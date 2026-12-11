#ifndef ALIEN_ML_RT_CUDA_SAMPLING_H
#define ALIEN_ML_RT_CUDA_SAMPLING_H

#include <float.h>
#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 On-GPU Token Sampling + Logit Processing + Fused SwiGLU
 * (sm_80 / sm_90, 0 spills, f32 + bf16 logits, 100% stream-ordered and
 * CUDA-Graph-capturable: no host round trip, no host-side allocation once the
 * workspace is warm).
 *
 *   SAMPLE_ARGMAX      greedy decode [B, V] -> [B] i32 (first index of the max,
 *                      NaN counts as the max, like torch.argmax). Multi-block per
 *                      row with a self-resetting last-block-done reduction.
 *   SAMPLE_TOPK_TOPP   temperature + top-k + top-p (nucleus) + multinomial with a
 *                      Philox-4x32-10 stream keyed by (seed, step, row). The step
 *                      counter lives in VRAM and is advanced on-device, so a
 *                      captured CUDA Graph replays with fresh randomness.
 *                      Paths:
 *                        mode 0  1 <= k <= 128: exact top-k (ties to lower id)
 *                                then softmax / top-p / inverse-CDF draw.
 *                                alien_sample_topk0_* (section 4b): per chunk,
 *                                a max-only 16-byte streaming pass, a bound t
 *                                from the per-thread maxima, a second pass that
 *                                compacts the keys >= t, rank counting (or a
 *                                radix select) of those few; the last block of
 *                                the row merges the C*k candidates the same
 *                                way. It runs only on shapes the chunked
 *                                radix-select kernel accepts (V >= 4096, chunk
 *                                <= 16384); other shapes take the chunked or
 *                                the general kernel exactly as before.
 *                        mode 1  top-p only: the same 128-candidate engine plus
 *                                exact full-vocab normalisation; rows whose
 *                                nucleus needs > 128 tokens are flagged and
 *                                finished by the general kernel. For B <= 2048
 *                                the same draws come from section 6's multi-CTA
 *                                kernels (tp1 / tp2 / tp4), which also replay the
 *                                general kernel's exact-mass nucleus and draw for
 *                                the flagged rows.
 *                        mode 2  plain multinomial (no top-k / top-p): one pass
 *                                of chunk log-sum-exp + an in-chunk rescan.
 *                        general one block per row, any k, any p: 8-bit radix
 *                                select over the row (counts for top-k, exact
 *                                64-bit fixed-point probability mass for top-p)
 *                                and an exact integer inverse-CDF draw.
 *                      Rows with no finite mass (all -inf, +inf or NaN logits)
 *                      fall back to the first index of the max (argmax rule).
 *                      Rows finished by the general fallback get probs 0 / ids -1
 *                      in the optional ranked outputs.
 *   SAMPLE_REP_PENALTY in-place HF/vLLM repetition penalty + OpenAI-style
 *                      presence/frequency penalties from a VRAM history buffer
 *                      [B, H] (negative ids are padding). Duplicates are counted
 *                      exactly in shared memory (8192-token vocab windows).
 *                      Penalties are f32 scalars: x / rep is IEEE division
 *                      (vLLM tensor semantics; HF's Python-float x / rep is
 *                      x * fp32(1/rep), within 1 ulp); bf16 logits are rounded
 *                      after each update (PyTorch with f32 penalty tensors).
 *   SWIGLU_SPLIT_FWD/BWD  SiLU(gate) * up over ONE combined [M, 2H] dual-projection
 *                      GEMM output (halves [gate | up] or interleaved pairs),
 *                      128-bit vectorised, bit-exact with PyTorch's unfused
 *                      F.silu(g) * u (libdevice expf sequence, bf16 rounding of
 *                      every intermediate PyTorch materialises).
 * ------------------------------------------------------------------------- */

/* dtype-specific element loads: LDRAW issues the load, CONV widens it to f32. */
#define SMP_F32_LDRAW(D, A, H)  "  ld.global.f32 " D ", [" A "];\n"
#define SMP_F32_CONV(D, H, T)   ""
#define SMP_BF16_LDRAW(D, A, H) "  ld.global.u16 " H ", [" A "];\n"
#define SMP_BF16_CONV(D, H, T)  "  cvt.u32.u16 " T ", " H "; shl.b32 " T ", " T ", 16; mov.b32 " D ", " T ";\n"

/* Order-preserving u32 key of an f32 (larger float -> larger key; -0 == +0; NaN -> max). */
#define SMP_KEYREGS "  .reg .f32 %kf; .reg .b32 %kb, %kn, %ko; .reg .pred %kq;\n"
#define SMP_KEY(K, F) \
    "  add.rn.f32 %kf, " F ", 0f00000000; mov.b32 %kb, %kf; not.b32 %kn, %kb; or.b32 %ko, %kb, 0x80000000;\n" \
    "  setp.lt.s32 %kq, %kb, 0; selp.b32 " K ", %kn, %ko, %kq; setp.nan.f32 %kq, " F ", " F "; selp.b32 " K ", 0xFFFFFFFF, " K ", %kq;\n"
#define SMP_UNKEY(F, K) \
    "  setp.ge.u32 %kq, " K ", 0x80000000; xor.b32 %ko, " K ", 0x80000000; not.b32 %kn, " K "; selp.b32 %kb, %ko, %kn, %kq; mov.b32 " F ", %kb;\n"

/* Philox-4x32-10 (Random123 / curand constants): counter %pc0..3, key %pk0..1. */
#define SMP_PHILOX_REGS "  .reg .b32 %pc0, %pc1, %pc2, %pc3, %pk0, %pk1, %ph0, %ph1, %pl0, %pl1;\n"
#define SMP_PHILOX_R \
    "  mul.hi.u32 %ph0, %pc0, 0xD2511F53; mul.lo.u32 %pl0, %pc0, 0xD2511F53; mul.hi.u32 %ph1, %pc2, 0xCD9E8D57; mul.lo.u32 %pl1, %pc2, 0xCD9E8D57;\n" \
    "  xor.b32 %pc0, %ph1, %pc1; xor.b32 %pc0, %pc0, %pk0; mov.b32 %pc1, %pl1; xor.b32 %pc2, %ph0, %pc3; xor.b32 %pc2, %pc2, %pk1; mov.b32 %pc3, %pl0;\n"
#define SMP_PHILOX_B "  add.u32 %pk0, %pk0, 0x9E3779B9; add.u32 %pk1, %pk1, 0xBB67AE85;\n"
#define SMP_PHILOX10 \
    SMP_PHILOX_R SMP_PHILOX_B SMP_PHILOX_R SMP_PHILOX_B SMP_PHILOX_R SMP_PHILOX_B SMP_PHILOX_R SMP_PHILOX_B \
    SMP_PHILOX_R SMP_PHILOX_B SMP_PHILOX_R SMP_PHILOX_B SMP_PHILOX_R SMP_PHILOX_B SMP_PHILOX_R SMP_PHILOX_B \
    SMP_PHILOX_R SMP_PHILOX_B SMP_PHILOX_R

/* DEN = 1 + expf(-X): bit-exact with libdevice __nv_expf as nvcc contracts it inside
 * PyTorch's silu / silu_backward kernels (x / (1 + exp(-x)), 1 / (1 + exp(-x))). */
#define SMP_SILU_REGS "  .reg .f32 %sn, %s1, %s2, %s3, %s4; .reg .b32 %si;\n"
#define SMP_SILU_DEN(DEN, X) \
    "  neg.f32 %sn, " X "; fma.rn.f32 %s1, %sn, 0f3BBB989D, 0f3F000000; cvt.sat.f32.f32 %s1, %s1;\n" \
    "  fma.rm.f32 %s2, %s1, 0f437C0000, 0f4B400001; add.rn.f32 %s3, %s2, 0fCB40007F; neg.f32 %s3, %s3;\n" \
    "  fma.rn.f32 %s3, %sn, 0f3FB8AA3B, %s3; fma.rn.f32 %s3, %sn, 0f32A57060, %s3;\n" \
    "  mov.b32 %si, %s2; shl.b32 %si, %si, 23; mov.b32 %s4, %si; ex2.approx.ftz.f32 %s3, %s3;\n" \
    "  fma.rn.f32 " DEN ", %s3, %s4, 0f3F800000;\n"

/* bf16 helpers: RNE round of an f32 register through bf16 and back, and word halves. */
#define SMP_BF16_ROUND(F, H, T) "  cvt.rn.bf16.f32 " H ", " F "; cvt.u32.u16 " T ", " H "; shl.b32 " T ", " T ", 16; mov.b32 " F ", " T ";\n"
#define SMP_BF16_LO(F, W, T) "  shl.b32 " T ", " W ", 16; mov.b32 " F ", " T ";\n"
#define SMP_BF16_HI(F, W, T) "  and.b32 " T ", " W ", 0xFFFF0000; mov.b32 " F ", " T ";\n"

/* Exact 64-bit shared-memory accumulation without the CAS spin loop that a 64-bit
 * shared atomic compiles to on sm_80: the value lives as (lo, hi) u32 words, the low word
 * is added with atom.add (old value -> carry) and the high word gets hi + carry. */
#define SMP_SADD64(PRED, ALO, AHI, Q) \
    "  mov.b64 {%sxl, %sxh}, " Q "; @" PRED " atom.shared.add.u32 %sxo, [" ALO "], %sxl; add.u32 %sxs, %sxo, %sxl;\n" \
    "  setp.lt.u32 %sxq, %sxs, %sxl; selp.u32 %sxc, 1, 0, %sxq; add.u32 %sxh, %sxh, %sxc; @" PRED " red.shared.add.u32 [" AHI "], %sxh;\n"
#define SMP_SADD64_REGS "  .reg .b32 %sxl, %sxh, %sxo, %sxs, %sxc; .reg .pred %sxq;\n"

/* -------------------------------------------------------------------------
 * Block radix select (256 threads) of the k largest composites (key desc, rev desc)
 * among n elements whose u32 keys sit in s_buf[0..n). 8-bit digits: passes 0..3 walk
 * key bits 31..0, passes 4..6 walk rev bits 23..0 (rev = reversed index, so equal
 * keys prefer the lower token id). Exits as soon as the chosen bin holds exactly the
 * remaining count. Result: s_var[0] = cut key, s_var[1] = cut rev; an element is
 * selected iff key > cut || (key == cut && rev >= cut_rev). Exactly min(k, n) are.
 * In: %rsN, %rsK; REV computes %rv for element %ri. s_var[4] (emit counter) := 0.
 * ------------------------------------------------------------------------- */
#define SMP_DIGIT_SELECT(P) \
    "  shl.b32 %dt0, %ln, 3; mov.u32 %dt1, 248; sub.u32 %dt1, %dt1, %dt0; shl.b32 %dt2, %dt1, 2; add.u32 %dt2, %ahist, %dt2;\n" \
    "  ld.shared.u32 %dh0, [%dt2+28]; ld.shared.u32 %dh1, [%dt2+24]; ld.shared.u32 %dh2, [%dt2+20]; ld.shared.u32 %dh3, [%dt2+16];\n" \
    "  ld.shared.u32 %dh4, [%dt2+12]; ld.shared.u32 %dh5, [%dt2+8]; ld.shared.u32 %dh6, [%dt2+4]; ld.shared.u32 %dh7, [%dt2];\n" \
    "  mov.u32 %dc1, %dh0; add.u32 %dc2, %dc1, %dh1; add.u32 %dc3, %dc2, %dh2; add.u32 %dc4, %dc3, %dh3;\n" \
    "  add.u32 %dc5, %dc4, %dh4; add.u32 %dc6, %dc5, %dh5; add.u32 %dc7, %dc6, %dh6; add.u32 %dsum, %dc7, %dh7; mov.u32 %dinc, %dsum;\n" \
    "  shfl.sync.up.b32 %dt3|%dq0, %dinc, 1, 0, 0xffffffff; @%dq0 add.u32 %dinc, %dinc, %dt3;\n" \
    "  shfl.sync.up.b32 %dt3|%dq0, %dinc, 2, 0, 0xffffffff; @%dq0 add.u32 %dinc, %dinc, %dt3;\n" \
    "  shfl.sync.up.b32 %dt3|%dq0, %dinc, 4, 0, 0xffffffff; @%dq0 add.u32 %dinc, %dinc, %dt3;\n" \
    "  shfl.sync.up.b32 %dt3|%dq0, %dinc, 8, 0, 0xffffffff; @%dq0 add.u32 %dinc, %dinc, %dt3;\n" \
    "  shfl.sync.up.b32 %dt3|%dq0, %dinc, 16, 0, 0xffffffff; @%dq0 add.u32 %dinc, %dinc, %dt3;\n" \
    "  setp.ge.u32 %dq1, %dinc, %rkr; vote.sync.ballot.b32 %dbal, %dq1, 0xffffffff;\n" \
    "  neg.s32 %dt4, %dbal; and.b32 %dt4, %dt4, %dbal; bfind.u32 %dL, %dt4;\n" \
    "  setp.ne.u32 %dq0, %ln, %dL; @%dq0 bra " P "DSE;\n" \
    "  sub.u32 %dex, %dinc, %dsum; sub.u32 %dneed, %rkr, %dex;\n" \
    "  mov.u32 %dsj, 7; mov.u32 %dscb, %dc7; mov.u32 %dsh, %dh7;\n" \
    "  setp.ge.u32 %dq2, %dc7, %dneed; @%dq2 mov.u32 %dsj, 6; @%dq2 mov.u32 %dscb, %dc6; @%dq2 mov.u32 %dsh, %dh6;\n" \
    "  setp.ge.u32 %dq2, %dc6, %dneed; @%dq2 mov.u32 %dsj, 5; @%dq2 mov.u32 %dscb, %dc5; @%dq2 mov.u32 %dsh, %dh5;\n" \
    "  setp.ge.u32 %dq2, %dc5, %dneed; @%dq2 mov.u32 %dsj, 4; @%dq2 mov.u32 %dscb, %dc4; @%dq2 mov.u32 %dsh, %dh4;\n" \
    "  setp.ge.u32 %dq2, %dc4, %dneed; @%dq2 mov.u32 %dsj, 3; @%dq2 mov.u32 %dscb, %dc3; @%dq2 mov.u32 %dsh, %dh3;\n" \
    "  setp.ge.u32 %dq2, %dc3, %dneed; @%dq2 mov.u32 %dsj, 2; @%dq2 mov.u32 %dscb, %dc2; @%dq2 mov.u32 %dsh, %dh2;\n" \
    "  setp.ge.u32 %dq2, %dc2, %dneed; @%dq2 mov.u32 %dsj, 1; @%dq2 mov.u32 %dscb, %dc1; @%dq2 mov.u32 %dsh, %dh1;\n" \
    "  setp.ge.u32 %dq2, %dc1, %dneed; @%dq2 mov.u32 %dsj, 0; @%dq2 mov.u32 %dscb, 0; @%dq2 mov.u32 %dsh, %dh0;\n" \
    "  add.u32 %dd, %dt1, 7; sub.u32 %dd, %dd, %dsj; sub.u32 %dnk, %dneed, %dscb;\n" \
    "  shl.b32 %dt5, %dd, %rsh; or.b32 %dt6, %rph, %dt5; or.b32 %dt7, %rpl, %dt5;\n" \
    "  selp.b32 %dt6, %dt6, %rph, %rpk; selp.b32 %dt7, %rpl, %dt7, %rpk;\n" \
    "  setp.eq.u32 %dq3, %dsh, %dnk; setp.eq.u32 %dq4, %rp, 6; or.pred %dq3, %dq3, %dq4; selp.u32 %dt8, 1, 0, %dq3;\n" \
    "  st.shared.u32 [%avar], %dt6; st.shared.u32 [%avar+4], %dt7; st.shared.u32 [%avar+8], %dnk;\n" \
    "  st.shared.u32 [%avar+12], %dt8; st.shared.u32 [%avar+20], %dsh;\n"

#define SMP_DIGIT_REGS \
    "  .reg .b32 %dt0, %dt1, %dt2, %dt3, %dt4, %dt5, %dt6, %dt7, %dt8, %dh0, %dh1, %dh2, %dh3, %dh4, %dh5, %dh6, %dh7;\n" \
    "  .reg .b32 %dc1, %dc2, %dc3, %dc4, %dc5, %dc6, %dc7, %dsum, %dinc, %dbal, %dL, %dex, %dneed, %dsj, %dscb, %dsh, %dd, %dnk;\n" \
    "  .reg .pred %dq0, %dq1, %dq2, %dq3, %dq4;\n"

#define SMP_RADIX_REGS \
    "  .reg .b32 %rsN, %rsK, %rp, %rph, %rpl, %rkr, %rdn, %rsh, %rmh, %rml, %ri, %rk, %rv;\n" \
    "  .reg .b32 %rt0, %rt1, %rt2, %rt3, %rt4, %rt5, %rt6, %rt7, %rt8, %rt9; .reg .pred %rpk, %rq0, %rq1, %rq2, %rq3;\n"

#define SMP_RADIX_SELECT(P, REV) \
    "  setp.ne.u32 %rq0, %tx, 0; @%rq0 bra " P "I1;\n" \
    "  mov.u32 %rt0, 0; st.shared.u32 [%avar], %rt0; st.shared.u32 [%avar+4], %rt0; st.shared.u32 [%avar+8], %rsK; st.shared.u32 [%avar+16], %rt0;\n" \
    "  setp.ge.s32 %rq1, %rsK, %rsN; selp.u32 %rt0, 1, 0, %rq1; st.shared.u32 [%avar+12], %rt0;\n" \
    P "I1:\n" \
    "  barrier.sync 0; mov.u32 %rp, 0;\n" \
    P "PASS:\n" \
    "  ld.shared.u32 %rdn, [%avar+12]; setp.ne.u32 %rq0, %rdn, 0; @%rq0 bra " P "END;\n" \
    "  ld.shared.u32 %rph, [%avar]; ld.shared.u32 %rpl, [%avar+4]; ld.shared.u32 %rkr, [%avar+8];\n" \
    "  setp.lt.u32 %rpk, %rp, 4; shl.b32 %rt0, %rp, 3;\n" \
    "  mov.u32 %rt1, 24; sub.u32 %rt1, %rt1, %rt0; mov.u32 %rt2, 48; sub.u32 %rt2, %rt2, %rt0; selp.b32 %rsh, %rt1, %rt2, %rpk;\n" \
    "  mov.b32 %rt3, 0xFFFFFFFF; mov.u32 %rt1, 32; sub.u32 %rt1, %rt1, %rt0; shl.b32 %rmh, %rt3, %rt1; selp.b32 %rmh, %rmh, %rt3, %rpk;\n" \
    "  mov.u32 %rt2, 56; sub.u32 %rt2, %rt2, %rt0; shl.b32 %rml, %rt3, %rt2; and.b32 %rml, %rml, 0x00FFFFFF; selp.b32 %rml, 0, %rml, %rpk;\n" \
    "  shl.b32 %rt4, %tx, 2; add.u32 %rt4, %ahist, %rt4; mov.u32 %rt0, 0; st.shared.u32 [%rt4], %rt0;\n" \
    "  barrier.sync 0; mov.u32 %ri, %tx;\n" \
    P "H:\n" \
    "  sub.s32 %rt5, %ri, %ln; setp.ge.s32 %rq0, %rt5, %rsN; @%rq0 bra " P "HE;\n" \
    "  setp.lt.s32 %rq3, %ri, %rsN; shl.b32 %rt5, %ri, 2; add.u32 %rt5, %abuf, %rt5; mov.u32 %rk, 0; @%rq3 ld.shared.u32 %rk, [%rt5];\n" \
    REV \
    "  and.b32 %rt6, %rk, %rmh; setp.eq.u32 %rq1, %rt6, %rph; and.b32 %rt7, %rv, %rml; setp.eq.u32 %rq2, %rt7, %rpl; and.pred %rq1, %rq1, %rq2;\n" \
    "  and.pred %rq1, %rq1, %rq3; selp.b32 %rt8, %rk, %rv, %rpk; shr.b32 %rt8, %rt8, %rsh; and.b32 %rt8, %rt8, 255;\n" \
    "  shl.b32 %rt8, %rt8, 2; add.u32 %rt8, %ahist, %rt8; @%rq1 red.shared.add.u32 [%rt8], 1;\n" \
    "  add.s32 %ri, %ri, 256; bra.uni " P "H;\n" \
    P "HE:\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %rq0, %wp, 0; @%rq0 bra " P "DSE;\n" \
    SMP_DIGIT_SELECT(P) \
    P "DSE:\n" \
    "  barrier.sync 0; add.u32 %rp, %rp, 1; setp.lt.u32 %rq0, %rp, 7; @%rq0 bra " P "PASS;\n" \
    P "END:\n" \
    "  barrier.sync 0;\n"

/* -------------------------------------------------------------------------
 * 0. Workspace zero fill
 * ------------------------------------------------------------------------- */
#define SMP_PTX_ZERO \
    ".visible .entry alien_sample_zero_u32(.param .u64 p_ptr, .param .u64 p_n) .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p0; .reg .b32 %r<4>; .reg .b64 %rd<5>;\n" \
    "  ld.param.u64 %rd0, [p_ptr]; ld.param.u64 %rd1, [p_n];\n" \
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %tid.x; mov.u32 %r2, 0;\n" \
    "  mul.wide.u32 %rd2, %r0, 256; cvt.u64.u32 %rd3, %r1; add.u64 %rd2, %rd2, %rd3;\n" \
    "  setp.ge.u64 %p0, %rd2, %rd1; @%p0 bra ZR_END;\n" \
    "  shl.b64 %rd4, %rd2, 2; add.u64 %rd4, %rd0, %rd4; st.global.u32 [%rd4], %r2;\n" \
    "ZR_END: ret;\n" \
    "}\n"

/* -------------------------------------------------------------------------
 * 1. Argmax: grid (C chunks, B rows) x 256 threads. Each element becomes the u64
 * composite (key << 32 | ~idx); the row argmax is the max composite. Blocks fold into
 * best[b] with red.max.u64; the last-arriving block emits ~low32 and resets best/cnt.
 * ------------------------------------------------------------------------- */
#define SMP_AM_STEP(F, I) \
    SMP_KEY("%r30", F) \
    "  not.b32 %r31, " I "; mov.b64 %rd12, {%r31, %r30}; max.u64 %rd5, %rd5, %rd12;\n"
#define SMP_U64MAX_BFLY(R, OFF) \
    "  mov.b64 {%r32, %r33}, " R "; shfl.sync.bfly.b32 %r34, %r32, " OFF ", 0x1f, 0xffffffff;\n" \
    "  shfl.sync.bfly.b32 %r35, %r33, " OFF ", 0x1f, 0xffffffff; mov.b64 %rd13, {%r34, %r35}; max.u64 " R ", " R ", %rd13;\n"

#define SMP_PTX_ARGMAX(SUF, EB, O1, O2, O3, LDRAW, CONV) \
    ".visible .entry alien_sample_argmax_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_out, .param .u64 p_best, .param .u64 p_cnt,\n" \
    "  .param .s32 p_V, .param .s32 p_L, .param .s32 p_C\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<6>; .reg .b16 %h<4>; .reg .b32 %r<40>; .reg .b64 %rd<16>; .reg .f32 %f<4>;\n" \
    SMP_KEYREGS \
    "  .shared .align 8 .b64 s_amb[8];\n" \
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_out]; ld.param.u64 %rd2, [p_best]; ld.param.u64 %rd3, [p_cnt];\n" \
    "  ld.param.s32 %r0, [p_V]; ld.param.s32 %r1, [p_L]; ld.param.s32 %r2, [p_C];\n" \
    "  mov.u32 %r3, %ctaid.x; mov.u32 %r4, %ctaid.y; mov.u32 %r5, %tid.x;\n" \
    "  mul.lo.s32 %r6, %r3, %r1; add.s32 %r7, %r6, %r1; min.s32 %r7, %r7, %r0;\n" \
    "  mul.wide.s32 %rd4, %r4, %r0; mul.lo.s64 %rd4, %rd4, " EB "; add.s64 %rd4, %rd0, %rd4;\n" \
    "  mov.b64 %rd5, 0; add.s32 %r8, %r6, %r5;\n" \
    "AM_L4:\n" \
    "  add.s32 %r9, %r8, 768; setp.ge.s32 %p0, %r9, %r7; @%p0 bra AM_L1;\n" \
    "  mul.wide.s32 %rd6, %r8, " EB "; add.s64 %rd6, %rd4, %rd6;\n" \
    LDRAW("%f0", "%rd6", "%h0") LDRAW("%f1", "%rd6+" O1, "%h1") LDRAW("%f2", "%rd6+" O2, "%h2") LDRAW("%f3", "%rd6+" O3, "%h3") \
    CONV("%f0", "%h0", "%r10") CONV("%f1", "%h1", "%r11") CONV("%f2", "%h2", "%r12") CONV("%f3", "%h3", "%r13") \
    SMP_AM_STEP("%f0", "%r8") \
    "  add.s32 %r14, %r8, 256;\n" SMP_AM_STEP("%f1", "%r14") \
    "  add.s32 %r14, %r8, 512;\n" SMP_AM_STEP("%f2", "%r14") \
    "  add.s32 %r14, %r8, 768;\n" SMP_AM_STEP("%f3", "%r14") \
    "  add.s32 %r8, %r8, 1024; bra.uni AM_L4;\n" \
    "AM_L1:\n" \
    "  setp.ge.s32 %p0, %r8, %r7; @%p0 bra AM_RED;\n" \
    "  mul.wide.s32 %rd6, %r8, " EB "; add.s64 %rd6, %rd4, %rd6;\n" \
    LDRAW("%f0", "%rd6", "%h0") CONV("%f0", "%h0", "%r10") SMP_AM_STEP("%f0", "%r8") \
    "  add.s32 %r8, %r8, 256; bra.uni AM_L1;\n" \
    "AM_RED:\n" \
    SMP_U64MAX_BFLY("%rd5", "16") SMP_U64MAX_BFLY("%rd5", "8") SMP_U64MAX_BFLY("%rd5", "4") \
    SMP_U64MAX_BFLY("%rd5", "2") SMP_U64MAX_BFLY("%rd5", "1") \
    "  and.b32 %r15, %r5, 31; shr.u32 %r16, %r5, 5; mov.u32 %r17, s_amb;\n" \
    "  setp.ne.u32 %p1, %r15, 0; shl.b32 %r18, %r16, 3; add.u32 %r18, %r17, %r18;\n" \
    "  @!%p1 st.shared.u64 [%r18], %rd5;\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %p2, %r16, 0; @%p2 bra AM_END;\n" \
    "  mov.b64 %rd5, 0; setp.lt.u32 %p3, %r15, 8; shl.b32 %r18, %r15, 3; add.u32 %r18, %r17, %r18;\n" \
    "  @%p3 ld.shared.u64 %rd5, [%r18];\n" \
    SMP_U64MAX_BFLY("%rd5", "4") SMP_U64MAX_BFLY("%rd5", "2") SMP_U64MAX_BFLY("%rd5", "1") \
    "  setp.ne.u32 %p1, %r15, 0; @%p1 bra AM_END;\n" \
    "  mul.wide.s32 %rd7, %r4, 4; add.s64 %rd8, %rd1, %rd7;\n" \
    "  setp.ne.s32 %p4, %r2, 1; @%p4 bra AM_MULTI;\n" \
    "  mov.b64 {%r19, %r20}, %rd5; not.b32 %r19, %r19; st.global.s32 [%rd8], %r19; bra.uni AM_END;\n" \
    "AM_MULTI:\n" \
    "  mul.wide.s32 %rd9, %r4, 8; add.s64 %rd9, %rd2, %rd9; red.global.max.u64 [%rd9], %rd5;\n" \
    "  membar.gl; add.s64 %rd10, %rd3, %rd7; atom.global.add.u32 %r21, [%rd10], 1;\n" \
    "  add.s32 %r22, %r2, -1; setp.ne.u32 %p5, %r21, %r22; @%p5 bra AM_END;\n" \
    "  membar.gl; mov.b64 %rd14, 0; atom.global.exch.b64 %rd11, [%rd9], %rd14; mov.u32 %r23, 0; st.global.u32 [%rd10], %r23;\n" \
    "  mov.b64 {%r19, %r20}, %rd11; not.b32 %r19, %r19; st.global.s32 [%rd8], %r19;\n" \
    "AM_END: ret;\n" \
    "}\n"

/* -------------------------------------------------------------------------
 * 2. Repetition / presence / frequency penalty, in place. grid (ceil(V/8192), B) x 256.
 * Each block owns an 8192-token vocab window: exact per-token history counts in shared
 * memory, then only tokens with count > 0 are rewritten:
 *   x1 = x < 0 ? x * rep : x / rep;  x2 = x1 - freq * count;  x3 = x2 - presence
 * (bf16: every step rounded to bf16 exactly like the equivalent PyTorch ops).
 * ------------------------------------------------------------------------- */
#define SMP_REP_APPLY_F32 \
    "  setp.lt.f32 %p2, %f3, 0f00000000; mul.rn.f32 %f4, %f3, %f0; div.rn.f32 %f5, %f3, %f0; selp.f32 %f6, %f4, %f5, %p2;\n" \
    "  cvt.rn.f32.u32 %f7, %r13; mul.rn.f32 %f8, %f2, %f7; sub.rn.f32 %f9, %f6, %f8; sub.rn.f32 %f10, %f9, %f1;\n" \
    "  st.global.f32 [%rd6], %f10;\n"
#define SMP_REP_APPLY_BF16 \
    "  setp.lt.f32 %p2, %f3, 0f00000000; mul.rn.f32 %f4, %f3, %f0; div.rn.f32 %f5, %f3, %f0; selp.f32 %f6, %f4, %f5, %p2;\n" \
    SMP_BF16_ROUND("%f6", "%h1", "%r15") \
    "  cvt.rn.f32.u32 %f7, %r13; mul.rn.f32 %f8, %f2, %f7; sub.rn.f32 %f9, %f6, %f8;\n" \
    SMP_BF16_ROUND("%f9", "%h2", "%r16") \
    "  sub.rn.f32 %f10, %f9, %f1; cvt.rn.bf16.f32 %h3, %f10; st.global.b16 [%rd6], %h3;\n"

#define SMP_PTX_REPPEN(SUF, EB, LDRAW, CONV, APPLY) \
    ".visible .entry alien_sample_rep_penalty_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_hist, .param .s32 p_V, .param .s32 p_H,\n" \
    "  .param .f32 p_rep, .param .f32 p_pres, .param .f32 p_freq\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<4>; .reg .b16 %h<4>; .reg .b32 %r<20>; .reg .b64 %rd<8>; .reg .f32 %f<12>;\n" \
    "  .shared .align 16 .b32 s_rpc[8192];\n" \
    "  ld.param.u64 %rd0, [p_x]; ld.param.u64 %rd1, [p_hist]; ld.param.s32 %r0, [p_V]; ld.param.s32 %r1, [p_H];\n" \
    "  ld.param.f32 %f0, [p_rep]; ld.param.f32 %f1, [p_pres]; ld.param.f32 %f2, [p_freq];\n" \
    "  mov.u32 %r2, %ctaid.x; mov.u32 %r3, %ctaid.y; mov.u32 %r4, %tid.x;\n" \
    "  shl.b32 %r5, %r2, 13; sub.s32 %r6, %r0, %r5; min.s32 %r6, %r6, 8192;\n" \
    "  mov.u32 %r7, s_rpc; shl.b32 %r8, %r4, 7; add.u32 %r8, %r7, %r8; mov.u32 %r17, 0;\n" \
    "  st.shared.v4.u32 [%r8], {%r17, %r17, %r17, %r17}; st.shared.v4.u32 [%r8+16], {%r17, %r17, %r17, %r17};\n" \
    "  st.shared.v4.u32 [%r8+32], {%r17, %r17, %r17, %r17}; st.shared.v4.u32 [%r8+48], {%r17, %r17, %r17, %r17};\n" \
    "  st.shared.v4.u32 [%r8+64], {%r17, %r17, %r17, %r17}; st.shared.v4.u32 [%r8+80], {%r17, %r17, %r17, %r17};\n" \
    "  st.shared.v4.u32 [%r8+96], {%r17, %r17, %r17, %r17}; st.shared.v4.u32 [%r8+112], {%r17, %r17, %r17, %r17};\n" \
    "  barrier.sync 0;\n" \
    "  mul.wide.s32 %rd2, %r3, %r1; shl.b64 %rd2, %rd2, 2; add.s64 %rd2, %rd1, %rd2; mov.u32 %r9, %r4;\n" \
    "RP_H:\n" \
    "  setp.ge.s32 %p0, %r9, %r1; @%p0 bra RP_HE;\n" \
    "  mul.wide.s32 %rd3, %r9, 4; add.s64 %rd3, %rd2, %rd3; ld.global.nc.s32 %r10, [%rd3];\n" \
    "  sub.s32 %r11, %r10, %r5; setp.lt.u32 %p1, %r11, %r6;\n" \
    "  shl.b32 %r12, %r11, 2; add.u32 %r12, %r7, %r12; @%p1 red.shared.add.u32 [%r12], 1;\n" \
    "  add.s32 %r9, %r9, 256; bra.uni RP_H;\n" \
    "RP_HE:\n" \
    "  barrier.sync 0;\n" \
    "  mul.wide.s32 %rd4, %r3, %r0; cvt.s64.s32 %rd5, %r5; add.s64 %rd4, %rd4, %rd5; mul.lo.s64 %rd4, %rd4, " EB "; add.s64 %rd4, %rd0, %rd4;\n" \
    "  mov.u32 %r9, %r4;\n" \
    "RP_A:\n" \
    "  setp.ge.s32 %p0, %r9, %r6; @%p0 bra RP_END;\n" \
    "  shl.b32 %r12, %r9, 2; add.u32 %r12, %r7, %r12; ld.shared.u32 %r13, [%r12];\n" \
    "  setp.eq.u32 %p1, %r13, 0; @%p1 bra RP_NEXT;\n" \
    "  mul.wide.s32 %rd6, %r9, " EB "; add.s64 %rd6, %rd4, %rd6;\n" \
    LDRAW("%f3", "%rd6", "%h0") CONV("%f3", "%h0", "%r14") \
    APPLY \
    "RP_NEXT:\n" \
    "  add.s32 %r9, %r9, 256; bra.uni RP_A;\n" \
    "RP_END: ret;\n" \
    "}\n"

/* -------------------------------------------------------------------------
 * 3. Fused dual-projection SwiGLU over gate_up [M, 2H] (layout 0: [gate | up] halves,
 * layout 1: interleaved (gate_j, up_j) pairs). grid (ceil(H/VW/256), min(M, 65535)).
 * Vector kernels need H % 4 == 0 (f32) / H % 8 == 0 (bf16) and 16-byte aligned rows;
 * the scalar kernels handle anything else.
 *   fwd: out = silu(g) * u
 *   bwd: du = dout * silu(g);  dg = silu_backward(dout * u, g)
 * ------------------------------------------------------------------------- */
#define SMP_SWF_F32(O, G, U) \
    SMP_SILU_DEN("%fd", G) "  div.rn.f32 %fs, " G ", %fd; mul.rn.f32 " O ", %fs, " U ";\n"
#define SMP_SWB_F32(DG, DU, G, U, D) \
    SMP_SILU_DEN("%fd", G) "  div.rn.f32 %fs, " G ", %fd; mul.rn.f32 " DU ", " D ", %fs; mul.rn.f32 %fy, " D ", " U ";\n" \
    "  rcp.rn.f32 %fr, %fd; mul.rn.f32 %fa, %fy, %fr; sub.rn.f32 %fb, %fone, %fr; fma.rn.f32 %fb, " G ", %fb, 0f3F800000; mul.rn.f32 " DG ", %fa, %fb;\n"
/* bf16: G, U, D are f32 registers holding bf16 values; HO / HDG / HDU are b16 results. */
#define SMP_SWF_BF16(HO, G, U) \
    SMP_SILU_DEN("%fd", G) "  div.rn.f32 %fs, " G ", %fd;\n" SMP_BF16_ROUND("%fs", "%hq", "%tq") \
    "  mul.rn.f32 %fo, %fs, " U "; cvt.rn.bf16.f32 " HO ", %fo;\n"
#define SMP_SWB_BF16(HDG, HDU, G, U, D) \
    SMP_SILU_DEN("%fd", G) "  div.rn.f32 %fs, " G ", %fd;\n" SMP_BF16_ROUND("%fs", "%hq", "%tq") \
    "  mul.rn.f32 %fo, " D ", %fs; cvt.rn.bf16.f32 " HDU ", %fo; mul.rn.f32 %fy, " D ", " U ";\n" SMP_BF16_ROUND("%fy", "%hq", "%tq") \
    "  rcp.rn.f32 %fr, %fd; mul.rn.f32 %fa, %fy, %fr; sub.rn.f32 %fb, %fone, %fr; fma.rn.f32 %fb, " G ", %fb, 0f3F800000;\n" \
    "  mul.rn.f32 %fo, %fa, %fb; cvt.rn.bf16.f32 " HDG ", %fo;\n"
#define SMP_SW_REGS \
    SMP_SILU_REGS \
    "  .reg .f32 %fd, %fs, %fo, %fy, %fr, %fa, %fb, %fone; .reg .b16 %hq; .reg .b32 %tq;\n"

/* Row loop prologue shared by the vector kernels: %j = vector index, %m = row. */
#define SMP_SW_PROLOGUE(VSH) \
    "  mov.u32 %r0, %ctaid.x; mov.u32 %r1, %tid.x; mad.lo.s32 %r2, %r0, 256, %r1;\n" \
    "  shr.s32 %r3, %r5, " VSH "; setp.ge.s32 %p0, %r2, %r3; @%p0 bra SW_END;\n" \
    "  mov.u32 %r7, %ctaid.y; mov.u32 %r8, %nctaid.y; setp.ne.s32 %p1, %r6, 0; mov.f32 %fone, 0f3F800000;\n"

#define SMP_PTX_SWIGLU_FWD_F32 \
    ".visible .entry alien_swiglu_fwd_v_f32(\n" \
    "  .param .u64 p_gu, .param .u64 p_out, .param .s32 p_M, .param .s32 p_H, .param .s32 p_layout\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<4>; .reg .b32 %r<12>; .reg .b64 %rd<12>; .reg .f32 %g<4>, %u<4>, %o<4>;\n" \
    SMP_SW_REGS \
    "  ld.param.u64 %rd0, [p_gu]; ld.param.u64 %rd1, [p_out]; ld.param.s32 %r4, [p_M]; ld.param.s32 %r5, [p_H]; ld.param.s32 %r6, [p_layout];\n" \
    SMP_SW_PROLOGUE("2") \
    "  mul.wide.s32 %rd2, %r5, 8; mul.wide.s32 %rd3, %r5, 4; mul.wide.s32 %rd4, %r2, 16; mul.wide.s32 %rd5, %r2, 32;\n" \
    "SW_ROW:\n" \
    "  setp.ge.s32 %p0, %r7, %r4; @%p0 bra SW_END;\n" \
    "  cvt.s64.s32 %rd6, %r7; mul.lo.s64 %rd7, %rd6, %rd2; add.s64 %rd7, %rd0, %rd7; mul.lo.s64 %rd8, %rd6, %rd3; add.s64 %rd8, %rd1, %rd8;\n" \
    "  @%p1 bra SW_IL;\n" \
    "  add.s64 %rd9, %rd7, %rd4; ld.global.nc.v4.f32 {%g0, %g1, %g2, %g3}, [%rd9]; add.s64 %rd9, %rd9, %rd3;\n" \
    "  ld.global.nc.v4.f32 {%u0, %u1, %u2, %u3}, [%rd9]; bra.uni SW_CMP;\n" \
    "SW_IL:\n" \
    "  add.s64 %rd9, %rd7, %rd5; ld.global.nc.v4.f32 {%g0, %u0, %g1, %u1}, [%rd9]; ld.global.nc.v4.f32 {%g2, %u2, %g3, %u3}, [%rd9+16];\n" \
    "SW_CMP:\n" \
    SMP_SWF_F32("%o0", "%g0", "%u0") SMP_SWF_F32("%o1", "%g1", "%u1") SMP_SWF_F32("%o2", "%g2", "%u2") SMP_SWF_F32("%o3", "%g3", "%u3") \
    "  add.s64 %rd10, %rd8, %rd4; st.global.v4.f32 [%rd10], {%o0, %o1, %o2, %o3};\n" \
    "  add.s32 %r7, %r7, %r8; bra.uni SW_ROW;\n" \
    "SW_END: ret;\n" \
    "}\n"

#define SMP_PTX_SWIGLU_BWD_F32 \
    ".visible .entry alien_swiglu_bwd_v_f32(\n" \
    "  .param .u64 p_gu, .param .u64 p_dout, .param .u64 p_dgu, .param .s32 p_M, .param .s32 p_H, .param .s32 p_layout\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<4>; .reg .b32 %r<12>; .reg .b64 %rd<16>; .reg .f32 %g<4>, %u<4>, %d<4>, %eg<4>, %eu<4>;\n" \
    SMP_SW_REGS \
    "  ld.param.u64 %rd0, [p_gu]; ld.param.u64 %rd1, [p_dout]; ld.param.u64 %rd11, [p_dgu];\n" \
    "  ld.param.s32 %r4, [p_M]; ld.param.s32 %r5, [p_H]; ld.param.s32 %r6, [p_layout];\n" \
    SMP_SW_PROLOGUE("2") \
    "  mul.wide.s32 %rd2, %r5, 8; mul.wide.s32 %rd3, %r5, 4; mul.wide.s32 %rd4, %r2, 16; mul.wide.s32 %rd5, %r2, 32;\n" \
    "SW_ROW:\n" \
    "  setp.ge.s32 %p0, %r7, %r4; @%p0 bra SW_END;\n" \
    "  cvt.s64.s32 %rd6, %r7; mul.lo.s64 %rd7, %rd6, %rd2; add.s64 %rd12, %rd11, %rd7; add.s64 %rd7, %rd0, %rd7;\n" \
    "  mul.lo.s64 %rd8, %rd6, %rd3; add.s64 %rd8, %rd1, %rd8; add.s64 %rd8, %rd8, %rd4; ld.global.nc.v4.f32 {%d0, %d1, %d2, %d3}, [%rd8];\n" \
    "  @%p1 bra SW_IL;\n" \
    "  add.s64 %rd9, %rd7, %rd4; ld.global.nc.v4.f32 {%g0, %g1, %g2, %g3}, [%rd9]; add.s64 %rd9, %rd9, %rd3;\n" \
    "  ld.global.nc.v4.f32 {%u0, %u1, %u2, %u3}, [%rd9]; bra.uni SW_CMP;\n" \
    "SW_IL:\n" \
    "  add.s64 %rd9, %rd7, %rd5; ld.global.nc.v4.f32 {%g0, %u0, %g1, %u1}, [%rd9]; ld.global.nc.v4.f32 {%g2, %u2, %g3, %u3}, [%rd9+16];\n" \
    "SW_CMP:\n" \
    SMP_SWB_F32("%eg0", "%eu0", "%g0", "%u0", "%d0") SMP_SWB_F32("%eg1", "%eu1", "%g1", "%u1", "%d1") \
    SMP_SWB_F32("%eg2", "%eu2", "%g2", "%u2", "%d2") SMP_SWB_F32("%eg3", "%eu3", "%g3", "%u3", "%d3") \
    "  @%p1 bra SW_SIL;\n" \
    "  add.s64 %rd10, %rd12, %rd4; st.global.v4.f32 [%rd10], {%eg0, %eg1, %eg2, %eg3}; add.s64 %rd10, %rd10, %rd3;\n" \
    "  st.global.v4.f32 [%rd10], {%eu0, %eu1, %eu2, %eu3}; bra.uni SW_NEXT;\n" \
    "SW_SIL:\n" \
    "  add.s64 %rd10, %rd12, %rd5; st.global.v4.f32 [%rd10], {%eg0, %eu0, %eg1, %eu1}; st.global.v4.f32 [%rd10+16], {%eg2, %eu2, %eg3, %eu3};\n" \
    "SW_NEXT:\n" \
    "  add.s32 %r7, %r7, %r8; bra.uni SW_ROW;\n" \
    "SW_END: ret;\n" \
    "}\n"

/* bf16 vector kernels: 8 elements (128 bits of output) per thread. */
#define SMP_SWF_BF16_PAIR(WO, WG, WU) \
    SMP_BF16_LO("%xg", WG, "%tq") SMP_BF16_LO("%xu", WU, "%tq") SMP_SWF_BF16("%ha", "%xg", "%xu") \
    SMP_BF16_HI("%xg", WG, "%tq") SMP_BF16_HI("%xu", WU, "%tq") SMP_SWF_BF16("%hb", "%xg", "%xu") \
    "  mov.b32 " WO ", {%ha, %hb};\n"
/* interleaved: word W holds (gate | up << 16) for one column. */
#define SMP_SWF_BF16_IL(WO, W0, W1) \
    SMP_BF16_LO("%xg", W0, "%tq") SMP_BF16_HI("%xu", W0, "%tq") SMP_SWF_BF16("%ha", "%xg", "%xu") \
    SMP_BF16_LO("%xg", W1, "%tq") SMP_BF16_HI("%xu", W1, "%tq") SMP_SWF_BF16("%hb", "%xg", "%xu") \
    "  mov.b32 " WO ", {%ha, %hb};\n"

#define SMP_PTX_SWIGLU_FWD_BF16 \
    ".visible .entry alien_swiglu_fwd_v_bf16(\n" \
    "  .param .u64 p_gu, .param .u64 p_out, .param .s32 p_M, .param .s32 p_H, .param .s32 p_layout\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<4>; .reg .b32 %r<12>; .reg .b64 %rd<12>; .reg .b32 %w<8>, %v<4>, %o<4>; .reg .f32 %xg, %xu; .reg .b16 %ha, %hb;\n" \
    SMP_SW_REGS \
    "  ld.param.u64 %rd0, [p_gu]; ld.param.u64 %rd1, [p_out]; ld.param.s32 %r4, [p_M]; ld.param.s32 %r5, [p_H]; ld.param.s32 %r6, [p_layout];\n" \
    SMP_SW_PROLOGUE("3") \
    "  mul.wide.s32 %rd2, %r5, 4; mul.wide.s32 %rd3, %r5, 2; mul.wide.s32 %rd4, %r2, 16; mul.wide.s32 %rd5, %r2, 32;\n" \
    "SW_ROW:\n" \
    "  setp.ge.s32 %p0, %r7, %r4; @%p0 bra SW_END;\n" \
    "  cvt.s64.s32 %rd6, %r7; mul.lo.s64 %rd7, %rd6, %rd2; add.s64 %rd7, %rd0, %rd7; mul.lo.s64 %rd8, %rd6, %rd3; add.s64 %rd8, %rd1, %rd8;\n" \
    "  @%p1 bra SW_IL;\n" \
    "  add.s64 %rd9, %rd7, %rd4; ld.global.nc.v4.u32 {%w0, %w1, %w2, %w3}, [%rd9]; add.s64 %rd9, %rd9, %rd3;\n" \
    "  ld.global.nc.v4.u32 {%v0, %v1, %v2, %v3}, [%rd9];\n" \
    SMP_SWF_BF16_PAIR("%o0", "%w0", "%v0") SMP_SWF_BF16_PAIR("%o1", "%w1", "%v1") \
    SMP_SWF_BF16_PAIR("%o2", "%w2", "%v2") SMP_SWF_BF16_PAIR("%o3", "%w3", "%v3") \
    "  bra.uni SW_ST;\n" \
    "SW_IL:\n" \
    "  add.s64 %rd9, %rd7, %rd5; ld.global.nc.v4.u32 {%w0, %w1, %w2, %w3}, [%rd9]; ld.global.nc.v4.u32 {%w4, %w5, %w6, %w7}, [%rd9+16];\n" \
    SMP_SWF_BF16_IL("%o0", "%w0", "%w1") SMP_SWF_BF16_IL("%o1", "%w2", "%w3") \
    SMP_SWF_BF16_IL("%o2", "%w4", "%w5") SMP_SWF_BF16_IL("%o3", "%w6", "%w7") \
    "SW_ST:\n" \
    "  add.s64 %rd10, %rd8, %rd4; st.global.v4.u32 [%rd10], {%o0, %o1, %o2, %o3};\n" \
    "  add.s32 %r7, %r7, %r8; bra.uni SW_ROW;\n" \
    "SW_END: ret;\n" \
    "}\n"

#define SMP_SWB_BF16_PAIR(WDG, WDU, WG, WU, WD) \
    SMP_BF16_LO("%xg", WG, "%tq") SMP_BF16_LO("%xu", WU, "%tq") SMP_BF16_LO("%xd", WD, "%tq") \
    SMP_SWB_BF16("%ha", "%hc", "%xg", "%xu", "%xd") \
    SMP_BF16_HI("%xg", WG, "%tq") SMP_BF16_HI("%xu", WU, "%tq") SMP_BF16_HI("%xd", WD, "%tq") \
    SMP_SWB_BF16("%hb", "%he", "%xg", "%xu", "%xd") \
    "  mov.b32 " WDG ", {%ha, %hb}; mov.b32 " WDU ", {%hc, %he};\n"
/* interleaved: W0/W1 = (g|u) words of two columns, D = their two dout values; outputs
 * O0/O1 = (dg|du) words. */
#define SMP_SWB_BF16_IL(O0, O1, W0, W1, WD) \
    SMP_BF16_LO("%xg", W0, "%tq") SMP_BF16_HI("%xu", W0, "%tq") SMP_BF16_LO("%xd", WD, "%tq") \
    SMP_SWB_BF16("%ha", "%hc", "%xg", "%xu", "%xd") "  mov.b32 " O0 ", {%ha, %hc};\n" \
    SMP_BF16_LO("%xg", W1, "%tq") SMP_BF16_HI("%xu", W1, "%tq") SMP_BF16_HI("%xd", WD, "%tq") \
    SMP_SWB_BF16("%hb", "%he", "%xg", "%xu", "%xd") "  mov.b32 " O1 ", {%hb, %he};\n"

#define SMP_PTX_SWIGLU_BWD_BF16 \
    ".visible .entry alien_swiglu_bwd_v_bf16(\n" \
    "  .param .u64 p_gu, .param .u64 p_dout, .param .u64 p_dgu, .param .s32 p_M, .param .s32 p_H, .param .s32 p_layout\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<4>; .reg .b32 %r<12>; .reg .b64 %rd<16>; .reg .b32 %w<8>, %v<4>, %d<4>, %o<8>, %q<4>;\n" \
    "  .reg .f32 %xg, %xu, %xd; .reg .b16 %ha, %hb, %hc, %he;\n" \
    SMP_SW_REGS \
    "  ld.param.u64 %rd0, [p_gu]; ld.param.u64 %rd1, [p_dout]; ld.param.u64 %rd11, [p_dgu];\n" \
    "  ld.param.s32 %r4, [p_M]; ld.param.s32 %r5, [p_H]; ld.param.s32 %r6, [p_layout];\n" \
    SMP_SW_PROLOGUE("3") \
    "  mul.wide.s32 %rd2, %r5, 4; mul.wide.s32 %rd3, %r5, 2; mul.wide.s32 %rd4, %r2, 16; mul.wide.s32 %rd5, %r2, 32;\n" \
    "SW_ROW:\n" \
    "  setp.ge.s32 %p0, %r7, %r4; @%p0 bra SW_END;\n" \
    "  cvt.s64.s32 %rd6, %r7; mul.lo.s64 %rd7, %rd6, %rd2; add.s64 %rd12, %rd11, %rd7; add.s64 %rd7, %rd0, %rd7;\n" \
    "  mul.lo.s64 %rd8, %rd6, %rd3; add.s64 %rd8, %rd1, %rd8; add.s64 %rd8, %rd8, %rd4; ld.global.nc.v4.u32 {%d0, %d1, %d2, %d3}, [%rd8];\n" \
    "  @%p1 bra SW_IL;\n" \
    "  add.s64 %rd9, %rd7, %rd4; ld.global.nc.v4.u32 {%w0, %w1, %w2, %w3}, [%rd9]; add.s64 %rd9, %rd9, %rd3;\n" \
    "  ld.global.nc.v4.u32 {%v0, %v1, %v2, %v3}, [%rd9];\n" \
    SMP_SWB_BF16_PAIR("%o0", "%q0", "%w0", "%v0", "%d0") SMP_SWB_BF16_PAIR("%o1", "%q1", "%w1", "%v1", "%d1") \
    SMP_SWB_BF16_PAIR("%o2", "%q2", "%w2", "%v2", "%d2") SMP_SWB_BF16_PAIR("%o3", "%q3", "%w3", "%v3", "%d3") \
    "  add.s64 %rd10, %rd12, %rd4; st.global.v4.u32 [%rd10], {%o0, %o1, %o2, %o3}; add.s64 %rd10, %rd10, %rd3;\n" \
    "  st.global.v4.u32 [%rd10], {%q0, %q1, %q2, %q3}; bra.uni SW_NEXT;\n" \
    "SW_IL:\n" \
    "  add.s64 %rd9, %rd7, %rd5; ld.global.nc.v4.u32 {%w0, %w1, %w2, %w3}, [%rd9]; ld.global.nc.v4.u32 {%w4, %w5, %w6, %w7}, [%rd9+16];\n" \
    SMP_SWB_BF16_IL("%o0", "%o1", "%w0", "%w1", "%d0") SMP_SWB_BF16_IL("%o2", "%o3", "%w2", "%w3", "%d1") \
    SMP_SWB_BF16_IL("%o4", "%o5", "%w4", "%w5", "%d2") SMP_SWB_BF16_IL("%o6", "%o7", "%w6", "%w7", "%d3") \
    "  add.s64 %rd10, %rd12, %rd5; st.global.v4.u32 [%rd10], {%o0, %o1, %o2, %o3}; st.global.v4.u32 [%rd10+16], {%o4, %o5, %o6, %o7};\n" \
    "SW_NEXT:\n" \
    "  add.s32 %r7, %r7, %r8; bra.uni SW_ROW;\n" \
    "SW_END: ret;\n" \
    "}\n"

/* Scalar fallback (any H / alignment): one column per thread; p_bf16 selects dtype. */
#define SMP_SWS_ADDR \
    "  cvt.s64.s32 %rd6, %r7; mul.wide.s32 %rd7, %r5, 2; mul.lo.s64 %rd7, %rd7, %rd6;\n" \
    "  cvt.s64.s32 %rd8, %r2; add.s64 %rd9, %rd7, %rd8; cvt.s64.s32 %rd10, %r5; add.s64 %rd10, %rd9, %rd10;\n" \
    "  shl.b64 %rd11, %rd8, 1; add.s64 %rd11, %rd7, %rd11; add.s64 %rd12, %rd11, 1;\n" \
    "  selp.b64 %rd9, %rd11, %rd9, %p1; selp.b64 %rd10, %rd12, %rd10, %p1;\n" \
    "  mul.lo.s64 %rd13, %rd6, %rd10; mul.wide.s32 %rd13, %r7, %r5; add.s64 %rd13, %rd13, %rd8;\n"
/* -> %rd9 = gate elem idx, %rd10 = up elem idx, %rd13 = [M, H] elem idx */
#define SMP_SWS_LD(F, IDX, BASE) \
    "  @%p2 bra SWS_LB_" F ";\n" \
    "  shl.b64 %rd14, " IDX ", 2; add.s64 %rd14, " BASE ", %rd14; ld.global.f32 %" F ", [%rd14]; bra.uni SWS_LE_" F ";\n" \
    "SWS_LB_" F ":\n" \
    "  shl.b64 %rd14, " IDX ", 1; add.s64 %rd14, " BASE ", %rd14; ld.global.u16 %hq, [%rd14]; cvt.u32.u16 %tq, %hq; shl.b32 %tq, %tq, 16; mov.b32 %" F ", %tq;\n" \
    "SWS_LE_" F ":\n"
#define SMP_SWS_ST(F, H, IDX, BASE, SFX) \
    "  @%p2 bra SWS_SB_" SFX ";\n" \
    "  shl.b64 %rd14, " IDX ", 2; add.s64 %rd14, " BASE ", %rd14; st.global.f32 [%rd14], " F "; bra.uni SWS_SE_" SFX ";\n" \
    "SWS_SB_" SFX ":\n" \
    "  shl.b64 %rd14, " IDX ", 1; add.s64 %rd14, " BASE ", %rd14; st.global.b16 [%rd14], " H ";\n" \
    "SWS_SE_" SFX ":\n"

#define SMP_PTX_SWIGLU_FWD_S \
    ".visible .entry alien_swiglu_fwd_s(\n" \
    "  .param .u64 p_gu, .param .u64 p_out, .param .s32 p_M, .param .s32 p_H, .param .s32 p_layout, .param .s32 p_bf16\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<4>; .reg .b32 %r<12>; .reg .b64 %rd<16>; .reg .f32 %xg, %xu, %xo; .reg .b16 %ho;\n" \
    SMP_SW_REGS \
    "  ld.param.u64 %rd0, [p_gu]; ld.param.u64 %rd1, [p_out]; ld.param.s32 %r4, [p_M]; ld.param.s32 %r5, [p_H];\n" \
    "  ld.param.s32 %r6, [p_layout]; ld.param.s32 %r9, [p_bf16]; setp.ne.s32 %p2, %r9, 0;\n" \
    SMP_SW_PROLOGUE("0") \
    "SW_ROW:\n" \
    "  setp.ge.s32 %p0, %r7, %r4; @%p0 bra SW_END;\n" \
    SMP_SWS_ADDR \
    SMP_SWS_LD("xg", "%rd9", "%rd0") SMP_SWS_LD("xu", "%rd10", "%rd0") \
    "  @%p2 bra SWS_CB;\n" \
    SMP_SWF_F32("%xo", "%xg", "%xu") "  bra.uni SWS_CE;\n" \
    "SWS_CB:\n" \
    SMP_SWF_BF16("%ho", "%xg", "%xu") \
    "SWS_CE:\n" \
    SMP_SWS_ST("%xo", "%ho", "%rd13", "%rd1", "o") \
    "  add.s32 %r7, %r7, %r8; bra.uni SW_ROW;\n" \
    "SW_END: ret;\n" \
    "}\n"

#define SMP_PTX_SWIGLU_BWD_S \
    ".visible .entry alien_swiglu_bwd_s(\n" \
    "  .param .u64 p_gu, .param .u64 p_dout, .param .u64 p_dgu, .param .s32 p_M, .param .s32 p_H, .param .s32 p_layout,\n" \
    "  .param .s32 p_bf16\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %p<4>; .reg .b32 %r<12>; .reg .b64 %rd<16>; .reg .f32 %xg, %xu, %xd, %xdg, %xdu; .reg .b16 %hdg, %hdu;\n" \
    SMP_SW_REGS \
    "  ld.param.u64 %rd0, [p_gu]; ld.param.u64 %rd1, [p_dout]; ld.param.u64 %rd2, [p_dgu]; ld.param.s32 %r4, [p_M]; ld.param.s32 %r5, [p_H];\n" \
    "  ld.param.s32 %r6, [p_layout]; ld.param.s32 %r9, [p_bf16]; setp.ne.s32 %p2, %r9, 0;\n" \
    SMP_SW_PROLOGUE("0") \
    "SW_ROW:\n" \
    "  setp.ge.s32 %p0, %r7, %r4; @%p0 bra SW_END;\n" \
    SMP_SWS_ADDR \
    SMP_SWS_LD("xg", "%rd9", "%rd0") SMP_SWS_LD("xu", "%rd10", "%rd0") SMP_SWS_LD("xd", "%rd13", "%rd1") \
    "  @%p2 bra SWS_CB;\n" \
    SMP_SWB_F32("%xdg", "%xdu", "%xg", "%xu", "%xd") "  bra.uni SWS_CE;\n" \
    "SWS_CB:\n" \
    SMP_SWB_BF16("%hdg", "%hdu", "%xg", "%xu", "%xd") \
    "SWS_CE:\n" \
    SMP_SWS_ST("%xdg", "%hdg", "%rd9", "%rd2", "g") SMP_SWS_ST("%xdu", "%hdu", "%rd10", "%rd2", "u") \
    "  add.s32 %r7, %r7, %r8; bra.uni SW_ROW;\n" \
    "SW_END: ret;\n" \
    "}\n"

/* -------------------------------------------------------------------------
 * Candidate-engine helpers of the mode-0 sampler (alien_sample_topk0_*, section 4b):
 *  SMP_TK_BOUND  a key t with >= KR keys at or above it, from per-thread max keys only:
 *     every full warp sorts its 32 thread maxima (bitonic, shuffles) and proposes its j-th
 *     largest (j = ceil(KR / full warps)); each proposal is checked by counting, over the
 *     block, the threads whose max reaches it (a thread whose max >= c holds a key >= c),
 *     and the largest proposal reached by >= KR threads wins (the smallest always is).
 *  SMP_R2_SELECT exact radix select of the KR largest composites (key desc, rev desc) among
 *     the candidates (same contract as SMP_RADIX_SELECT: 8-bit digits, key passes 0..3, rev
 *     passes 4..6, early exit once the chosen bin holds exactly the remaining count). Three
 *     rotating histogram buffers and a digit scan every warp runs on its own registers leave
 *     one barrier per pass; bf16 keys have a constant low half given their high half, so
 *     after pass 1 the cut key is complete and passes 2..3 are skipped; rev pass 4 is skipped
 *     when every rev < 2^16. Result (all threads): %cph cut key, %cpl cut rev; selected iff
 *     key > %cph || (key == %cph && rev >= %cpl).
 * ------------------------------------------------------------------------- */
#define SMP_TK_BLO(W) "  shl.b32 %zx, " W ", 16; mov.b32 %f0, %zx;\n"
#define SMP_TK_BHI(W) "  and.b32 %zx, " W ", 0xFFFF0000; mov.b32 %f0, %zx;\n"

#define SMP_R2_REGS \
    "  .reg .b32 %zt, %zlt, %zp, %ze, %zph, %zpl, %zkr, %zsh, %zmh, %zml, %zhb, %zi, %zk, %zv, %zd, %zix, %zcn, %ztb;\n" \
    "  .reg .b32 %zh<8>, %zs<9>, %zinc, %zbal, %zL, %zneed, %zj, %zab, %zcnt, %zx, %zo, %zc;\n" \
    "  .reg .b32 %zhd, %znv, %ztl0; .reg .b64 %zga0, %zgv;\n" \
    "  .reg .pred %zq, %zq1, %zq2, %zq3, %zpk, %zdone, %zr16, %zfb, %zh0p;\n"

/* one bitonic compare-exchange step (descending overall) of %zv across the warp */
#define SMP_TK_BSTEP(K, J) \
    "  shfl.sync.bfly.b32 %zo, %zv, " J ", 0x1f, 0xffffffff; and.b32 %zt, %ln, " K "; setp.eq.u32 %zq1, %zt, 0;\n" \
    "  and.b32 %zt, %ln, " J "; setp.eq.u32 %zq2, %zt, 0; xor.pred %zq1, %zq1, %zq2;\n" \
    "  max.u32 %zt, %zv, %zo; min.u32 %zo, %zv, %zo; selp.b32 %zv, %zo, %zt, %zq1;\n"
/* candidate I (word I of s_tw): this warp's count of threads whose max reaches it, summed over
 * the warps into s_tw[8 + I] */
#define SMP_TK_BCNT(I) \
    "  ld.shared.u32 %zx, [%atw+" I "]; setp.ge.u32 %zq1, %mx, %zx; vote.sync.ballot.b32 %zbal, %zq1, 0xffffffff; popc.b32 %zc, %zbal;\n" \
    "  @%zq red.shared.add.u32 [%atw+32+" I "], %zc;\n"
/* the largest candidate reached by >= KR threads wins */
#define SMP_TK_BPICK(KR, C, T) \
    "  setp.ge.u32 %zq1, " T ", " KR "; setp.gt.u32 %zq2, " C ", %ztb; and.pred %zq1, %zq1, %zq2; @%zq1 mov.u32 %ztb, " C ";\n"
#define SMP_TK_BOUND(KR, NE) \
    "  setp.lt.u32 %zq, %tx, 8; shl.b32 %zt, %tx, 2; add.u32 %zt, %atw, %zt; mov.u32 %zx, 0; @%zq st.shared.u32 [%zt+32], %zx;\n" \
    "  mov.u32 %zv, %mx;\n" \
    SMP_TK_BSTEP("2", "1") \
    SMP_TK_BSTEP("4", "2") SMP_TK_BSTEP("4", "1") \
    SMP_TK_BSTEP("8", "4") SMP_TK_BSTEP("8", "2") SMP_TK_BSTEP("8", "1") \
    SMP_TK_BSTEP("16", "8") SMP_TK_BSTEP("16", "4") SMP_TK_BSTEP("16", "2") SMP_TK_BSTEP("16", "1") \
    SMP_TK_BSTEP("32", "16") SMP_TK_BSTEP("32", "8") SMP_TK_BSTEP("32", "4") SMP_TK_BSTEP("32", "2") SMP_TK_BSTEP("32", "1") \
    "  shr.u32 %zx, " NE ", 5; setp.eq.u32 %zq, %zx, 0; selp.u32 %zd, 1, %zx, %zq;\n" \
    "  add.s32 %zt, " KR ", %zd; add.s32 %zt, %zt, -1; div.u32 %zt, %zt, %zd; setp.gt.u32 %zq1, %zt, 32; or.pred %zq1, %zq1, %zq;\n" \
    "  min.u32 %zd, %zt, 32; add.s32 %zd, %zd, -1; shfl.sync.idx.b32 %zv, %zv, %zd, 31, 0xffffffff;\n" \
    "  setp.ge.u32 %zq2, %wp, %zx; @%zq2 mov.u32 %zv, 0xFFFFFFFF; @%zq1 mov.u32 %zv, 0;\n" \
    "  setp.eq.u32 %zq, %ln, 0; shl.b32 %zt, %wp, 2; add.u32 %zt, %atw, %zt; @%zq st.shared.u32 [%zt], %zv;\n" \
    "  barrier.sync 0;\n" \
    SMP_TK_BCNT("0") SMP_TK_BCNT("4") SMP_TK_BCNT("8") SMP_TK_BCNT("12") \
    SMP_TK_BCNT("16") SMP_TK_BCNT("20") SMP_TK_BCNT("24") SMP_TK_BCNT("28") \
    "  barrier.sync 0;\n" \
    "  ld.shared.v4.u32 {%zh0, %zh1, %zh2, %zh3}, [%atw]; ld.shared.v4.u32 {%zh4, %zh5, %zh6, %zh7}, [%atw+16];\n" \
    "  min.u32 %ztb, %zh0, %zh1; min.u32 %ztb, %ztb, %zh2; min.u32 %ztb, %ztb, %zh3; min.u32 %ztb, %ztb, %zh4;\n" \
    "  min.u32 %ztb, %ztb, %zh5; min.u32 %ztb, %ztb, %zh6; min.u32 %ztb, %ztb, %zh7;\n" \
    "  ld.shared.v4.u32 {%zs1, %zs2, %zs3, %zs4}, [%atw+32];\n" \
    SMP_TK_BPICK(KR, "%zh0", "%zs1") SMP_TK_BPICK(KR, "%zh1", "%zs2") SMP_TK_BPICK(KR, "%zh2", "%zs3") SMP_TK_BPICK(KR, "%zh3", "%zs4") \
    "  ld.shared.v4.u32 {%zs1, %zs2, %zs3, %zs4}, [%atw+48];\n" \
    SMP_TK_BPICK(KR, "%zh4", "%zs1") SMP_TK_BPICK(KR, "%zh5", "%zs2") SMP_TK_BPICK(KR, "%zh6", "%zs3") SMP_TK_BPICK(KR, "%zh7", "%zs4")

/* Digit scan of histogram %zhb in every warp: bin holding the %zkr-th largest remaining
 * composite -> prefix (%zph key / %zpl rev, shift %zsh, %zpk = key pass), %zkr, %zdone. */
#define SMP_R2_DIGIT \
    "  shl.b32 %zt, %ln, 3; mov.u32 %zx, 248; sub.u32 %zx, %zx, %zt; shl.b32 %zt, %zx, 2; add.u32 %zt, %zhb, %zt;\n" \
    "  ld.shared.v4.u32 {%zh7, %zh6, %zh5, %zh4}, [%zt]; ld.shared.v4.u32 {%zh3, %zh2, %zh1, %zh0}, [%zt+16];\n" \
    "  mov.u32 %zs1, %zh0; add.u32 %zs2, %zs1, %zh1; add.u32 %zs3, %zs2, %zh2; add.u32 %zs4, %zs3, %zh3;\n" \
    "  add.u32 %zs5, %zs4, %zh4; add.u32 %zs6, %zs5, %zh5; add.u32 %zs7, %zs6, %zh6; add.u32 %zs8, %zs7, %zh7; mov.u32 %zinc, %zs8;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zinc, 1, 0, 0xffffffff; @%zq add.u32 %zinc, %zinc, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zinc, 2, 0, 0xffffffff; @%zq add.u32 %zinc, %zinc, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zinc, 4, 0, 0xffffffff; @%zq add.u32 %zinc, %zinc, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zinc, 8, 0, 0xffffffff; @%zq add.u32 %zinc, %zinc, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zinc, 16, 0, 0xffffffff; @%zq add.u32 %zinc, %zinc, %zt;\n" \
    "  setp.ge.u32 %zq1, %zinc, %zkr; vote.sync.ballot.b32 %zbal, %zq1, 0xffffffff;\n" \
    "  neg.s32 %zt, %zbal; and.b32 %zt, %zt, %zbal; bfind.u32 %zL, %zt;\n" \
    "  sub.u32 %zab, %zinc, %zs8; sub.u32 %zneed, %zkr, %zab;\n" \
    "  mov.u32 %zj, 7; mov.u32 %zab, %zs7; mov.u32 %zcnt, %zh7;\n" \
    "  setp.ge.u32 %zq2, %zs7, %zneed; @%zq2 mov.u32 %zj, 6; @%zq2 mov.u32 %zab, %zs6; @%zq2 mov.u32 %zcnt, %zh6;\n" \
    "  setp.ge.u32 %zq2, %zs6, %zneed; @%zq2 mov.u32 %zj, 5; @%zq2 mov.u32 %zab, %zs5; @%zq2 mov.u32 %zcnt, %zh5;\n" \
    "  setp.ge.u32 %zq2, %zs5, %zneed; @%zq2 mov.u32 %zj, 4; @%zq2 mov.u32 %zab, %zs4; @%zq2 mov.u32 %zcnt, %zh4;\n" \
    "  setp.ge.u32 %zq2, %zs4, %zneed; @%zq2 mov.u32 %zj, 3; @%zq2 mov.u32 %zab, %zs3; @%zq2 mov.u32 %zcnt, %zh3;\n" \
    "  setp.ge.u32 %zq2, %zs3, %zneed; @%zq2 mov.u32 %zj, 2; @%zq2 mov.u32 %zab, %zs2; @%zq2 mov.u32 %zcnt, %zh2;\n" \
    "  setp.ge.u32 %zq2, %zs2, %zneed; @%zq2 mov.u32 %zj, 1; @%zq2 mov.u32 %zab, %zs1; @%zq2 mov.u32 %zcnt, %zh1;\n" \
    "  setp.ge.u32 %zq2, %zs1, %zneed; @%zq2 mov.u32 %zj, 0; @%zq2 mov.u32 %zab, 0; @%zq2 mov.u32 %zcnt, %zh0;\n" \
    "  add.u32 %zd, %zx, 7; sub.u32 %zd, %zd, %zj; sub.u32 %zneed, %zneed, %zab;\n" \
    "  shfl.sync.idx.b32 %zd, %zd, %zL, 31, 0xffffffff; shfl.sync.idx.b32 %zneed, %zneed, %zL, 31, 0xffffffff;\n" \
    "  shfl.sync.idx.b32 %zcnt, %zcnt, %zL, 31, 0xffffffff;\n" \
    "  shl.b32 %zt, %zd, %zsh; @%zpk or.b32 %zph, %zph, %zt; @!%zpk or.b32 %zpl, %zpl, %zt;\n" \
    "  setp.eq.u32 %zdone, %zcnt, %zneed; mov.u32 %zkr, %zneed;\n"

/* Radix select over the %zcn candidates; ELEM sets %zq3 (= %zi < %zcn), key %zk and rev %zv of
 * candidate %zi. H0 holds the pass-0 histogram iff %zh0p. */
#define SMP_R2_SELECT(P, ELEM, BF, R16) \
    "  mov.u32 %zph, 0; mov.u32 %zpl, 0; mov.u32 %zkr, %rsK; setp.ge.s32 %zdone, %rsK, %rsN; mov.u32 %zp, 0; mov.u32 %ze, 0;\n" \
    P "PASS:\n" \
    "  @%zdone bra.uni " P "END;\n" \
    "  setp.lt.u32 %zpk, %zp, 4; shl.b32 %zt, %zp, 3;\n" \
    "  mov.u32 %zx, 24; sub.u32 %zx, %zx, %zt; mov.u32 %zsh, 48; sub.u32 %zsh, %zsh, %zt; selp.b32 %zsh, %zx, %zsh, %zpk;\n" \
    "  mov.u32 %zx, 32; sub.u32 %zx, %zx, %zt; mov.b32 %zmh, 0xFFFFFFFF; shl.b32 %zmh, %zmh, %zx; selp.b32 %zmh, %zmh, 0xFFFFFFFF, %zpk;\n" \
    "  mov.u32 %zx, 56; sub.u32 %zx, %zx, %zt; mov.b32 %zml, 0xFFFFFFFF; shl.b32 %zml, %zml, %zx; and.b32 %zml, %zml, 0x00FFFFFF;\n" \
    "  selp.b32 %zml, 0, %zml, %zpk;\n" \
    "  rem.u32 %zt, %ze, 3; shl.b32 %zt, %zt, 10; add.u32 %zhb, %ahist, %zt;\n" \
    "  setp.eq.u32 %zq, %ze, 0; and.pred %zq, %zq, %zh0p; @%zq bra.uni " P "HD;\n" \
    "  add.u32 %zt, %ze, 1; rem.u32 %zt, %zt, 3; shl.b32 %zt, %zt, 10; add.u32 %zt, %ahist, %zt; shl.b32 %zx, %tx, 2; add.u32 %zt, %zt, %zx;\n" \
    "  mov.u32 %zx, 0; st.shared.u32 [%zt], %zx; mov.u32 %zi, %tx;\n" \
    P "H:\n" \
    "  sub.s32 %zt, %zi, %ln; setp.ge.s32 %zq, %zt, %zcn; @%zq bra.uni " P "HE;\n" \
    ELEM \
    "  and.b32 %zx, %zk, %zmh; setp.eq.u32 %zq1, %zx, %zph; and.b32 %zx, %zv, %zml; setp.eq.u32 %zq2, %zx, %zpl; and.pred %zq1, %zq1, %zq2;\n" \
    "  and.pred %zq1, %zq1, %zq3; selp.b32 %zd, %zk, %zv, %zpk; shr.b32 %zd, %zd, %zsh; and.b32 %zd, %zd, 255;\n" \
    "  shl.b32 %zd, %zd, 2; add.u32 %zd, %zhb, %zd; @%zq1 red.shared.add.u32 [%zd], 1;\n" \
    "  add.s32 %zi, %zi, 256; bra.uni " P "H;\n" \
    P "HE:\n" \
    "  barrier.sync 0;\n" \
    P "HD:\n" \
    SMP_R2_DIGIT \
    "  setp.eq.u32 %zq, %zp, 6; or.pred %zdone, %zdone, %zq; add.u32 %ze, %ze, 1;\n" \
    /* bf16: after pass 1 the high half fixes the key (low half 0xFFFF for negative values and NaN) */ \
    "  @%zdone bra.uni " P "NB; setp.eq.u32 %zq, %zp, 1; setp.eq.u32 %zq1, " BF ", 1; and.pred %zq, %zq, %zq1; @!%zq bra.uni " P "NB;\n" \
    "  shr.u32 %zt, %zph, 16; setp.eq.u32 %zq1, %zt, 0xFFFF; setp.lt.u32 %zq2, %zt, 0x8000; setp.ne.u32 %zq3, %zt, 0;\n" \
    "  and.pred %zq2, %zq2, %zq3; or.pred %zq1, %zq1, %zq2; @%zq1 or.b32 %zph, %zph, 0xFFFF; mov.u32 %zp, 3;\n" \
    P "NB:\n" \
    "  setp.eq.u32 %zq, %zp, 3; and.pred %zq, %zq, " R16 "; @%zq mov.u32 %zp, 4;\n" \
    "  add.u32 %zp, %zp, 1; bra.uni " P "PASS;\n" \
    P "END:\n" \
    "  mov.u32 %cph, %zph; mov.u32 %cpl, %zpl;\n"

/* Shared tail of the chunked sampler kernels (alien_sample_topk_* and alien_sample_topk0_*):
 * from the merged top-k candidates in s_sk / s_si (rsK of them) to the drawn token, the
 * optional ranked outputs and the step-counter advance (plus the mode-2 rescan). DRAWU
 * computes the row's Philox uniform %fu in thread 0 (empty when it was computed earlier). */
/* Philox-4x32-10 uniform of this row's draw (thread 0): u = (x0 >> 8) * 2^-24. */
#define SMP_TK_DRAWU \
    "  ld.global.cg.u64 %stp, [%sp]; mov.b64 {%pc0, %pc1}, %stp; mov.u32 %pc2, %by; mov.u32 %pc3, 0; mov.u32 %pk0, %seedlo; mov.u32 %pk1, %seedhi;\n" \
    SMP_PHILOX10 \
    "  shr.u32 %t0, %pc0, 8; cvt.rn.f32.u32 %fu, %t0; mul.rn.f32 %fu, %fu, 0f33800000;\n"
/* Unresolved mode-1 row (default): flag it for the general kernel. */
#define SMP_TK_UNR_FLAG \
    "  setp.ne.u32 %q1, %tx, 0; @%q1 bra TK_DONE;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %fp, %ga; mov.u32 %t0, 1; st.global.u32 [%ta], %t0; bra.uni TK_DONE;\n"
/* Mode-1 normaliser step (default): %fs += exp2((max_c - x_0) * cexp) * sum_c for chunk %t0 (wms). */
#define SMP_TK_ZT_WMS \
    "  add.s32 %t2, %t1, %t0; mul.wide.s32 %ga, %t2, 8; add.s64 %ta, %wmp, %ga; ld.global.cg.v2.f32 {%f0, %f1}, [%ta];\n" \
    "  sub.rn.f32 %f0, %f0, %fM; mul.rn.f32 %f0, %f0, %cexp; ex2.approx.ftz.f32 %f0, %f0; mul.rn.f32 %f0, %f0, %f1; add.rn.f32 %fs, %fs, %f0;\n"
#define SMP_TK_TAIL(EB, LDRAW, CONV, DRAWU) SMP_TK_TAIL_X(EB, LDRAW, CONV, DRAWU, SMP_TK_UNR_FLAG, SMP_TK_ZT_WMS)
/* UNR: code every thread runs for an unresolved mode-1 row once the optional outputs are cleared;
 * ZT: one step of the mode-1 normaliser (chunks summed in order by thread 0). */
#define SMP_TK_TAIL_X(EB, LDRAW, CONV, DRAWU, UNR, ZT) \
    /* ---- rank sort (descending key, ascending id) */ \
    "  setp.ge.s32 %q0, %tx, %rsK; @%q0 bra TK_RSE;\n" \
    "  shl.b32 %t9, %tx, 2; add.u32 %t10, %ask, %t9; ld.shared.u32 %myk, [%t10]; add.u32 %t10, %asi, %t9; ld.shared.u32 %myi, [%t10];\n" \
    "  mov.u32 %rank, 0; mov.u32 %t0, 0;\n" \
    "TK_RS:\n" \
    "  setp.ge.s32 %q1, %t0, %rsK; @%q1 bra TK_RSW;\n" \
    "  shl.b32 %t9, %t0, 2; add.u32 %t10, %ask, %t9; ld.shared.u32 %k2, [%t10]; add.u32 %t10, %asi, %t9; ld.shared.u32 %k3, [%t10];\n" \
    "  setp.gt.u32 %q2, %k2, %myk; setp.eq.u32 %q3, %k2, %myk; setp.lt.u32 %q4, %k3, %myi; and.pred %q3, %q3, %q4; or.pred %q2, %q2, %q3;\n" \
    "  @%q2 add.u32 %rank, %rank, 1; add.s32 %t0, %t0, 1; bra.uni TK_RS;\n" \
    "TK_RSW:\n" \
    "  shl.b32 %t9, %rank, 2; add.u32 %t10, %aok, %t9; st.shared.u32 [%t10], %myk; add.u32 %t10, %aoi, %t9; st.shared.u32 [%t10], %myi;\n" \
    "TK_RSE:\n" \
    "  barrier.sync 0;\n" \
    /* ---- probabilities e_j = exp2((x_j - x_0) * cexp) and inclusive scan S_j (warps 0..3) */ \
    "  setp.ge.u32 %q0, %tx, 128; @%q0 bra TK_PE;\n" \
    "  ld.shared.u32 %k0, [%aok];\n" SMP_UNKEY("%fM", "%k0") \
    "  mov.f32 %fe, 0f00000000; setp.ge.s32 %q1, %tx, %rsK; @%q1 bra TK_P1;\n" \
    "  shl.b32 %t9, %tx, 2; add.u32 %t10, %aok, %t9; ld.shared.u32 %k1, [%t10];\n" SMP_UNKEY("%f0", "%k1") \
    "  sub.rn.f32 %f0, %f0, %fM; mul.rn.f32 %f0, %f0, %cexp; ex2.approx.ftz.f32 %fe, %f0;\n" \
    "TK_P1:\n" \
    "  mov.f32 %fi, %fe;\n" \
    "  shfl.sync.up.b32 %fz|%q2, %fi, 1, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %fz;\n" \
    "  shfl.sync.up.b32 %fz|%q2, %fi, 2, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %fz;\n" \
    "  shfl.sync.up.b32 %fz|%q2, %fi, 4, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %fz;\n" \
    "  shfl.sync.up.b32 %fz|%q2, %fi, 8, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %fz;\n" \
    "  shfl.sync.up.b32 %fz|%q2, %fi, 16, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %fz;\n" \
    "  shl.b32 %t9, %wp, 2; add.u32 %t10, %ared, %t9; setp.eq.u32 %q3, %ln, 31; @%q3 st.shared.f32 [%t10], %fi;\n" \
    "  shl.b32 %t9, %tx, 2; add.u32 %t10, %ae, %t9; st.shared.f32 [%t10], %fe;\n" \
    "  bar.sync 1, 128;\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [%ared]; mov.f32 %fz, 0f00000000;\n" \
    "  setp.gt.u32 %q4, %wp, 0; @%q4 add.rn.f32 %fz, %fz, %f0; setp.gt.u32 %q4, %wp, 1; @%q4 add.rn.f32 %fz, %fz, %f1;\n" \
    "  setp.gt.u32 %q4, %wp, 2; @%q4 add.rn.f32 %fz, %fz, %f2; add.rn.f32 %fi, %fz, %fi;\n" \
    "  shl.b32 %t9, %tx, 2; add.u32 %t10, %aS, %t9; st.shared.f32 [%t10], %fi;\n" \
    "TK_PE:\n" \
    "  barrier.sync 0;\n" \
    /* ---- thresholds (thread 0) */ \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_TH;\n" \
    "  ld.shared.f32 %fZ, [%aS+508]; mov.u32 %res, 1;\n" \
    "  setp.eq.s32 %q1, %mode, 1; @%q1 bra TK_TH1;\n" \
    "  setp.lt.f32 %q2, %topp, 0f3F800000; mul.rn.f32 %fthr, %topp, %fZ; selp.f32 %fthr, %fthr, 0f7F800000, %q2; bra.uni TK_THW;\n" \
    "TK_TH1:\n" \
    "  mov.f32 %fs, 0f00000000; mov.u32 %t0, 0; mul.lo.s32 %t1, %by, %C;\n" \
    "TK_ZA:\n" \
    "  setp.ge.s32 %q2, %t0, %C; @%q2 bra TK_ZAE;\n" \
    ZT \
    "  add.s32 %t0, %t0, 1; bra.uni TK_ZA;\n" \
    "TK_ZAE:\n" \
    "  mul.rn.f32 %fthr, %topp, %fs; add.s32 %t2, %rsK, -1; shl.b32 %t2, %t2, 2; add.u32 %t2, %aS, %t2; ld.shared.f32 %f1, [%t2];\n" \
    "  setp.ge.f32 %q2, %f1, %fthr; setp.ge.s32 %q3, %rsK, %V; or.pred %q2, %q2, %q3; selp.u32 %res, 1, 0, %q2;\n" \
    "TK_THW:\n" \
    "  st.shared.f32 [%avar+28], %fthr; st.shared.u32 [%avar+32], %res; mov.u32 %t9, 0x7FFFFFFF; st.shared.u32 [%avar+36], %t9;\n" \
    "TK_TH:\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.f32 %fthr, [%avar+28]; ld.shared.u32 %res, [%avar+32];\n" \
    "  setp.ne.u32 %q0, %res, 0; @%q0 bra TK_RESOLVED;\n" \
    /* unresolved (nucleus > 128 tokens): clear the optional outputs, flag the row for the general kernel */ \
    "  setp.eq.u64 %q1, %pp, 0; setp.ge.s32 %q2, %tx, %K; or.pred %q1, %q1, %q2; @%q1 bra TK_UNR;\n" \
    "  mad.lo.s32 %t0, %by, %K, %tx; mul.wide.s32 %ga, %t0, 4; add.s64 %ta, %pp, %ga; add.s64 %tb, %ip, %ga;\n" \
    "  mov.f32 %f2, 0f00000000; mov.u32 %k1, 0xFFFFFFFF; st.global.f32 [%ta], %f2; st.global.u32 [%tb], %k1;\n" \
    "TK_UNR:\n" \
    UNR \
    "TK_RESOLVED:\n" \
    /* ---- nucleus size: keep_j = j == 0 || S_{j-1} < thr (a prefix of the ranking). The f32 warp scan
     * S_j can dip by an ulp, so several j may end a prefix: the smallest wins (shared min, order-free). */ \
    "  setp.ge.s32 %q0, %tx, %rsK; @%q0 bra TK_NK;\n" \
    "  shl.b32 %t9, %tx, 2; add.u32 %t10, %aS, %t9; ld.shared.f32 %f0, [%t10]; setp.lt.f32 %q1, %f0, %fthr;\n" \
    "  add.s32 %t0, %tx, 1; setp.lt.s32 %q2, %t0, %rsK; and.pred %q1, %q1, %q2;\n" \
    "  setp.eq.u32 %q3, %tx, 0; @%q3 bra TK_NK1;\n" \
    "  ld.shared.f32 %f1, [%t10+-4]; setp.lt.f32 %q3, %f1, %fthr;\n" \
    "TK_NK1:\n" \
    "  @%q1 bra TK_NK; @!%q3 bra TK_NK; red.shared.min.u32 [%avar+36], %t0;\n" \
    "TK_NK:\n" \
    "  barrier.sync 0; ld.shared.u32 %nk, [%avar+36];\n" \
    /* ---- Philox draw (thread 0): u = (x0 >> 8) * 2^-24, target = u * S_{nkeep-1} */ \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_DRAW;\n" \
    DRAWU \
    "  add.s32 %t1, %nk, -1; shl.b32 %t1, %t1, 2; add.u32 %t1, %aS, %t1; ld.shared.f32 %fZ, [%t1]; mul.rn.f32 %ftg, %fu, %fZ;\n" \
    "  st.shared.f32 [%avar+40], %ftg; mov.u32 %t9, 0xFFFFFFFF; st.shared.u32 [%avar+44], %t9;\n" \
    "TK_DRAW:\n" \
    "  barrier.sync 0; ld.shared.f32 %ftg, [%avar+40];\n" \
    "  setp.ge.s32 %q0, %tx, %nk; @%q0 bra TK_HE;\n" \
    "  shl.b32 %t9, %tx, 2; add.u32 %t10, %aS, %t9; ld.shared.f32 %f0, [%t10]; mov.f32 %f1, 0f00000000;\n" \
    "  setp.eq.u32 %q1, %tx, 0; @!%q1 ld.shared.f32 %f1, [%t10+-4];\n" \
    "  setp.gt.f32 %q2, %f0, %ftg; setp.le.f32 %q3, %f1, %ftg; and.pred %q2, %q2, %q3;\n" \
    "  add.s32 %t0, %nk, -1; setp.eq.s32 %q4, %tx, %t0; setp.le.f32 %q5, %f0, %ftg; and.pred %q4, %q4, %q5; or.pred %q2, %q2, %q4;\n" \
    /* the hit: first j with S_j > target (else nk-1); a dipping scan can give several, the smallest wins */ \
    "  @!%q2 bra TK_HE; red.shared.min.u32 [%avar+44], %tx;\n" \
    "TK_HE:\n" \
    /* ---- optional sorted (probability, id) outputs, width K */ \
    "  setp.eq.u64 %q0, %pp, 0; @%q0 bra TK_AUXE;\n" \
    "  setp.ge.s32 %q0, %tx, %K; @%q0 bra TK_AUXE;\n" \
    "  mad.lo.s32 %t0, %by, %K, %tx; mul.wide.s32 %ga, %t0, 4; add.s64 %ta, %pp, %ga; add.s64 %tb, %ip, %ga;\n" \
    "  mov.f32 %f2, 0f00000000; mov.u32 %k1, 0xFFFFFFFF; shl.b32 %t9, %tx, 2;\n" \
    "  setp.lt.s32 %q1, %tx, %rsK; add.u32 %t10, %aoi, %t9; @%q1 ld.shared.u32 %k1, [%t10];\n" \
    "  setp.lt.s32 %q2, %tx, %nk; @!%q2 bra TK_AUXW;\n" \
    "  add.s32 %t1, %nk, -1; shl.b32 %t1, %t1, 2; add.u32 %t1, %aS, %t1; ld.shared.f32 %fZ, [%t1];\n" \
    "  add.u32 %t10, %ae, %t9; ld.shared.f32 %f0, [%t10]; div.rn.f32 %f2, %f0, %fZ;\n" \
    "TK_AUXW:\n" \
    "  st.global.f32 [%ta], %f2; st.global.u32 [%tb], %k1;\n" \
    "TK_AUXE:\n" \
    "  barrier.sync 0; setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_DONE;\n" \
    "  ld.shared.u32 %t0, [%avar+44]; setp.eq.u32 %q1, %t0, 0xFFFFFFFF; selp.u32 %t0, 0, %t0, %q1; shl.b32 %t9, %t0, 2; add.u32 %t10, %aoi, %t9;\n" \
    "  ld.shared.u32 %k0, [%t10]; mul.wide.s32 %ga, %by, 4; add.s64 %ta, %op, %ga; st.global.u32 [%ta], %k0;\n" \
    "  setp.eq.u64 %q1, %fp, 0; @%q1 bra TK_DONE;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %fp, %ga; mov.u32 %t0, 0; st.global.u32 [%ta], %t0; bra.uni TK_DONE;\n" \
    /* ---- mode 2: plain multinomial; pick the chunk by its scaled mass, rescan it */ \
    "TK_M2:\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_M2B;\n" \
    "  mul.lo.s32 %t1, %by, %C; mov.u32 %t0, 0; mov.f32 %fM, 0fFF800000; mov.u32 %t5, 0; mov.u32 %t6, 0;\n" \
    "TK_M2A:\n" \
    "  setp.ge.s32 %q2, %t0, %C; @%q2 bra TK_M2AE;\n" \
    "  add.s32 %t2, %t1, %t0; mul.wide.s32 %ga, %t2, 8; add.s64 %ta, %wmp, %ga; ld.global.cg.f32 %f0, [%ta];\n" \
    /* first chunk holding the max (a NaN chunk max wins, like argmax) */ \
    "  setp.eq.u32 %q5, %t6, 0; setp.gt.f32 %q3, %f0, %fM; and.pred %q3, %q3, %q5; setp.nan.f32 %q4, %f0, %f0; and.pred %q4, %q4, %q5;\n" \
    "  or.pred %q3, %q3, %q4; @%q3 mov.u32 %t5, %t0; @%q4 mov.u32 %t6, 1; max.f32 %fM, %fM, %f0;\n" \
    "  add.s32 %t0, %t0, 1; bra.uni TK_M2A;\n" \
    "TK_M2AE:\n" \
    "  mov.f32 %fs, 0f00000000; mov.u32 %t0, 0;\n" \
    "TK_M2Z:\n" \
    "  setp.ge.s32 %q2, %t0, %C; @%q2 bra TK_M2ZE;\n" \
    "  add.s32 %t2, %t1, %t0; mul.wide.s32 %ga, %t2, 8; add.s64 %ta, %wmp, %ga; ld.global.cg.v2.f32 {%f0, %f1}, [%ta];\n" \
    "  sub.rn.f32 %f0, %f0, %fM; mul.rn.f32 %f0, %f0, %cexp; ex2.approx.ftz.f32 %f0, %f0; mul.rn.f32 %f0, %f0, %f1;\n" \
    "  shl.b32 %t3, %t0, 2; add.u32 %t3, %abuf, %t3; st.shared.f32 [%t3], %f0; add.rn.f32 %fs, %fs, %f0;\n" \
    "  add.s32 %t0, %t0, 1; bra.uni TK_M2Z;\n" \
    "TK_M2ZE:\n" \
    "  ld.global.cg.u64 %stp, [%sp]; mov.b64 {%pc0, %pc1}, %stp; mov.u32 %pc2, %by; mov.u32 %pc3, 0; mov.u32 %pk0, %seedlo; mov.u32 %pk1, %seedhi;\n" \
    SMP_PHILOX10 \
    "  shr.u32 %t0, %pc0, 8; cvt.rn.f32.u32 %fu, %t0; mul.rn.f32 %fu, %fu, 0f33800000; mul.rn.f32 %ftg, %fu, %fs;\n" \
    "  mov.u32 %t0, 0; mov.f32 %fz, 0f00000000; mov.u32 %t4, %t5; mov.f32 %f2, 0f00000000;\n" \
    "TK_M2F:\n" \
    "  setp.ge.s32 %q2, %t0, %C; @%q2 bra TK_M2FE;\n" \
    "  shl.b32 %t3, %t0, 2; add.u32 %t3, %abuf, %t3; ld.shared.f32 %f0, [%t3]; add.rn.f32 %f1, %fz, %f0;\n" \
    "  setp.gt.f32 %q3, %f0, 0f00000000; @%q3 mov.u32 %t4, %t0; @%q3 mov.f32 %f2, %f0;\n" \
    "  setp.gt.f32 %q4, %f1, %ftg; and.pred %q4, %q4, %q3; @%q4 bra TK_M2FH;\n" \
    "  mov.f32 %fz, %f1; add.s32 %t0, %t0, 1; bra.uni TK_M2F;\n" \
    "TK_M2FH:\n" \
    "  sub.rn.f32 %f2, %ftg, %fz;\n" \
    "TK_M2FE:\n" \
    /* degenerate rows (NaN present, or no finite positive total mass) rescan the chunk holding the max
     * and take its first max element */ \
    "  mov.u32 %t9, %t6; setp.gt.f32 %q2, %fs, 0f00000000; setp.lt.f32 %q3, %fs, 0f7F800000; and.pred %q2, %q2, %q3;\n" \
    "  setp.eq.u32 %q3, %t9, 0; and.pred %q2, %q2, %q3; @!%q2 mov.u32 %t4, %t5; selp.u32 %t8, 0, 1, %q2; st.shared.u32 [%avar+36], %t8;\n" \
    "  mov.u32 %t5, 0xFFFFFFFF; mov.u32 %t6, 0;\n" \
    "  st.shared.u32 [%avar+44], %t4; st.shared.f32 [%avar+48], %f2; st.shared.f32 [%avar+28], %fM;\n" \
    "  st.shared.u32 [%avar+52], %t5; st.shared.u32 [%avar+56], %t6; st.shared.u32 [%avar+60], %t5;\n" \
    SMP_KEY("%k3", "%fM") "  setp.ne.u32 %q3, %t9, 0; @%q3 mov.u32 %k3, 0xFFFFFFFF; st.shared.u32 [%avar+32], %k3;\n" \
    "TK_M2B:\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %t4, [%avar+44]; ld.shared.f32 %ftg, [%avar+48]; ld.shared.f32 %fM, [%avar+28]; ld.shared.u32 %k2, [%avar+32];\n" \
    "  mul.lo.s32 %s0, %t4, %L; sub.s32 %n, %V, %s0; min.s32 %n, %n, %L; mov.f32 %fz, 0f00000000; mov.u32 %t5, 0;\n" \
    "TK_M2T:\n" \
    "  setp.ge.s32 %q0, %t5, %n; @%q0 bra TK_M2END;\n" \
    "  add.s32 %t6, %t5, %tx; setp.lt.s32 %q1, %t6, %n; mov.f32 %fe, 0f00000000;\n" \
    "  add.s32 %t7, %s0, %t6; mul.wide.s32 %ga, %t7, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    "  @%q1 " LDRAW("%f0", "%ga", "%h0") CONV("%f0", "%h0", "%t8") \
    SMP_KEY("%k3", "%f0") "  setp.eq.u32 %q2, %k3, %k2; and.pred %q2, %q2, %q1; @%q2 red.shared.min.u32 [%avar+60], %t7;\n" \
    "  sub.rn.f32 %f0, %f0, %fM; mul.rn.f32 %f0, %f0, %cexp; @%q1 ex2.approx.ftz.f32 %fe, %f0;\n" \
    "  mov.f32 %fi, %fe;\n" \
    "  shfl.sync.up.b32 %f1|%q2, %fi, 1, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %f1;\n" \
    "  shfl.sync.up.b32 %f1|%q2, %fi, 2, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %f1;\n" \
    "  shfl.sync.up.b32 %f1|%q2, %fi, 4, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %f1;\n" \
    "  shfl.sync.up.b32 %f1|%q2, %fi, 8, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %f1;\n" \
    "  shfl.sync.up.b32 %f1|%q2, %fi, 16, 0, 0xffffffff; @%q2 add.rn.f32 %fi, %fi, %f1;\n" \
    "  shl.b32 %t9, %wp, 2; add.u32 %t10, %ared, %t9; setp.eq.u32 %q3, %ln, 31; @%q3 st.shared.f32 [%t10], %fi;\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [%ared]; ld.shared.v4.f32 {%f4, %f5, %f6, %f7}, [%ared+16];\n" \
    "  mov.f32 %fs, %fz; setp.gt.u32 %q4, %wp, 0; @%q4 add.rn.f32 %fs, %fs, %f0; setp.gt.u32 %q4, %wp, 1; @%q4 add.rn.f32 %fs, %fs, %f1;\n" \
    "  setp.gt.u32 %q4, %wp, 2; @%q4 add.rn.f32 %fs, %fs, %f2; setp.gt.u32 %q4, %wp, 3; @%q4 add.rn.f32 %fs, %fs, %f3;\n" \
    "  setp.gt.u32 %q4, %wp, 4; @%q4 add.rn.f32 %fs, %fs, %f4; setp.gt.u32 %q4, %wp, 5; @%q4 add.rn.f32 %fs, %fs, %f5;\n" \
    "  setp.gt.u32 %q4, %wp, 6; @%q4 add.rn.f32 %fs, %fs, %f6; add.rn.f32 %fi, %fs, %fi; sub.rn.f32 %fs, %fi, %fe;\n" \
    /* hit: incl > resid >= incl - e with positive mass (lowest index wins); last positive is the fallback */ \
    "  setp.gt.f32 %q5, %fe, 0f00000000; setp.gt.f32 %q6, %fi, %ftg; and.pred %q6, %q6, %q5; setp.le.f32 %q7, %fs, %ftg; and.pred %q6, %q6, %q7;\n" \
    "  add.u32 %t8, %t7, 1; @%q6 red.shared.min.u32 [%avar+52], %t7; @%q5 red.shared.max.u32 [%avar+56], %t8;\n" \
    "  add.rn.f32 %fz, %fz, %f0; add.rn.f32 %fz, %fz, %f1; add.rn.f32 %fz, %fz, %f2; add.rn.f32 %fz, %fz, %f3;\n" \
    "  add.rn.f32 %fz, %fz, %f4; add.rn.f32 %fz, %fz, %f5; add.rn.f32 %fz, %fz, %f6; add.rn.f32 %fz, %fz, %f7;\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %t8, [%avar+52]; setp.ne.u32 %q0, %t8, 0xFFFFFFFF; @%q0 bra TK_M2END;\n" \
    "  add.s32 %t5, %t5, 256; bra.uni TK_M2T;\n" \
    "TK_M2END:\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_DONE;\n" \
    /* hit, else last positive-mass element, else first element equal to the max (all -inf / inf rows) */ \
    "  ld.shared.u32 %k0, [%avar+52]; ld.shared.u32 %k1, [%avar+56]; ld.shared.u32 %k2, [%avar+60];\n" \
    "  setp.eq.u32 %q2, %k2, 0xFFFFFFFF; selp.b32 %k2, 0, %k2, %q2; setp.eq.u32 %q2, %k1, 0; add.u32 %k1, %k1, -1; selp.b32 %k1, %k2, %k1, %q2;\n" \
    "  setp.eq.u32 %q1, %k0, 0xFFFFFFFF; selp.b32 %k0, %k1, %k0, %q1; ld.shared.u32 %k3, [%avar+36]; setp.ne.u32 %q1, %k3, 0; @%q1 mov.u32 %k0, %k2;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %op, %ga; st.global.u32 [%ta], %k0;\n" \
    /* ---- row done: the last row advances the VRAM step counter */ \
    "TK_DONE:\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_EXIT; setp.eq.s32 %q1, %adv, 0; @%q1 bra TK_EXIT;\n" \
    "  membar.gl; atom.global.add.u32 %t0, [%dp], 1; add.s32 %t1, %B, -1; setp.ne.u32 %q2, %t0, %t1; @%q2 bra TK_EXIT;\n" \
    "  mov.u32 %t2, 0; st.global.u32 [%dp], %t2; ld.global.cg.u64 %stp, [%sp]; add.u64 %stp, %stp, 1; st.global.u64 [%sp], %stp;\n" \
    "TK_EXIT: ret;\n" \
    "}\n"

/* -------------------------------------------------------------------------
 * 4. Chunked top-k / top-p / multinomial sampler. grid (C, B) x 256, chunk length L.
 *  stage 1 (every block): chunk keys -> s_buf; modes 1/2 store (chunk max, sum exp);
 *     modes 0/1 radix-select exactly min(k, n) candidates -> workspace (sentinel pad).
 *  merge (last block of the row, self-resetting counter): modes 0/1 select the global
 *     k (ties -> lower id), rank-sort them, softmax with temperature, top-p prefix,
 *     Philox draw, inverse CDF. Mode 2 picks the chunk by its scaled mass and rescans it.
 * s_var: 0 cut key 1 cut rev 2 krem 3 done 4 emit 5 bin 6 last 7 thr 8 resolved
 *        9 nkeep 10 target 11 chunk 12 resid
 * ------------------------------------------------------------------------- */
#define SMP_PTX_TOPK(SUF, EB, O1, O2, O3, LDRAW, CONV) \
    ".visible .entry alien_sample_topk_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_out, .param .u64 p_step, .param .u64 p_wkey, .param .u64 p_widx,\n" \
    "  .param .u64 p_wms, .param .u64 p_cnt, .param .u64 p_done, .param .u64 p_flag, .param .u64 p_probs,\n" \
    "  .param .u64 p_ids, .param .s32 p_V, .param .s32 p_L, .param .s32 p_C, .param .s32 p_K,\n" \
    "  .param .s32 p_mode, .param .f32 p_topp, .param .f32 p_cexp, .param .u32 p_seedlo,\n" \
    "  .param .u32 p_seedhi, .param .s32 p_adv, .param .s32 p_B\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %q<8>; .reg .b16 %h<4>; .reg .f32 %f<8>; .reg .b32 %t<12>, %k<4>;\n" \
    "  .reg .b64 %xp, %op, %sp, %wkp, %wip, %wmp, %cp, %dp, %fp, %pp, %ip, %rowp, %ga, %ta, %tb, %stp;\n" \
    "  .reg .b32 %V, %L, %C, %K, %mode, %seedlo, %seedhi, %adv, %B, %cx, %by, %tx, %ln, %wp;\n" \
    "  .reg .b32 %s0, %n, %mx, %rsN1, %cph, %cpl, %pos, %wbase, %Nc, %Vm1, %nk, %rank, %myk, %myi, %res;\n" \
    "  .reg .b32 %abuf, %ahist, %avar, %ask, %asi, %aok, %aoi, %ae, %aS, %ared;\n" \
    "  .reg .f32 %topp, %cexp, %fM, %fe, %fi, %fz, %fZ, %fthr, %fu, %ftg, %fs;\n" \
    SMP_KEYREGS SMP_PHILOX_REGS SMP_DIGIT_REGS SMP_RADIX_REGS \
    "  .shared .align 16 .b32 s_buf[8192]; .shared .align 4 .b32 s_hist[256]; .shared .align 4 .b32 s_var[16];\n" \
    "  .shared .align 4 .b32 s_sk[128]; .shared .align 4 .b32 s_si[128]; .shared .align 4 .b32 s_ok[128];\n" \
    "  .shared .align 4 .b32 s_oi[128]; .shared .align 4 .f32 s_e[128]; .shared .align 4 .f32 s_S[256];\n" \
    "  .shared .align 4 .b32 s_red[8];\n" \
    "  ld.param.u64 %xp, [p_x]; ld.param.u64 %op, [p_out]; ld.param.u64 %sp, [p_step]; ld.param.u64 %wkp, [p_wkey];\n" \
    "  ld.param.u64 %wip, [p_widx]; ld.param.u64 %wmp, [p_wms]; ld.param.u64 %cp, [p_cnt]; ld.param.u64 %dp, [p_done];\n" \
    "  ld.param.u64 %fp, [p_flag]; ld.param.u64 %pp, [p_probs]; ld.param.u64 %ip, [p_ids];\n" \
    "  ld.param.s32 %V, [p_V]; ld.param.s32 %L, [p_L]; ld.param.s32 %C, [p_C]; ld.param.s32 %K, [p_K];\n" \
    "  ld.param.s32 %mode, [p_mode]; ld.param.f32 %topp, [p_topp]; ld.param.f32 %cexp, [p_cexp];\n" \
    "  ld.param.u32 %seedlo, [p_seedlo]; ld.param.u32 %seedhi, [p_seedhi]; ld.param.s32 %adv, [p_adv]; ld.param.s32 %B, [p_B];\n" \
    "  mov.u32 %cx, %ctaid.x; mov.u32 %by, %ctaid.y; mov.u32 %tx, %tid.x; and.b32 %ln, %tx, 31; shr.u32 %wp, %tx, 5;\n" \
    "  mov.u32 %abuf, s_buf; mov.u32 %ahist, s_hist; mov.u32 %avar, s_var; mov.u32 %ask, s_sk; mov.u32 %asi, s_si;\n" \
    "  mov.u32 %aok, s_ok; mov.u32 %aoi, s_oi; mov.u32 %ae, s_e; mov.u32 %aS, s_S; mov.u32 %ared, s_red;\n" \
    "  mul.lo.s32 %s0, %cx, %L; sub.s32 %n, %V, %s0; min.s32 %n, %n, %L;\n" \
    "  mul.wide.s32 %rowp, %by, %V; mul.lo.s64 %rowp, %rowp, " EB "; add.s64 %rowp, %xp, %rowp;\n" \
    /* ---- stage 1: chunk -> keys in s_buf, running max key */ \
    "  mov.u32 %mx, 0; mov.u32 %ri, %tx;\n" \
    "TK_LD:\n" \
    "  setp.ge.s32 %q0, %ri, %n; @%q0 bra TK_LDE;\n" \
    "  add.s32 %t0, %ri, 256; add.s32 %t1, %ri, 512; add.s32 %t2, %ri, 768;\n" \
    "  setp.lt.s32 %q1, %t0, %n; setp.lt.s32 %q2, %t1, %n; setp.lt.s32 %q3, %t2, %n;\n" \
    "  add.s32 %t3, %s0, %ri; mul.wide.s32 %ga, %t3, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    LDRAW("%f0", "%ga", "%h0") "  @%q1 " LDRAW("%f1", "%ga+" O1, "%h1") "  @%q2 " LDRAW("%f2", "%ga+" O2, "%h2") \
    "  @%q3 " LDRAW("%f3", "%ga+" O3, "%h3") \
    CONV("%f0", "%h0", "%t4") CONV("%f1", "%h1", "%t5") CONV("%f2", "%h2", "%t6") CONV("%f3", "%h3", "%t7") \
    "  shl.b32 %t8, %ri, 2; add.u32 %t8, %abuf, %t8;\n" \
    SMP_KEY("%k0", "%f0") "  st.shared.u32 [%t8], %k0; max.u32 %mx, %mx, %k0;\n" \
    SMP_KEY("%k1", "%f1") "  @%q1 st.shared.u32 [%t8+1024], %k1; @%q1 max.u32 %mx, %mx, %k1;\n" \
    SMP_KEY("%k2", "%f2") "  @%q2 st.shared.u32 [%t8+2048], %k2; @%q2 max.u32 %mx, %mx, %k2;\n" \
    SMP_KEY("%k3", "%f3") "  @%q3 st.shared.u32 [%t8+3072], %k3; @%q3 max.u32 %mx, %mx, %k3;\n" \
    "  add.s32 %ri, %ri, 1024; bra.uni TK_LD;\n" \
    "TK_LDE:\n" \
    "  barrier.sync 0;\n" \
    "  setp.eq.s32 %q0, %mode, 0; @%q0 bra TK_SEL1;\n" \
    /* ---- modes 1/2: chunk max + sum exp((x - max) * cexp) -> wms[b, c] */ \
    "  shfl.sync.bfly.b32 %t0, %mx, 16, 0x1f, 0xffffffff; max.u32 %mx, %mx, %t0; shfl.sync.bfly.b32 %t0, %mx, 8, 0x1f, 0xffffffff; max.u32 %mx, %mx, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %mx, 4, 0x1f, 0xffffffff; max.u32 %mx, %mx, %t0; shfl.sync.bfly.b32 %t0, %mx, 2, 0x1f, 0xffffffff; max.u32 %mx, %mx, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %mx, 1, 0x1f, 0xffffffff; max.u32 %mx, %mx, %t0;\n" \
    "  shl.b32 %t1, %wp, 2; add.u32 %t1, %ared, %t1; setp.eq.u32 %q1, %ln, 0; @%q1 st.shared.u32 [%t1], %mx;\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.v4.u32 {%t2, %t3, %t4, %t5}, [%ared]; ld.shared.v4.u32 {%t6, %t7, %t8, %t9}, [%ared+16];\n" \
    "  max.u32 %mx, %t2, %t3; max.u32 %mx, %mx, %t4; max.u32 %mx, %mx, %t5; max.u32 %mx, %mx, %t6;\n" \
    "  max.u32 %mx, %mx, %t7; max.u32 %mx, %mx, %t8; max.u32 %mx, %mx, %t9;\n" \
    SMP_UNKEY("%fM", "%mx") \
    "  barrier.sync 0; mov.f32 %fs, 0f00000000; mov.u32 %ri, %tx;\n" \
    "TK_ZS:\n" \
    "  setp.ge.s32 %q0, %ri, %n; @%q0 bra TK_ZSE;\n" \
    "  shl.b32 %t8, %ri, 2; add.u32 %t8, %abuf, %t8; ld.shared.u32 %k0, [%t8];\n" \
    SMP_UNKEY("%f0", "%k0") \
    "  sub.rn.f32 %f0, %f0, %fM; mul.rn.f32 %f0, %f0, %cexp; ex2.approx.ftz.f32 %f0, %f0; add.rn.f32 %fs, %fs, %f0;\n" \
    "  add.s32 %ri, %ri, 256; bra.uni TK_ZS;\n" \
    "TK_ZSE:\n" \
    "  shfl.sync.bfly.b32 %fz, %fs, 16, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz; shfl.sync.bfly.b32 %fz, %fs, 8, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz;\n" \
    "  shfl.sync.bfly.b32 %fz, %fs, 4, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz; shfl.sync.bfly.b32 %fz, %fs, 2, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz;\n" \
    "  shfl.sync.bfly.b32 %fz, %fs, 1, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz;\n" \
    "  @%q1 st.shared.f32 [%t1], %fs;\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_ZW;\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [%ared]; add.rn.f32 %fs, %f0, %f1; add.rn.f32 %fs, %fs, %f2; add.rn.f32 %fs, %fs, %f3;\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [%ared+16]; add.rn.f32 %fs, %fs, %f0; add.rn.f32 %fs, %fs, %f1; add.rn.f32 %fs, %fs, %f2; add.rn.f32 %fs, %fs, %f3;\n" \
    "  mad.lo.s32 %t2, %by, %C, %cx; mul.wide.s32 %ga, %t2, 8; add.s64 %ta, %wmp, %ga; st.global.v2.f32 [%ta], {%fM, %fs};\n" \
    "TK_ZW:\n" \
    "  setp.eq.s32 %q0, %mode, 2; @%q0 bra TK_ARRIVE;\n" \
    /* ---- modes 0/1: exact local top-k of the chunk -> workspace */ \
    "TK_SEL1:\n" \
    "  min.s32 %rsK, %K, %n; mov.u32 %rsN, %n; add.s32 %rsN1, %n, -1;\n" \
    SMP_RADIX_SELECT("RA_", "  sub.s32 %rv, %rsN1, %ri;\n") \
    "  ld.shared.u32 %cph, [%avar]; ld.shared.u32 %cpl, [%avar+4];\n" \
    "  mad.lo.s32 %t5, %by, %C, %cx; mul.lo.s32 %wbase, %t5, %K; mov.u32 %ri, %tx;\n" \
    "TK_EM:\n" \
    "  setp.ge.s32 %q0, %ri, %n; @%q0 bra TK_EME;\n" \
    "  shl.b32 %t8, %ri, 2; add.u32 %t8, %abuf, %t8; ld.shared.u32 %k0, [%t8]; sub.s32 %rv, %rsN1, %ri;\n" \
    "  setp.gt.u32 %q1, %k0, %cph; setp.eq.u32 %q2, %k0, %cph; setp.ge.u32 %q3, %rv, %cpl; and.pred %q2, %q2, %q3; or.pred %q1, %q1, %q2;\n" \
    "  @!%q1 bra TK_EMN;\n" \
    "  atom.shared.add.u32 %pos, [%avar+16], 1;\n" \
    "  add.s32 %t6, %wbase, %pos; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; st.global.u32 [%ta], %k0;\n" \
    "  add.s64 %tb, %wip, %ga; add.s32 %t7, %s0, %ri; st.global.u32 [%tb], %t7;\n" \
    "TK_EMN:\n" \
    "  add.s32 %ri, %ri, 256; bra.uni TK_EM;\n" \
    "TK_EME:\n" \
    "  add.s32 %ri, %rsK, %tx; mov.u32 %t9, 0; mov.u32 %t10, 0xFFFFFFFF;\n" \
    "TK_PAD:\n" \
    "  setp.ge.s32 %q0, %ri, %K; @%q0 bra TK_ARRIVE;\n" \
    "  add.s32 %t6, %wbase, %ri; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; st.global.u32 [%ta], %t9;\n" \
    "  add.s64 %tb, %wip, %ga; st.global.u32 [%tb], %t10;\n" \
    "  add.s32 %ri, %ri, 256; bra.uni TK_PAD;\n" \
    /* ---- last-block-done arrival */ \
    "TK_ARRIVE:\n" \
    "  membar.gl; barrier.sync 0;\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_ARR;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %cp, %ga; atom.global.add.u32 %t8, [%ta], 1;\n" \
    "  add.s32 %t9, %C, -1; setp.eq.u32 %q1, %t8, %t9; selp.u32 %t8, 1, 0, %q1; st.shared.u32 [%avar+24], %t8;\n" \
    "  mov.u32 %t9, 0; @%q1 st.global.u32 [%ta], %t9;\n" \
    "TK_ARR:\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %t8, [%avar+24]; setp.eq.u32 %q0, %t8, 0; @%q0 bra TK_EXIT;\n" \
    "  membar.gl;\n" \
    "  setp.eq.s32 %q0, %mode, 2; @%q0 bra TK_M2;\n" \
    /* ---- merge: load C*K candidates (keys -> s_buf, ids -> s_buf+16KB) */ \
    "  mul.lo.s32 %Nc, %C, %K; mul.lo.s32 %t5, %by, %C; mul.lo.s32 %wbase, %t5, %K; mov.u32 %ri, %tx;\n" \
    "TK_ML:\n" \
    "  setp.ge.s32 %q0, %ri, %Nc; @%q0 bra TK_MLE;\n" \
    "  add.s32 %t6, %wbase, %ri; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; ld.global.cg.u32 %k0, [%ta];\n" \
    "  add.s64 %tb, %wip, %ga; ld.global.cg.u32 %k1, [%tb];\n" \
    "  shl.b32 %t8, %ri, 2; add.u32 %t8, %abuf, %t8; st.shared.u32 [%t8], %k0; st.shared.u32 [%t8+16384], %k1;\n" \
    "  add.s32 %ri, %ri, 256; bra.uni TK_ML;\n" \
    "TK_MLE:\n" \
    "  barrier.sync 0;\n" \
    "  min.s32 %rsK, %K, %V; mov.u32 %rsN, %Nc; add.s32 %Vm1, %V, -1;\n" \
    SMP_RADIX_SELECT("RB_", "  shl.b32 %rt9, %ri, 2; add.u32 %rt9, %abuf, %rt9; mov.u32 %rv, 0; @%rq3 ld.shared.u32 %rv, [%rt9+16384]; sub.u32 %rv, %Vm1, %rv;\n") \
    "  ld.shared.u32 %cph, [%avar]; ld.shared.u32 %cpl, [%avar+4]; mov.u32 %ri, %tx;\n" \
    "TK_ME:\n" \
    "  setp.ge.s32 %q0, %ri, %Nc; @%q0 bra TK_MEE;\n" \
    "  shl.b32 %t8, %ri, 2; add.u32 %t8, %abuf, %t8; ld.shared.u32 %k0, [%t8]; ld.shared.u32 %k1, [%t8+16384]; sub.u32 %rv, %Vm1, %k1;\n" \
    "  setp.gt.u32 %q1, %k0, %cph; setp.eq.u32 %q2, %k0, %cph; setp.ge.u32 %q3, %rv, %cpl; and.pred %q2, %q2, %q3; or.pred %q1, %q1, %q2;\n" \
    "  @!%q1 bra TK_MEN;\n" \
    "  atom.shared.add.u32 %pos, [%avar+16], 1; shl.b32 %t9, %pos, 2;\n" \
    "  add.u32 %t10, %ask, %t9; st.shared.u32 [%t10], %k0; add.u32 %t10, %asi, %t9; st.shared.u32 [%t10], %k1;\n" \
    "TK_MEN:\n" \
    "  add.s32 %ri, %ri, 256; bra.uni TK_ME;\n" \
    "TK_MEE:\n" \
    "  barrier.sync 0;\n" \
    SMP_TK_TAIL(EB, LDRAW, CONV, SMP_TK_DRAWU)

/* -------------------------------------------------------------------------
 * 4b. Mode-0 sampler (1 <= top_k <= 128, C*K <= 4096): same contract, workspace and tail
 * as alien_sample_topk_* mode 0, with almost nothing staged in shared memory:
 *  stage 1 (every CTA, one chunk): pass 1 streams the chunk with 16-byte loads (4 per
 *    thread in flight; warp 0 adds the unaligned head / tail element) for the per-thread
 *    max key only; the warp bound (SMP_TK_BOUND) gives t; pass 2 re-streams the chunk
 *    (L2-resident) and compacts the keys >= t into s_cand (key, chunk index). With <= 256
 *    candidates each one counts its rank among them (composite key desc, index asc) and the
 *    k with rank < k are written to slot (rank * P) mod k (P prime to k, so the merge's
 *    256-strided thread slots mix ranks). Pass 2 also counts / lists the keys > t (a of
 *    them): a < k with many ties takes the tie shortcut (SMP_T0_TC); a <= 256 >= k ranks just
 *    those; otherwise the v2 radix select runs on the
 *    candidates (or, past SMP_T0_CAP candidates, on all n keys re-read from memory).
 *  merge (last CTA of the row): the same two passes over the row's C*K candidates, 16 per
 *    thread at stride 256 (ids fetched for the survivors only); rank counting writes the
 *    final ranking straight into s_ok / s_oi (else radix + SMP_TK_TAIL's rank sort); the
 *    row's Philox uniform is drawn before the bound is computed.
 * The selected set and its ranking equal the chunked kernel's for any chunking, so the
 * draws, ranked outputs and step counter are bit-identical.
 * ------------------------------------------------------------------------- */
#define SMP_T0_CAP 4096
#define SMP_T0_CAP_S "4096"
#define SMP_T0_CAPB_S "16384"
#define SMP_T0_CAND_S "8192"

#define SMP_T0_REGS \
    "  .reg .b32 %zy<16>, %zyx, %zeb, %zxi, %ack, %zvb, %zrk, %zki, %zii, %zkj, %zij, %zns, %zbm; .reg .pred %zqm;\n" \
    "  .reg .f32 %zfm, %ztf; .reg .b64 %zci, %zcj; .reg .b32 %zc2, %zo2, %agt, %zag, %zrr, %zcum, %zpar; .reg .pred %zqg;\n"

#define SMP_T1_EIDX(OFF) "  add.s32 %zix, %zeb, " OFF ";\n"
/* Thread-local compaction (no per-element vote): count this thread's candidates (key %zk,
 * PRED && key >= %ztb) into %zc, reserve the warp's slots with one shared atomic (warp scan),
 * then write (key, index) at %zo++ (stores past SMP_T0_CAP are dropped; the count stays exact). */
#define SMP_T1_CNT(PRED) \
    "  setp.ge.u32 %zq1, %zk, %ztb; and.pred %zq1, %zq1, " PRED "; selp.u32 %zx, 1, 0, %zq1; add.u32 %zc, %zc, %zx;\n"
#define SMP_T1_RESERVE(P) \
    "  mov.u32 %zo, %zc;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 1, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 2, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 4, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 8, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 16, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.idx.b32 %zd, %zo, 31, 31, 0xffffffff; setp.eq.u32 %zq, %zd, 0; @%zq bra.uni " P "W;\n" \
    "  setp.eq.u32 %zq, %ln, 31; @%zq atom.shared.add.u32 %zt, [%avar+52], %zd; shfl.sync.idx.b32 %zt, %zt, 31, 31, 0xffffffff;\n" \
    "  add.u32 %zo, %zo, %zt; sub.u32 %zo, %zo, %zc;\n"
#define SMP_T1_WR(PRED, IDX) \
    "  setp.ge.u32 %zq1, %zk, %ztb; and.pred %zq1, %zq1, " PRED "; setp.lt.u32 %zq2, %zo, " SMP_T0_CAP_S "; and.pred %zq2, %zq2, %zq1;\n" \
    IDX "  shl.b32 %zt, %zo, 2; add.u32 %zt, %ack, %zt; @%zq2 st.shared.u32 [%zt], %zk; @%zq2 st.shared.u32 [%zt+" SMP_T0_CAPB_S "], %zix;\n" \
    "  @%zq1 add.u32 %zo, %zo, 1;\n"

/* pass 1 element bodies: NaN-propagating max in the float domain (the key map is monotonic,
 * identifies -0 / +0 and sends every NaN to the top key, so key(max) = max(key)); bf16 takes
 * the packed max of the raw words (HMNMX2, subnormals kept). */
#define SMP_T1_P1_F32(W0, W1, W2, W3, PRED) \
    "  mov.b32 %f0, " W0 "; @" PRED " max.NaN.f32 %zfm, %zfm, %f0; mov.b32 %f0, " W1 "; @" PRED " max.NaN.f32 %zfm, %zfm, %f0;\n" \
    "  mov.b32 %f0, " W2 "; @" PRED " max.NaN.f32 %zfm, %zfm, %f0; mov.b32 %f0, " W3 "; @" PRED " max.NaN.f32 %zfm, %zfm, %f0;\n"
#define SMP_T1_P1_BF16(W0, W1, W2, W3, PRED) \
    "  @" PRED " max.NaN.bf16x2 %zbm, %zbm, " W0 "; @" PRED " max.NaN.bf16x2 %zbm, %zbm, " W1 ";\n" \
    "  @" PRED " max.NaN.bf16x2 %zbm, %zbm, " W2 "; @" PRED " max.NaN.bf16x2 %zbm, %zbm, " W3 ";\n"
/* bf16: fold the two halves of the packed max into %zfm (f32 accumulates in %zfm directly) */
#define SMP_T1_MXK_BF16 \
    "  shl.b32 %zx, %zbm, 16; mov.b32 %f0, %zx; and.b32 %zx, %zbm, 0xFFFF0000; mov.b32 %f1, %zx; max.NaN.f32 %zfm, %f0, %f1;\n"

/* pass 2 element bodies: candidate test in the float domain (x >= unkey(t) or NaN, t clamped to the
 * +inf key, so geu is exactly key(x) >= t); the key is built for the candidates only. */
#define SMP_T1_FC(PRED) \
    "  setp.geu.f32 %zq1, %f0, %ztf; and.pred %zq1, %zq1, " PRED "; selp.u32 %zx, 1, 0, %zq1; add.u32 %zc, %zc, %zx;\n"
/* pass 2b (only when the >= t set is large): count / list the keys > t into s_gt (cap 256) */
#define SMP_T1_GC(PRED) \
    "  setp.gtu.f32 %zq1, %f0, %ztf; and.pred %zq1, %zq1, " PRED "; selp.u32 %zx, 1, 0, %zq1; add.u32 %zc2, %zc2, %zx;\n"
#define SMP_T1_GW(PRED, OFF) \
    "  setp.gtu.f32 %zq1, %f0, %ztf; and.pred %zq1, %zq1, " PRED ";\n" SMP_KEY("%zk", "%f0") \
    "  add.s32 %zix, %zeb, " OFF "; not.b32 %zix, %zix; setp.lt.u32 %zq3, %zo2, 256; and.pred %zq3, %zq3, %zq1;\n" \
    "  shl.b32 %zt, %zo2, 2; add.u32 %zt, %agt, %zt; @%zq3 st.shared.u32 [%zt], %zk; @%zq3 st.shared.u32 [%zt+1024], %zix; @%zq1 add.u32 %zo2, %zo2, 1;\n"
#define SMP_T1_FW(PRED, OFF) \
    "  setp.geu.f32 %zq1, %f0, %ztf; and.pred %zq1, %zq1, " PRED ";\n" SMP_KEY("%zk", "%f0") \
    "  setp.lt.u32 %zq2, %zo, " SMP_T0_CAP_S "; and.pred %zq2, %zq2, %zq1; add.s32 %zix, %zeb, " OFF "; not.b32 %zix, %zix;\n" \
    "  shl.b32 %zt, %zo, 2; add.u32 %zt, %ack, %zt; @%zq2 st.shared.u32 [%zt], %zk; @%zq2 st.shared.u32 [%zt+" SMP_T0_CAPB_S "], %zix;\n" \
    "  @%zq1 add.u32 %zo, %zo, 1;\n"
/* second warp reservation (stage 1): strict-greater slots, counter s_var[14] */
#define SMP_T1_RESERVE_GT(P) \
    "  mov.u32 %zo2, %zc2;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo2, 1, 0, 0xffffffff; @%zq add.u32 %zo2, %zo2, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo2, 2, 0, 0xffffffff; @%zq add.u32 %zo2, %zo2, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo2, 4, 0, 0xffffffff; @%zq add.u32 %zo2, %zo2, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo2, 8, 0, 0xffffffff; @%zq add.u32 %zo2, %zo2, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo2, 16, 0, 0xffffffff; @%zq add.u32 %zo2, %zo2, %zt;\n" \
    "  shfl.sync.idx.b32 %zd, %zo2, 31, 31, 0xffffffff; setp.eq.u32 %zq, %zd, 0; @%zq bra.uni " P "W;\n" \
    "  setp.eq.u32 %zq, %ln, 31; @%zq atom.shared.add.u32 %zt, [%avar+56], %zd; shfl.sync.idx.b32 %zt, %zt, 31, 31, 0xffffffff;\n" \
    "  add.u32 %zo2, %zo2, %zt; sub.u32 %zo2, %zo2, %zc2;\n"
#define SMP_T1_P2C_F32 \
    "  mov.b32 %f0, %zy0;\n" SMP_T1_FC("%q1") \
    "  mov.b32 %f0, %zy1;\n" SMP_T1_FC("%q1") \
    "  mov.b32 %f0, %zy2;\n" SMP_T1_FC("%q1") \
    "  mov.b32 %f0, %zy3;\n" SMP_T1_FC("%q1") \
    "  mov.b32 %f0, %zy4;\n" SMP_T1_FC("%q2") \
    "  mov.b32 %f0, %zy5;\n" SMP_T1_FC("%q2") \
    "  mov.b32 %f0, %zy6;\n" SMP_T1_FC("%q2") \
    "  mov.b32 %f0, %zy7;\n" SMP_T1_FC("%q2") \
    "  mov.b32 %f0, %zy8;\n" SMP_T1_FC("%q3") \
    "  mov.b32 %f0, %zy9;\n" SMP_T1_FC("%q3") \
    "  mov.b32 %f0, %zy10;\n" SMP_T1_FC("%q3") \
    "  mov.b32 %f0, %zy11;\n" SMP_T1_FC("%q3") \
    "  mov.b32 %f0, %zy12;\n" SMP_T1_FC("%q4") \
    "  mov.b32 %f0, %zy13;\n" SMP_T1_FC("%q4") \
    "  mov.b32 %f0, %zy14;\n" SMP_T1_FC("%q4") \
    "  mov.b32 %f0, %zy15;\n" SMP_T1_FC("%q4")
#define SMP_T1_P2W_F32 \
    "  mov.b32 %f0, %zy0;\n" SMP_T1_FW("%q1", "0") \
    "  mov.b32 %f0, %zy1;\n" SMP_T1_FW("%q1", "1") \
    "  mov.b32 %f0, %zy2;\n" SMP_T1_FW("%q1", "2") \
    "  mov.b32 %f0, %zy3;\n" SMP_T1_FW("%q1", "3") \
    "  mov.b32 %f0, %zy4;\n" SMP_T1_FW("%q2", "1024") \
    "  mov.b32 %f0, %zy5;\n" SMP_T1_FW("%q2", "1025") \
    "  mov.b32 %f0, %zy6;\n" SMP_T1_FW("%q2", "1026") \
    "  mov.b32 %f0, %zy7;\n" SMP_T1_FW("%q2", "1027") \
    "  mov.b32 %f0, %zy8;\n" SMP_T1_FW("%q3", "2048") \
    "  mov.b32 %f0, %zy9;\n" SMP_T1_FW("%q3", "2049") \
    "  mov.b32 %f0, %zy10;\n" SMP_T1_FW("%q3", "2050") \
    "  mov.b32 %f0, %zy11;\n" SMP_T1_FW("%q3", "2051") \
    "  mov.b32 %f0, %zy12;\n" SMP_T1_FW("%q4", "3072") \
    "  mov.b32 %f0, %zy13;\n" SMP_T1_FW("%q4", "3073") \
    "  mov.b32 %f0, %zy14;\n" SMP_T1_FW("%q4", "3074") \
    "  mov.b32 %f0, %zy15;\n" SMP_T1_FW("%q4", "3075")
#define SMP_T1_P2C_BF16 \
    SMP_TK_BLO("%zy0") SMP_T1_FC("%q1") \
    SMP_TK_BHI("%zy0") SMP_T1_FC("%q1") \
    SMP_TK_BLO("%zy1") SMP_T1_FC("%q1") \
    SMP_TK_BHI("%zy1") SMP_T1_FC("%q1") \
    SMP_TK_BLO("%zy2") SMP_T1_FC("%q1") \
    SMP_TK_BHI("%zy2") SMP_T1_FC("%q1") \
    SMP_TK_BLO("%zy3") SMP_T1_FC("%q1") \
    SMP_TK_BHI("%zy3") SMP_T1_FC("%q1") \
    SMP_TK_BLO("%zy4") SMP_T1_FC("%q2") \
    SMP_TK_BHI("%zy4") SMP_T1_FC("%q2") \
    SMP_TK_BLO("%zy5") SMP_T1_FC("%q2") \
    SMP_TK_BHI("%zy5") SMP_T1_FC("%q2") \
    SMP_TK_BLO("%zy6") SMP_T1_FC("%q2") \
    SMP_TK_BHI("%zy6") SMP_T1_FC("%q2") \
    SMP_TK_BLO("%zy7") SMP_T1_FC("%q2") \
    SMP_TK_BHI("%zy7") SMP_T1_FC("%q2") \
    SMP_TK_BLO("%zy8") SMP_T1_FC("%q3") \
    SMP_TK_BHI("%zy8") SMP_T1_FC("%q3") \
    SMP_TK_BLO("%zy9") SMP_T1_FC("%q3") \
    SMP_TK_BHI("%zy9") SMP_T1_FC("%q3") \
    SMP_TK_BLO("%zy10") SMP_T1_FC("%q3") \
    SMP_TK_BHI("%zy10") SMP_T1_FC("%q3") \
    SMP_TK_BLO("%zy11") SMP_T1_FC("%q3") \
    SMP_TK_BHI("%zy11") SMP_T1_FC("%q3") \
    SMP_TK_BLO("%zy12") SMP_T1_FC("%q4") \
    SMP_TK_BHI("%zy12") SMP_T1_FC("%q4") \
    SMP_TK_BLO("%zy13") SMP_T1_FC("%q4") \
    SMP_TK_BHI("%zy13") SMP_T1_FC("%q4") \
    SMP_TK_BLO("%zy14") SMP_T1_FC("%q4") \
    SMP_TK_BHI("%zy14") SMP_T1_FC("%q4") \
    SMP_TK_BLO("%zy15") SMP_T1_FC("%q4") \
    SMP_TK_BHI("%zy15") SMP_T1_FC("%q4")
#define SMP_T1_P2W_BF16 \
    SMP_TK_BLO("%zy0") SMP_T1_FW("%q1", "0") \
    SMP_TK_BHI("%zy0") SMP_T1_FW("%q1", "1") \
    SMP_TK_BLO("%zy1") SMP_T1_FW("%q1", "2") \
    SMP_TK_BHI("%zy1") SMP_T1_FW("%q1", "3") \
    SMP_TK_BLO("%zy2") SMP_T1_FW("%q1", "4") \
    SMP_TK_BHI("%zy2") SMP_T1_FW("%q1", "5") \
    SMP_TK_BLO("%zy3") SMP_T1_FW("%q1", "6") \
    SMP_TK_BHI("%zy3") SMP_T1_FW("%q1", "7") \
    SMP_TK_BLO("%zy4") SMP_T1_FW("%q2", "2048") \
    SMP_TK_BHI("%zy4") SMP_T1_FW("%q2", "2049") \
    SMP_TK_BLO("%zy5") SMP_T1_FW("%q2", "2050") \
    SMP_TK_BHI("%zy5") SMP_T1_FW("%q2", "2051") \
    SMP_TK_BLO("%zy6") SMP_T1_FW("%q2", "2052") \
    SMP_TK_BHI("%zy6") SMP_T1_FW("%q2", "2053") \
    SMP_TK_BLO("%zy7") SMP_T1_FW("%q2", "2054") \
    SMP_TK_BHI("%zy7") SMP_T1_FW("%q2", "2055") \
    SMP_TK_BLO("%zy8") SMP_T1_FW("%q3", "4096") \
    SMP_TK_BHI("%zy8") SMP_T1_FW("%q3", "4097") \
    SMP_TK_BLO("%zy9") SMP_T1_FW("%q3", "4098") \
    SMP_TK_BHI("%zy9") SMP_T1_FW("%q3", "4099") \
    SMP_TK_BLO("%zy10") SMP_T1_FW("%q3", "4100") \
    SMP_TK_BHI("%zy10") SMP_T1_FW("%q3", "4101") \
    SMP_TK_BLO("%zy11") SMP_T1_FW("%q3", "4102") \
    SMP_TK_BHI("%zy11") SMP_T1_FW("%q3", "4103") \
    SMP_TK_BLO("%zy12") SMP_T1_FW("%q4", "6144") \
    SMP_TK_BHI("%zy12") SMP_T1_FW("%q4", "6145") \
    SMP_TK_BLO("%zy13") SMP_T1_FW("%q4", "6146") \
    SMP_TK_BHI("%zy13") SMP_T1_FW("%q4", "6147") \
    SMP_TK_BLO("%zy14") SMP_T1_FW("%q4", "6148") \
    SMP_TK_BHI("%zy14") SMP_T1_FW("%q4", "6149") \
    SMP_TK_BLO("%zy15") SMP_T1_FW("%q4", "6150") \
    SMP_TK_BHI("%zy15") SMP_T1_FW("%q4", "6151")

#define SMP_T1_P2GC_F32 \
    "  mov.b32 %f0, %zy0;\n" SMP_T1_GC("%q1") \
    "  mov.b32 %f0, %zy1;\n" SMP_T1_GC("%q1") \
    "  mov.b32 %f0, %zy2;\n" SMP_T1_GC("%q1") \
    "  mov.b32 %f0, %zy3;\n" SMP_T1_GC("%q1") \
    "  mov.b32 %f0, %zy4;\n" SMP_T1_GC("%q2") \
    "  mov.b32 %f0, %zy5;\n" SMP_T1_GC("%q2") \
    "  mov.b32 %f0, %zy6;\n" SMP_T1_GC("%q2") \
    "  mov.b32 %f0, %zy7;\n" SMP_T1_GC("%q2") \
    "  mov.b32 %f0, %zy8;\n" SMP_T1_GC("%q3") \
    "  mov.b32 %f0, %zy9;\n" SMP_T1_GC("%q3") \
    "  mov.b32 %f0, %zy10;\n" SMP_T1_GC("%q3") \
    "  mov.b32 %f0, %zy11;\n" SMP_T1_GC("%q3") \
    "  mov.b32 %f0, %zy12;\n" SMP_T1_GC("%q4") \
    "  mov.b32 %f0, %zy13;\n" SMP_T1_GC("%q4") \
    "  mov.b32 %f0, %zy14;\n" SMP_T1_GC("%q4") \
    "  mov.b32 %f0, %zy15;\n" SMP_T1_GC("%q4")
#define SMP_T1_P2GW_F32 \
    "  mov.b32 %f0, %zy0;\n" SMP_T1_GW("%q1", "0") \
    "  mov.b32 %f0, %zy1;\n" SMP_T1_GW("%q1", "1") \
    "  mov.b32 %f0, %zy2;\n" SMP_T1_GW("%q1", "2") \
    "  mov.b32 %f0, %zy3;\n" SMP_T1_GW("%q1", "3") \
    "  mov.b32 %f0, %zy4;\n" SMP_T1_GW("%q2", "1024") \
    "  mov.b32 %f0, %zy5;\n" SMP_T1_GW("%q2", "1025") \
    "  mov.b32 %f0, %zy6;\n" SMP_T1_GW("%q2", "1026") \
    "  mov.b32 %f0, %zy7;\n" SMP_T1_GW("%q2", "1027") \
    "  mov.b32 %f0, %zy8;\n" SMP_T1_GW("%q3", "2048") \
    "  mov.b32 %f0, %zy9;\n" SMP_T1_GW("%q3", "2049") \
    "  mov.b32 %f0, %zy10;\n" SMP_T1_GW("%q3", "2050") \
    "  mov.b32 %f0, %zy11;\n" SMP_T1_GW("%q3", "2051") \
    "  mov.b32 %f0, %zy12;\n" SMP_T1_GW("%q4", "3072") \
    "  mov.b32 %f0, %zy13;\n" SMP_T1_GW("%q4", "3073") \
    "  mov.b32 %f0, %zy14;\n" SMP_T1_GW("%q4", "3074") \
    "  mov.b32 %f0, %zy15;\n" SMP_T1_GW("%q4", "3075")
#define SMP_T1_P2GC_BF16 \
    SMP_TK_BLO("%zy0") SMP_T1_GC("%q1") \
    SMP_TK_BHI("%zy0") SMP_T1_GC("%q1") \
    SMP_TK_BLO("%zy1") SMP_T1_GC("%q1") \
    SMP_TK_BHI("%zy1") SMP_T1_GC("%q1") \
    SMP_TK_BLO("%zy2") SMP_T1_GC("%q1") \
    SMP_TK_BHI("%zy2") SMP_T1_GC("%q1") \
    SMP_TK_BLO("%zy3") SMP_T1_GC("%q1") \
    SMP_TK_BHI("%zy3") SMP_T1_GC("%q1") \
    SMP_TK_BLO("%zy4") SMP_T1_GC("%q2") \
    SMP_TK_BHI("%zy4") SMP_T1_GC("%q2") \
    SMP_TK_BLO("%zy5") SMP_T1_GC("%q2") \
    SMP_TK_BHI("%zy5") SMP_T1_GC("%q2") \
    SMP_TK_BLO("%zy6") SMP_T1_GC("%q2") \
    SMP_TK_BHI("%zy6") SMP_T1_GC("%q2") \
    SMP_TK_BLO("%zy7") SMP_T1_GC("%q2") \
    SMP_TK_BHI("%zy7") SMP_T1_GC("%q2") \
    SMP_TK_BLO("%zy8") SMP_T1_GC("%q3") \
    SMP_TK_BHI("%zy8") SMP_T1_GC("%q3") \
    SMP_TK_BLO("%zy9") SMP_T1_GC("%q3") \
    SMP_TK_BHI("%zy9") SMP_T1_GC("%q3") \
    SMP_TK_BLO("%zy10") SMP_T1_GC("%q3") \
    SMP_TK_BHI("%zy10") SMP_T1_GC("%q3") \
    SMP_TK_BLO("%zy11") SMP_T1_GC("%q3") \
    SMP_TK_BHI("%zy11") SMP_T1_GC("%q3") \
    SMP_TK_BLO("%zy12") SMP_T1_GC("%q4") \
    SMP_TK_BHI("%zy12") SMP_T1_GC("%q4") \
    SMP_TK_BLO("%zy13") SMP_T1_GC("%q4") \
    SMP_TK_BHI("%zy13") SMP_T1_GC("%q4") \
    SMP_TK_BLO("%zy14") SMP_T1_GC("%q4") \
    SMP_TK_BHI("%zy14") SMP_T1_GC("%q4") \
    SMP_TK_BLO("%zy15") SMP_T1_GC("%q4") \
    SMP_TK_BHI("%zy15") SMP_T1_GC("%q4")
#define SMP_T1_P2GW_BF16 \
    SMP_TK_BLO("%zy0") SMP_T1_GW("%q1", "0") \
    SMP_TK_BHI("%zy0") SMP_T1_GW("%q1", "1") \
    SMP_TK_BLO("%zy1") SMP_T1_GW("%q1", "2") \
    SMP_TK_BHI("%zy1") SMP_T1_GW("%q1", "3") \
    SMP_TK_BLO("%zy2") SMP_T1_GW("%q1", "4") \
    SMP_TK_BHI("%zy2") SMP_T1_GW("%q1", "5") \
    SMP_TK_BLO("%zy3") SMP_T1_GW("%q1", "6") \
    SMP_TK_BHI("%zy3") SMP_T1_GW("%q1", "7") \
    SMP_TK_BLO("%zy4") SMP_T1_GW("%q2", "2048") \
    SMP_TK_BHI("%zy4") SMP_T1_GW("%q2", "2049") \
    SMP_TK_BLO("%zy5") SMP_T1_GW("%q2", "2050") \
    SMP_TK_BHI("%zy5") SMP_T1_GW("%q2", "2051") \
    SMP_TK_BLO("%zy6") SMP_T1_GW("%q2", "2052") \
    SMP_TK_BHI("%zy6") SMP_T1_GW("%q2", "2053") \
    SMP_TK_BLO("%zy7") SMP_T1_GW("%q2", "2054") \
    SMP_TK_BHI("%zy7") SMP_T1_GW("%q2", "2055") \
    SMP_TK_BLO("%zy8") SMP_T1_GW("%q3", "4096") \
    SMP_TK_BHI("%zy8") SMP_T1_GW("%q3", "4097") \
    SMP_TK_BLO("%zy9") SMP_T1_GW("%q3", "4098") \
    SMP_TK_BHI("%zy9") SMP_T1_GW("%q3", "4099") \
    SMP_TK_BLO("%zy10") SMP_T1_GW("%q3", "4100") \
    SMP_TK_BHI("%zy10") SMP_T1_GW("%q3", "4101") \
    SMP_TK_BLO("%zy11") SMP_T1_GW("%q3", "4102") \
    SMP_TK_BHI("%zy11") SMP_T1_GW("%q3", "4103") \
    SMP_TK_BLO("%zy12") SMP_T1_GW("%q4", "6144") \
    SMP_TK_BHI("%zy12") SMP_T1_GW("%q4", "6145") \
    SMP_TK_BLO("%zy13") SMP_T1_GW("%q4", "6146") \
    SMP_TK_BHI("%zy13") SMP_T1_GW("%q4", "6147") \
    SMP_TK_BLO("%zy14") SMP_T1_GW("%q4", "6148") \
    SMP_TK_BHI("%zy14") SMP_T1_GW("%q4", "6149") \
    SMP_TK_BLO("%zy15") SMP_T1_GW("%q4", "6150") \
    SMP_TK_BHI("%zy15") SMP_T1_GW("%q4", "6151")

/* 4 vectors per thread per iteration at %zgv + 16 * (tx + %zvb + 256 u), predicates %q1..%q4. */
#define SMP_T1_LD4 \
    "  add.s32 %zt, %tx, %zvb; setp.lt.s32 %q1, %zt, %znv; add.s32 %zx, %zt, 256; setp.lt.s32 %q2, %zx, %znv;\n" \
    "  add.s32 %zx, %zt, 512; setp.lt.s32 %q3, %zx, %znv; add.s32 %zx, %zt, 768; setp.lt.s32 %q4, %zx, %znv;\n" \
    "  mul.wide.s32 %ga, %zt, 16; add.s64 %ga, %zgv, %ga;\n" \
    "  @%q1 ld.global.nc.v4.u32 {%zy0, %zy1, %zy2, %zy3}, [%ga]; @%q2 ld.global.nc.v4.u32 {%zy4, %zy5, %zy6, %zy7}, [%ga+4096];\n" \
    "  @%q3 ld.global.nc.v4.u32 {%zy8, %zy9, %zy10, %zy11}, [%ga+8192]; @%q4 ld.global.nc.v4.u32 {%zy12, %zy13, %zy14, %zy15}, [%ga+12288];\n"
/* pass 2: only threads whose max reaches t can hold candidates; the others load nothing */
#define SMP_T1_QM "  and.pred %q1, %q1, %zqm; and.pred %q2, %q2, %zqm; and.pred %q3, %q3, %zqm; and.pred %q4, %q4, %zqm;\n"
#define SMP_T1_LD4M \
    "  add.s32 %zt, %tx, %zvb; setp.lt.s32 %q1, %zt, %znv; add.s32 %zx, %zt, 256; setp.lt.s32 %q2, %zx, %znv;\n" \
    "  add.s32 %zx, %zt, 512; setp.lt.s32 %q3, %zx, %znv; add.s32 %zx, %zt, 768; setp.lt.s32 %q4, %zx, %znv;\n" SMP_T1_QM \
    "  mul.wide.s32 %ga, %zt, 16; add.s64 %ga, %zgv, %ga;\n" \
    "  @%q1 ld.global.nc.v4.u32 {%zy0, %zy1, %zy2, %zy3}, [%ga]; @%q2 ld.global.nc.v4.u32 {%zy4, %zy5, %zy6, %zy7}, [%ga+4096];\n" \
    "  @%q3 ld.global.nc.v4.u32 {%zy8, %zy9, %zy10, %zy11}, [%ga+8192]; @%q4 ld.global.nc.v4.u32 {%zy12, %zy13, %zy14, %zy15}, [%ga+12288];\n"
#define SMP_T1_P1(BODY) \
    BODY("%zy0", "%zy1", "%zy2", "%zy3", "%q1") BODY("%zy4", "%zy5", "%zy6", "%zy7", "%q2") \
    BODY("%zy8", "%zy9", "%zy10", "%zy11", "%q3") BODY("%zy12", "%zy13", "%zy14", "%zy15", "%q4")
/* After the compaction barrier: candidate count %zcn (or the all-element fallback, %zfb). */
#define SMP_T0_COUNT(P, N) \
    "  ld.shared.u32 %zcn, [%avar+52]; setp.gt.s32 %zfb, %zcn, " SMP_T0_CAP_S "; selp.b32 %zcn, " N ", %zcn, %zfb; setp.ne.u32 %zh0p, 0, 0;\n"

/* Candidate %zi of the stage-1 radix select: key %zk, chunk index %zix, rev %zv (fallback: re-read x). */
#define SMP_T0_ELEM1(P, EB, LDRAW, CONV) \
    "  setp.lt.s32 %zq3, %zi, %zcn; mov.u32 %zk, 0; mov.u32 %zix, %zi; @%zfb bra.uni " P "F;\n" \
    "  shl.b32 %zt, %zi, 2; add.u32 %zt, %ack, %zt; @%zq3 ld.shared.u32 %zk, [%zt]; @%zq3 ld.shared.u32 %zix, [%zt+" SMP_T0_CAPB_S "];\n" \
    "  not.b32 %zix, %zix; bra.uni " P "D;\n" \
    P "F:\n" \
    "  add.s32 %zt, %s0, %zi; mul.wide.s32 %ga, %zt, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    "  @%zq3 " LDRAW("%f0", "%ga", "%h0") CONV("%f0", "%h0", "%t4") SMP_KEY("%zk", "%f0") \
    P "D:\n" \
    "  sub.s32 %zv, %rsN1, %zix;\n"
/* Candidate %zi of the merge radix select: key %zk, token id %zix, rev %zv (fallback: re-read workspace). */
#define SMP_T0_ELEM2(P) \
    "  setp.lt.s32 %zq3, %zi, %zcn; mov.u32 %zk, 0; mov.u32 %zix, 0; @%zfb bra.uni " P "F;\n" \
    "  shl.b32 %zt, %zi, 2; add.u32 %zt, %ack, %zt; @%zq3 ld.shared.u32 %zk, [%zt]; @%zq3 ld.shared.u32 %zix, [%zt+" SMP_T0_CAPB_S "];\n" \
    "  not.b32 %zix, %zix; bra.uni " P "D;\n" \
    P "F:\n" \
    "  add.s32 %zt, %wbase, %zi; mul.wide.s32 %ga, %zt, 4; add.s64 %ta, %wkp, %ga; add.s64 %tb, %wip, %ga;\n" \
    "  @%zq3 ld.global.cg.u32 %zk, [%ta]; @%zq3 ld.global.cg.u32 %zix, [%tb];\n" \
    P "D:\n" \
    "  sub.u32 %zv, %Vm1, %zix;\n"

/* Rank of candidate %tx among the %zcn candidates (key desc, then lower index / id): %zrk. The
 * second half of s_cand holds ~index, so the composite (key << 32 | ~index) orders candidates
 * exactly; 4 candidates per iteration from two 16-byte broadcast loads. */
#define SMP_T0_RJ(K, I) \
    "  mov.b64 %zcj, {" I ", " K "}; setp.gt.u64 %zq1, %zcj, %zci; selp.u32 %zx, 1, 0, %zq1; add.u32 %zrk, %zrk, %zx;\n"
#define SMP_T0_RANK(P) SMP_T0_RANKL(P, "%ack", SMP_T0_CAPB_S)
#define SMP_T0_RANKL(P, BASE, IOFF) \
    "  shl.b32 %zt, %tx, 2; add.u32 %zt, " BASE ", %zt; ld.shared.u32 %zki, [%zt]; ld.shared.u32 %zii, [%zt+" IOFF "];\n" \
    "  mov.b64 %zci, {%zii, %zki}; mov.u32 %zrk, 0; mov.u32 %zi, 0; mov.u32 %zt, " BASE "; and.b32 %zd, %zcn, -4;\n" \
    P "R4:\n" \
    "  setp.ge.s32 %zq, %zi, %zd; @%zq bra " P "R1;\n" \
    "  ld.shared.v4.u32 {%zh0, %zh1, %zh2, %zh3}, [%zt]; ld.shared.v4.u32 {%zh4, %zh5, %zh6, %zh7}, [%zt+" IOFF "];\n" \
    SMP_T0_RJ("%zh0", "%zh4") SMP_T0_RJ("%zh1", "%zh5") SMP_T0_RJ("%zh2", "%zh6") SMP_T0_RJ("%zh3", "%zh7") \
    "  add.s32 %zi, %zi, 4; add.u32 %zt, %zt, 16; bra " P "R4;\n" \
    P "R1:\n" \
    "  setp.ge.s32 %zq, %zi, %zcn; @%zq bra " P "RE;\n" \
    "  ld.shared.u32 %zkj, [%zt]; ld.shared.u32 %zij, [%zt+" IOFF "];\n" SMP_T0_RJ("%zkj", "%zij") \
    "  add.s32 %zi, %zi, 1; add.u32 %zt, %zt, 4; bra " P "R1;\n" \
    P "RE:\n" \
    "  not.b32 %zii, %zii;\n"

/* Tie shortcut (stage 1, a = #keys > t < k <= #keys >= t, so t is the k-th largest key): the
 * k winners are the a keys > t (s_gt) plus the r = k - a lowest-index keys == t, found by one
 * index-ordered block scan of the chunk (head, vectors in order, tail) that stops as soon as r
 * ties are seen. Same composite order (key desc, index asc) as the radix select. */
#define SMP_T0_TC(UNPACK) \
    UNPACK "  setp.eq.f32 %zq1, %f0, %ztf; and.pred %zq1, %zq1, %q1; selp.u32 %zx, 1, 0, %zq1; add.u32 %zc, %zc, %zx;\n"
#define SMP_T0_TE(UNPACK, K) \
    UNPACK "  setp.eq.f32 %zq1, %f0, %ztf; and.pred %zq1, %zq1, %q1; add.u32 %zt, %zcum, %zo; setp.lt.u32 %zq2, %zt, %zrr; and.pred %zq2, %zq2, %zq1;\n" \
    "  add.s32 %t6, %wbase, %zag; add.s32 %t6, %t6, %zt; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; add.s64 %tb, %wip, %ga;\n" \
    "  add.s32 %t7, %s0, %zeb; add.s32 %t7, %t7, " K "; @%zq2 st.global.u32 [%ta], %ztb; @%zq2 st.global.u32 [%tb], %t7; @%zq1 add.u32 %zo, %zo, 1;\n"
#define SMP_T0_MOVF(W) "  mov.b32 %f0, " W ";\n"
#define SMP_T0_TIE_F32 \
    SMP_T0_TC(SMP_T0_MOVF("%zy0")) SMP_T0_TC(SMP_T0_MOVF("%zy1")) SMP_T0_TC(SMP_T0_MOVF("%zy2")) SMP_T0_TC(SMP_T0_MOVF("%zy3"))
#define SMP_T0_TIEW_F32 \
    SMP_T0_TE(SMP_T0_MOVF("%zy0"), "0") SMP_T0_TE(SMP_T0_MOVF("%zy1"), "1") SMP_T0_TE(SMP_T0_MOVF("%zy2"), "2") SMP_T0_TE(SMP_T0_MOVF("%zy3"), "3")
#define SMP_T0_TIE_BF16 \
    SMP_T0_TC(SMP_TK_BLO("%zy0")) SMP_T0_TC(SMP_TK_BHI("%zy0")) SMP_T0_TC(SMP_TK_BLO("%zy1")) SMP_T0_TC(SMP_TK_BHI("%zy1")) \
    SMP_T0_TC(SMP_TK_BLO("%zy2")) SMP_T0_TC(SMP_TK_BHI("%zy2")) SMP_T0_TC(SMP_TK_BLO("%zy3")) SMP_T0_TC(SMP_TK_BHI("%zy3"))
#define SMP_T0_TIEW_BF16 \
    SMP_T0_TE(SMP_TK_BLO("%zy0"), "0") SMP_T0_TE(SMP_TK_BHI("%zy0"), "1") SMP_T0_TE(SMP_TK_BLO("%zy1"), "2") SMP_T0_TE(SMP_TK_BHI("%zy1"), "3") \
    SMP_T0_TE(SMP_TK_BLO("%zy2"), "4") SMP_T0_TE(SMP_TK_BHI("%zy2"), "5") SMP_T0_TE(SMP_TK_BLO("%zy3"), "6") SMP_T0_TE(SMP_TK_BHI("%zy3"), "7")
/* head (lanes 0..15) or tail (lanes 16..31) ties of warp 0's extra slot, in lane = index order */
#define SMP_T0_TXT(SIDE) \
    "  setp.eq.u32 %zq1, %zyx, %ztb; and.pred %zq1, %zq1, %q5; setp." SIDE ".u32 %zq2, %ln, 16; and.pred %zq1, %zq1, %zq2;\n" \
    "  vote.sync.ballot.b32 %zbal, %zq1, 0xffffffff; and.b32 %zt, %zbal, %zlt; popc.b32 %zt, %zt; add.u32 %zt, %zt, %zcum;\n" \
    "  setp.lt.u32 %zq2, %zt, %zrr; and.pred %zq2, %zq2, %zq1;\n" \
    "  add.s32 %t6, %wbase, %zag; add.s32 %t6, %t6, %zt; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; add.s64 %tb, %wip, %ga;\n" \
    "  add.s32 %t7, %s0, %zxi; @%zq2 st.global.u32 [%ta], %ztb; @%zq2 st.global.u32 [%tb], %t7; popc.b32 %zc, %zbal;\n"

#define SMP_PTX_TOPK0(SUF, EB, O1, O2, O3, LDRAW, CONV, ESH, VSH, VE, P1BODY, MXK, P2C, P2W, BF, TIEC, TIEW, GTC, GTW) \
    ".visible .entry alien_sample_topk0_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_out, .param .u64 p_step, .param .u64 p_wkey, .param .u64 p_widx,\n" \
    "  .param .u64 p_wms, .param .u64 p_cnt, .param .u64 p_done, .param .u64 p_flag, .param .u64 p_probs,\n" \
    "  .param .u64 p_ids, .param .s32 p_V, .param .s32 p_L, .param .s32 p_C, .param .s32 p_K,\n" \
    "  .param .s32 p_mode, .param .f32 p_topp, .param .f32 p_cexp, .param .u32 p_seedlo,\n" \
    "  .param .u32 p_seedhi, .param .s32 p_adv, .param .s32 p_B\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %q<8>; .reg .b16 %h<4>; .reg .f32 %f<8>; .reg .b32 %t<12>, %k<4>;\n" \
    "  .reg .b64 %xp, %op, %sp, %wkp, %wip, %wmp, %cp, %dp, %fp, %pp, %ip, %rowp, %ga, %ta, %tb, %stp;\n" \
    "  .reg .b32 %V, %L, %C, %K, %mode, %seedlo, %seedhi, %adv, %B, %cx, %by, %tx, %ln, %wp;\n" \
    "  .reg .b32 %s0, %n, %mx, %rsN1, %cph, %cpl, %pos, %wbase, %Nc, %Vm1, %nk, %rank, %myk, %myi, %res;\n" \
    "  .reg .b32 %abuf, %ahist, %avar, %ask, %asi, %aok, %aoi, %ae, %aS, %ared, %atw, %alist;\n" \
    "  .reg .f32 %topp, %cexp, %fM, %fe, %fi, %fz, %fZ, %fthr, %fu, %ftg, %fs;\n" \
    SMP_KEYREGS SMP_PHILOX_REGS SMP_RADIX_REGS SMP_R2_REGS SMP_T0_REGS \
    /* shared layout (aliases): s_hist[0..255] = s_sk / s_si (merge radix emission, after its last
     * pass), s_hist[256..767] = s_gt (stage 1, never live with the radix); s_ok / s_oi / s_e / s_S
     * sit in s_cand bytes 4096..6655 (tail only; the merge rank path reads s_cand entries < 256) */ \
    "  .shared .align 16 .b32 s_cand[" SMP_T0_CAND_S "]; .shared .align 16 .b32 s_hist[768]; .shared .align 4 .b32 s_var[16];\n" \
    "  .shared .align 4 .b32 s_red[8]; .shared .align 16 .b32 s_tw[16];\n" \
    "  ld.param.u64 %xp, [p_x]; ld.param.u64 %op, [p_out]; ld.param.u64 %sp, [p_step]; ld.param.u64 %wkp, [p_wkey];\n" \
    "  ld.param.u64 %wip, [p_widx]; ld.param.u64 %wmp, [p_wms]; ld.param.u64 %cp, [p_cnt]; ld.param.u64 %dp, [p_done];\n" \
    "  ld.param.u64 %fp, [p_flag]; ld.param.u64 %pp, [p_probs]; ld.param.u64 %ip, [p_ids];\n" \
    "  ld.param.s32 %V, [p_V]; ld.param.s32 %L, [p_L]; ld.param.s32 %C, [p_C]; ld.param.s32 %K, [p_K];\n" \
    "  ld.param.s32 %mode, [p_mode]; ld.param.f32 %topp, [p_topp]; ld.param.f32 %cexp, [p_cexp];\n" \
    "  ld.param.u32 %seedlo, [p_seedlo]; ld.param.u32 %seedhi, [p_seedhi]; ld.param.s32 %adv, [p_adv]; ld.param.s32 %B, [p_B];\n" \
    "  mov.u32 %cx, %ctaid.x; mov.u32 %by, %ctaid.y; mov.u32 %tx, %tid.x; and.b32 %ln, %tx, 31; shr.u32 %wp, %tx, 5;\n" \
    "  mov.u32 %ack, s_cand; mov.u32 %abuf, s_cand; mov.u32 %ahist, s_hist; mov.u32 %avar, s_var; mov.u32 %ared, s_red;\n" \
    "  add.u32 %ask, %ahist, 0; add.u32 %asi, %ahist, 512; add.u32 %agt, %ahist, 1024;\n" \
    "  add.u32 %aok, %ack, 4096; add.u32 %aoi, %ack, 4608; add.u32 %ae, %ack, 5120; add.u32 %aS, %ack, 5632;\n" \
    "  mov.u32 %atw, s_tw; mov.u32 %alist, s_cand;\n" \
    "  mul.lo.s32 %s0, %cx, %L; sub.s32 %n, %V, %s0; min.s32 %n, %n, %L;\n" \
    "  mul.wide.s32 %rowp, %by, %V; mul.lo.s64 %rowp, %rowp, " EB "; add.s64 %rowp, %xp, %rowp;\n" \
    /* ---- stage 1, pass 1: per-thread max key of the chunk */ \
    "  shl.b32 %t8, %tx, 2; add.u32 %t8, %ahist, %t8; mov.u32 %t9, 0;\n" \
    "  st.shared.u32 [%t8], %t9; st.shared.u32 [%t8+1024], %t9; st.shared.u32 [%t8+2048], %t9;\n" \
    "  setp.eq.u32 %q0, %tx, 0; @%q0 st.shared.u32 [%avar+16], %t9; @%q0 st.shared.u32 [%avar+52], %t9; @%q0 st.shared.u32 [%avar+56], %t9;\n" \
    "  mov.u32 %zlt, %lanemask_lt; mov.u32 %mx, 0;\n" \
    "  mul.wide.s32 %ga, %s0, " EB "; add.s64 %zga0, %rowp, %ga;\n" \
    "  cvt.u32.u64 %zt, %zga0; and.b32 %zt, %zt, 15; shr.u32 %zt, %zt, " ESH ";\n" \
    "  mov.u32 %zhd, " VE "; sub.u32 %zhd, %zhd, %zt; and.b32 %zhd, %zhd, " VE "-1; min.s32 %zhd, %zhd, %n;\n" \
    "  sub.s32 %znv, %n, %zhd; shr.s32 %znv, %znv, " VSH "; shl.b32 %ztl0, %znv, " VSH "; add.s32 %ztl0, %ztl0, %zhd;\n" \
    "  mul.wide.s32 %ga, %zhd, " EB "; add.s64 %zgv, %zga0, %ga; mov.u32 %zvb, 0;\n" \
    "  mov.b32 %zfm, 0fFF800000; mov.u32 %zbm, 0xFF80FF80;\n" \
    "T1_P1:\n" \
    "  setp.ge.s32 %zq, %zvb, %znv; @%zq bra.uni T1_P1E;\n" \
    SMP_T1_LD4 SMP_T1_P1(P1BODY) \
    "  add.s32 %zvb, %zvb, 1024; bra.uni T1_P1;\n" \
    "T1_P1E:\n" \
    MXK SMP_KEY("%mx", "%zfm") "  setp.ge.s32 %zq, %tx, %znv; @%zq mov.u32 %mx, 0;\n" \
    /* head / tail element (warp 0: lanes 0..15 head, 16..31 tail) -> %zyx under %q5 */ \
    "  setp.eq.u32 %zq, %wp, 0; setp.lt.u32 %zq1, %ln, 16; add.s32 %zxi, %ztl0, %ln; add.s32 %zxi, %zxi, -16; selp.b32 %zxi, %ln, %zxi, %zq1;\n" \
    "  setp.lt.s32 %zq2, %zxi, %zhd; setp.lt.s32 %zq3, %zxi, %n; setp.ge.s32 %q5, %zxi, %ztl0; and.pred %zq3, %zq3, %q5;\n" \
    "  and.pred %zq2, %zq2, %zq1; not.pred %zq1, %zq1; and.pred %zq3, %zq3, %zq1; or.pred %q5, %zq2, %zq3; and.pred %q5, %q5, %zq;\n" \
    "  mul.wide.s32 %ga, %zxi, " EB "; add.s64 %ga, %zga0, %ga;\n" \
    "  @%q5 " LDRAW("%f0", "%ga", "%h0") CONV("%f0", "%h0", "%t4") SMP_KEY("%zyx", "%f0") \
    "  @%q5 max.u32 %mx, %mx, %zyx;\n" \
    "  min.s32 %rsK, %K, %n; mov.u32 %rsN, %n; add.s32 %rsN1, %n, -1; min.s32 %t1, %znv, 256;\n" \
    SMP_TK_BOUND("%rsK", "%t1") \
    /* ---- stage 1, pass 2: re-stream, compact the keys >= t (warp-uniform loop) */ \
    "  mov.u32 %zvb, 0; min.u32 %ztb, %ztb, 0xFF800000; setp.ge.u32 %zqm, %mx, %ztb;\n" \
    SMP_UNKEY("%ztf", "%ztb") \
    "T1_P2:\n" \
    "  sub.s32 %zt, %tx, %ln; add.s32 %zt, %zt, %zvb; setp.ge.s32 %zq, %zt, %znv; @%zq bra.uni T1_P2E;\n" \
    SMP_T1_LD4M \
    "  add.s32 %zeb, %tx, %zvb; shl.b32 %zeb, %zeb, " VSH "; add.s32 %zeb, %zeb, %zhd; mov.u32 %zc, 0;\n" \
    P2C SMP_T1_RESERVE("T1R") \
    "  setp.eq.u32 %zq, %zc, 0; @%zq bra T1_RW;\n" \
    P2W \
    "T1_RW:\n" \
    "T1RW:\n" \
    "  add.s32 %zvb, %zvb, 1024; bra.uni T1_P2;\n" \
    "T1_P2E:\n" \
    "  setp.ne.u32 %zq, %wp, 0; @%zq bra.uni T1_XE;\n" \
    "  mov.u32 %zc, 0; mov.u32 %zk, %zyx;\n" SMP_T1_CNT("%q5") SMP_T1_RESERVE("T1Y") \
    SMP_T1_WR("%q5", "  not.b32 %zix, %zxi;\n") \
    "T1_XE:\n" \
    "T1Y" "W:\n" \
    "  barrier.sync 0;\n" \
    SMP_T0_COUNT("T0B", "%n") \
    "  mad.lo.s32 %t5, %by, %C, %cx; mul.lo.s32 %wbase, %t5, %K;\n" \
    "  @%zfb bra.uni T0_P2B; setp.gt.s32 %zq, %zcn, 256; @%zq bra.uni T0_P2B;\n" \
    /* ---- <= 256 candidates: rank counting, the k best written in rank order */ \
    "  setp.ge.s32 %zq, %tx, %zcn; @%zq bra T0_EME;\n" \
    SMP_T0_RANK("T0K") \
    "  setp.ge.u32 %zq, %zrk, %rsK; @%zq bra T0_EME;\n" \
    /* slot (rank * P) mod K, P prime to K: the merge's thread slots (stride 256) then see mixed ranks */ \
    "  rem.u32 %zt, %K, 37; setp.eq.u32 %zq, %zt, 0; selp.u32 %zt, 41, 37, %zq; mul.lo.u32 %zt, %zrk, %zt; rem.u32 %zt, %zt, %K;\n" \
    "  add.s32 %t6, %wbase, %zt; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; st.global.u32 [%ta], %zki;\n" \
    "  add.s64 %tb, %wip, %ga; add.s32 %t7, %s0, %zii; st.global.u32 [%tb], %t7; bra T0_EME;\n" \
    /* ---- > 256 keys >= t: pass 2b lists the a keys > t; tie shortcut if a < k, rank them if
     * a <= 256, else the radix select */ \
    "T0_P2B:\n" \
    "  mov.u32 %zvb, 0;\n" \
    "T1_P3:\n" \
    "  sub.s32 %zt, %tx, %ln; add.s32 %zt, %zt, %zvb; setp.ge.s32 %zq, %zt, %znv; @%zq bra.uni T1_P3E;\n" \
    SMP_T1_LD4M \
    "  add.s32 %zeb, %tx, %zvb; shl.b32 %zeb, %zeb, " VSH "; add.s32 %zeb, %zeb, %zhd; mov.u32 %zc2, 0;\n" \
    GTC SMP_T1_RESERVE_GT("T1G") \
    "  setp.eq.u32 %zq, %zc2, 0; @%zq bra T1_GN;\n" \
    GTW \
    "T1_GN:\n" \
    "T1GW:\n" \
    "  add.s32 %zvb, %zvb, 1024; bra.uni T1_P3;\n" \
    "T1_P3E:\n" \
    "  setp.ne.u32 %zq, %wp, 0; @%zq bra.uni T1_GXE;\n" \
    "  setp.gt.u32 %zq1, %zyx, %ztb; and.pred %zq1, %zq1, %q5; selp.u32 %zc2, 1, 0, %zq1;\n" SMP_T1_RESERVE_GT("T1H") \
    "  setp.gt.u32 %zq1, %zyx, %ztb; and.pred %zq1, %zq1, %q5; not.b32 %zix, %zxi; setp.lt.u32 %zq3, %zo2, 256; and.pred %zq3, %zq3, %zq1;\n" \
    "  shl.b32 %zt, %zo2, 2; add.u32 %zt, %agt, %zt; @%zq3 st.shared.u32 [%zt], %zyx; @%zq3 st.shared.u32 [%zt+1024], %zix;\n" \
    "T1_GXE:\n" \
    "T1HW:\n" \
    "  barrier.sync 0; ld.shared.u32 %zag, [%avar+56];\n" \
    "  setp.lt.s32 %zq, %zag, %rsK; @%zq bra.uni T0_TIE;\n" \
    "  setp.gt.s32 %zq, %zag, 256; @%zq bra.uni T0_RDX;\n" \
    /* ---- the k best are among the a <= 256 keys > t: rank counting over s_gt */ \
    "T0_GTR:\n" \
    "  mov.u32 %zcn, %zag; setp.ge.s32 %zq, %tx, %zcn; @%zq bra T0_EME;\n" \
    SMP_T0_RANKL("T0J", "%agt", "1024") \
    "  setp.ge.u32 %zq, %zrk, %rsK; @%zq bra T0_EME;\n" \
    "  rem.u32 %zt, %K, 37; setp.eq.u32 %zq, %zt, 0; selp.u32 %zt, 41, 37, %zq; mul.lo.u32 %zt, %zrk, %zt; rem.u32 %zt, %zt, %K;\n" \
    "  add.s32 %t6, %wbase, %zt; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; st.global.u32 [%ta], %zki;\n" \
    "  add.s64 %tb, %wip, %ga; add.s32 %t7, %s0, %zii; st.global.u32 [%tb], %t7; bra T0_EME;\n" \
    /* ---- tie shortcut: the a keys > t, then the k - a lowest-index keys == t (index-ordered scan) */ \
    "T0_TIE:\n" \
    "  setp.ge.s32 %zq, %tx, %zag; @%zq bra T0_TG;\n" \
    "  shl.b32 %zt, %tx, 2; add.u32 %zt, %agt, %zt; ld.shared.u32 %zk, [%zt]; ld.shared.u32 %zix, [%zt+1024]; not.b32 %zix, %zix;\n" \
    "  add.s32 %t6, %wbase, %tx; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; st.global.u32 [%ta], %zk;\n" \
    "  add.s64 %tb, %wip, %ga; add.s32 %t7, %s0, %zix; st.global.u32 [%tb], %t7;\n" \
    "T0_TG:\n" \
    "  sub.s32 %zrr, %rsK, %zag; mov.u32 %zcum, 0; setp.ne.u32 %zq, %wp, 0; @%zq bra.uni T0_TH;\n" \
    SMP_T0_TXT("lt") "  setp.eq.u32 %zq, %ln, 0; @%zq st.shared.u32 [%avar+60], %zc;\n" \
    "T0_TH:\n" \
    "  barrier.sync 0; ld.shared.u32 %zcum, [%avar+60]; mov.u32 %zvb, 0; mov.u32 %zpar, 0;\n" \
    "T0_TL:\n" \
    "  setp.ge.u32 %zq, %zcum, %zrr; @%zq bra.uni T0_TD; setp.ge.s32 %zq, %zvb, %znv; @%zq bra.uni T0_TD;\n" \
    "  add.s32 %zt, %zvb, %tx; setp.lt.s32 %q1, %zt, %znv; mul.wide.s32 %ga, %zt, 16; add.s64 %ga, %zgv, %ga;\n" \
    "  @%q1 ld.global.nc.v4.u32 {%zy0, %zy1, %zy2, %zy3}, [%ga]; shl.b32 %zeb, %zt, " VSH "; add.s32 %zeb, %zeb, %zhd; mov.u32 %zc, 0;\n" \
    TIEC \
    "  mov.u32 %zo, %zc;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 1, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 2, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 4, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 8, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shfl.sync.up.b32 %zt|%zq, %zo, 16, 0, 0xffffffff; @%zq add.u32 %zo, %zo, %zt;\n" \
    "  shl.b32 %zt, %zpar, 5; add.u32 %zt, %zt, %atw; shl.b32 %zd, %wp, 2; add.u32 %zd, %zd, %zt; setp.eq.u32 %zq, %ln, 31; @%zq st.shared.u32 [%zd], %zo;\n" \
    "  sub.u32 %zo, %zo, %zc; barrier.sync 0;\n" \
    "  ld.shared.v4.u32 {%zh0, %zh1, %zh2, %zh3}, [%zt]; ld.shared.v4.u32 {%zh4, %zh5, %zh6, %zh7}, [%zt+16];\n" \
    "  setp.gt.u32 %zq, %wp, 0; @%zq add.u32 %zo, %zo, %zh0; setp.gt.u32 %zq, %wp, 1; @%zq add.u32 %zo, %zo, %zh1;\n" \
    "  setp.gt.u32 %zq, %wp, 2; @%zq add.u32 %zo, %zo, %zh2; setp.gt.u32 %zq, %wp, 3; @%zq add.u32 %zo, %zo, %zh3;\n" \
    "  setp.gt.u32 %zq, %wp, 4; @%zq add.u32 %zo, %zo, %zh4; setp.gt.u32 %zq, %wp, 5; @%zq add.u32 %zo, %zo, %zh5;\n" \
    "  setp.gt.u32 %zq, %wp, 6; @%zq add.u32 %zo, %zo, %zh6;\n" \
    "  add.u32 %zh0, %zh0, %zh1; add.u32 %zh2, %zh2, %zh3; add.u32 %zh4, %zh4, %zh5; add.u32 %zh6, %zh6, %zh7;\n" \
    "  add.u32 %zh0, %zh0, %zh2; add.u32 %zh4, %zh4, %zh6; add.u32 %zh0, %zh0, %zh4;\n" \
    "  setp.eq.u32 %zq, %zc, 0; @%zq bra T0_TW;\n" \
    TIEW \
    "T0_TW:\n" \
    "  add.u32 %zcum, %zcum, %zh0; add.s32 %zvb, %zvb, 256; xor.b32 %zpar, %zpar, 1; bra.uni T0_TL;\n" \
    "T0_TD:\n" \
    "  setp.ne.u32 %zq, %wp, 0; @%zq bra.uni T0_EME; setp.ge.u32 %zq, %zcum, %zrr; @%zq bra.uni T0_EME;\n" \
    SMP_T0_TXT("ge") \
    "  bra.uni T0_EME;\n" \
    "T0_RDX:\n" \
    "  setp.le.s32 %zr16, %n, 65536;\n" \
    SMP_R2_SELECT("T0R", SMP_T0_ELEM1("T0E", EB, LDRAW, CONV), BF, "%zr16") \
    "  mov.u32 %zi, %tx;\n" \
    "T0_EM:\n" \
    "  sub.s32 %zt, %zi, %ln; setp.ge.s32 %q0, %zt, %zcn; @%q0 bra.uni T0_EME;\n" \
    SMP_T0_ELEM1("T0M", EB, LDRAW, CONV) \
    "  setp.gt.u32 %q1, %zk, %cph; setp.eq.u32 %q2, %zk, %cph; setp.ge.u32 %q3, %zv, %cpl; and.pred %q2, %q2, %q3; or.pred %q1, %q1, %q2;\n" \
    "  and.pred %q1, %q1, %zq3; @!%q1 bra T0_EMN;\n" \
    "  atom.shared.add.u32 %pos, [%avar+16], 1; setp.ge.u32 %q4, %pos, %rsK; @%q4 bra T0_EMN;\n" \
    "  add.s32 %t6, %wbase, %pos; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; st.global.u32 [%ta], %zk;\n" \
    "  add.s64 %tb, %wip, %ga; add.s32 %t7, %s0, %zix; st.global.u32 [%tb], %t7;\n" \
    "T0_EMN:\n" \
    "  add.s32 %zi, %zi, 256; bra.uni T0_EM;\n" \
    "T0_EME:\n" \
    "  add.s32 %ri, %rsK, %tx; mov.u32 %t9, 0; mov.u32 %t10, 0xFFFFFFFF;\n" \
    "TK_PAD:\n" \
    "  setp.ge.s32 %q0, %ri, %K; @%q0 bra TK_ARRIVE;\n" \
    "  add.s32 %t6, %wbase, %ri; mul.wide.s32 %ga, %t6, 4; add.s64 %ta, %wkp, %ga; st.global.u32 [%ta], %t9;\n" \
    "  add.s64 %tb, %wip, %ga; st.global.u32 [%tb], %t10;\n" \
    "  add.s32 %ri, %ri, 256; bra.uni TK_PAD;\n" \
    /* ---- last-block-done arrival */ \
    "TK_ARRIVE:\n" \
    "  membar.gl; barrier.sync 0;\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_ARR;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %cp, %ga; atom.global.add.u32 %t8, [%ta], 1;\n" \
    "  add.s32 %t9, %C, -1; setp.eq.u32 %q1, %t8, %t9; selp.u32 %t8, 1, 0, %q1; st.shared.u32 [%avar+24], %t8;\n" \
    "  mov.u32 %t9, 0; @%q1 st.global.u32 [%ta], %t9;\n" \
    "TK_ARR:\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %t8, [%avar+24]; setp.eq.u32 %q0, %t8, 0; @%q0 bra TK_EXIT;\n" \
    "  membar.gl;\n" \
    /* ---- merge, pass 1: max of the row's C*K (<= 4096) candidate keys, all 16 per thread in flight */ \
    "  shl.b32 %t8, %tx, 2; add.u32 %t8, %ahist, %t8; mov.u32 %t9, 0; st.shared.u32 [%t8], %t9; st.shared.u32 [%t8+1024], %t9;\n" \
    "  setp.eq.u32 %q0, %tx, 0; @%q0 st.shared.u32 [%avar+16], %t9; @%q0 st.shared.u32 [%avar+52], %t9;\n" \
    "  mul.lo.s32 %Nc, %C, %K; mul.lo.s32 %t5, %by, %C; mul.lo.s32 %wbase, %t5, %K; mov.u32 %mx, 0; mov.u32 %zvb, 0;\n" \
    "  mul.wide.s32 %ga, %wbase, 4; add.s64 %zgv, %wkp, %ga;\n" \
    SMP_T0_MLD16("") \
    SMP_T0_MMX("0") SMP_T0_MMX("1") SMP_T0_MMX("2") SMP_T0_MMX("3") \
    SMP_T0_MMX("4") SMP_T0_MMX("5") SMP_T0_MMX("6") SMP_T0_MMX("7") \
    SMP_T0_MMX("8") SMP_T0_MMX("9") SMP_T0_MMX("10") SMP_T0_MMX("11") \
    SMP_T0_MMX("12") SMP_T0_MMX("13") SMP_T0_MMX("14") SMP_T0_MMX("15") \
    "  min.s32 %rsK, %K, %V; mov.u32 %rsN, %Nc; add.s32 %Vm1, %V, -1; setp.lt.s32 %zr16, %V, 65536; min.s32 %t1, %Nc, 256;\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra T0_PU;\n" SMP_TK_DRAWU "T0_PU:\n" \
    SMP_TK_BOUND("%rsK", "%t1") \
    /* ---- merge, pass 2: compact the candidates >= t (survivors carry their workspace position) */ \
    "  mov.u32 %zvb, 0; setp.ge.u32 %zqm, %mx, %ztb;\n" \
    SMP_T0_MLD16(" and.pred %zq, %zq, %zqm;") \
    "  add.s32 %zeb, %wbase, %tx; mov.u32 %zc, 0;\n" \
    "  setp.lt.s32 %zq3, 0, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy0;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 1, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy1;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 2, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy2;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 3, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy3;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 4, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy4;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 5, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy5;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 6, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy6;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 7, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy7;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 8, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy8;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 9, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy9;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 10, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy10;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 11, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy11;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 12, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy12;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 13, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy13;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 14, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy14;\n" SMP_T1_CNT("%zq3") \
    "  setp.lt.s32 %zq3, 15, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy15;\n" SMP_T1_CNT("%zq3") \
    SMP_T1_RESERVE("T0Q") \
    "  setp.eq.u32 %zq, %zc, 0; @%zq bra T0_QW;\n" \
    "  setp.lt.s32 %zq3, 0, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy0;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("0")) \
    "  setp.lt.s32 %zq3, 1, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy1;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("256")) \
    "  setp.lt.s32 %zq3, 2, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy2;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("512")) \
    "  setp.lt.s32 %zq3, 3, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy3;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("768")) \
    "  setp.lt.s32 %zq3, 4, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy4;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("1024")) \
    "  setp.lt.s32 %zq3, 5, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy5;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("1280")) \
    "  setp.lt.s32 %zq3, 6, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy6;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("1536")) \
    "  setp.lt.s32 %zq3, 7, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy7;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("1792")) \
    "  setp.lt.s32 %zq3, 8, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy8;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("2048")) \
    "  setp.lt.s32 %zq3, 9, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy9;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("2304")) \
    "  setp.lt.s32 %zq3, 10, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy10;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("2560")) \
    "  setp.lt.s32 %zq3, 11, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy11;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("2816")) \
    "  setp.lt.s32 %zq3, 12, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy12;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("3072")) \
    "  setp.lt.s32 %zq3, 13, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy13;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("3328")) \
    "  setp.lt.s32 %zq3, 14, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy14;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("3584")) \
    "  setp.lt.s32 %zq3, 15, %zns; and.pred %zq3, %zq3, %zqm; mov.u32 %zk, %zy15;\n" SMP_T1_WR("%zq3", SMP_T1_EIDX("3840")) \
    "T0_QW:\n" \
    "T0QW:\n" \
    "  barrier.sync 0;\n" \
    SMP_T0_COUNT("T0D", "%Nc") \
    "  @%zfb bra.uni T0_IDE; mov.u32 %zi, %tx;\n" \
    "T0_ID:\n" \
    "  setp.ge.s32 %q0, %zi, %zcn; @%q0 bra T0_IDW;\n" \
    "  shl.b32 %zt, %zi, 2; add.u32 %zt, %ack, %zt; ld.shared.u32 %zix, [%zt+" SMP_T0_CAPB_S "];\n" \
    "  mul.wide.s32 %ga, %zix, 4; add.s64 %tb, %wip, %ga; ld.global.cg.u32 %zix, [%tb]; not.b32 %zix, %zix; st.shared.u32 [%zt+" SMP_T0_CAPB_S "], %zix;\n" \
    "  add.s32 %zi, %zi, 256; bra T0_ID;\n" \
    "T0_IDW:\n" \
    "  barrier.sync 0;\n" \
    "  setp.gt.s32 %zq, %zcn, 256; @%zq bra.uni T0_MRX;\n" \
    /* ---- <= 256 survivors: rank counting writes the final ranking (skips the rank sort) */ \
    "  setp.ge.s32 %zq, %tx, %zcn; @%zq bra TK_RSE;\n" \
    SMP_T0_RANK("T0L") \
    "  setp.ge.u32 %zq, %zrk, %rsK; @%zq bra TK_RSE;\n" \
    "  shl.b32 %t9, %zrk, 2; add.u32 %t10, %aok, %t9; st.shared.u32 [%t10], %zki; add.u32 %t10, %aoi, %t9; st.shared.u32 [%t10], %zii;\n" \
    "  bra TK_RSE;\n" \
    "T0_IDE:\n" \
    "T0_MRX:\n" \
    SMP_R2_SELECT("T0S", SMP_T0_ELEM2("T0F"), BF, "%zr16") \
    "  barrier.sync 0; mov.u32 %zi, %tx;\n" \
    "T0_ME:\n" \
    "  sub.s32 %zt, %zi, %ln; setp.ge.s32 %q0, %zt, %zcn; @%q0 bra.uni TK_MEE;\n" \
    SMP_T0_ELEM2("T0G") \
    "  setp.gt.u32 %q1, %zk, %cph; setp.eq.u32 %q2, %zk, %cph; setp.ge.u32 %q3, %zv, %cpl; and.pred %q2, %q2, %q3; or.pred %q1, %q1, %q2;\n" \
    "  and.pred %q1, %q1, %zq3; @!%q1 bra T0_MEN;\n" \
    "  atom.shared.add.u32 %pos, [%avar+16], 1; setp.ge.u32 %q4, %pos, %rsK; @%q4 bra T0_MEN; shl.b32 %t9, %pos, 2;\n" \
    "  add.u32 %t10, %ask, %t9; st.shared.u32 [%t10], %zk; add.u32 %t10, %asi, %t9; st.shared.u32 [%t10], %zix;\n" \
    "T0_MEN:\n" \
    "  add.s32 %zi, %zi, 256; bra.uni T0_ME;\n" \
    "TK_MEE:\n" \
    "  barrier.sync 0;\n" \
    SMP_TK_TAIL(EB, LDRAW, CONV, "")

/* merge: the row's (<= 4096) candidate keys, slot s = workspace index wbase + tx + 256 s, all 16 loads
 * in flight; validity of slot s is "tx + 256 s < Nc" = "s < %zns" (%zns = slots of this thread) */
#define SMP_T0_MLD16(QM) \
    "  sub.s32 %zt, %Nc, %tx; add.s32 %zt, %zt, 255; shr.s32 %zns, %zt, 8; mul.wide.s32 %ga, %tx, 4; add.s64 %ga, %zgv, %ga;\n" \
    SMP_T0_ML1("0", "0", QM) SMP_T0_ML1("1", "1024", QM) SMP_T0_ML1("2", "2048", QM) SMP_T0_ML1("3", "3072", QM) \
    SMP_T0_ML1("4", "4096", QM) SMP_T0_ML1("5", "5120", QM) SMP_T0_ML1("6", "6144", QM) SMP_T0_ML1("7", "7168", QM) \
    SMP_T0_ML1("8", "8192", QM) SMP_T0_ML1("9", "9216", QM) SMP_T0_ML1("10", "10240", QM) SMP_T0_ML1("11", "11264", QM) \
    SMP_T0_ML1("12", "12288", QM) SMP_T0_ML1("13", "13312", QM) SMP_T0_ML1("14", "14336", QM) SMP_T0_ML1("15", "15360", QM)
#define SMP_T0_ML1(S, OFF, QM) "  setp.lt.s32 %zq, " S ", %zns;" QM " @%zq ld.global.cg.u32 %zy" S ", [%ga+" OFF "];\n"
#define SMP_T0_MMX(S) "  setp.lt.s32 %zq, " S ", %zns; @%zq max.u32 %mx, %mx, %zy" S ";\n"

/* -------------------------------------------------------------------------
 * 5. General sampler: one 512-thread block per row, any k, any p. Works on 64-bit
 * fixed-point masses q = rint(exp2((x - max) * cexp) * 2^32), so every histogram,
 * threshold and inverse-CDF comparison is exact integer arithmetic (deterministic
 * and self-consistent across passes).
 *   pass 0      row max key (+ top-8-bit count histogram when top-k is on)
 *   top-k       radix select of the k-th key (8-bit digits, early exit); ties at
 *               the cut are kept in index order up to k
 *   top-p       4 mass-histogram passes find the smallest kept key v* (mass strictly
 *               above it < p * Z_k); ties at v* are kept in index order while the
 *               mass above them stays < p * Z_k
 *   draw        segment masses (tiles of 512) -> warp-0 scan -> Philox 64-bit
 *               target -> exact rescan of one segment
 * With p_flag != 0 only rows whose flag is set are processed (mode-1 fallback).
 * s_gv: 0 cut 1 pl(0) 2 krem 3 done 4 - 5 bin 6 seg 7 tie start 8 found
 * ------------------------------------------------------------------------- */
#define SMP_GQP(PRED, Q, F) \
    "  @" PRED " sub.rn.f32 %gf, " F ", %gM; @" PRED " mul.rn.f32 %gf, %gf, %cexp; @" PRED " ex2.approx.ftz.f32 %gf, %gf;\n" \
    "  @" PRED " max.f32 %gf, %gf, 0f00000000; @" PRED " min.f32 %gf, %gf, 0f3F800000;\n" \
    "  @" PRED " mul.rn.f32 %gf, %gf, 0f4F800000; @" PRED " cvt.rni.u64.f32 " Q ", %gf;\n"
#define SMP_U64ADD_BFLY(R, OFF) \
    "  mov.b64 {%gw0, %gw1}, " R "; shfl.sync.bfly.b32 %gw2, %gw0, " OFF ", 0x1f, 0xffffffff;\n" \
    "  shfl.sync.bfly.b32 %gw3, %gw1, " OFF ", 0x1f, 0xffffffff; mov.b64 %gw64, {%gw2, %gw3}; add.u64 " R ", " R ", %gw64;\n"
#define SMP_U64SCAN_UP(R, OFF) \
    "  mov.b64 {%gw0, %gw1}, " R "; shfl.sync.up.b32 %gw2|%gq6, %gw0, " OFF ", 0, 0xffffffff;\n" \
    "  shfl.sync.up.b32 %gw3|%gq6, %gw1, " OFF ", 0, 0xffffffff; mov.b64 %gw64, {%gw2, %gw3}; @%gq6 add.u64 " R ", " R ", %gw64;\n"
#define SMP_G_BODY0(F, K, VP) \
    "  @" VP " max.u32 %gmx, %gmx, " K "; shr.b32 %gt2, " K ", 24; and.pred %gq1, %gKon, " VP "; shl.b32 %gt2, %gt2, 2; add.u32 %gt2, %ahist, %gt2;\n" \
    "  @%gq1 red.shared.add.u32 [%gt2], 1;\n"
#define SMP_G_BODYK(F, K, VP) \
    "  and.b32 %gt2, " K ", %rmh; setp.eq.u32 %gq1, %gt2, %rph; and.pred %gq1, %gq1, " VP "; shr.b32 %gt3, " K ", %rsh; and.b32 %gt3, %gt3, 255;\n" \
    "  shl.b32 %gt3, %gt3, 2; add.u32 %gt3, %ahist, %gt3; @%gq1 red.shared.add.u32 [%gt3], 1;\n"
/* mass histogram: counts in s_gh, masses as split (lo, hi) u32 words in s_gml / s_gmh */
#define SMP_G_BODYP(F, K, VP) \
    "  setp.ge.u32 %gq1, " K ", %gTK; and.b32 %gt2, " K ", %rmh; setp.eq.u32 %gq2, %gt2, %rph; and.pred %gq1, %gq1, %gq2; and.pred %gq1, %gq1, " VP ";\n" \
    "  shr.b32 %gt3, " K ", %rsh; and.b32 %gt3, %gt3, 255; shl.b32 %gt3, %gt3, 2; add.u32 %gt4, %ahist, %gt3; add.u32 %gt5, %amass, %gt3; add.u32 %gt3, %amassh, %gt3;\n" \
    "  @%gq1 red.shared.add.u32 [%gt4], 1; mov.u64 %gq, 0;\n" SMP_GQP("%gq1", "%gq", F) SMP_SADD64("%gq1", "%gt5", "%gt3", "%gq")
/* Coalesced 4-way unrolled pass over the row (stride 512); BODY(F, K) per element. */
#define SMP_G_ROW(P, EB, O1, O2, O3, LDRAW, CONV, BODY) \
    "  mov.u32 %gi, %tx;\n" \
    P "L4:\n" \
    "  sub.s32 %gt0, %gi, %ln; add.s32 %gt0, %gt0, 1567; setp.ge.s32 %gq0, %gt0, %V; @%gq0 bra " P "L1;\n" \
    "  mul.wide.s32 %ga, %gi, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    LDRAW("%gx0", "%ga", "%gh0") LDRAW("%gx1", "%ga+" O1, "%gh1") LDRAW("%gx2", "%ga+" O2, "%gh2") LDRAW("%gx3", "%ga+" O3, "%gh3") \
    CONV("%gx0", "%gh0", "%gt6") CONV("%gx1", "%gh1", "%gt7") CONV("%gx2", "%gh2", "%gt8") CONV("%gx3", "%gh3", "%gt9") \
    SMP_KEY("%gk0", "%gx0") SMP_KEY("%gk1", "%gx1") SMP_KEY("%gk2", "%gx2") SMP_KEY("%gk3", "%gx3") \
    BODY("%gx0", "%gk0", "%gqT") BODY("%gx1", "%gk1", "%gqT") BODY("%gx2", "%gk2", "%gqT") BODY("%gx3", "%gk3", "%gqT") \
    "  add.s32 %gi, %gi, 2048; bra.uni " P "L4;\n" \
    P "L1:\n" \
    "  sub.s32 %gt0, %gi, %ln; setp.ge.s32 %gq0, %gt0, %V; @%gq0 bra " P "E;\n" \
    "  setp.lt.s32 %gq3, %gi, %V; mul.wide.s32 %ga, %gi, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    "  @%gq3 " LDRAW("%gx0", "%ga", "%gh0") CONV("%gx0", "%gh0", "%gt6") SMP_KEY("%gk0", "%gx0") BODY("%gx0", "%gk0", "%gq3") \
    "  add.s32 %gi, %gi, 512; bra.uni " P "L1;\n" \
    P "E:\n"
/* Draw pass A element: fold one strided element into its segment's (mass, ties). */
#define SMP_G_SEG(F, K, I) \
    "  setp.lt.s32 %gq3, " I ", %V; setp.gt.u32 %gq1, " K ", %gTF; and.pred %gq1, %gq1, %gq3;\n" \
    "  setp.eq.u32 %gq2, " K ", %gTF; and.pred %gq2, %gq2, %gq3; mov.u64 %gq, 0;\n" \
    SMP_GQP("%gq1", "%gq", F) \
    SMP_U64ADD_BFLY("%gq", "16") SMP_U64ADD_BFLY("%gq", "8") SMP_U64ADD_BFLY("%gq", "4") SMP_U64ADD_BFLY("%gq", "2") SMP_U64ADD_BFLY("%gq", "1") \
    "  vote.sync.ballot.b32 %gt2, %gq2, 0xffffffff; popc.b32 %gt2, %gt2; shr.u32 %gt3, " I ", %segsh;\n" \
    "  setp.eq.u32 %gq4, %ln, 0; and.pred %gq4, %gq4, %gq3; shl.b32 %gt3, %gt3, 2; add.u32 %gt4, %asegm, %gt3; add.u32 %gt5, %asegt, %gt3;\n" \
    "  add.u32 %gt3, %asegh, %gt3; @%gq4 red.shared.add.u32 [%gt5], %gt2;\n" SMP_SADD64("%gq4", "%gt4", "%gt3", "%gq")

/* Mass-digit sweep step for bin J of this lane (bins visited high -> low). */
#define SMP_G_MSEL(N, M, J) \
    "  setp.ne.u32 %gq1, " N ", 0; cvt.rn.f64.u64 %gd0, %gu2; setp.lt.f64 %gq2, %gd0, %gthr; and.pred %gq2, %gq2, %gq1;\n" \
    "  @%gq2 mov.u32 %gt4, " J "; @%gq2 mov.u64 %gu3, %gu2; @%gq2 mov.u32 %gt5, " N "; or.pred %gq3, %gq3, %gq2;\n" \
    "  not.pred %gq5, %gq4; and.pred %gq5, %gq5, %gq1; @%gq5 mov.u32 %gt6, " J "; @%gq5 mov.u64 %gu4, %gu2; @%gq5 mov.u32 %gt7, " N ";\n" \
    "  or.pred %gq4, %gq4, %gq1; add.u64 %gu2, %gu2, " M ";\n"
/* Warp 0: kept mass per segment (ties in index order), exact prefix, Philox target,
 * locate the segment. Writes s_gv[6] = segment, s_gv[7] = its tie start,
 * s_g64[1] = residual target, s_gv[8] = 0 (found flag). */
#define SMP_G_SCAN \
    "  add.u32 %gt0, %gG, 31; shr.u32 %gt0, %gt0, 5; mul.lo.u32 %gt1, %ln, %gt0; add.u32 %gt2, %gt1, %gt0; min.u32 %gt2, %gt2, %gG;\n" \
    "  mov.u32 %gt3, 0; mov.u32 %gt4, %gt1;\n" \
    "GS_A:\n" \
    "  setp.ge.u32 %gq0, %gt4, %gt2; @%gq0 bra GS_AE;\n" \
    "  shl.b32 %gt6, %gt4, 2; add.u32 %gt6, %asegt, %gt6; ld.shared.u32 %gt6, [%gt6]; add.u32 %gt3, %gt3, %gt6; add.u32 %gt4, %gt4, 1; bra.uni GS_A;\n" \
    "GS_AE:\n" \
    "  mov.u32 %gt5, %gt3;\n" \
    "  shfl.sync.up.b32 %gt6|%gq1, %gt5, 1, 0, 0xffffffff; @%gq1 add.u32 %gt5, %gt5, %gt6; shfl.sync.up.b32 %gt6|%gq1, %gt5, 2, 0, 0xffffffff; @%gq1 add.u32 %gt5, %gt5, %gt6;\n" \
    "  shfl.sync.up.b32 %gt6|%gq1, %gt5, 4, 0, 0xffffffff; @%gq1 add.u32 %gt5, %gt5, %gt6; shfl.sync.up.b32 %gt6|%gq1, %gt5, 8, 0, 0xffffffff; @%gq1 add.u32 %gt5, %gt5, %gt6;\n" \
    "  shfl.sync.up.b32 %gt6|%gq1, %gt5, 16, 0, 0xffffffff; @%gq1 add.u32 %gt5, %gt5, %gt6; sub.u32 %gt5, %gt5, %gt3;\n" \
    "  mov.u64 %gu0, 0; mov.u32 %gt4, %gt1;\n" \
    "GS_B:\n" \
    "  setp.ge.u32 %gq0, %gt4, %gt2; @%gq0 bra GS_BE;\n" \
    "  shl.b32 %gt6, %gt4, 2; add.u32 %gt8, %asegm, %gt6; ld.shared.u32 %gt9, [%gt8]; add.u32 %gt8, %asegh, %gt6; ld.shared.u32 %gt8, [%gt8]; mov.b64 %gu1, {%gt9, %gt8};\n" \
    "  add.u32 %gt6, %asegt, %gt6; ld.shared.u32 %gt7, [%gt6]; shl.b32 %gt8, %gt4, 3; add.u32 %gt8, %asegw, %gt8;\n" \
    "  setp.lt.u32 %gq1, %gt5, %grF; sub.u32 %gt9, %grF, %gt5; selp.u32 %gt9, %gt9, 0, %gq1; min.u32 %gt9, %gt9, %gt7; selp.u32 %gt9, %gt9, %gt7, %gtr;\n" \
    "  cvt.u64.u32 %gu2, %gt9; mul.lo.u64 %gu2, %gu2, %qF; add.u64 %gu1, %gu1, %gu2; st.shared.u64 [%gt8], %gu1; st.shared.u32 [%gt6], %gt5;\n" \
    "  add.u32 %gt5, %gt5, %gt7; add.u64 %gu0, %gu0, %gu1; add.u32 %gt4, %gt4, 1; bra.uni GS_B;\n" \
    "GS_BE:\n" \
    "  mov.u64 %gu1, %gu0;\n" \
    SMP_U64SCAN_UP("%gu1", "1") SMP_U64SCAN_UP("%gu1", "2") SMP_U64SCAN_UP("%gu1", "4") SMP_U64SCAN_UP("%gu1", "8") SMP_U64SCAN_UP("%gu1", "16") \
    "  sub.u64 %gu2, %gu1, %gu0; mov.b64 {%gw0, %gw1}, %gu1; shfl.sync.idx.b32 %gw2, %gw0, 31, 0x1f, 0xffffffff; shfl.sync.idx.b32 %gw3, %gw1, 31, 0x1f, 0xffffffff;\n" \
    "  mov.b64 %gZ, {%gw2, %gw3};\n" \
    "  ld.global.cg.u64 %stp, [%sp]; mov.b64 {%pc0, %pc1}, %stp; mov.u32 %pc2, %by; mov.u32 %pc3, 0; mov.u32 %pk0, %seedlo; mov.u32 %pk1, %seedhi;\n" \
    SMP_PHILOX10 \
    "  mov.b64 %gu3, {%pc0, %pc1}; mul.hi.u64 %gu3, %gu3, %gZ;\n" \
    "  setp.eq.u32 %gq1, %ln, 0; mov.u32 %gt6, 0; mov.u64 %gu4, 0; mov.u32 %gt7, 0xFFFFFFFF; @%gq1 st.shared.u32 [%avar+32], %gt6;\n" \
    "  @%gq1 st.shared.u32 [%avar+24], %gt6; @%gq1 st.shared.u32 [%avar+28], %gt6; @%gq1 st.shared.u64 [%ag64+8], %gu4; @%gq1 st.shared.u32 [%avar+36], %gt7;\n" \
    "  bar.warp.sync 0xffffffff;\n" \
    "  setp.le.u64 %gq1, %gu2, %gu3; setp.gt.u64 %gq2, %gu1, %gu3; and.pred %gq1, %gq1, %gq2; @!%gq1 bra GS_E;\n" \
    "  mov.u32 %gt4, %gt1;\n" \
    "GS_C:\n" \
    "  setp.ge.u32 %gq0, %gt4, %gt2; @%gq0 bra GS_E;\n" \
    "  shl.b32 %gt8, %gt4, 3; add.u32 %gt8, %asegw, %gt8; ld.shared.u64 %gu1, [%gt8]; add.u64 %gu0, %gu2, %gu1;\n" \
    "  setp.ne.u64 %gq1, %gu1, 0; setp.gt.u64 %gq2, %gu0, %gu3; and.pred %gq1, %gq1, %gq2; @%gq1 bra GS_CH;\n" \
    "  mov.u64 %gu2, %gu0; add.u32 %gt4, %gt4, 1; bra.uni GS_C;\n" \
    "GS_CH:\n" \
    "  sub.u64 %gu3, %gu3, %gu2; shl.b32 %gt6, %gt4, 2; add.u32 %gt6, %asegt, %gt6; ld.shared.u32 %gt7, [%gt6];\n" \
    "  st.shared.u32 [%avar+24], %gt4; st.shared.u32 [%avar+28], %gt7; st.shared.u64 [%ag64+8], %gu3;\n"

#define SMP_PTX_GENERAL(SUF, EB, O1, O2, O3, LDRAW, CONV) \
    ".visible .entry alien_sample_general_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_out, .param .u64 p_step, .param .u64 p_flag, .param .u64 p_done,\n" \
    "  .param .s32 p_V, .param .s32 p_K, .param .f32 p_topp, .param .f32 p_cexp, .param .u32 p_seedlo,\n" \
    "  .param .u32 p_seedhi, .param .s32 p_adv, .param .s32 p_B, .param .s32 p_segsh\n" \
    ") .maxntid 512, 1, 1 .minnctapersm 1 {\n" \
    "  .reg .pred %gq<8>, %gKon, %gPon, %gtr, %gqT; .reg .b16 %gh<4>; .reg .f32 %gx<4>, %gM, %gf, %topp, %cexp;\n" \
    "  .reg .b32 %gk<4>, %gt<12>, %gw<4>, %V, %K, %seedlo, %seedhi, %adv, %B, %segsh, %by, %tx, %ln, %wp, %gi, %gmx;\n" \
    "  .reg .b32 %gTK, %grK, %gneK, %gex, %gTF, %grF, %gneF, %gG, %gnseg, %gall;\n" \
    "  .reg .b32 %ahist, %amass, %amassh, %avar, %ag64, %asegm, %asegh, %asegw, %asegt, %awsc, %awtc;\n" \
    "  .reg .b64 %xp, %op, %sp, %fp, %dp, %rowp, %ga, %ta, %stp, %gq, %gw64, %gA, %qT, %qF, %gZ, %gu0, %gu1, %gu2, %gu3, %gu4;\n" \
    "  .reg .b64 %gm<8>; .reg .f64 %gthr, %gd0, %gd1;\n" \
    SMP_KEYREGS SMP_PHILOX_REGS SMP_DIGIT_REGS SMP_SADD64_REGS \
    "  .reg .b32 %rp, %rph, %rpl, %rkr, %rsh, %rmh; .reg .pred %rpk;\n" \
    "  .shared .align 4 .b32 s_gh[256]; .shared .align 4 .b32 s_gml[256]; .shared .align 4 .b32 s_gmh[256]; .shared .align 4 .b32 s_gv[16];\n" \
    "  .shared .align 8 .b64 s_g64[4]; .shared .align 4 .b32 s_segl[512]; .shared .align 4 .b32 s_segh[512]; .shared .align 8 .b64 s_segw[512];\n" \
    "  .shared .align 4 .b32 s_segt[512];\n" \
    "  .shared .align 8 .b64 s_wsc[16]; .shared .align 4 .b32 s_wtc[16];\n" \
    "  ld.param.u64 %xp, [p_x]; ld.param.u64 %op, [p_out]; ld.param.u64 %sp, [p_step]; ld.param.u64 %fp, [p_flag]; ld.param.u64 %dp, [p_done];\n" \
    "  ld.param.s32 %V, [p_V]; ld.param.s32 %K, [p_K]; ld.param.f32 %topp, [p_topp]; ld.param.f32 %cexp, [p_cexp];\n" \
    "  ld.param.u32 %seedlo, [p_seedlo]; ld.param.u32 %seedhi, [p_seedhi]; ld.param.s32 %adv, [p_adv]; ld.param.s32 %B, [p_B]; ld.param.s32 %segsh, [p_segsh];\n" \
    "  mov.u32 %by, %ctaid.x; mov.u32 %tx, %tid.x; and.b32 %ln, %tx, 31; shr.u32 %wp, %tx, 5; setp.eq.u32 %gqT, %tx, %tx; mov.b32 %gall, 0xFFFFFFFF;\n" \
    "  mov.u32 %ahist, s_gh; mov.u32 %amass, s_gml; mov.u32 %amassh, s_gmh; mov.u32 %avar, s_gv; mov.u32 %ag64, s_g64;\n" \
    "  mov.u32 %asegm, s_segl; mov.u32 %asegh, s_segh; mov.u32 %asegw, s_segw;\n" \
    "  mov.u32 %asegt, s_segt; mov.u32 %awsc, s_wsc; mov.u32 %awtc, s_wtc;\n" \
    "  mul.wide.s32 %rowp, %by, %V; mul.lo.s64 %rowp, %rowp, " EB "; add.s64 %rowp, %xp, %rowp;\n" \
    "  setp.eq.u64 %gq0, %fp, 0; @%gq0 bra G_GO;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %fp, %ga; ld.global.cg.u32 %gt0, [%ta]; setp.eq.u32 %gq0, %gt0, 0; @%gq0 bra G_ROWDONE;\n" \
    "G_GO:\n" \
    "  setp.gt.s32 %gKon, %K, 0; setp.lt.s32 %gq1, %K, %V; and.pred %gKon, %gKon, %gq1; setp.lt.f32 %gPon, %topp, 0f3F800000;\n" \
    "  mov.u32 %gt0, 0; setp.lt.u32 %gq0, %tx, 256; shl.b32 %gt1, %tx, 2; add.u32 %gt1, %ahist, %gt1; @%gq0 st.shared.u32 [%gt1], %gt0;\n" \
    "  barrier.sync 0; mov.u32 %gmx, 0;\n" \
    SMP_G_ROW("G0_", EB, O1, O2, O3, LDRAW, CONV, SMP_G_BODY0) \
    "  shfl.sync.bfly.b32 %gt0, %gmx, 16, 0x1f, 0xffffffff; max.u32 %gmx, %gmx, %gt0; shfl.sync.bfly.b32 %gt0, %gmx, 8, 0x1f, 0xffffffff; max.u32 %gmx, %gmx, %gt0;\n" \
    "  shfl.sync.bfly.b32 %gt0, %gmx, 4, 0x1f, 0xffffffff; max.u32 %gmx, %gmx, %gt0; shfl.sync.bfly.b32 %gt0, %gmx, 2, 0x1f, 0xffffffff; max.u32 %gmx, %gmx, %gt0;\n" \
    "  shfl.sync.bfly.b32 %gt0, %gmx, 1, 0x1f, 0xffffffff; max.u32 %gmx, %gmx, %gt0;\n" \
    "  shl.b32 %gt1, %wp, 2; add.u32 %gt1, %awtc, %gt1; setp.eq.u32 %gq0, %ln, 0; @%gq0 st.shared.u32 [%gt1], %gmx;\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.v4.u32 {%gt0, %gt1, %gt2, %gt3}, [%awtc]; max.u32 %gmx, %gt0, %gt1; max.u32 %gmx, %gmx, %gt2; max.u32 %gmx, %gmx, %gt3;\n" \
    "  ld.shared.v4.u32 {%gt0, %gt1, %gt2, %gt3}, [%awtc+16]; max.u32 %gmx, %gmx, %gt0; max.u32 %gmx, %gmx, %gt1; max.u32 %gmx, %gmx, %gt2; max.u32 %gmx, %gmx, %gt3;\n" \
    "  ld.shared.v4.u32 {%gt0, %gt1, %gt2, %gt3}, [%awtc+32]; max.u32 %gmx, %gmx, %gt0; max.u32 %gmx, %gmx, %gt1; max.u32 %gmx, %gmx, %gt2; max.u32 %gmx, %gmx, %gt3;\n" \
    "  ld.shared.v4.u32 {%gt0, %gt1, %gt2, %gt3}, [%awtc+48]; max.u32 %gmx, %gmx, %gt0; max.u32 %gmx, %gmx, %gt1; max.u32 %gmx, %gmx, %gt2; max.u32 %gmx, %gmx, %gt3;\n" \
    SMP_UNKEY("%gM", "%gmx") \
    "  mov.u32 %gTK, 0; mov.u32 %grK, 0xFFFFFFFF; mov.u32 %gneK, 0;\n" \
    "  @!%gKon bra G_KEND;\n" \
    /* ---- top-k: count radix select over the row */ \
    "  setp.ne.u32 %gq0, %tx, 0; mov.u32 %gt0, 0; @!%gq0 st.shared.u32 [%avar], %gt0; @!%gq0 st.shared.u32 [%avar+4], %gt0;\n" \
    "  @!%gq0 st.shared.u32 [%avar+8], %K; @!%gq0 st.shared.u32 [%avar+12], %gt0;\n" \
    "  barrier.sync 0; mov.u32 %rp, 0; mov.u32 %rpl, 0; setp.eq.u32 %rpk, %rp, %rp;\n" \
    "G_KP:\n" \
    "  ld.shared.u32 %rph, [%avar]; ld.shared.u32 %rkr, [%avar+8]; shl.b32 %gt0, %rp, 3;\n" \
    "  mov.u32 %rsh, 24; sub.u32 %rsh, %rsh, %gt0; mov.u32 %gt1, 32; sub.u32 %gt1, %gt1, %gt0; shl.b32 %rmh, %gall, %gt1;\n" \
    "  setp.eq.u32 %gq0, %rp, 0; @%gq0 bra G_KDS;\n" \
    "  mov.u32 %gt0, 0; setp.lt.u32 %gq0, %tx, 256; shl.b32 %gt1, %tx, 2; add.u32 %gt1, %ahist, %gt1; @%gq0 st.shared.u32 [%gt1], %gt0;\n" \
    "  barrier.sync 0;\n" \
    SMP_G_ROW("GK_", EB, O1, O2, O3, LDRAW, CONV, SMP_G_BODYK) \
    "  barrier.sync 0;\n" \
    "G_KDS:\n" \
    "  setp.ne.u32 %gq0, %wp, 0; @%gq0 bra GD_DSE;\n" \
    SMP_DIGIT_SELECT("GD_") \
    "GD_DSE:\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %gt0, [%avar+12]; setp.ne.u32 %gq0, %gt0, 0; @%gq0 bra G_KEARLY;\n" \
    "  add.u32 %rp, %rp, 1; setp.lt.u32 %gq0, %rp, 4; @%gq0 bra G_KP;\n" \
    "  ld.shared.u32 %gTK, [%avar]; ld.shared.u32 %grK, [%avar+8]; ld.shared.u32 %gneK, [%avar+20]; bra.uni G_KEND;\n" \
    "G_KEARLY:\n" \
    "  ld.shared.u32 %gTK, [%avar];\n" \
    "G_KEND:\n" \
    "  mov.u32 %gTF, %gTK; mov.u32 %grF, %grK; mov.u32 %gneF, %gneK;\n" \
    "  @!%gPon bra G_PEND;\n" \
    "  barrier.sync 0;\n" \
    /* ---- top-p: exact fixed-point mass radix select */ \
    "  setp.eq.u32 %gq0, %grK, 0xFFFFFFFF; sub.u32 %gex, %gneK, %grK; selp.u32 %gex, 0, %gex, %gq0;\n" \
    SMP_UNKEY("%gf", "%gTK") "  mov.f32 %gx0, %gf; mov.u64 %qT, 0;\n" SMP_GQP("%gqT", "%qT", "%gx0") \
    "  setp.ne.u32 %gq0, %tx, 0; mov.u32 %gt0, 0; mov.u64 %gq, 0; @!%gq0 st.shared.u32 [%avar], %gt0; @!%gq0 st.shared.u64 [%ag64], %gq;\n" \
    "  barrier.sync 0; mov.u32 %rp, 0;\n" \
    "G_PP:\n" \
    "  ld.shared.u32 %rph, [%avar]; shl.b32 %gt0, %rp, 3;\n" \
    "  mov.u32 %rsh, 24; sub.u32 %rsh, %rsh, %gt0; mov.u32 %gt1, 32; sub.u32 %gt1, %gt1, %gt0; shl.b32 %rmh, %gall, %gt1;\n" \
    "  mov.u32 %gt0, 0; mov.u64 %gq, 0; setp.lt.u32 %gq0, %tx, 256; shl.b32 %gt1, %tx, 2; add.u32 %gt1, %ahist, %gt1; @%gq0 st.shared.u32 [%gt1], %gt0;\n" \
    "  shl.b32 %gt1, %tx, 2; add.u32 %gt2, %amass, %gt1; @%gq0 st.shared.u32 [%gt2], %gt0; add.u32 %gt2, %amassh, %gt1; @%gq0 st.shared.u32 [%gt2], %gt0;\n" \
    "  barrier.sync 0;\n" \
    SMP_G_ROW("GP_", EB, O1, O2, O3, LDRAW, CONV, SMP_G_BODYP) \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %gq0, %wp, 0; @%gq0 bra GP_DSE;\n" \
    /* lane 0 removes the over-k ties at the top-k cut from the histogram */ \
    "  and.b32 %gt0, %gTK, %rmh; setp.eq.u32 %gq1, %gt0, %rph; setp.ne.u32 %gq2, %gex, 0; and.pred %gq1, %gq1, %gq2;\n" \
    "  setp.eq.u32 %gq2, %ln, 0; and.pred %gq1, %gq1, %gq2; @!%gq1 bra GP_EXC;\n" \
    "  shr.b32 %gt0, %gTK, %rsh; and.b32 %gt0, %gt0, 255; shl.b32 %gt1, %gt0, 2; add.u32 %gt1, %ahist, %gt1; ld.shared.u32 %gt2, [%gt1];\n" \
    "  sub.u32 %gt2, %gt2, %gex; st.shared.u32 [%gt1], %gt2; shl.b32 %gt1, %gt0, 2; add.u32 %gt2, %amass, %gt1; add.u32 %gt3, %amassh, %gt1;\n" \
    "  ld.shared.u32 %gt4, [%gt2]; ld.shared.u32 %gt5, [%gt3]; mov.b64 %gu0, {%gt4, %gt5};\n" \
    "  cvt.u64.u32 %gu1, %gex; mul.lo.u64 %gu1, %gu1, %qT; sub.u64 %gu0, %gu0, %gu1; mov.b64 {%gt4, %gt5}, %gu0; st.shared.u32 [%gt2], %gt4; st.shared.u32 [%gt3], %gt5;\n" \
    "GP_EXC:\n" \
    "  bar.warp.sync 0xffffffff;\n" \
    "  shl.b32 %gt0, %ln, 3; mov.u32 %gt1, 248; sub.u32 %gt1, %gt1, %gt0; shl.b32 %gt2, %gt1, 2; add.u32 %gt3, %amass, %gt2; add.u32 %gt9, %amassh, %gt2; add.u32 %gt2, %ahist, %gt2;\n" \
    "  ld.shared.u32 %dh0, [%gt2+28]; ld.shared.u32 %dh1, [%gt2+24]; ld.shared.u32 %dh2, [%gt2+20]; ld.shared.u32 %dh3, [%gt2+16];\n" \
    "  ld.shared.u32 %dh4, [%gt2+12]; ld.shared.u32 %dh5, [%gt2+8]; ld.shared.u32 %dh6, [%gt2+4]; ld.shared.u32 %dh7, [%gt2];\n" \
    "  ld.shared.u32 %gt4, [%gt3+28]; ld.shared.u32 %gt5, [%gt9+28]; mov.b64 %gm0, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+24]; ld.shared.u32 %gt5, [%gt9+24]; mov.b64 %gm1, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+20]; ld.shared.u32 %gt5, [%gt9+20]; mov.b64 %gm2, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+16]; ld.shared.u32 %gt5, [%gt9+16]; mov.b64 %gm3, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+12]; ld.shared.u32 %gt5, [%gt9+12]; mov.b64 %gm4, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+8]; ld.shared.u32 %gt5, [%gt9+8]; mov.b64 %gm5, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+4]; ld.shared.u32 %gt5, [%gt9+4]; mov.b64 %gm6, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+0]; ld.shared.u32 %gt5, [%gt9+0]; mov.b64 %gm7, {%gt4, %gt5};\n" \
    "  add.u64 %gu0, %gm0, %gm1; add.u64 %gu0, %gu0, %gm2; add.u64 %gu0, %gu0, %gm3; add.u64 %gu0, %gu0, %gm4;\n" \
    "  add.u64 %gu0, %gu0, %gm5; add.u64 %gu0, %gu0, %gm6; add.u64 %gu0, %gu0, %gm7; mov.u64 %gu1, %gu0;\n" \
    SMP_U64SCAN_UP("%gu1", "1") SMP_U64SCAN_UP("%gu1", "2") SMP_U64SCAN_UP("%gu1", "4") SMP_U64SCAN_UP("%gu1", "8") SMP_U64SCAN_UP("%gu1", "16") \
    "  setp.ne.u32 %gq0, %rp, 0; @%gq0 bra GP_THL;\n" \
    "  mov.b64 {%gw0, %gw1}, %gu1; shfl.sync.idx.b32 %gw2, %gw0, 31, 0x1f, 0xffffffff; shfl.sync.idx.b32 %gw3, %gw1, 31, 0x1f, 0xffffffff;\n" \
    "  mov.b64 %gZ, {%gw2, %gw3}; cvt.rn.f64.u64 %gd0, %gZ; cvt.f64.f32 %gd1, %topp; mul.rn.f64 %gthr, %gd0, %gd1;\n" \
    "  setp.eq.u32 %gq1, %ln, 0; @%gq1 st.shared.f64 [%ag64+16], %gthr; bra.uni GP_THD;\n" \
    "GP_THL:\n" \
    "  ld.shared.f64 %gthr, [%ag64+16];\n" \
    "GP_THD:\n" \
    "  ld.shared.u64 %gA, [%ag64]; sub.u64 %gu2, %gu1, %gu0; add.u64 %gu2, %gu2, %gA;\n" \
    /* sweep bins high -> low: lowest non-empty bin with mass-above < thr; fallback: highest non-empty bin */ \
    "  mov.u32 %gt4, 0; mov.u64 %gu3, 0; mov.u32 %gt5, 0; setp.ne.u32 %gq3, %gt4, %gt4; mov.u32 %gt6, 0; mov.u64 %gu4, 0; mov.u32 %gt7, 0; setp.ne.u32 %gq4, %gt4, %gt4;\n" \
    SMP_G_MSEL("%dh0", "%gm0", "0") SMP_G_MSEL("%dh1", "%gm1", "1") SMP_G_MSEL("%dh2", "%gm2", "2") SMP_G_MSEL("%dh3", "%gm3", "3") \
    SMP_G_MSEL("%dh4", "%gm4", "4") SMP_G_MSEL("%dh5", "%gm5", "5") SMP_G_MSEL("%dh6", "%gm6", "6") SMP_G_MSEL("%dh7", "%gm7", "7") \
    "  vote.sync.ballot.b32 %gt8, %gq3, 0xffffffff; vote.sync.ballot.b32 %gt9, %gq4, 0xffffffff; setp.ne.u32 %gq5, %gt8, 0;\n" \
    "  bfind.u32 %gt10, %gt8; neg.s32 %gt0, %gt9; and.b32 %gt0, %gt0, %gt9; bfind.u32 %gt0, %gt0; selp.b32 %gt10, %gt10, %gt0, %gq5;\n" \
    "  selp.b32 %gt4, %gt4, %gt6, %gq5; selp.b64 %gu3, %gu3, %gu4, %gq5; selp.b32 %gt5, %gt5, %gt7, %gq5;\n" \
    "  setp.ne.u32 %gq0, %ln, %gt10; @%gq0 bra GP_DSE;\n" \
    "  add.u32 %gt0, %gt1, 7; sub.u32 %gt0, %gt0, %gt4; shl.b32 %gt0, %gt0, %rsh; or.b32 %gt0, %rph, %gt0;\n" \
    "  st.shared.u32 [%avar], %gt0; st.shared.u64 [%ag64], %gu3; st.shared.u32 [%avar+20], %gt5;\n" \
    "GP_DSE:\n" \
    "  barrier.sync 0; add.u32 %rp, %rp, 1; setp.lt.u32 %gq0, %rp, 4; @%gq0 bra G_PP;\n" \
    "  ld.shared.u32 %gTF, [%avar]; ld.shared.u64 %gA, [%ag64]; ld.shared.u32 %gt5, [%avar+20]; ld.shared.f64 %gthr, [%ag64+16];\n" \
    SMP_UNKEY("%gf", "%gTF") "  mov.f32 %gx0, %gf; mov.u64 %gu0, 0;\n" SMP_GQP("%gqT", "%gu0", "%gx0") \
    "  cvt.rn.f64.u64 %gd0, %gA; sub.rn.f64 %gd0, %gthr, %gd0; cvt.rn.f64.u64 %gd1, %gu0; div.rn.f64 %gd0, %gd0, %gd1;\n" \
    "  cvt.rpi.u32.f64 %grF, %gd0; max.u32 %grF, %grF, 1; min.u32 %grF, %grF, %gt5; setp.eq.u64 %gq0, %gu0, 0; selp.b32 %grF, %gt5, %grF, %gq0;\n" \
    "  setp.eq.u32 %gq0, %gTF, %gTK; setp.ne.u32 %gq1, %gex, 0; and.pred %gq0, %gq0, %gq1; selp.b32 %gneF, %gneK, %gt5, %gq0;\n" \
    "G_PEND:\n" \
    /* ---- draw: segment masses, warp-0 scan, Philox target, exact segment rescan */ \
    "  setp.ne.u32 %gtr, %grF, 0xFFFFFFFF; setp.lt.u32 %gq0, %grF, %gneF; and.pred %gtr, %gtr, %gq0;\n" \
    SMP_UNKEY("%gf", "%gTF") "  mov.f32 %gx0, %gf; mov.u64 %qF, 0;\n" SMP_GQP("%gqT", "%qF", "%gx0") \
    "  mov.u32 %gt0, 1; shl.b32 %gt0, %gt0, %segsh; add.s32 %gt1, %V, %gt0; add.s32 %gt1, %gt1, -1; shr.u32 %gG, %gt1, %segsh;\n" \
    "  mov.u32 %gt0, 0; shl.b32 %gt1, %tx, 2; add.u32 %gt2, %asegm, %gt1; st.shared.u32 [%gt2], %gt0; add.u32 %gt2, %asegh, %gt1; st.shared.u32 [%gt2], %gt0;\n" \
    "  add.u32 %gt1, %asegt, %gt1; st.shared.u32 [%gt1], %gt0;\n" \
    "  barrier.sync 0; mov.u32 %gi, %tx;\n" \
    "GA_L4:\n" \
    "  sub.s32 %gt0, %gi, %ln; setp.ge.s32 %gq0, %gt0, %V; @%gq0 bra GA_E;\n" \
    "  add.s32 %gt0, %gi, 512; add.s32 %gt1, %gi, 1024; add.s32 %gt10, %gi, 1536; setp.lt.s32 %gq0, %gi, %V;\n" \
    "  setp.lt.s32 %gq5, %gt0, %V; setp.lt.s32 %gq6, %gt1, %V; setp.lt.s32 %gq7, %gt10, %V;\n" \
    "  mul.wide.s32 %ga, %gi, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    "  @%gq0 " LDRAW("%gx0", "%ga", "%gh0") "  @%gq5 " LDRAW("%gx1", "%ga+" O1, "%gh1") "  @%gq6 " LDRAW("%gx2", "%ga+" O2, "%gh2") \
    "  @%gq7 " LDRAW("%gx3", "%ga+" O3, "%gh3") \
    CONV("%gx0", "%gh0", "%gt6") CONV("%gx1", "%gh1", "%gt7") CONV("%gx2", "%gh2", "%gt8") CONV("%gx3", "%gh3", "%gt9") \
    SMP_KEY("%gk0", "%gx0") SMP_KEY("%gk1", "%gx1") SMP_KEY("%gk2", "%gx2") SMP_KEY("%gk3", "%gx3") \
    SMP_G_SEG("%gx0", "%gk0", "%gi") SMP_G_SEG("%gx1", "%gk1", "%gt0") SMP_G_SEG("%gx2", "%gk2", "%gt1") SMP_G_SEG("%gx3", "%gk3", "%gt10") \
    "  add.s32 %gi, %gi, 2048; bra.uni GA_L4;\n" \
    "GA_E:\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %gq0, %wp, 0; @%gq0 bra GS_E;\n" \
    SMP_G_SCAN \
    "GS_E:\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %gt0, [%avar+24]; ld.shared.u32 %gt1, [%avar+28]; ld.shared.u64 %gA, [%ag64+8];\n" \
    "  shl.b32 %gnseg, %gt0, %segsh; mov.u32 %gt2, 1; shl.b32 %gt2, %gt2, %segsh; add.s32 %gt2, %gnseg, %gt2; min.s32 %gt2, %gt2, %V;\n" \
    "  mov.u64 %gu4, 0;\n" \
    "GB_T:\n" \
    "  setp.ge.s32 %gq0, %gnseg, %gt2; @%gq0 bra GB_E;\n" \
    "  add.s32 %gi, %gnseg, %tx; setp.lt.s32 %gq3, %gi, %gt2; mul.wide.s32 %ga, %gi, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    "  @%gq3 " LDRAW("%gx0", "%ga", "%gh0") CONV("%gx0", "%gh0", "%gt6") SMP_KEY("%gk0", "%gx0") \
    "  setp.gt.u32 %gq1, %gk0, %gTF; and.pred %gq1, %gq1, %gq3; setp.eq.u32 %gq2, %gk0, %gTF; and.pred %gq2, %gq2, %gq3;\n" \
    "  vote.sync.ballot.b32 %gt3, %gq2, 0xffffffff; mov.u32 %gt4, %lanemask_lt; and.b32 %gt4, %gt4, %gt3; popc.b32 %gt4, %gt4; popc.b32 %gt3, %gt3;\n" \
    "  shl.b32 %gt5, %wp, 2; add.u32 %gt5, %awtc, %gt5; setp.eq.u32 %gq4, %ln, 0; @%gq4 st.shared.u32 [%gt5], %gt3;\n" \
    "  mov.u64 %gq, 0;\n" SMP_GQP("%gq1", "%gq", "%gx0") \
    "  barrier.sync 0; mov.u32 %gt5, 0; mov.u32 %gt7, 0; mov.u32 %gt8, 0; mov.u64 %gu1, 0; mov.u64 %gu2, 0;\n" \
    "GB_W:\n" \
    "  setp.ge.u32 %gq0, %gt5, 16; @%gq0 bra GB_WE;\n" \
    "  shl.b32 %gt9, %gt5, 2; add.u32 %gt9, %awtc, %gt9; ld.shared.u32 %gt9, [%gt9]; setp.lt.u32 %gq4, %gt5, %wp; @%gq4 add.u32 %gt7, %gt7, %gt9; add.u32 %gt8, %gt8, %gt9;\n" \
    "  add.u32 %gt5, %gt5, 1; bra.uni GB_W;\n" \
    "GB_WE:\n" \
    /* tie rank in index order; kept ties carry qF */ \
    "  add.u32 %gt4, %gt4, %gt7; add.u32 %gt4, %gt4, %gt1; setp.lt.u32 %gq4, %gt4, %grF; not.pred %gq5, %gtr; or.pred %gq4, %gq4, %gq5; and.pred %gq4, %gq4, %gq2;\n" \
    "  @%gq4 mov.u64 %gq, %qF; mov.u64 %gu0, %gq;\n" \
    SMP_U64SCAN_UP("%gu0", "1") SMP_U64SCAN_UP("%gu0", "2") SMP_U64SCAN_UP("%gu0", "4") SMP_U64SCAN_UP("%gu0", "8") SMP_U64SCAN_UP("%gu0", "16") \
    "  shl.b32 %gt5, %wp, 3; add.u32 %gt5, %awsc, %gt5; setp.eq.u32 %gq4, %ln, 31; @%gq4 st.shared.u64 [%gt5], %gu0;\n" \
    "  barrier.sync 0; mov.u32 %gt5, 0;\n" \
    "GB_X:\n" \
    "  setp.ge.u32 %gq0, %gt5, 16; @%gq0 bra GB_XE;\n" \
    "  shl.b32 %gt9, %gt5, 3; add.u32 %gt9, %awsc, %gt9; ld.shared.u64 %gu3, [%gt9]; setp.lt.u32 %gq4, %gt5, %wp; @%gq4 add.u64 %gu1, %gu1, %gu3; add.u64 %gu2, %gu2, %gu3;\n" \
    "  add.u32 %gt5, %gt5, 1; bra.uni GB_X;\n" \
    "GB_XE:\n" \
    "  add.u64 %gu1, %gu1, %gu4; add.u64 %gu0, %gu0, %gu1; sub.u64 %gu3, %gu0, %gq;\n" \
    "  setp.gt.u64 %gq4, %gu0, %gA; setp.le.u64 %gq5, %gu3, %gA; and.pred %gq4, %gq4, %gq5; setp.ne.u64 %gq5, %gq, 0; and.pred %gq4, %gq4, %gq5;\n" \
    "  mul.wide.s32 %ta, %by, 4; add.s64 %ta, %op, %ta; @%gq4 st.global.u32 [%ta], %gi; mov.u32 %gt9, 1; @%gq4 st.shared.u32 [%avar+32], %gt9;\n" \
    "  add.u64 %gu4, %gu4, %gu2; add.u32 %gt1, %gt1, %gt8;\n" \
    "  barrier.sync 0; ld.shared.u32 %gt9, [%avar+32]; setp.ne.u32 %gq0, %gt9, 0; @%gq0 bra GB_E;\n" \
    "  add.s32 %gnseg, %gnseg, 512; bra.uni GB_T;\n" \
    "GB_E:\n" \
    /* zero total mass (all -inf / +inf / NaN rows): fall back to the first index of the max key */ \
    "  ld.shared.u32 %gt9, [%avar+32]; setp.ne.u32 %gq0, %gt9, 0; @%gq0 bra G_ROWDONE; mov.u32 %gi, %tx;\n" \
    "G_FB:\n" \
    "  setp.ge.s32 %gq0, %gi, %V; @%gq0 bra G_FBE;\n" \
    "  mul.wide.s32 %ga, %gi, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    LDRAW("%gx0", "%ga", "%gh0") CONV("%gx0", "%gh0", "%gt6") SMP_KEY("%gk0", "%gx0") \
    "  setp.eq.u32 %gq1, %gk0, %gmx; @%gq1 red.shared.min.u32 [%avar+36], %gi; add.s32 %gi, %gi, 512; bra.uni G_FB;\n" \
    "G_FBE:\n" \
    "  barrier.sync 0; setp.ne.u32 %gq0, %tx, 0; @%gq0 bra G_ROWDONE;\n" \
    "  ld.shared.u32 %gt9, [%avar+36]; mul.wide.s32 %ta, %by, 4; add.s64 %ta, %op, %ta; st.global.u32 [%ta], %gt9;\n" \
    "G_ROWDONE:\n" \
    "  setp.ne.u32 %gq0, %tx, 0; @%gq0 bra G_EXIT; setp.eq.s32 %gq1, %adv, 0; @%gq1 bra G_EXIT;\n" \
    "  membar.gl; atom.global.add.u32 %gt0, [%dp], 1; add.s32 %gt1, %B, -1; setp.ne.u32 %gq2, %gt0, %gt1; @%gq2 bra G_EXIT;\n" \
    "  mov.u32 %gt2, 0; st.global.u32 [%dp], %gt2; ld.global.cg.u64 %stp, [%sp]; add.u64 %stp, %stp, 1; st.global.u64 [%sp], %stp;\n" \
    "G_EXIT: ret;\n" \
    "}\n"

/* -------------------------------------------------------------------------
 * 6. Top-p-only sampler (mode 1, B <= SMP_TP_MAX_B, V >= SMP_TP_MIN_V or V >= SMP_TP_MIN_V_SMALLB at
 * B <= 64): the chunked kernel's mode 1 plus the
 * general-kernel fallback, reproduced bit for bit with the full-row phases spread over many CTAs
 * (the general kernel walks a 128K row six times with one CTA).
 *  tp1  grid (C, B), the mode-1 chunking: per chunk the max key, the chunked kernel's exact chunk
 *       sum of exp2((x - max) * cexp) (same thread mapping, same reduction order), the first index
 *       of the max and the smallest per-thread max -> wms / wkf.
 *  tp2  grid (C2, B): row max M; per element the general kernel's 64-bit fixed-point mass q and a
 *       bucket of d = (x - M) * cexp (SMP_TP_BKT: 255 buckets over [d0, 0], monotone in the key,
 *       bucket 0 = below d0; d0 from the chunk sums and tp1's bounds so that the cut and the top
 *       128 stay above it). Exact per-bucket counts / masses (shared, then integer atomics into a
 *       per-row histogram: order independent), per chunk the mass / count at or above each bucket
 *       and the chunk's element indices in bucket-descending order. The last CTA of the row derives
 *       Z, thr = Z * p, the bucket b1 of the general kernel's cut key v* (v* is the smallest key
 *       whose mass above is < thr, so b1 is the lowest non-empty bucket whose mass above is < thr)
 *       and the bucket bT of the 128th largest key.
 *  tp4  grid B, 1024 threads: gathers the top-128 candidates (buckets >= bT) and the cut-bucket
 *       elements through tp2's index order, selects the exact top-128 (ties -> lower id) and runs
 *       the chunked kernel's mode-1 tail; an unresolved row replays the general kernel on the cut
 *       bucket (4-pass mass radix select from the mass above b1, the same tie count, Philox 64-bit
 *       target and index-order inverse CDF, over per-chunk masses plus one chunk rescan). Rows
 *       whose top-128 reaches the catch-all or holds > 1024 candidates take a streamed radix
 *       select; a cut bucket beyond SMP_TP_CB elements leaves the row flagged for the general
 *       kernel, which also advances the step counter.
 * ------------------------------------------------------------------------- */
#define SMP_TP_MAX_B 2048
/* top-p-only path only from V >= 8192 (or V >= 3000 at B <= 64): below, mode 1 + general is faster */
#define SMP_TP_MIN_V 8192
#define SMP_TP_MIN_V_SMALLB 3000
#define SMP_TP_NB    256
#define SMP_TPZ_ROW ((size_t)SMP_TP_NB * 12) /* top-p zero-state bytes per row (rt_smp_tp_bytes) */
#define SMP_TP_CB    4096
#define SMP_TP_CB_S  "4096"

/* tp1: element j of a thread is chunk element tx + 256 j (the chunked kernel's mapping), in
 * register slot j (32 slots: L <= 8192). M(J, OFF = 256 J, A, B) per slot, 8 slots per group. */
#define SMP_TP1_G0(M, A, B) M(0, "0", A, B) M(1, "256", A, B) M(2, "512", A, B) M(3, "768", A, B) \
    M(4, "1024", A, B) M(5, "1280", A, B) M(6, "1536", A, B) M(7, "1792", A, B)
#define SMP_TP1_G1(M, A, B) M(8, "2048", A, B) M(9, "2304", A, B) M(10, "2560", A, B) M(11, "2816", A, B) \
    M(12, "3072", A, B) M(13, "3328", A, B) M(14, "3584", A, B) M(15, "3840", A, B)
#define SMP_TP1_G2(M, A, B) M(16, "4096", A, B) M(17, "4352", A, B) M(18, "4608", A, B) M(19, "4864", A, B) \
    M(20, "5120", A, B) M(21, "5376", A, B) M(22, "5632", A, B) M(23, "5888", A, B)
#define SMP_TP1_G3(M, A, B) M(24, "6144", A, B) M(25, "6400", A, B) M(26, "6656", A, B) M(27, "6912", A, B) \
    M(28, "7168", A, B) M(29, "7424", A, B) M(30, "7680", A, B) M(31, "7936", A, B)
#define SMP_TP1_R0(M, A, B) M(7, "1792", A, B) M(6, "1536", A, B) M(5, "1280", A, B) M(4, "1024", A, B) \
    M(3, "768", A, B) M(2, "512", A, B) M(1, "256", A, B) M(0, "0", A, B)
#define SMP_TP1_R1(M, A, B) M(15, "3840", A, B) M(14, "3584", A, B) M(13, "3328", A, B) M(12, "3072", A, B) \
    M(11, "2816", A, B) M(10, "2560", A, B) M(9, "2304", A, B) M(8, "2048", A, B)
#define SMP_TP1_R2(M, A, B) M(23, "5888", A, B) M(22, "5632", A, B) M(21, "5376", A, B) M(20, "5120", A, B) \
    M(19, "4864", A, B) M(18, "4608", A, B) M(17, "4352", A, B) M(16, "4096", A, B)
#define SMP_TP1_R3(M, A, B) M(31, "7936", A, B) M(30, "7680", A, B) M(29, "7424", A, B) M(28, "7168", A, B) \
    M(27, "6912", A, B) M(26, "6656", A, B) M(25, "6400", A, B) M(24, "6144", A, B)
/* all 4 groups with warp-uniform skips once the chunk is exhausted (P = label prefix) */
#define SMP_TP1_ALL(G0, G1, G2, G3, M, A, B, P) \
    G0(M, A, B) "  setp.le.s32 %q2, %n, 2048; @%q2 bra " P ";\n" G1(M, A, B) "  setp.le.s32 %q2, %n, 4096; @%q2 bra " P ";\n" \
    G2(M, A, B) "  setp.le.s32 %q2, %n, 6144; @%q2 bra " P ";\n" G3(M, A, B) P ":\n"
#define SMP_TP1_LD(J, OFF, EB, LDRAW) \
    "  add.s32 %t0, %tx, " OFF "; setp.lt.s32 %q1, %t0, %n; mul.wide.s32 %ga, %t0, " EB "; add.s64 %ga, %rowc, %ga;\n" \
    "  @%q1 " LDRAW("%v" #J, "%ga", "%h" #J)
/* NaN-propagating max in the float domain: key(max) = max(key) (the key map is monotone, identifies
 * -0 / +0 and sends every NaN to the top key) */
#define SMP_TP1_KM(J, OFF, CONV, U) \
    CONV("%v" #J, "%h" #J, "%t1") "  setp.gt.s32 %q1, %nv, " #J "; @%q1 max.NaN.f32 %fm, %fm, %v" #J ";\n"
/* x - max on the raw float equals the chunked kernel's unkey(key(x)) - max: only -0 / +0 differ,
 * and they give the same exp2 (a NaN gives NaN either way) */
#define SMP_TP1_SUM(J, OFF, U, W) \
    "  sub.rn.f32 %f0, %v" #J ", %fM; mul.rn.f32 %f0, %f0, %cexp; ex2.approx.ftz.f32 %f0, %f0;\n" \
    "  setp.gt.s32 %q1, %nv, " #J "; @%q1 add.rn.f32 %fs, %fs, %f0;\n"
#define SMP_TP1_FM(J, OFF, U, W) \
    SMP_KEY("%t3", "%v" #J) "  setp.gt.s32 %q1, %nv, " #J "; setp.eq.u32 %q2, %t3, %mx; and.pred %q1, %q1, %q2; @%q1 add.s32 %fmi, %tb, " OFF ";\n"

#define SMP_PTX_TP1(SUF, EB, LDRAW, CONV) \
    ".visible .entry alien_sample_tp1_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_wms, .param .u64 p_wkf, .param .s32 p_V, .param .s32 p_L, .param .s32 p_C,\n" \
    "  .param .f32 p_cexp\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %q<4>; .reg .b16 %h<32>; .reg .f32 %v<32>, %f<8>, %fM, %fm, %fs, %fz, %cexp;\n" \
    "  .reg .b32 %t<12>, %V, %L, %C, %cx, %by, %tx, %ln, %wp, %s0, %n, %nv, %tb, %mx, %fmi;\n" \
    "  .reg .b64 %xp, %wmp, %wfp, %rowc, %ga;\n" \
    SMP_KEYREGS \
    "  .shared .align 16 .f32 s_red[8]; .shared .align 16 .f32 s_sum[8]; .shared .align 16 .f32 s_mn[8]; .shared .align 4 .b32 s_fmi[1];\n" \
    "  ld.param.u64 %xp, [p_x]; ld.param.u64 %wmp, [p_wms]; ld.param.u64 %wfp, [p_wkf];\n" \
    "  ld.param.s32 %V, [p_V]; ld.param.s32 %L, [p_L]; ld.param.s32 %C, [p_C]; ld.param.f32 %cexp, [p_cexp];\n" \
    "  mov.u32 %cx, %ctaid.x; mov.u32 %by, %ctaid.y; mov.u32 %tx, %tid.x; and.b32 %ln, %tx, 31; shr.u32 %wp, %tx, 5;\n" \
    "  mul.lo.s32 %s0, %cx, %L; sub.s32 %n, %V, %s0; min.s32 %n, %n, %L; add.s32 %tb, %s0, %tx;\n" \
    "  add.s32 %nv, %n, 255; sub.s32 %nv, %nv, %tx; shr.s32 %nv, %nv, 8;\n" \
    "  mul.wide.s32 %rowc, %by, %V; cvt.s64.s32 %ga, %s0; add.s64 %rowc, %rowc, %ga; mul.lo.s64 %rowc, %rowc, " EB ";\n" \
    "  add.s64 %rowc, %xp, %rowc; setp.eq.u32 %q1, %tx, 0; mov.u32 %t0, 0xFFFFFFFF; @%q1 st.shared.u32 [s_fmi], %t0;\n" \
    /* every load of the thread in flight, then keys and the max */ \
    SMP_TP1_ALL(SMP_TP1_G0, SMP_TP1_G1, SMP_TP1_G2, SMP_TP1_G3, SMP_TP1_LD, EB, LDRAW, "TP1_LE") \
    "  mov.f32 %fm, 0fFF800000;\n" \
    SMP_TP1_ALL(SMP_TP1_G0, SMP_TP1_G1, SMP_TP1_G2, SMP_TP1_G3, SMP_TP1_KM, CONV, _, "TP1_KE") \
    /* the smallest per-thread max: >= min(n, 256) elements of the chunk are >= it (tp2's bucket range) */ \
    "  setp.gt.s32 %q1, %nv, 0; selp.f32 %fz, %fm, 0f7F800000, %q1;\n" \
    "  shfl.sync.bfly.b32 %f0, %fz, 16, 0x1f, 0xffffffff; min.f32 %fz, %fz, %f0; shfl.sync.bfly.b32 %f0, %fz, 8, 0x1f, 0xffffffff; min.f32 %fz, %fz, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %fz, 4, 0x1f, 0xffffffff; min.f32 %fz, %fz, %f0; shfl.sync.bfly.b32 %f0, %fz, 2, 0x1f, 0xffffffff; min.f32 %fz, %fz, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %fz, 1, 0x1f, 0xffffffff; min.f32 %fz, %fz, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %fm, 16, 0x1f, 0xffffffff; max.NaN.f32 %fm, %fm, %f0; shfl.sync.bfly.b32 %f0, %fm, 8, 0x1f, 0xffffffff; max.NaN.f32 %fm, %fm, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %fm, 4, 0x1f, 0xffffffff; max.NaN.f32 %fm, %fm, %f0; shfl.sync.bfly.b32 %f0, %fm, 2, 0x1f, 0xffffffff; max.NaN.f32 %fm, %fm, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %fm, 1, 0x1f, 0xffffffff; max.NaN.f32 %fm, %fm, %f0;\n" \
    "  shl.b32 %t1, %wp, 2; mov.u32 %t2, s_red; add.u32 %t2, %t2, %t1; setp.eq.u32 %q1, %ln, 0; @%q1 st.shared.f32 [%t2], %fm;\n" \
    "  mov.u32 %t2, s_mn; add.u32 %t2, %t2, %t1; @%q1 st.shared.f32 [%t2], %fz;\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [s_red]; ld.shared.v4.f32 {%f4, %f5, %f6, %f7}, [s_red+16];\n" \
    "  max.NaN.f32 %fm, %f0, %f1; max.NaN.f32 %fm, %fm, %f2; max.NaN.f32 %fm, %fm, %f3; max.NaN.f32 %fm, %fm, %f4;\n" \
    "  max.NaN.f32 %fm, %fm, %f5; max.NaN.f32 %fm, %fm, %f6; max.NaN.f32 %fm, %fm, %f7;\n" \
    SMP_KEY("%mx", "%fm") SMP_UNKEY("%fM", "%mx") \
    /* the chunked kernel's sum: per thread in element order, butterfly, then warps 0..7 in order */ \
    "  mov.f32 %fs, 0f00000000;\n" \
    SMP_TP1_ALL(SMP_TP1_G0, SMP_TP1_G1, SMP_TP1_G2, SMP_TP1_G3, SMP_TP1_SUM, _, _, "TP1_SE") \
    /* the first index of the max matters only for a non-finite max (tp4's M = +-inf / NaN path) */ \
    "  mov.u32 %fmi, 0xFFFFFFFF; setp.gt.u32 %q1, %mx, 0x007FFFFF; setp.lt.u32 %q2, %mx, 0xFF800000; and.pred %q1, %q1, %q2; @%q1 bra TP1_FE;\n" \
    "  setp.le.s32 %q2, %n, 6144; @%q2 bra TP1_F2;\n" SMP_TP1_R3(SMP_TP1_FM, _, _) \
    "TP1_F2:\n  setp.le.s32 %q2, %n, 4096; @%q2 bra TP1_F1;\n" SMP_TP1_R2(SMP_TP1_FM, _, _) \
    "TP1_F1:\n  setp.le.s32 %q2, %n, 2048; @%q2 bra TP1_F0;\n" SMP_TP1_R1(SMP_TP1_FM, _, _) \
    "TP1_F0:\n" SMP_TP1_R0(SMP_TP1_FM, _, _) \
    "  setp.ne.u32 %q1, %fmi, 0xFFFFFFFF; @%q1 red.shared.min.u32 [s_fmi], %fmi;\n" \
    "TP1_FE:\n" \
    "  shfl.sync.bfly.b32 %fz, %fs, 16, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz; shfl.sync.bfly.b32 %fz, %fs, 8, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz;\n" \
    "  shfl.sync.bfly.b32 %fz, %fs, 4, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz; shfl.sync.bfly.b32 %fz, %fs, 2, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz;\n" \
    "  shfl.sync.bfly.b32 %fz, %fs, 1, 0x1f, 0xffffffff; add.rn.f32 %fs, %fs, %fz;\n" \
    "  mov.u32 %t2, s_sum; add.u32 %t2, %t2, %t1; setp.eq.u32 %q1, %ln, 0; @%q1 st.shared.f32 [%t2], %fs;\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %q1, %tx, 0; @%q1 bra TP1_X;\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [s_sum]; add.rn.f32 %fs, %f0, %f1; add.rn.f32 %fs, %fs, %f2; add.rn.f32 %fs, %fs, %f3;\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [s_sum+16]; add.rn.f32 %fs, %fs, %f0; add.rn.f32 %fs, %fs, %f1; add.rn.f32 %fs, %fs, %f2;\n" \
    "  add.rn.f32 %fs, %fs, %f3; mad.lo.s32 %t2, %by, %C, %cx; mul.wide.s32 %ga, %t2, 8; add.s64 %rowc, %wmp, %ga;\n" \
    "  st.global.v2.f32 [%rowc], {%fM, %fs}; ld.shared.u32 %fmi, [s_fmi];\n" \
    "  ld.shared.v4.f32 {%f0, %f1, %f2, %f3}, [s_mn]; ld.shared.v4.f32 {%f4, %f5, %f6, %f7}, [s_mn+16]; min.f32 %fz, %f0, %f1; min.f32 %fz, %fz, %f2;\n" \
    "  min.f32 %fz, %fz, %f3; min.f32 %fz, %fz, %f4; min.f32 %fz, %fz, %f5; min.f32 %fz, %fz, %f6; min.f32 %fz, %fz, %f7;\n" \
    SMP_KEY("%t3", "%fz") "  mul.wide.s32 %ga, %t2, 16; add.s64 %rowc, %wfp, %ga; mov.u32 %t4, 0; st.global.v4.u32 [%rowc], {%mx, %fmi, %t3, %t4};\n" \
    "TP1_X: ret;\n" \
    "}\n"

/* Bucket of d = (x - M) * cexp under the row scale %fS (plan): floor(d * S) + 255 through the
 * magic-number floor (add.rm onto 2^23 + 255; d * S clamped to -8e6 keeps the sum positive), <= 0
 * -> 0 (catch-all). Monotone in d, hence in the key; tp2 and tp4 share it bit for bit. */
#define SMP_TP_BKT(D, B) \
    "  mul.rn.f32 %fb, " D ", %fS; max.f32 %fb, %fb, 0fCAF42400; add.rm.f32 %fb, %fb, 0f4B0000FF; mov.b32 " B ", %fb;\n" \
    "  sub.s32 " B ", " B ", 0x4B000000; max.s32 " B ", " B ", 0;\n"
/* Block inclusive scan of u64 R over the 256 threads (thread order); warp totals in s_g64[2 + w]
 * (byte offset 16 + 8 w); T = block total. Clobbers %gu3, %gq4, %gw*, %gq6. */
#define SMP_TP_SCAN64_W(W, OFF, R, T) \
    "  ld.shared.u64 %gu3, [%ag64+" OFF "]; add.u64 " T ", " T ", %gu3; setp.gt.u32 %gq4, %wp, " W "; @%gq4 add.u64 " R ", " R ", %gu3;\n"
#define SMP_TP_SCAN64(R, T) \
    SMP_U64SCAN_UP(R, "1") SMP_U64SCAN_UP(R, "2") SMP_U64SCAN_UP(R, "4") SMP_U64SCAN_UP(R, "8") SMP_U64SCAN_UP(R, "16") \
    "  setp.eq.u32 %gq4, %ln, 31; shl.b32 %gt11, %wp, 3; add.u32 %gt11, %ag64, %gt11; @%gq4 st.shared.u64 [%gt11+16], " R ";\n" \
    "  barrier.sync 0; mov.u64 " T ", 0;\n" \
    SMP_TP_SCAN64_W("0", "16", R, T) SMP_TP_SCAN64_W("1", "24", R, T) SMP_TP_SCAN64_W("2", "32", R, T) SMP_TP_SCAN64_W("3", "40", R, T) \
    SMP_TP_SCAN64_W("4", "48", R, T) SMP_TP_SCAN64_W("5", "56", R, T) SMP_TP_SCAN64_W("6", "64", R, T) SMP_TP_SCAN64_W("7", "72", R, T) \
    "  barrier.sync 0;\n"
/* the same for u32 R (warp totals in s_red) */
#define SMP_TP_SCAN32_W(W, OFF, R, T) \
    "  ld.shared.u32 %gt10, [%ared+" OFF "]; add.u32 " T ", " T ", %gt10; setp.gt.u32 %gq4, %wp, " W "; @%gq4 add.u32 " R ", " R ", %gt10;\n"
#define SMP_TP_SCAN32(R, T) \
    "  shfl.sync.up.b32 %gt10|%gq4, " R ", 1, 0, 0xffffffff; @%gq4 add.u32 " R ", " R ", %gt10; shfl.sync.up.b32 %gt10|%gq4, " R ", 2, 0, 0xffffffff;\n" \
    "  @%gq4 add.u32 " R ", " R ", %gt10; shfl.sync.up.b32 %gt10|%gq4, " R ", 4, 0, 0xffffffff; @%gq4 add.u32 " R ", " R ", %gt10;\n" \
    "  shfl.sync.up.b32 %gt10|%gq4, " R ", 8, 0, 0xffffffff; @%gq4 add.u32 " R ", " R ", %gt10; shfl.sync.up.b32 %gt10|%gq4, " R ", 16, 0, 0xffffffff;\n" \
    "  @%gq4 add.u32 " R ", " R ", %gt10; setp.eq.u32 %gq4, %ln, 31; shl.b32 %gt11, %wp, 2; add.u32 %gt11, %ared, %gt11; @%gq4 st.shared.u32 [%gt11], " R ";\n" \
    "  barrier.sync 0; mov.u32 " T ", 0;\n" \
    SMP_TP_SCAN32_W("0", "0", R, T) SMP_TP_SCAN32_W("1", "4", R, T) SMP_TP_SCAN32_W("2", "8", R, T) SMP_TP_SCAN32_W("3", "12", R, T) \
    SMP_TP_SCAN32_W("4", "16", R, T) SMP_TP_SCAN32_W("5", "20", R, T) SMP_TP_SCAN32_W("6", "24", R, T) SMP_TP_SCAN32_W("7", "28", R, T) \
    "  barrier.sync 0;\n"

/* tp2 element: the general kernel's mass q (SMP_GQP sequence) and the bucket of d; buckets >= 1
 * add (count << 48 | q) to the shared histogram (lo word with carry out, hi word + 0x10000:
 * per-CTA counts < 2^16, masses < 2^48), the catch-all counts in registers. */
#define SMP_TP2_EL(F, PRED) \
    "  sub.rn.f32 %f5, " F ", %fM; mul.rn.f32 %f5, %f5, %cexp; ex2.approx.ftz.f32 %f6, %f5; max.f32 %f6, %f6, 0f00000000;\n" \
    "  min.f32 %f6, %f6, 0f3F800000; mul.rn.f32 %f6, %f6, 0f4F800000; cvt.rni.u64.f32 %gq, %f6;\n" \
    SMP_TP_BKT("%f5", "%t5") \
    "  setp.gt.s32 %q5, %t5, 0; and.pred %q6, %q5, " PRED "; not.pred %q5, %q5; and.pred %q5, %q5, " PRED ";\n" \
    "  @%q5 add.u32 %c0, %c0, 1; @%q5 add.u64 %m0, %m0, %gq;\n" \
    "  mov.b64 {%sxl, %sxh}, %gq; add.u32 %sxh, %sxh, 65536; shl.b32 %t6, %t5, 2; add.u32 %t6, %ahist, %t6;\n" \
    "  @%q6 atom.shared.add.u32 %sxo, [%t6], %sxl; add.u32 %sxs, %sxo, %sxl; setp.lt.u32 %sxq, %sxs, %sxl; selp.u32 %sxc, 1, 0, %sxq;\n" \
    "  add.u32 %sxh, %sxh, %sxc; @%q6 red.shared.add.u32 [%t6+1024], %sxh;\n"
#define SMP_TP2_ELJ(J, OFF, CONV, U) \
    CONV("%v" #J, "%h" #J, "%t1") "  setp.gt.s32 %q4, %nv, " #J ";\n" SMP_TP2_EL("%v" #J, "%q4")
/* second pass over the slots: chunk index of each element of buckets >= 1 at its place in the
 * chunk's bucket-descending order (shared s_srt, copied out coalesced; tp4 reads only the ranges it
 * needs) */
#define SMP_TP2_SRT(J, OFF, U, W) \
    "  setp.gt.s32 %q4, %nv, " #J "; sub.rn.f32 %f5, %v" #J ", %fM; mul.rn.f32 %f5, %f5, %cexp;\n" SMP_TP_BKT("%f5", "%t5") \
    "  setp.gt.s32 %q5, %t5, 0; and.pred %q5, %q5, %q4; shl.b32 %t6, %t5, 2; add.u32 %t6, %ahist, %t6; @%q5 atom.shared.add.u32 %t7, [%t6], 1;\n" \
    "  add.s32 %t8, %tx, " OFF "; cvt.u16.u32 %hb, %t8; shl.b32 %t7, %t7, 1; add.u32 %t7, %asrt, %t7; @%q5 st.shared.u16 [%t7], %hb;\n"

/* plan[b] (64 B): 0 Z (u64)  8 thr (f64)  16 mass above b1 (u64)  24 b1  28 count(b1)
 *   (0xFFFFFFFF: no cut bucket -> general kernel)  32 bT  36 row max key  40 M finite  44 bucket scale S
 * cum[b, c2, k] = mass of tp2 chunk c2 in buckets >= k (u64). */
#define SMP_PTX_TP2(SUF, EB, O1, O2, O3, LDRAW, CONV) \
    ".visible .entry alien_sample_tp2_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_wkf, .param .u64 p_wms, .param .u64 p_hc, .param .u64 p_hm, .param .u64 p_cum,\n" \
    "  .param .u64 p_cnt, .param .u64 p_plan, .param .u64 p_srt, .param .u64 p_cc, .param .s32 p_V, .param .s32 p_L2, .param .s32 p_C2,\n" \
    "  .param .s32 p_C, .param .f32 p_topp, .param .f32 p_cexp\n" \
    ") .maxntid 256, 1, 1 {\n" \
    "  .reg .pred %q<8>, %fin, %gq4, %gq6; .reg .b16 %h<32>, %hb; .reg .f32 %f<8>, %v<32>, %fM, %fS, %fb, %cexp, %topp;\n" \
    "  .reg .b32 %t<12>, %V, %L2, %C2, %C, %cx, %by, %tx, %ln, %wp, %s0, %n, %nv, %mx, %c0, %ahist, %ared, %ag64, %asrt, %gw<4>, %gt10, %gt11;\n" \
    "  .reg .b32 %cb, %ic, %Zc;\n" \
    "  .reg .b64 %xp, %wfp, %wmp, %hcp, %hmp, %cup, %cp, %plp, %srp, %srtc, %ccp, %rowp, %rowc, %ga, %gq, %m0, %gw64, %gu3, %mb, %im, %Zm;\n" \
    "  .reg .f64 %d0, %d1, %thr;\n" \
    SMP_KEYREGS SMP_SADD64_REGS \
    "  .shared .align 16 .b32 s_h[512]; .shared .align 4 .b32 s_tv[4]; .shared .align 16 .b32 s_red[8]; .shared .align 8 .b64 s_g64[10];\n" \
    "  .shared .align 16 .b16 s_srt[8192];\n" \
    "  ld.param.u64 %xp, [p_x]; ld.param.u64 %wfp, [p_wkf]; ld.param.u64 %wmp, [p_wms]; ld.param.u64 %hcp, [p_hc]; ld.param.u64 %hmp, [p_hm];\n" \
    "  ld.param.u64 %cup, [p_cum]; ld.param.u64 %cp, [p_cnt]; ld.param.u64 %plp, [p_plan]; ld.param.u64 %srp, [p_srt]; ld.param.u64 %ccp, [p_cc];\n" \
    "  ld.param.s32 %V, [p_V]; ld.param.s32 %L2, [p_L2]; ld.param.s32 %C2, [p_C2]; ld.param.s32 %C, [p_C]; ld.param.f32 %topp, [p_topp];\n" \
    "  ld.param.f32 %cexp, [p_cexp];\n" \
    /* rows in reverse order: the first rows read are the ones tp1 read last (still in L2) */ \
    "  mov.u32 %cx, %ctaid.x; mov.u32 %by, %nctaid.y; mov.u32 %t0, %ctaid.y; sub.u32 %by, %by, %t0; sub.u32 %by, %by, 1;\n" \
    "  mov.u32 %tx, %tid.x; and.b32 %ln, %tx, 31; shr.u32 %wp, %tx, 5;\n" \
    "  mov.u32 %ahist, s_h; mov.u32 %ared, s_red; mov.u32 %ag64, s_g64; mov.u32 %asrt, s_srt;\n" \
    /* row max key and an estimate of the row mass Z / 2^32 from the C <= 32 chunk (max, sum) (every warp) */ \
    "  setp.lt.s32 %q1, %ln, %C; mov.u32 %mx, 0; mov.u32 %t3, 0xFFFFFFFF; mov.f32 %f0, 0f00000000; mov.f32 %f1, 0f00000000; mad.lo.s32 %t0, %by, %C, %ln;\n" \
    "  mul.wide.s32 %ga, %t0, 16; add.s64 %rowp, %wfp, %ga; @%q1 ld.global.v4.u32 {%mx, %t2, %t3, %t4}, [%rowp]; mul.wide.s32 %ga, %t0, 8; add.s64 %rowp, %wmp, %ga;\n" \
    "  @%q1 ld.global.v2.f32 {%f0, %f1}, [%rowp];\n" \
    "  shfl.sync.bfly.b32 %t0, %t3, 16, 0x1f, 0xffffffff; min.u32 %t3, %t3, %t0; shfl.sync.bfly.b32 %t0, %t3, 8, 0x1f, 0xffffffff; min.u32 %t3, %t3, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %t3, 4, 0x1f, 0xffffffff; min.u32 %t3, %t3, %t0; shfl.sync.bfly.b32 %t0, %t3, 2, 0x1f, 0xffffffff; min.u32 %t3, %t3, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %t3, 1, 0x1f, 0xffffffff; min.u32 %t3, %t3, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %mx, 16, 0x1f, 0xffffffff; max.u32 %t1, %mx, %t0; shfl.sync.bfly.b32 %t0, %t1, 8, 0x1f, 0xffffffff; max.u32 %t1, %t1, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %t1, 4, 0x1f, 0xffffffff; max.u32 %t1, %t1, %t0; shfl.sync.bfly.b32 %t0, %t1, 2, 0x1f, 0xffffffff; max.u32 %t1, %t1, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %t1, 1, 0x1f, 0xffffffff; max.u32 %mx, %t1, %t0;\n" \
    /* M = +-inf / NaN: every q is 0 (Z = 0), tp4 takes the first index of the max */ \
    "  setp.gt.u32 %fin, %mx, 0x007FFFFF; setp.lt.u32 %q2, %mx, 0xFF800000; and.pred %fin, %fin, %q2;\n" \
    SMP_UNKEY("%fM", "%mx") \
    "  sub.rn.f32 %f0, %f0, %fM; mul.rn.f32 %f0, %f0, %cexp; ex2.approx.ftz.f32 %f0, %f0; mul.rn.f32 %f1, %f1, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %f1, 16, 0x1f, 0xffffffff; add.rn.f32 %f1, %f1, %f0; shfl.sync.bfly.b32 %f0, %f1, 8, 0x1f, 0xffffffff; add.rn.f32 %f1, %f1, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %f1, 4, 0x1f, 0xffffffff; add.rn.f32 %f1, %f1, %f0; shfl.sync.bfly.b32 %f0, %f1, 2, 0x1f, 0xffffffff; add.rn.f32 %f1, %f1, %f0;\n" \
    "  shfl.sync.bfly.b32 %f0, %f1, 1, 0x1f, 0xffffffff; add.rn.f32 %f1, %f1, %f0;\n" \
    /* bucket range [d0, 0]: the elements below d0 hold <= V 2^d0 <= (1 - p) Z / 8 of the mass, so the
     * cut never falls into the catch-all (if it did, the row would overflow to the general kernel),
     * and d0 is below d(T) (T: the smallest chunk bound from tp1), so >= 128 elements sit above the
     * catch-all and the top-128 bucket is a real one unless d0 hits its floor (masked rows) */ \
    "  mov.f32 %f2, 0f3F800000; sub.rn.f32 %f2, %f2, %topp; mul.rn.f32 %f1, %f1, %f2; cvt.rn.f32.s32 %f2, %V; mul.rn.f32 %f2, %f2, 0f41000000;\n" \
    "  div.rn.f32 %f1, %f1, %f2; lg2.approx.f32 %f1, %f1;\n" SMP_UNKEY("%f2", "%t3") \
    "  sub.rn.f32 %f2, %f2, %fM; mul.rn.f32 %f2, %f2, %cexp; fma.rn.f32 %f2, %f2, 0f3F8147AE, 0fBC23D70A; min.f32 %f1, %f1, %f2;\n" \
    "  max.f32 %f1, %f1, 0fC4FA0000; min.f32 %f1, %f1, 0fBF800000; neg.f32 %f1, %f1;\n" \
    "  div.rn.f32 %fS, 0f437F0000, %f1;\n" \
    "  setp.eq.u32 %q1, %tx, 0; mov.u32 %t0, 0; @%q1 st.shared.u32 [s_tv+4], %t0;\n" \
    "  @!%fin bra TP2_ARRIVE;\n" \
    "  shl.b32 %t0, %tx, 3; add.u32 %t0, %ahist, %t0; mov.u32 %t1, 0; st.shared.v2.u32 [%t0], {%t1, %t1};\n" \
    "  barrier.sync 0;\n" \
    "  mul.lo.s32 %s0, %cx, %L2; sub.s32 %n, %V, %s0; min.s32 %n, %n, %L2; add.s32 %nv, %n, 255; sub.s32 %nv, %nv, %tx; shr.s32 %nv, %nv, 8;\n" \
    "  mul.wide.s32 %rowc, %by, %V; cvt.s64.s32 %ga, %s0; add.s64 %rowc, %rowc, %ga; mul.lo.s64 %rowc, %rowc, " EB "; add.s64 %rowc, %xp, %rowc;\n" \
    "  mad.lo.s32 %t0, %by, %C2, %cx; mul.lo.s32 %t0, %t0, %L2; mul.wide.s32 %ga, %t0, 2; add.s64 %srtc, %srp, %ga; mov.u32 %c0, 0; mov.u64 %m0, 0;\n" \
    /* every load of the thread (element tx + 256 j, j < 32: L2 <= 8192) in flight, then the elements */ \
    SMP_TP1_ALL(SMP_TP1_G0, SMP_TP1_G1, SMP_TP1_G2, SMP_TP1_G3, SMP_TP1_LD, EB, LDRAW, "TP2_LE") \
    SMP_TP1_ALL(SMP_TP1_G0, SMP_TP1_G1, SMP_TP1_G2, SMP_TP1_G3, SMP_TP2_ELJ, CONV, _, "TP2_EE") \
    "  barrier.sync 0;\n" \
    /* thread tx <-> bucket 255 - tx: this chunk's mass at or above it -> cum, counts / masses -> row histogram */ \
    "  mov.u32 %t0, 255; sub.u32 %t0, %t0, %tx; shl.b32 %t1, %t0, 2; add.u32 %t1, %ahist, %t1; ld.shared.u32 %t2, [%t1]; ld.shared.u32 %t3, [%t1+1024];\n" \
    "  shr.u32 %cb, %t3, 16; and.b32 %t3, %t3, 65535; mov.b64 %mb, {%t2, %t3}; mov.u64 %im, %mb; mov.u32 %ic, %cb;\n" \
    SMP_TP_SCAN64("%im", "%Zm") SMP_TP_SCAN32("%ic", "%Zc") \
    /* bucket b's elements go to [count above b, count at or above b) of the chunk's order */ \
    "  sub.u32 %t2, %ic, %cb; st.shared.u32 [%t1], %t2; setp.eq.u32 %q1, %t0, 1; @%q1 st.shared.u32 [s_tv+8], %ic;\n" \
    "  mad.lo.s32 %t4, %by, %C2, %cx; shl.b32 %t4, %t4, 8; add.s32 %t4, %t4, %t0; mul.wide.s32 %ga, %t4, 8; add.s64 %ga, %cup, %ga; st.global.u64 [%ga], %im;\n" \
    "  mul.wide.s32 %ga, %t4, 4; add.s64 %ga, %ccp, %ga; st.global.u32 [%ga], %ic;\n" \
    "  shl.b32 %t4, %by, 8; add.s32 %t4, %t4, %t0; mul.wide.s32 %ga, %t4, 4; add.s64 %ga, %hcp, %ga; setp.ne.u32 %q1, %cb, 0; @%q1 red.global.add.u32 [%ga], %cb;\n" \
    "  mul.wide.s32 %ga, %t4, 8; add.s64 %ga, %hmp, %ga; setp.ne.u64 %q1, %mb, 0; @%q1 red.global.add.u64 [%ga], %mb;\n" \
    "  shfl.sync.bfly.b32 %t0, %c0, 16, 0x1f, 0xffffffff; add.u32 %c0, %c0, %t0; shfl.sync.bfly.b32 %t0, %c0, 8, 0x1f, 0xffffffff; add.u32 %c0, %c0, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %c0, 4, 0x1f, 0xffffffff; add.u32 %c0, %c0, %t0; shfl.sync.bfly.b32 %t0, %c0, 2, 0x1f, 0xffffffff; add.u32 %c0, %c0, %t0;\n" \
    "  shfl.sync.bfly.b32 %t0, %c0, 1, 0x1f, 0xffffffff; add.u32 %c0, %c0, %t0;\n" \
    SMP_U64ADD_BFLY("%m0", "16") SMP_U64ADD_BFLY("%m0", "8") SMP_U64ADD_BFLY("%m0", "4") SMP_U64ADD_BFLY("%m0", "2") SMP_U64ADD_BFLY("%m0", "1") \
    "  mul.wide.s32 %ga, %by, 1024; add.s64 %rowp, %hcp, %ga; mul.wide.s32 %ga, %by, 2048; add.s64 %ga, %hmp, %ga;\n" \
    "  setp.eq.u32 %q1, %ln, 0; setp.ne.u32 %q2, %c0, 0; and.pred %q2, %q2, %q1; @%q2 red.global.add.u32 [%rowp], %c0;\n" \
    "  setp.ne.u64 %q2, %m0, 0; and.pred %q2, %q2, %q1; @%q2 red.global.add.u64 [%ga], %m0;\n" \
    "  barrier.sync 0;\n" \
    SMP_TP1_ALL(SMP_TP1_G0, SMP_TP1_G1, SMP_TP1_G2, SMP_TP1_G3, SMP_TP2_SRT, _, _, "TP2_SE") \
    "  barrier.sync 0; ld.shared.u32 %t9, [s_tv+8]; mov.u32 %t10, %tx;\n" \
    "TP2_CP:\n" \
    "  setp.ge.u32 %q1, %t10, %t9; @%q1 bra TP2_ARRIVE; shl.b32 %t1, %t10, 1; add.u32 %t1, %asrt, %t1; ld.shared.u16 %hb, [%t1];\n" \
    "  mul.wide.u32 %ga, %t10, 2; add.s64 %ga, %srtc, %ga; st.global.u16 [%ga], %hb; add.u32 %t10, %t10, 256; bra.uni TP2_CP;\n" \
    "TP2_ARRIVE:\n" \
    "  membar.gl; barrier.sync 0;\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TP2_ARR;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ga, %cp, %ga; atom.global.add.u32 %t0, [%ga], 1; add.s32 %t1, %C2, -1;\n" \
    "  setp.eq.u32 %q1, %t0, %t1; selp.u32 %t0, 1, 0, %q1; st.shared.u32 [s_tv], %t0; mov.u32 %t1, 0; @%q1 st.global.u32 [%ga], %t1;\n" \
    "TP2_ARR:\n" \
    "  barrier.sync 0; ld.shared.u32 %t0, [s_tv]; setp.eq.u32 %q0, %t0, 0; @%q0 bra TP2_X;\n" \
    "  membar.gl; mul.wide.s32 %ga, %by, 64; add.s64 %plp, %plp, %ga;\n" \
    "  @%fin bra TP2_PLAN;\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TP2_X; mov.u64 %gq, 0; mov.u32 %t0, 0;\n" \
    "  st.global.u64 [%plp], %gq; st.global.u32 [%plp+36], %mx; st.global.u32 [%plp+40], %t0; bra.uni TP2_X;\n" \
    /* last CTA: thread tx <-> bucket 255 - tx of the row histogram (re-zeroed after the read) */ \
    "TP2_PLAN:\n" \
    "  mov.u32 %t0, 255; sub.u32 %t0, %t0, %tx; shl.b32 %t4, %by, 8; add.s32 %t4, %t4, %t0;\n" \
    "  mul.wide.s32 %ga, %t4, 4; add.s64 %rowp, %hcp, %ga; mul.wide.s32 %ga, %t4, 8; add.s64 %ga, %hmp, %ga;\n" \
    "  ld.global.cg.u32 %cb, [%rowp]; ld.global.cg.u64 %mb, [%ga]; mov.u32 %t1, 0; mov.u64 %gq, 0; st.global.u32 [%rowp], %t1; st.global.u64 [%ga], %gq;\n" \
    "  mov.u32 %ic, %cb; mov.u64 %im, %mb;\n" \
    SMP_TP_SCAN32("%ic", "%Zc") SMP_TP_SCAN64("%im", "%Zm") \
    "  sub.u32 %ic, %ic, %cb; sub.u64 %im, %im, %mb;\n" \
    "  cvt.rn.f64.u64 %d0, %Zm; cvt.f64.f32 %d1, %topp; mul.rn.f64 %thr, %d0, %d1;\n" \
    /* the cut bucket: lowest non-empty bucket with f64(mass above) < thr (the highest such thread) */ \
    "  setp.ne.u32 %q1, %cb, 0; cvt.rn.f64.u64 %d0, %im; setp.lt.f64 %q2, %d0, %thr; and.pred %q1, %q1, %q2;\n" \
    "  add.u32 %t5, %tx, 1; @%q1 red.shared.max.u32 [s_tv+4], %t5;\n" \
    /* the bucket holding the 128th largest key */ \
    "  setp.lt.u32 %q1, %ic, 128; add.u32 %t6, %ic, %cb; setp.ge.u32 %q2, %t6, 128; and.pred %q1, %q1, %q2; @%q1 st.global.u32 [%plp+32], %t0;\n" \
    "  barrier.sync 0; ld.shared.u32 %t6, [s_tv+4]; setp.eq.u32 %q1, %t6, %t5;\n" \
    "  @%q1 st.global.u64 [%plp+16], %im; @%q1 st.global.v2.u32 [%plp+24], {%t0, %cb};\n" \
    "  setp.ne.u32 %q1, %tx, 0; @%q1 bra TP2_X;\n" \
    "  st.global.u64 [%plp], %Zm; st.global.f64 [%plp+8], %thr; st.global.u32 [%plp+36], %mx; mov.u32 %t7, 1; st.global.u32 [%plp+40], %t7;\n" \
    "  st.global.f32 [%plp+44], %fS; setp.eq.u32 %q2, %t6, 0; mov.u32 %t7, 0xFFFFFFFF; mov.u32 %t8, 0; @%q2 st.global.v2.u32 [%plp+24], {%t8, %t7};\n" \
    "TP2_X: ret;\n" \
    "}\n"

/* general-path rescan: 8 elements per batch at %gi + J (valid while < %ge1), loads first */
#define SMP_TP_RL(J, EB, LDRAW) \
    "  add.s32 %gt0, %gi, " #J "; setp.lt.s32 %gq5, %gt0, %ge1; mul.wide.s32 %ga, %gt0, " EB "; add.s64 %ga, %rowp, %ga;\n" \
    "  @%gq5 " LDRAW("%v" #J, "%ga", "%hv" #J)
/* element J of the batch: key %gt5, %gq1 = key > v*, %gq2 = tie with v*, q of the keys above v* in %gq */
#define SMP_TP_RE(J, CONV) \
    "  add.s32 %gt0, %gi, " #J "; setp.lt.s32 %gq5, %gt0, %ge1;\n" CONV("%v" #J, "%hv" #J, "%gt4") SMP_KEY("%gt5", "%v" #J) \
    "  setp.gt.u32 %gq1, %gt5, %gTF; and.pred %gq1, %gq1, %gq5; setp.eq.u32 %gq2, %gt5, %gTF; and.pred %gq2, %gq2, %gq5; mov.u64 %gq, 0;\n" \
    SMP_GQP("%gq1", "%gq", "%v" #J)
/* pass A element J: mass above v* -> %gmJ, tie bit J -> %gtm; pass B walks them in index order */
#define SMP_TP_RA(J, BIT, CONV) \
    SMP_TP_RE(J, CONV) "  @%gq2 add.u32 %gt3, %gt3, 1; @%gq2 or.b32 %gtm, %gtm, " BIT "; add.u64 %gu0, %gu0, %gq; mov.u64 %gm" #J ", %gq;\n"
#define SMP_TP_RB(J, BIT, U) \
    "  and.b32 %gt4, %gtm, " BIT "; setp.ne.u32 %gq2, %gt4, 0; mov.u64 %gq, %gm" #J ";\n" \
    "  setp.lt.u32 %gq3, %gt6, %grF; not.pred %gq4, %gtr; or.pred %gq3, %gq3, %gq4; and.pred %gq3, %gq3, %gq2; @%gq3 mov.u64 %gq, %qF;\n" \
    "  @%gq2 add.u32 %gt6, %gt6, 1; add.u64 %gu3, %gu2, %gq; setp.ne.u64 %gq1, %gq, 0; setp.gt.u64 %gq4, %gu3, %gu4; and.pred %gq1, %gq1, %gq4;\n" \
    "  @%gq1 add.s32 %gt0, %ge0, " #J "; @%gq1 bra TPG_HIT; mov.u64 %gu2, %gu3;\n"
#define SMP_TP_R8(M, A, B) M(0, A, B) M(1, A, B) M(2, A, B) M(3, A, B) M(4, A, B) M(5, A, B) M(6, A, B) M(7, A, B)
#define SMP_TP_E8(M, A) M(0, "1", A) M(1, "2", A) M(2, "4", A) M(3, "8", A) M(4, "16", A) M(5, "32", A) M(6, "64", A) M(7, "128", A)
/* candidate merge for <= 256 candidates: rank (key desc, id asc) by counting, 4 per step */
#define SMP_TP_RK(KJ, IJ) \
    "  setp.gt.u32 %q2, " KJ ", %myk; setp.eq.u32 %q3, " KJ ", %myk; setp.lt.u32 %q4, " IJ ", %myi; and.pred %q3, %q3, %q4; or.pred %q2, %q2, %q3;\n" \
    "  @%q2 add.u32 %rank, %rank, 1;\n"

/* tp4 gather: position P of a list whose per-chunk inclusive counts sit in shared array A (C2 <= 256
 * entries): chunk %gt1 = the first with A[chunk] > P (binary search), %gt2 = P - (count before it). */
#define SMP_TP4_FIND(P, A) \
    "  mov.u32 %gt1, 0; mov.u32 %gt2, 256;\n" \
    "TPF_" A "_L:\n" \
    "  setp.ge.u32 %gq1, %gt1, %gt2; @%gq1 bra TPF_" A "_E; add.u32 %gt3, %gt1, %gt2; shr.u32 %gt3, %gt3, 1; shl.b32 %gt4, %gt3, 2;\n" \
    "  add.u32 %gt4, %gt4, %a" A "; ld.shared.u32 %gt4, [%gt4]; setp.gt.u32 %gq1, %gt4, " P "; @%gq1 mov.u32 %gt2, %gt3; add.u32 %gt3, %gt3, 1;\n" \
    "  @!%gq1 mov.u32 %gt1, %gt3; bra.uni TPF_" A "_L;\n" \
    "TPF_" A "_E:\n" \
    "  mov.u32 %gt2, " P "; setp.eq.u32 %gq1, %gt1, 0; @%gq1 bra TPF_" A "_Z; shl.b32 %gt4, %gt1, 2; add.u32 %gt4, %gt4, %a" A ";\n" \
    "  ld.shared.u32 %gt4, [%gt4+-4]; sub.u32 %gt2, %gt2, %gt4;\n" \
    "TPF_" A "_Z:\n"
/* block (1024 threads) inclusive scans over the 32 warps: u32 totals in s_red[32], u64 in s_g64[8 + w] */
#define SMP_TP4_SCAN32(R, T, LB) \
    "  shfl.sync.up.b32 %gt10|%gq4, " R ", 1, 0, 0xffffffff; @%gq4 add.u32 " R ", " R ", %gt10; shfl.sync.up.b32 %gt10|%gq4, " R ", 2, 0, 0xffffffff;\n" \
    "  @%gq4 add.u32 " R ", " R ", %gt10; shfl.sync.up.b32 %gt10|%gq4, " R ", 4, 0, 0xffffffff; @%gq4 add.u32 " R ", " R ", %gt10;\n" \
    "  shfl.sync.up.b32 %gt10|%gq4, " R ", 8, 0, 0xffffffff; @%gq4 add.u32 " R ", " R ", %gt10; shfl.sync.up.b32 %gt10|%gq4, " R ", 16, 0, 0xffffffff;\n" \
    "  @%gq4 add.u32 " R ", " R ", %gt10; setp.eq.u32 %gq4, %ln, 31; shl.b32 %gt11, %wp, 2; add.u32 %gt11, %ared, %gt11; @%gq4 st.shared.u32 [%gt11], " R ";\n" \
    "  barrier.sync 0; mov.u32 " T ", 0; mov.u32 %gt11, 0;\n" \
    LB ":\n" \
    "  shl.b32 %gt10, %gt11, 2; add.u32 %gt10, %gt10, %ared; ld.shared.u32 %gt10, [%gt10]; add.u32 " T ", " T ", %gt10; setp.lt.u32 %gq4, %gt11, %wp;\n" \
    "  @%gq4 add.u32 " R ", " R ", %gt10; add.u32 %gt11, %gt11, 1; setp.lt.u32 %gq4, %gt11, 32; @%gq4 bra.uni " LB ";\n" \
    "  barrier.sync 0;\n"
#define SMP_TP4_SCAN64(R, T, LB) \
    SMP_U64SCAN_UP(R, "1") SMP_U64SCAN_UP(R, "2") SMP_U64SCAN_UP(R, "4") SMP_U64SCAN_UP(R, "8") SMP_U64SCAN_UP(R, "16") \
    "  setp.eq.u32 %gq4, %ln, 31; shl.b32 %gt11, %wp, 3; add.u32 %gt11, %ag64, %gt11; @%gq4 st.shared.u64 [%gt11+64], " R ";\n" \
    "  barrier.sync 0; mov.u64 " T ", 0; mov.u32 %gt11, 0;\n" \
    LB ":\n" \
    "  shl.b32 %gt10, %gt11, 3; add.u32 %gt10, %gt10, %ag64; ld.shared.u64 %gu3, [%gt10+64]; add.u64 " T ", " T ", %gu3; setp.lt.u32 %gq4, %gt11, %wp;\n" \
    "  @%gq4 add.u64 " R ", " R ", %gu3; add.u32 %gt11, %gt11, 1; setp.lt.u32 %gq4, %gt11, 32; @%gq4 bra.uni " LB ";\n" \
    "  barrier.sync 0;\n"
/* global radix pass element (overflowing top-128 candidates, bucket >= bT): key %rk / rev %rv of row
 * element %ri, %rq3 = candidate */
/* 8 row elements per step (%ri + 1024 j), loads first */
#define SMP_TP4_GL(J, OFF, EB, LDRAW) \
    "  add.s32 %rt0, %ri, " OFF "; setp.lt.s32 %rq3, %rt0, %V; mul.wide.s32 %ga, %rt0, " EB "; add.s64 %ta, %rowp, %ga; @%rq3 " LDRAW("%v" #J, "%ta", "%hv" #J)
#define SMP_TP4_GREL(J, OFF, CONV) \
    "  add.s32 %rt2, %ri, " OFF "; setp.lt.s32 %rq3, %rt2, %V;\n" CONV("%v" #J, "%hv" #J, "%rt1") \
    "  sub.rn.f32 %f5, %v" #J ", %gM; mul.rn.f32 %f5, %f5, %cexp;\n" \
    SMP_TP_BKT("%f5", "%rt0") "  setp.ge.s32 %rq0, %rt0, %pbT; and.pred %rq3, %rq3, %rq0;\n" SMP_KEY("%rk", "%v" #J) "  sub.s32 %rv, %Vm1, %rt2;\n"
#define SMP_TP4_GH(J, OFF, CONV, U) SMP_TP4_GREL(J, OFF, CONV) \
    "  and.b32 %rt6, %rk, %rmh; setp.eq.u32 %rq1, %rt6, %rph; and.b32 %rt7, %rv, %rml; setp.eq.u32 %rq2, %rt7, %rpl; and.pred %rq1, %rq1, %rq2;\n" \
    "  and.pred %rq1, %rq1, %rq3; selp.b32 %rt8, %rk, %rv, %rpk; shr.b32 %rt8, %rt8, %rsh; and.b32 %rt8, %rt8, 255;\n" \
    "  shl.b32 %rt8, %rt8, 2; add.u32 %rt8, %ahist, %rt8; @%rq1 red.shared.add.u32 [%rt8], 1;\n"
#define SMP_TP4_GE(J, OFF, CONV, U) SMP_TP4_GREL(J, OFF, CONV) \
    "  setp.gt.u32 %q1, %rk, %cph; setp.eq.u32 %q2, %rk, %cph; setp.ge.u32 %q3, %rv, %cpl; and.pred %q2, %q2, %q3; or.pred %q1, %q1, %q2;\n" \
    "  and.pred %q1, %q1, %rq3; @%q1 atom.shared.add.u32 %pos, [%avar+16], 1; shl.b32 %t9, %pos, 2;\n" \
    "  add.u32 %t10, %ask, %t9; @%q1 st.shared.u32 [%t10], %rk; add.u32 %t10, %asi, %t9; @%q1 st.shared.u32 [%t10], %rt2;\n"
#define SMP_TP4_G8(M, A, B) M(0, "0", A, B) M(1, "1024", A, B) M(2, "2048", A, B) M(3, "3072", A, B) \
    M(4, "4096", A, B) M(5, "5120", A, B) M(6, "6144", A, B) M(7, "7168", A, B)

#define SMP_PTX_TP4(SUF, EB, LDRAW, CONV) \
    ".visible .entry alien_sample_tp4_" SUF "(\n" \
    "  .param .u64 p_x, .param .u64 p_out, .param .u64 p_step, .param .u64 p_wms, .param .u64 p_done, .param .u64 p_flag,\n" \
    "  .param .u64 p_probs, .param .u64 p_ids, .param .s32 p_V, .param .s32 p_C, .param .s32 p_K, .param .f32 p_topp,\n" \
    "  .param .f32 p_cexp, .param .u32 p_seedlo, .param .u32 p_seedhi, .param .s32 p_B, .param .u64 p_wkf, .param .u64 p_plan,\n" \
    "  .param .u64 p_srt, .param .u64 p_cc, .param .u64 p_cum, .param .s32 p_L2, .param .s32 p_C2\n" \
    ") .maxntid 1024, 1, 1 {\n" \
    "  .reg .pred %q<8>; .reg .b16 %h<4>, %hv<8>; .reg .f32 %f<8>, %v<8>; .reg .b32 %t<16>, %k<4>;\n" \
    "  .reg .b64 %xp, %op, %sp, %wmp, %dp, %fp, %pp, %ip, %rowp, %ga, %ta, %tb, %stp;\n" \
    "  .reg .b32 %V, %L, %C, %K, %mode, %seedlo, %seedhi, %adv, %B, %by, %tx, %ln, %wp, %acn, %abn, %ach;\n" \
    "  .reg .b32 %s0, %n, %cph, %cpl, %pos, %Nc, %Vm1, %nk, %rank, %myk, %myi, %res, %nb;\n" \
    "  .reg .b32 %abuf, %ahist, %avar, %ask, %asi, %aok, %aoi, %ae, %aS, %ared, %aci, %ack, %ali, %alk;\n" \
    "  .reg .f32 %topp, %cexp, %fM, %fe, %fi, %fz, %fZ, %fthr, %fu, %ftg, %fs;\n" \
    SMP_KEYREGS SMP_PHILOX_REGS SMP_DIGIT_REGS SMP_RADIX_REGS SMP_SADD64_REGS \
    "  .reg .b64 %wfp, %plp, %srp, %ccp, %cup, %pA1, %gq, %gw64, %gu0, %gu1, %gu2, %gu3, %gu4, %gA, %gZ, %qF, %gb;\n" \
    "  .reg .b64 %gm<8>; .reg .b32 %pb1, %pn1, %pbT, %pmx, %pfin, %gt<12>, %gw<4>, %gTF, %grF, %gall, %gi, %gE, %ge0, %ge1, %L2, %C2;\n" \
    "  .reg .b32 %amass, %amassh, %ag64, %gtm; .reg .f32 %gM, %gf, %gx0, %fS, %fb; .reg .f64 %gthr, %gd0, %gd1;\n" \
    "  .reg .pred %gq<8>, %gtr, %gqT, %gqB;\n" \
    "  .shared .align 16 .b32 s_lk[" SMP_TP_CB_S "]; .shared .align 16 .b32 s_li[" SMP_TP_CB_S "];\n" \
    "  .shared .align 16 .b32 s_ck[1024]; .shared .align 16 .b32 s_ci[1024]; .shared .align 4 .b32 s_hist[256]; .shared .align 4 .b32 s_var[32];\n" \
    "  .shared .align 4 .b32 s_sk[128]; .shared .align 4 .b32 s_si[128]; .shared .align 4 .b32 s_ok[128];\n" \
    "  .shared .align 4 .b32 s_oi[128]; .shared .align 4 .f32 s_e[128]; .shared .align 4 .f32 s_S[256];\n" \
    "  .shared .align 16 .b32 s_red[32]; .shared .align 8 .b64 s_g64[40]; .shared .align 8 .f32 s_wms[32]; .shared .align 4 .b32 s_chi[256];\n" \
    "  ld.param.u64 %xp, [p_x]; ld.param.u64 %op, [p_out]; ld.param.u64 %sp, [p_step]; ld.param.u64 %wmp, [p_wms];\n" \
    "  ld.param.u64 %dp, [p_done]; ld.param.u64 %fp, [p_flag]; ld.param.u64 %pp, [p_probs]; ld.param.u64 %ip, [p_ids];\n" \
    "  ld.param.s32 %V, [p_V]; ld.param.s32 %C, [p_C]; ld.param.s32 %K, [p_K]; ld.param.f32 %topp, [p_topp]; ld.param.f32 %cexp, [p_cexp];\n" \
    "  ld.param.u32 %seedlo, [p_seedlo]; ld.param.u32 %seedhi, [p_seedhi]; ld.param.s32 %B, [p_B];\n" \
    "  ld.param.u64 %wfp, [p_wkf]; ld.param.u64 %plp, [p_plan]; ld.param.u64 %srp, [p_srt]; ld.param.u64 %ccp, [p_cc]; ld.param.u64 %cup, [p_cum];\n" \
    "  ld.param.s32 %L2, [p_L2]; ld.param.s32 %C2, [p_C2];\n" \
    /* the mode-1 tail runs as in the chunked kernel (mode 1, no step advance: the general kernel does it) */ \
    "  mov.u32 %mode, 1; mov.u32 %adv, 0; mov.u32 %L, 0; mov.u32 %s0, 0; mov.u32 %n, 0;\n" \
    "  mov.u32 %by, %ctaid.x; mov.u32 %tx, %tid.x; and.b32 %ln, %tx, 31; shr.u32 %wp, %tx, 5;\n" \
    "  mov.u32 %acn, s_hist; mov.u32 %abn, s_S; mov.u32 %ach, s_chi;\n" \
    "  mov.u32 %abuf, s_ck; mov.u32 %ack, s_ck; mov.u32 %aci, s_ci; mov.u32 %alk, s_lk; mov.u32 %ali, s_li; mov.u32 %ahist, s_hist;\n" \
    "  mov.u32 %avar, s_var; mov.u32 %ask, s_sk; mov.u32 %asi, s_si; mov.u32 %aok, s_ok; mov.u32 %aoi, s_oi; mov.u32 %ae, s_e;\n" \
    "  mov.u32 %aS, s_S; mov.u32 %ared, s_red; mov.u32 %ag64, s_g64; setp.eq.u32 %gqT, %tx, %tx; mov.b32 %gall, 0xFFFFFFFF;\n" \
    "  mul.wide.s32 %rowp, %by, %V; mul.lo.s64 %rowp, %rowp, " EB "; add.s64 %rowp, %xp, %rowp;\n" \
    "  min.s32 %rsK, %K, %V; add.s32 %Vm1, %V, -1;\n" \
    "  mul.wide.s32 %ga, %by, 64; add.s64 %ta, %plp, %ga; ld.global.u64 %pA1, [%ta+16]; ld.global.f64 %gthr, [%ta+8];\n" \
    "  ld.global.v2.u32 {%pb1, %pn1}, [%ta+24]; ld.global.v2.u32 {%pbT, %pmx}, [%ta+32]; ld.global.v2.u32 {%pfin, %t0}, [%ta+40];\n" \
    "  mov.b32 %fS, %t0;\n" SMP_UNKEY("%gM", "%pmx") "  setp.le.u32 %gqB, %pn1, " SMP_TP_CB_S ";\n" \
    /* the mode-1 normaliser's chunk terms exp2((max_c - x_0) * cexp) * sum_c (x_0 = the row max), one
     * per thread into s_wms; the tail adds them in chunk order exactly like the chunked kernel */ \
    "  setp.lt.s32 %q1, %tx, %C; mad.lo.s32 %t0, %by, %C, %tx; mul.wide.s32 %ga, %t0, 8; add.s64 %ta, %wmp, %ga; @%q1 ld.global.v2.f32 {%f0, %f1}, [%ta];\n" \
    "  sub.rn.f32 %f0, %f0, %gM; mul.rn.f32 %f0, %f0, %cexp; ex2.approx.ftz.f32 %f0, %f0; mul.rn.f32 %f0, %f0, %f1;\n" \
    "  shl.b32 %t1, %tx, 2; mov.u32 %t2, s_wms; add.u32 %t1, %t1, %t2; @%q1 st.shared.f32 [%t1], %f0;\n" \
    "  setp.eq.u32 %q0, %pfin, 0; @%q0 bra TP_Z0;\n" \
    /* ---- per tp2 chunk (thread tx < C2): its candidates (buckets >= bT: the first cumcnt[bT] entries of
     * its bucket-descending index order) and cut-bucket elements ([cumcnt[b1 + 1], cumcnt[b1])); inclusive
     * prefixes over the chunks -> s_hist / s_S, cut-bucket start -> s_chi. bT = 0 (the top-128 reaches
     * the catch-all, which is not indexed) takes the streamed radix select. */ \
    "  setp.lt.s32 %gq1, %tx, %C2; mov.u32 %gt5, 0; mov.u32 %gt6, 0; mov.u32 %gt7, 0; mad.lo.s32 %gt0, %by, %C2, %tx; shl.b32 %gt0, %gt0, 8;\n" \
    "  add.s32 %gt1, %gt0, %pbT; mul.wide.s32 %ga, %gt1, 4; add.s64 %ta, %ccp, %ga; setp.ne.u32 %gq2, %pbT, 0; and.pred %gq2, %gq2, %gq1;\n" \
    "  @%gq2 ld.global.u32 %gt5, [%ta]; add.s32 %gt1, %gt0, %pb1; mul.wide.s32 %ga, %gt1, 4; add.s64 %ta, %ccp, %ga; and.pred %gq3, %gq1, %gqB;\n" \
    "  @%gq3 ld.global.u32 %gt6, [%ta]; setp.lt.u32 %gq2, %pb1, 255; and.pred %gq2, %gq2, %gq3; @%gq2 ld.global.u32 %gt7, [%ta+4];\n" \
    "  sub.u32 %gt6, %gt6, %gt7; shl.b32 %gt8, %tx, 2; add.u32 %gt9, %ach, %gt8; @%gq1 st.shared.u32 [%gt9], %gt7;\n" \
    SMP_TP_SCAN32("%gt5", "%Nc") SMP_TP_SCAN32("%gt6", "%nb") \
    "  setp.lt.u32 %gq1, %tx, 256; add.u32 %gt9, %acn, %gt8; @%gq1 st.shared.u32 [%gt9], %gt5; add.u32 %gt9, %abn, %gt8; @%gq1 st.shared.u32 [%gt9], %gt6;\n" \
    "  setp.eq.u32 %q0, %pbT, 0; selp.u32 %Nc, 0xFFFFFFFF, %Nc, %q0;\n" \
    "  barrier.sync 0; mov.u32 %t11, %tx;\n" \
    /* cut-bucket elements: (key, index) -> s_lk / s_li */ \
    "TP4_LK:\n" \
    "  setp.ge.u32 %q0, %t11, %nb; @%q0 bra TP4_LKE;\n" \
    SMP_TP4_FIND("%t11", "bn") \
    "  shl.b32 %gt4, %gt1, 2; add.u32 %gt4, %gt4, %ach; ld.shared.u32 %gt4, [%gt4]; add.u32 %gt2, %gt2, %gt4; mad.lo.s32 %gt3, %by, %C2, %gt1;\n" \
    "  mul.lo.s32 %gt4, %gt3, %L2; add.s32 %gt4, %gt4, %gt2; mul.wide.s32 %ga, %gt4, 2; add.s64 %ta, %srp, %ga; ld.global.u16 %h0, [%ta];\n" \
    "  cvt.u32.u16 %gt4, %h0; mad.lo.s32 %t1, %gt1, %L2, %gt4; mul.wide.s32 %ga, %t1, " EB "; add.s64 %ta, %rowp, %ga;\n" \
    LDRAW("%f0", "%ta", "%h1") CONV("%f0", "%h1", "%t2") SMP_KEY("%t0", "%f0") \
    "  shl.b32 %t9, %t11, 2; add.u32 %t8, %alk, %t9; st.shared.u32 [%t8], %t0; add.u32 %t8, %ali, %t9; st.shared.u32 [%t8], %t1;\n" \
    "  add.u32 %t11, %t11, 1024; bra.uni TP4_LK;\n" \
    "TP4_LKE:\n" \
    "  setp.gt.u32 %q0, %Nc, 1024; @%q0 bra TP4_GR;\n" \
    /* candidates: (key, index) -> s_ck / s_ci */ \
    "  setp.ge.u32 %q0, %tx, %Nc; @%q0 bra TP4_CKE;\n" \
    SMP_TP4_FIND("%tx", "cn") \
    "  mad.lo.s32 %gt3, %by, %C2, %gt1; mul.lo.s32 %gt4, %gt3, %L2; add.s32 %gt4, %gt4, %gt2; mul.wide.s32 %ga, %gt4, 2; add.s64 %ta, %srp, %ga;\n" \
    "  ld.global.u16 %h0, [%ta]; cvt.u32.u16 %gt4, %h0; mad.lo.s32 %myi, %gt1, %L2, %gt4; mul.wide.s32 %ga, %myi, " EB "; add.s64 %ta, %rowp, %ga;\n" \
    LDRAW("%f0", "%ta", "%h1") CONV("%f0", "%h1", "%t2") SMP_KEY("%myk", "%f0") \
    "  shl.b32 %t9, %tx, 2; add.u32 %t8, %ack, %t9; st.shared.u32 [%t8], %myk; add.u32 %t8, %aci, %t9; st.shared.u32 [%t8], %myi;\n" \
    "TP4_CKE:\n" \
    /* pad the candidates to a multiple of 4 with key 0 (never a real key: it never outranks one) */ \
    "  add.u32 %t0, %Nc, %tx; and.b32 %t1, %Nc, 3; mov.u32 %t2, 4; sub.u32 %t2, %t2, %t1; and.b32 %t2, %t2, 3; setp.lt.u32 %q1, %tx, %t2;\n" \
    "  shl.b32 %t1, %t0, 2; add.u32 %t3, %ack, %t1; add.u32 %t1, %aci, %t1; mov.u32 %t2, 0; mov.u32 %t4, 0xFFFFFFFF;\n" \
    "  @%q1 st.shared.u32 [%t3], %t2; @%q1 st.shared.u32 [%t1], %t4;\n" \
    "  barrier.sync 0;\n" \
    /* exact top-128 by rank counting (key desc, id asc): the final ranking (the tail's rank sort is skipped) */ \
    "  setp.ge.u32 %q0, %tx, %Nc; @%q0 bra TP4_RKE;\n" \
    "  mov.u32 %rank, 0; mov.u32 %t8, 0; add.u32 %t7, %Nc, 3; shl.b32 %t7, %t7, 2; and.b32 %t7, %t7, 0xFFFFFFF0;\n" \
    "TP4_RK:\n" \
    "  setp.ge.u32 %q1, %t8, %t7; @%q1 bra TP4_RKW;\n" \
    "  add.u32 %t9, %ack, %t8; ld.shared.v4.u32 {%t0, %t1, %t2, %t3}, [%t9]; add.u32 %t9, %aci, %t8; ld.shared.v4.u32 {%t4, %t5, %t6, %t10}, [%t9];\n" \
    SMP_TP_RK("%t0", "%t4") SMP_TP_RK("%t1", "%t5") SMP_TP_RK("%t2", "%t6") SMP_TP_RK("%t3", "%t10") \
    "  add.u32 %t8, %t8, 16; bra.uni TP4_RK;\n" \
    "TP4_RKW:\n" \
    "  setp.ge.u32 %q1, %rank, %rsK; @%q1 bra TP4_RKE;\n" \
    "  shl.b32 %t9, %rank, 2; add.u32 %t10, %aok, %t9; st.shared.u32 [%t10], %myk; add.u32 %t10, %aoi, %t9; st.shared.u32 [%t10], %myi;\n" \
    "TP4_RKE:\n" \
    "  bra.uni TK_RSE;\n" \
    /* > 1024 candidates (ties at the top, masked rows): the chunked kernel's radix select of the top-128
     * composites (key desc, rev desc) over the row's candidates, streamed from memory */ \
    "TP4_GR:\n" \
    "  setp.ne.u32 %rq0, %tx, 0; @%rq0 bra TP4_G1;\n" \
    "  mov.u32 %rt0, 0; st.shared.u32 [%avar], %rt0; st.shared.u32 [%avar+4], %rt0; st.shared.u32 [%avar+8], %rsK; st.shared.u32 [%avar+16], %rt0;\n" \
    "  st.shared.u32 [%avar+12], %rt0;\n" \
    "TP4_G1:\n" \
    "  barrier.sync 0; mov.u32 %rp, 0;\n" \
    "TP4_GP:\n" \
    "  ld.shared.u32 %rdn, [%avar+12]; setp.ne.u32 %rq0, %rdn, 0; @%rq0 bra TP4_GPE;\n" \
    "  ld.shared.u32 %rph, [%avar]; ld.shared.u32 %rpl, [%avar+4]; ld.shared.u32 %rkr, [%avar+8];\n" \
    "  setp.lt.u32 %rpk, %rp, 4; shl.b32 %rt0, %rp, 3;\n" \
    "  mov.u32 %rt1, 24; sub.u32 %rt1, %rt1, %rt0; mov.u32 %rt2, 48; sub.u32 %rt2, %rt2, %rt0; selp.b32 %rsh, %rt1, %rt2, %rpk;\n" \
    "  mov.b32 %rt3, 0xFFFFFFFF; mov.u32 %rt1, 32; sub.u32 %rt1, %rt1, %rt0; shl.b32 %rmh, %rt3, %rt1; selp.b32 %rmh, %rmh, %rt3, %rpk;\n" \
    "  mov.u32 %rt2, 56; sub.u32 %rt2, %rt2, %rt0; shl.b32 %rml, %rt3, %rt2; and.b32 %rml, %rml, 0x00FFFFFF; selp.b32 %rml, 0, %rml, %rpk;\n" \
    "  setp.lt.u32 %rq0, %tx, 256; shl.b32 %rt4, %tx, 2; add.u32 %rt4, %ahist, %rt4; mov.u32 %rt0, 0; @%rq0 st.shared.u32 [%rt4], %rt0;\n" \
    "  barrier.sync 0; mov.u32 %ri, %tx;\n" \
    "TP4_GH:\n" \
    "  setp.ge.s32 %rq0, %ri, %V; @%rq0 bra TP4_GHE;\n" \
    SMP_TP4_G8(SMP_TP4_GL, EB, LDRAW) SMP_TP4_G8(SMP_TP4_GH, CONV, _) \
    "  add.s32 %ri, %ri, 8192; bra.uni TP4_GH;\n" \
    "TP4_GHE:\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %rq0, %wp, 0; @%rq0 bra TP4G_DSE;\n" \
    SMP_DIGIT_SELECT("TP4G_") \
    "TP4G_DSE:\n" \
    "  barrier.sync 0; add.u32 %rp, %rp, 1; setp.lt.u32 %rq0, %rp, 7; @%rq0 bra TP4_GP;\n" \
    "TP4_GPE:\n" \
    "  barrier.sync 0; ld.shared.u32 %cph, [%avar]; ld.shared.u32 %cpl, [%avar+4]; mov.u32 %ri, %tx;\n" \
    "TP4_GE:\n" \
    "  setp.ge.s32 %q0, %ri, %V; @%q0 bra TP4_GEE;\n" \
    SMP_TP4_G8(SMP_TP4_GL, EB, LDRAW) SMP_TP4_G8(SMP_TP4_GE, CONV, _) \
    "  add.s32 %ri, %ri, 8192; bra.uni TP4_GE;\n" \
    "TP4_GEE:\n" \
    "  barrier.sync 0; bra.uni TP4_TAIL;\n" \
    /* ---- unresolved row: the general kernel on the cut-bucket list (keys s_lk, ids s_li). Key range
     * first: one key -> v* with the mass above b1; else the 4-pass mass radix select from the first
     * digit the keys differ in (the higher digits are common, their pass would pick that digit).
     * Counts in s_hist, masses as split words in s_ck */ \
    "TP_GEN:\n" \
    "  setp.gt.u32 %q0, %pn1, " SMP_TP_CB_S "; @%q0 bra TP_GFL;\n" \
    "  mov.u32 %amass, %ack; add.u32 %amassh, %ack, 1024;\n" \
    "  setp.eq.u32 %q0, %tx, 0; mov.u32 %t0, 0xFFFFFFFF; mov.u32 %t1, 0; @%q0 st.shared.u32 [%avar+88], %t0; @%q0 st.shared.u32 [%avar+92], %t1;\n" \
    "  barrier.sync 0; mov.u32 %gt0, 0xFFFFFFFF; mov.u32 %gt1, 0; mov.u32 %gi, %tx;\n" \
    "TPG_K:\n" \
    "  setp.ge.u32 %q0, %gi, %pn1; @%q0 bra TPG_KE;\n" \
    "  shl.b32 %gt3, %gi, 2; add.u32 %gt3, %alk, %gt3; ld.shared.u32 %gt3, [%gt3]; min.u32 %gt0, %gt0, %gt3; max.u32 %gt1, %gt1, %gt3;\n" \
    "  add.u32 %gi, %gi, 1024; bra.uni TPG_K;\n" \
    "TPG_KE:\n" \
    "  red.shared.min.u32 [%avar+88], %gt0; red.shared.max.u32 [%avar+92], %gt1;\n" \
    "  barrier.sync 0; ld.shared.u32 %gt0, [%avar+88]; ld.shared.u32 %gt1, [%avar+92];\n" \
    "  mov.u32 %gTF, %gt0; mov.u64 %gA, %pA1; mov.u32 %gt5, %pn1; setp.eq.u32 %q0, %gt0, %gt1; @%q0 bra TPG_V;\n" \
    "  xor.b32 %gt1, %gt0, %gt1; clz.b32 %gt1, %gt1; shr.u32 %rp, %gt1, 3; shl.b32 %gt1, %rp, 3; mov.u32 %gt2, 32; sub.u32 %gt2, %gt2, %gt1;\n" \
    "  shl.b32 %gt2, %gall, %gt2; and.b32 %gt0, %gt0, %gt2;\n" \
    "  setp.eq.u32 %q0, %tx, 0; @%q0 st.shared.u32 [%avar+72], %gt0; @%q0 st.shared.u64 [%ag64], %pA1;\n" \
    "TPG_P:\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %rph, [%avar+72]; shl.b32 %gt0, %rp, 3;\n" \
    "  mov.u32 %rsh, 24; sub.u32 %rsh, %rsh, %gt0; mov.u32 %gt1, 32; sub.u32 %gt1, %gt1, %gt0; shl.b32 %rmh, %gall, %gt1;\n" \
    "  setp.lt.u32 %q1, %tx, 256; mov.u32 %gt0, 0; shl.b32 %gt1, %tx, 2; add.u32 %gt2, %ahist, %gt1; @%q1 st.shared.u32 [%gt2], %gt0;\n" \
    "  add.u32 %gt2, %amass, %gt1; @%q1 st.shared.u32 [%gt2], %gt0; add.u32 %gt2, %amassh, %gt1; @%q1 st.shared.u32 [%gt2], %gt0;\n" \
    "  barrier.sync 0; mov.u32 %gi, %tx;\n" \
    "TPG_H:\n" \
    "  setp.ge.u32 %q0, %gi, %pn1; @%q0 bra TPG_HE;\n" \
    "  shl.b32 %gt3, %gi, 2; add.u32 %gt3, %alk, %gt3; ld.shared.u32 %gt3, [%gt3];\n" \
    "  and.b32 %gt5, %gt3, %rmh; setp.eq.u32 %gq1, %gt5, %rph;\n" \
    "  shr.b32 %gt5, %gt3, %rsh; and.b32 %gt5, %gt5, 255; shl.b32 %gt5, %gt5, 2; add.u32 %gt6, %ahist, %gt5; add.u32 %gt7, %amass, %gt5;\n" \
    "  add.u32 %gt5, %amassh, %gt5; @%gq1 red.shared.add.u32 [%gt6], 1;\n" \
    SMP_UNKEY("%gx0", "%gt3") "  mov.u64 %gq, 0;\n" SMP_GQP("%gq1", "%gq", "%gx0") SMP_SADD64("%gq1", "%gt7", "%gt5", "%gq") \
    "  add.u32 %gi, %gi, 1024; bra.uni TPG_H;\n" \
    "TPG_HE:\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u32 %q0, %wp, 0; @%q0 bra TPG_DSE;\n" \
    /* the general kernel's sweep: lowest non-empty bin with f64(mass above) < thr (else the highest) */ \
    "  shl.b32 %gt0, %ln, 3; mov.u32 %gt1, 248; sub.u32 %gt1, %gt1, %gt0; shl.b32 %gt2, %gt1, 2; add.u32 %gt3, %amass, %gt2; add.u32 %gt9, %amassh, %gt2;\n" \
    "  add.u32 %gt2, %ahist, %gt2;\n" \
    "  ld.shared.u32 %dh0, [%gt2+28]; ld.shared.u32 %dh1, [%gt2+24]; ld.shared.u32 %dh2, [%gt2+20]; ld.shared.u32 %dh3, [%gt2+16];\n" \
    "  ld.shared.u32 %dh4, [%gt2+12]; ld.shared.u32 %dh5, [%gt2+8]; ld.shared.u32 %dh6, [%gt2+4]; ld.shared.u32 %dh7, [%gt2];\n" \
    "  ld.shared.u32 %gt4, [%gt3+28]; ld.shared.u32 %gt5, [%gt9+28]; mov.b64 %gm0, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+24]; ld.shared.u32 %gt5, [%gt9+24]; mov.b64 %gm1, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+20]; ld.shared.u32 %gt5, [%gt9+20]; mov.b64 %gm2, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+16]; ld.shared.u32 %gt5, [%gt9+16]; mov.b64 %gm3, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+12]; ld.shared.u32 %gt5, [%gt9+12]; mov.b64 %gm4, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+8]; ld.shared.u32 %gt5, [%gt9+8]; mov.b64 %gm5, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+4]; ld.shared.u32 %gt5, [%gt9+4]; mov.b64 %gm6, {%gt4, %gt5};\n" \
    "  ld.shared.u32 %gt4, [%gt3+0]; ld.shared.u32 %gt5, [%gt9+0]; mov.b64 %gm7, {%gt4, %gt5};\n" \
    "  add.u64 %gu0, %gm0, %gm1; add.u64 %gu0, %gu0, %gm2; add.u64 %gu0, %gu0, %gm3; add.u64 %gu0, %gu0, %gm4;\n" \
    "  add.u64 %gu0, %gu0, %gm5; add.u64 %gu0, %gu0, %gm6; add.u64 %gu0, %gu0, %gm7; mov.u64 %gu1, %gu0;\n" \
    SMP_U64SCAN_UP("%gu1", "1") SMP_U64SCAN_UP("%gu1", "2") SMP_U64SCAN_UP("%gu1", "4") SMP_U64SCAN_UP("%gu1", "8") SMP_U64SCAN_UP("%gu1", "16") \
    "  ld.shared.u64 %gA, [%ag64]; sub.u64 %gu2, %gu1, %gu0; add.u64 %gu2, %gu2, %gA;\n" \
    "  mov.u32 %gt4, 0; mov.u64 %gu3, 0; mov.u32 %gt5, 0; setp.ne.u32 %gq3, %gt4, %gt4; mov.u32 %gt6, 0; mov.u64 %gu4, 0; mov.u32 %gt7, 0; setp.ne.u32 %gq4, %gt4, %gt4;\n" \
    SMP_G_MSEL("%dh0", "%gm0", "0") SMP_G_MSEL("%dh1", "%gm1", "1") SMP_G_MSEL("%dh2", "%gm2", "2") SMP_G_MSEL("%dh3", "%gm3", "3") \
    SMP_G_MSEL("%dh4", "%gm4", "4") SMP_G_MSEL("%dh5", "%gm5", "5") SMP_G_MSEL("%dh6", "%gm6", "6") SMP_G_MSEL("%dh7", "%gm7", "7") \
    "  vote.sync.ballot.b32 %gt8, %gq3, 0xffffffff; vote.sync.ballot.b32 %gt9, %gq4, 0xffffffff; setp.ne.u32 %gq5, %gt8, 0;\n" \
    "  bfind.u32 %gt10, %gt8; neg.s32 %gt0, %gt9; and.b32 %gt0, %gt0, %gt9; bfind.u32 %gt0, %gt0; selp.b32 %gt10, %gt10, %gt0, %gq5;\n" \
    "  selp.b32 %gt4, %gt4, %gt6, %gq5; selp.b64 %gu3, %gu3, %gu4, %gq5; selp.b32 %gt5, %gt5, %gt7, %gq5; bar.warp.sync 0xffffffff;\n" \
    "  setp.ne.u32 %gq0, %ln, %gt10; @%gq0 bra TPG_DSE;\n" \
    "  add.u32 %gt0, %gt1, 7; sub.u32 %gt0, %gt0, %gt4; shl.b32 %gt0, %gt0, %rsh; or.b32 %gt0, %rph, %gt0;\n" \
    "  st.shared.u32 [%avar+72], %gt0; st.shared.u64 [%ag64], %gu3; st.shared.u32 [%avar+76], %gt5;\n" \
    "TPG_DSE:\n" \
    "  add.u32 %rp, %rp, 1; setp.lt.u32 %q0, %rp, 4; @%q0 bra TPG_P;\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %gTF, [%avar+72]; ld.shared.u64 %gA, [%ag64]; ld.shared.u32 %gt5, [%avar+76];\n" \
    /* kept ties at v*: the general kernel's count */ \
    "TPG_V:\n" \
    SMP_UNKEY("%gf", "%gTF") "  mov.f32 %gx0, %gf; mov.u64 %gu0, 0;\n" SMP_GQP("%gqT", "%gu0", "%gx0") \
    "  cvt.rn.f64.u64 %gd0, %gA; sub.rn.f64 %gd0, %gthr, %gd0; cvt.rn.f64.u64 %gd1, %gu0; div.rn.f64 %gd0, %gd0, %gd1;\n" \
    "  cvt.rpi.u32.f64 %grF, %gd0; max.u32 %grF, %grF, 1; min.u32 %grF, %grF, %gt5; setp.eq.u64 %gq0, %gu0, 0; selp.b32 %grF, %gt5, %grF, %gq0;\n" \
    "  setp.ne.u32 %gtr, %grF, 0xFFFFFFFF; setp.lt.u32 %gq0, %grF, %gt5; and.pred %gtr, %gtr, %gq0; mov.u64 %qF, %gu0;\n" \
    /* per tp2 chunk (thread tx < C2 <= 256): tie counts (s_ci[0..256)) and masses above v* (split words,
     * s_ci[256..768)) of the list */ \
    "  barrier.sync 0; setp.lt.u32 %q1, %tx, 256; shl.b32 %gt0, %tx, 2; add.u32 %gt0, %aci, %gt0; mov.u32 %gt1, 0;\n" \
    "  @%q1 st.shared.u32 [%gt0], %gt1; @%q1 st.shared.u32 [%gt0+1024], %gt1; @%q1 st.shared.u32 [%gt0+2048], %gt1;\n" \
    "  barrier.sync 0; mov.u32 %gi, %tx;\n" \
    "TPG_A:\n" \
    "  setp.ge.u32 %q0, %gi, %pn1; @%q0 bra TPG_AE;\n" \
    "  shl.b32 %gt4, %gi, 2; add.u32 %gt3, %alk, %gt4; ld.shared.u32 %gt3, [%gt3]; add.u32 %gt4, %ali, %gt4; ld.shared.u32 %gt4, [%gt4];\n" \
    "  div.u32 %gt4, %gt4, %L2; shl.b32 %gt4, %gt4, 2; add.u32 %gt4, %aci, %gt4;\n" \
    "  setp.gt.u32 %gq1, %gt3, %gTF; setp.eq.u32 %gq2, %gt3, %gTF; @%gq2 red.shared.add.u32 [%gt4], 1;\n" \
    SMP_UNKEY("%gx0", "%gt3") "  mov.u64 %gq, 0;\n" SMP_GQP("%gq1", "%gq", "%gx0") \
    "  add.u32 %gt5, %gt4, 1024; add.u32 %gt6, %gt4, 2048;\n" SMP_SADD64("%gq1", "%gt5", "%gt6", "%gq") \
    "  add.u32 %gi, %gi, 1024; bra.uni TPG_A;\n" \
    "TPG_AE:\n" \
    "  barrier.sync 0;\n" \
    /* thread = tp2 chunk: kept mass W = mass of its buckets above b1 + list masses above v* + kept ties,
     * exact prefix over the chunks (warps 0..7), Philox 64-bit target -> chunk, residual, tie start */ \
    "  setp.lt.s32 %gq1, %tx, %C2; mov.u64 %gu1, 0; mov.u32 %gt3, 0; mov.u32 %gt4, 0; mov.u32 %gt5, 0;\n" \
    "  mad.lo.s32 %gt1, %by, %C2, %tx; shl.b32 %gt1, %gt1, 8; add.s32 %gt1, %gt1, %pb1; add.s32 %gt1, %gt1, 1; mul.wide.s32 %gb, %gt1, 8;\n" \
    "  add.s64 %gb, %cup, %gb; setp.lt.u32 %gq2, %pb1, 255; and.pred %gq2, %gq2, %gq1; @%gq2 ld.global.u64 %gu1, [%gb];\n" \
    "  @%gq1 ld.shared.u32 %gt3, [%gt0]; @%gq1 ld.shared.u32 %gt4, [%gt0+1024]; @%gq1 ld.shared.u32 %gt5, [%gt0+2048];\n" \
    "  mov.b64 %gu2, {%gt4, %gt5}; add.u64 %gu1, %gu1, %gu2; mov.u32 %gt6, %gt3;\n" \
    SMP_TP_SCAN32("%gt6", "%gt7") \
    "  sub.u32 %gt6, %gt6, %gt3;\n" \
    "  setp.lt.u32 %gq2, %gt6, %grF; sub.u32 %gt7, %grF, %gt6; selp.u32 %gt7, %gt7, 0, %gq2; min.u32 %gt7, %gt7, %gt3; selp.u32 %gt7, %gt7, %gt3, %gtr;\n" \
    "  cvt.u64.u32 %gu2, %gt7; mul.lo.u64 %gu2, %gu2, %qF; add.u64 %gu1, %gu1, %gu2; mov.u64 %gu0, %gu1;\n" \
    SMP_TP_SCAN64("%gu1", "%gZ") \
    "  sub.u64 %gu2, %gu1, %gu0;\n" \
    "  ld.global.u64 %stp, [%sp]; mov.b64 {%pc0, %pc1}, %stp; mov.u32 %pc2, %by; mov.u32 %pc3, 0; mov.u32 %pk0, %seedlo; mov.u32 %pk1, %seedhi;\n" \
    SMP_PHILOX10 \
    "  mov.b64 %gu3, {%pc0, %pc1}; mul.hi.u64 %gu3, %gu3, %gZ;\n" \
    "  setp.eq.u32 %q0, %tx, 0; mov.u32 %gt8, 0xFFFFFFFF; mov.u32 %gt9, 0; @%q0 st.shared.u32 [%avar+80], %gt8; @%q0 st.shared.u32 [%avar+88], %gt9;\n" \
    "  barrier.sync 0;\n" \
    "  setp.ne.u64 %gq3, %gu0, 0; and.pred %gq3, %gq3, %gq1; setp.le.u64 %gq4, %gu2, %gu3; and.pred %gq3, %gq3, %gq4; setp.gt.u64 %gq4, %gu1, %gu3;\n" \
    "  and.pred %gq3, %gq3, %gq4; sub.u64 %gu4, %gu3, %gu2; @%gq3 st.shared.u32 [%avar+80], %tx; @%gq3 st.shared.u64 [%ag64+8], %gu4;\n" \
    "  @%gq3 st.shared.u32 [%avar+84], %gt6;\n" \
    "  barrier.sync 0;\n" \
    "  ld.shared.u32 %gt0, [%avar+80]; setp.eq.u32 %q0, %gt0, 0xFFFFFFFF; @%q0 bra TP_GFL;\n" \
    /* rescan of that chunk in index order: thread tx owns E <= 8 contiguous elements, loads in flight */ \
    "  ld.shared.u64 %gu4, [%ag64+8]; ld.shared.u32 %gt9, [%avar+84];\n" \
    "  mul.lo.s32 %gt1, %gt0, %L2; sub.s32 %gt2, %V, %gt1; min.s32 %gt2, %gt2, %L2; add.s32 %gE, %gt2, 1023; shr.s32 %gE, %gE, 10;\n" \
    "  mul.lo.s32 %ge0, %tx, %gE; add.s32 %ge1, %ge0, %gE; min.s32 %ge1, %ge1, %gt2; add.s32 %ge0, %ge0, %gt1; add.s32 %ge1, %ge1, %gt1;\n" \
    "  mov.u64 %gu0, 0; mov.u32 %gt3, 0; mov.u32 %gtm, 0; mov.u32 %gi, %ge0;\n" \
    SMP_TP_R8(SMP_TP_RL, EB, LDRAW) SMP_TP_E8(SMP_TP_RA, CONV) \
    "  mov.u32 %gt6, %gt3;\n" SMP_TP4_SCAN32("%gt6", "%gt7", "TPS32_R") \
    "  sub.u32 %gt6, %gt6, %gt3; add.u32 %gt6, %gt6, %gt9;\n" \
    "  setp.lt.u32 %gq2, %gt6, %grF; sub.u32 %gt7, %grF, %gt6; selp.u32 %gt7, %gt7, 0, %gq2; min.u32 %gt7, %gt7, %gt3; selp.u32 %gt7, %gt7, %gt3, %gtr;\n" \
    "  cvt.u64.u32 %gu1, %gt7; mul.lo.u64 %gu1, %gu1, %qF; add.u64 %gu0, %gu0, %gu1; mov.u64 %gu1, %gu0;\n" \
    SMP_TP4_SCAN64("%gu1", "%gu2", "TPS64_R") \
    "  sub.u64 %gu2, %gu1, %gu0;\n" \
    "  setp.ne.u64 %gq1, %gu0, 0; setp.le.u64 %gq2, %gu2, %gu4; and.pred %gq1, %gq1, %gq2; setp.gt.u64 %gq2, %gu1, %gu4; and.pred %gq1, %gq1, %gq2;\n" \
    "  @!%gq1 bra TPG_RBE; mov.u32 %gi, %ge0;\n" \
    SMP_TP_E8(SMP_TP_RB, _) \
    "  bra.uni TPG_RBE;\n" \
    "TPG_HIT:\n" \
    "  mul.wide.s32 %ta, %by, 4; add.s64 %ta, %op, %ta; st.global.u32 [%ta], %gt0; mov.u32 %gt0, 1; st.shared.u32 [%avar+88], %gt0;\n" \
    "TPG_RBE:\n" \
    "  barrier.sync 0; ld.shared.u32 %gt0, [%avar+88]; setp.eq.u32 %q0, %gt0, 0; @%q0 bra TP_GFL;\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_DONE;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %fp, %ga; mov.u32 %t0, 0; st.global.u32 [%ta], %t0; bra.uni TK_DONE;\n" \
    /* cut-bucket list overflow (or no cut bucket): the general kernel finishes the row */ \
    "TP_GFL:\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_DONE;\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %fp, %ga; mov.u32 %t0, 1; st.global.u32 [%ta], %t0; bra.uni TK_DONE;\n" \
    /* M = +-inf / NaN: mode 1 never resolves such a row and the general kernel takes the first index of
     * the max key (the first chunk holding it) */ \
    "TP_Z0:\n" \
    "  setp.eq.u64 %q1, %pp, 0; setp.ge.s32 %q2, %tx, %K; or.pred %q1, %q1, %q2; @%q1 bra TPZ_1;\n" \
    "  mad.lo.s32 %t0, %by, %K, %tx; mul.wide.s32 %ga, %t0, 4; add.s64 %ta, %pp, %ga; add.s64 %tb, %ip, %ga;\n" \
    "  mov.f32 %f2, 0f00000000; mov.u32 %k1, 0xFFFFFFFF; st.global.f32 [%ta], %f2; st.global.u32 [%tb], %k1;\n" \
    "TPZ_1:\n" \
    "  setp.ne.u32 %q0, %tx, 0; @%q0 bra TK_DONE;\n" \
    "  mov.u32 %t0, 0; mul.lo.s32 %t1, %by, %C;\n" \
    "TPZ_L:\n" \
    "  add.s32 %t2, %t1, %t0; mul.wide.s32 %ga, %t2, 16; add.s64 %ta, %wfp, %ga; ld.global.v2.u32 {%t3, %t4}, [%ta];\n" \
    "  setp.eq.u32 %q1, %t3, %pmx; @%q1 bra TPZ_H; add.s32 %t0, %t0, 1; setp.lt.s32 %q1, %t0, %C; @%q1 bra TPZ_L;\n" \
    "TPZ_H:\n" \
    "  mul.wide.s32 %ga, %by, 4; add.s64 %ta, %op, %ga; st.global.u32 [%ta], %t4; add.s64 %ta, %fp, %ga; mov.u32 %t0, 0;\n" \
    "  st.global.u32 [%ta], %t0; bra.uni TK_DONE;\n" \
    "TP4_TAIL:\n" \
    SMP_TK_TAIL_X(EB, LDRAW, CONV, SMP_TK_DRAWU, "  bra.uni TP_GEN;\n", \
                  "  shl.b32 %t2, %t0, 2; mov.u32 %t3, s_wms; add.u32 %t2, %t2, %t3; ld.shared.f32 %f0, [%t2]; add.rn.f32 %fs, %fs, %f0;\n")

static const char RT_CUDA_SAMPLING_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    SMP_PTX_ZERO
    SMP_PTX_ARGMAX("f32", "4", "1024", "2048", "3072", SMP_F32_LDRAW, SMP_F32_CONV)
    SMP_PTX_ARGMAX("bf16", "2", "512", "1024", "1536", SMP_BF16_LDRAW, SMP_BF16_CONV)
    SMP_PTX_REPPEN("f32", "4", SMP_F32_LDRAW, SMP_F32_CONV, SMP_REP_APPLY_F32)
    SMP_PTX_REPPEN("bf16", "2", SMP_BF16_LDRAW, SMP_BF16_CONV, SMP_REP_APPLY_BF16)
    SMP_PTX_SWIGLU_FWD_F32
    SMP_PTX_SWIGLU_BWD_F32
    SMP_PTX_SWIGLU_FWD_BF16
    SMP_PTX_SWIGLU_BWD_BF16
    SMP_PTX_SWIGLU_FWD_S
    SMP_PTX_SWIGLU_BWD_S
    SMP_PTX_TOPK("f32", "4", "1024", "2048", "3072", SMP_F32_LDRAW, SMP_F32_CONV)
    SMP_PTX_TOPK("bf16", "2", "512", "1024", "1536", SMP_BF16_LDRAW, SMP_BF16_CONV)
    SMP_PTX_TOPK0("f32", "4", "1024", "2048", "3072", SMP_F32_LDRAW, SMP_F32_CONV, "2", "2", "4", SMP_T1_P1_F32, "", SMP_T1_P2C_F32, SMP_T1_P2W_F32, "0",
                  SMP_T0_TIE_F32, SMP_T0_TIEW_F32, SMP_T1_P2GC_F32, SMP_T1_P2GW_F32)
    SMP_PTX_TOPK0("bf16", "2", "512", "1024", "1536", SMP_BF16_LDRAW, SMP_BF16_CONV, "1", "3", "8", SMP_T1_P1_BF16, SMP_T1_MXK_BF16, SMP_T1_P2C_BF16, SMP_T1_P2W_BF16, "1",
                  SMP_T0_TIE_BF16, SMP_T0_TIEW_BF16, SMP_T1_P2GC_BF16, SMP_T1_P2GW_BF16)
    SMP_PTX_GENERAL("f32", "4", "2048", "4096", "6144", SMP_F32_LDRAW, SMP_F32_CONV)
    SMP_PTX_GENERAL("bf16", "2", "1024", "2048", "3072", SMP_BF16_LDRAW, SMP_BF16_CONV)
    SMP_PTX_TP1("f32", "4", SMP_F32_LDRAW, SMP_F32_CONV)
    SMP_PTX_TP1("bf16", "2", SMP_BF16_LDRAW, SMP_BF16_CONV)
    SMP_PTX_TP2("f32", "4", "1024", "2048", "3072", SMP_F32_LDRAW, SMP_F32_CONV)
    SMP_PTX_TP2("bf16", "2", "512", "1024", "1536", SMP_BF16_LDRAW, SMP_BF16_CONV)
    SMP_PTX_TP4("f32", "4", SMP_F32_LDRAW, SMP_F32_CONV)
    SMP_PTX_TP4("bf16", "2", SMP_BF16_LDRAW, SMP_BF16_CONV);

/* -------------------------------------------------------------------------
 * Host side: module, workspace, launch wrappers, RPC verbs
 * ------------------------------------------------------------------------- */

/* Fixed workspace layout (bytes). Counters are zeroed once at allocation and every
 * kernel leaves them zero again, so the same buffer is reused by eager calls and by
 * any number of captured graphs. Buffers are never freed while the session lives
 * (growth retires the old buffer to a graveyard) so captured graphs stay valid.
 * The counters and the candidate region assume launches that use one buffer never
 * overlap, so each CUDA stream gets its own workspace (S11 streams run concurrently);
 * a graph keeps the workspace of the stream it was captured on (CGRAPH_RUN orders replays on
 * another stream against that stream), and a workspace a live graph captured is never adopted
 * by another stream. */
#define SMP_MAX_B            65535
#define SMP_MAX_V            (INT32_MAX - (1 << 23) + 1)   /* keeps every in-kernel s32 index + stride in range */
#define SMP_MAX_H            (INT32_MAX - 255)             /* rep-penalty history: (H - 1) + 256 <= INT32_MAX */
#define SMP_WS_ARGMAX_CNT    ((size_t)0)
#define SMP_WS_ARGMAX_BEST   ((size_t)256 * 1024)
#define SMP_WS_TOPK_CNT      ((size_t)768 * 1024)
#define SMP_WS_DONE          ((size_t)1024 * 1024)
#define SMP_WS_FLAG          ((size_t)1024 * 1024 + 256)
#define SMP_WS_DYN           ((size_t)1536 * 1024)
#define SMP_FAST_MAX_K       128
#define SMP_FAST_MAX_L       8192
#define SMP_FAST_MAX_CAND    4096
#define SMP_WS_SLOTS         (RT_MAX_STREAMS + 2)          /* default + user streams + comm stream, + spare */

typedef struct {
    bool used;
    bool captured; /* a live CUDA Graph captured nodes using ws (uses = the captures that baked it in) */
    struct RtSmpGraphUses { uint64_t first, last; } uses;
    CUstream stream;
    CUdeviceptr ws;
    size_t ws_bytes;
    CUdeviceptr tpz;  /* PERF C3 top-p-only zero-state rows (histogram, list counters), see rt_smp_tp_bytes */
    size_t tpz_bytes;
    int32_t tpz_rows; /* row capacity tpz is laid out for */
} RtSmpWorkspace;

typedef struct {
    CUmodule mod;
    CUfunction fn_zero;
    CUfunction fn_argmax[2];
    CUfunction fn_rep[2];
    CUfunction fn_topk[2];
    CUfunction fn_topk0[2];
    CUfunction fn_general[2];
    CUfunction fn_tp1[2];
    CUfunction fn_tp2[2];
    CUfunction fn_tp4[2];
    CUfunction fn_swf_v[2];
    CUfunction fn_swb_v[2];
    CUfunction fn_swf_s;
    CUfunction fn_swb_s;
    RtSmpWorkspace wss[SMP_WS_SLOTS]; /* one workspace per stream (keyed by CUstream) */
    CUdeviceptr *grave;
    struct RtSmpGraphUses *grave_uses; /* parallel to grave: captures that baked each retired buffer in */
    int n_grave;
    int cap_grave;
} RtCudaSamplingCtx;

static void rt_cuda_sampling_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtCudaSamplingCtx *cx = (RtCudaSamplingCtx *)st->cu.sampling;
    if (!cx) return;
    if (st->cu.loaded) {
        for (int i = 0; i < SMP_WS_SLOTS; ++i) {
            if (cx->wss[i].ws && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->wss[i].ws);
            if (cx->wss[i].tpz && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->wss[i].tpz);
        }
        for (int i = 0; i < cx->n_grave; ++i) {
            if (cx->grave[i] && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->grave[i]);
        }
        if (cx->mod) st->cu.cuModuleUnload(cx->mod);
    }
    free(cx->grave);
    free(cx->grave_uses);
    free(cx);
    st->cu.sampling = NULL;
    st->cu.sampling_teardown = NULL;
}

static bool rt_smp_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static RtCudaSamplingCtx *rt_cuda_ensure_sampling(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.sampling) return (RtCudaSamplingCtx *)st->cu.sampling;
    if (!st->is_cuda || !st->cu.loaded) {
        rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    if (st->cu.is_capturing) {
        rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                    "sampling module must be warmed up by one eager call before CUDA Graph capture");
        return NULL;
    }
    RtCudaSamplingCtx *cx = (RtCudaSamplingCtx *)calloc(1, sizeof(RtCudaSamplingCtx));
    if (!cx) { rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling ctx alloc failed"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&cx->mod, RT_CUDA_SAMPLING_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !cx->mod) {
        free(cx);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(sampling) failed: %d", r);
        return NULL;
    }
    static const char *const names[] = {
        "alien_sample_zero_u32",
        "alien_sample_argmax_f32", "alien_sample_argmax_bf16",
        "alien_sample_rep_penalty_f32", "alien_sample_rep_penalty_bf16",
        "alien_sample_topk_f32", "alien_sample_topk_bf16",
        "alien_sample_topk0_f32", "alien_sample_topk0_bf16",
        "alien_sample_general_f32", "alien_sample_general_bf16",
        "alien_sample_tp1_f32", "alien_sample_tp1_bf16", "alien_sample_tp2_f32", "alien_sample_tp2_bf16",
        "alien_sample_tp4_f32", "alien_sample_tp4_bf16",
        "alien_swiglu_fwd_v_f32", "alien_swiglu_fwd_v_bf16",
        "alien_swiglu_bwd_v_f32", "alien_swiglu_bwd_v_bf16",
        "alien_swiglu_fwd_s", "alien_swiglu_bwd_s"
    };
    CUfunction *slots[] = {
        &cx->fn_zero, &cx->fn_argmax[0], &cx->fn_argmax[1], &cx->fn_rep[0], &cx->fn_rep[1],
        &cx->fn_topk[0], &cx->fn_topk[1], &cx->fn_topk0[0], &cx->fn_topk0[1], &cx->fn_general[0], &cx->fn_general[1],
        &cx->fn_tp1[0], &cx->fn_tp1[1], &cx->fn_tp2[0], &cx->fn_tp2[1], &cx->fn_tp4[0], &cx->fn_tp4[1],
        &cx->fn_swf_v[0], &cx->fn_swf_v[1], &cx->fn_swb_v[0], &cx->fn_swb_v[1],
        &cx->fn_swf_s, &cx->fn_swb_s
    };
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        if (st->cu.cuModuleGetFunction(slots[i], cx->mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed", names[i]);
            return NULL;
        }
    }
    st->cu.sampling = cx;
    st->cu.sampling_teardown = rt_cuda_sampling_teardown;
    return cx;
}

static bool rt_smp_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx,
                          void **params, const char *what, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* True while stream s can still have queued work: the current stream or a live S11 stream
 * (STREAM_FREE drains a stream before destroying it, so a dead stream's workspace is idle). */
static bool rt_smp_stream_live(RtState *st, CUstream s) {
    if (s == st->cu.stream) return true;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss) return false;
    if (s == ss->default_stream || s == ss->comm_stream) return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i) {
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    }
    return false;
}

/* Capture sequences are monotonic; a live graph in this interval conservatively pins the scratch. */
static bool rt_smp_graph_uses_live(const RtState *st, struct RtSmpGraphUses uses) {
    if (!uses.first) return false;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        const RtCudaGraph *cg = &st->cgraphs[i];
        if (cg->in_use && cg->sampling_stream && cg->cap_seq >= uses.first && cg->cap_seq <= uses.last) return true;
    }
    return false;
}

/* Ensure the current stream's workspace holds SMP_WS_DYN + dyn bytes (zero-filled on
 * allocation) and return it in *ws_out. Never allocates during CUDA Graph capture. */
static bool rt_smp_ws_reserve(RtState *st, RtCudaSamplingCtx *cx, size_t dyn, CUdeviceptr *ws_out,
                              char *errcode, char *errbuf, size_t errsz) {
    size_t need = SMP_WS_DYN + dyn;
    int gid = st->cu.capturing_gid;
    if (st->cu.is_capturing && gid != 0 && (gid < 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].cap_seq))
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "sampling requires a managed CUDA Graph capture");
    /* Free retired buffers only after their last graph and all queued eager uses have finished. */
    if (!st->cu.is_capturing) {
        bool drained = false;
        for (int i = 0; i < cx->n_grave;) {
            if (rt_smp_graph_uses_live(st, cx->grave_uses[i])) { ++i; continue; }
            if (!drained && !rt_streams_drain_all(st, false))
                return rt_smp_fail(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                                   errbuf, errsz, "could not drain sampling workspace");
            drained = true;
            if (st->cu.cuMemFree_v2(cx->grave[i]) != CUDA_SUCCESS)
                return rt_smp_fail(errcode, "ERR_CUDA", errbuf, errsz, "could not retire sampling workspace");
            cx->grave[i] = cx->grave[--cx->n_grave];
            cx->grave_uses[i] = cx->grave_uses[cx->n_grave];
        }
    }
    RtSmpWorkspace *w = NULL, *idle = NULL, *fresh = NULL, *pinned = NULL;
    for (int i = 0; i < SMP_WS_SLOTS && !w; ++i) {
        RtSmpWorkspace *e = &cx->wss[i];
        if (e->captured && !rt_smp_graph_uses_live(st, e->uses)) {
            e->captured = false;
            e->uses = (struct RtSmpGraphUses){0};
        }
        if (e->used && e->stream == st->cu.stream) w = e;
        else if (!e->used) { if (!fresh) fresh = e; }
        else if (rt_smp_stream_live(st, e->stream)) continue;
        else if (e->captured) { if (!pinned) pinned = e; } /* a live graph still replays with it */
        else if (!idle) idle = e;
    }
    if (w && w->ws_bytes >= need) {
        if (st->cu.is_capturing) {
            w->captured = true; /* the graph now bakes in w->ws */
            if (gid > 0 && gid < RT_MAX_CGRAPHS) {
                RtCudaGraph *cg = &st->cgraphs[gid];
                cg->sampling_stream = st->cu.stream;
                if (!w->uses.first) w->uses.first = cg->cap_seq;
                w->uses.last = cg->cap_seq;
            }
        }
        *ws_out = w->ws;
        return true;
    }
    if (st->cu.is_capturing) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    }
    if (!w) {
        /* Adopt the (zeroed, idle) buffer of a destroyed stream, else an empty slot. A buffer a
         * live graph captured is never adopted (eager work here would race the graph's replays
         * on its self-resetting counters): if only such a slot is left, retire its buffer to the
         * graveyard and start the slot afresh. */
        w = idle ? idle : fresh;
        if (!w && pinned) {
            if (cx->n_grave + 2 > cx->cap_grave) {
                int nc = cx->cap_grave ? cx->cap_grave * 2 : 4;
                CUdeviceptr *ng = (CUdeviceptr *)realloc(cx->grave, (size_t)nc * sizeof(CUdeviceptr));
                if (!ng) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
                cx->grave = ng;
                struct RtSmpGraphUses *nu = realloc(cx->grave_uses, (size_t)nc * sizeof(*nu));
                if (!nu) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
                cx->grave_uses = nu;
                cx->cap_grave = nc;
            }
            if (pinned->ws) {
                cx->grave_uses[cx->n_grave] = pinned->uses;
                cx->grave[cx->n_grave++] = pinned->ws;
            }
            /* its top-p zero-state rows go with it (a live graph may still replay into them) */
            if (pinned->tpz && cx->n_grave < cx->cap_grave) {
                cx->grave_uses[cx->n_grave] = pinned->uses;
                cx->grave[cx->n_grave++] = pinned->tpz;
                pinned->tpz = 0;
                pinned->tpz_bytes = 0;
                pinned->tpz_rows = 0;
            }
            pinned->ws = 0;
            pinned->ws_bytes = 0;
            pinned->captured = false;
            pinned->uses = (struct RtSmpGraphUses){0};
            w = pinned;
        }
        if (!w) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling workspace table full");
        w->used = true;
        w->stream = st->cu.stream;
        if (w->ws && w->ws_bytes >= need) {
            *ws_out = w->ws;
            return true;
        }
    }
    size_t nb = w->ws_bytes * 2;
    if (nb < need) nb = need;
    nb = (nb + ((size_t)1 << 20) - 1) & ~(((size_t)1 << 20) - 1);
    if (cx->n_grave == cx->cap_grave) {
        int nc = cx->cap_grave ? cx->cap_grave * 2 : 4;
        CUdeviceptr *ng = (CUdeviceptr *)realloc(cx->grave, (size_t)nc * sizeof(CUdeviceptr));
        if (!ng) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
        cx->grave = ng;
        struct RtSmpGraphUses *nu = realloc(cx->grave_uses, (size_t)nc * sizeof(*nu));
        if (!nu) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
        cx->grave_uses = nu;
        cx->cap_grave = nc;
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, nb) != CUDA_SUCCESS || !p) {
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling workspace cuMemAlloc failed");
    }
    uint64_t nwords = (uint64_t)(nb / 4);
    void *params[2] = { &p, &nwords };
    if (!rt_smp_launch(st, cx->fn_zero, (unsigned)((nwords + 255u) / 256u), 1u, 256u, params,
                       "sampling workspace zero", errcode, errbuf, errsz)) {
        st->cu.cuMemFree_v2(p);
        return false;
    }
    if (w->ws) {
        cx->grave_uses[cx->n_grave] = w->uses;
        cx->grave[cx->n_grave++] = w->ws;
    }
    w->ws = p;
    w->ws_bytes = nb;
    /* The old graph may still use the top-p rows, even after ws grew. */
    if (!w->tpz) {
        w->captured = false;
        w->uses = (struct RtSmpGraphUses){0};
    }
    *ws_out = p;
    return true;
}


/* PERF C3 top-p-only zero-state rows (histogram + list counters laid out for a row capacity R >= B) of the current
 * stream's workspace slot, so two streams' top-p calls never share self-resetting counters (persist-asan per-stream
 * rule). Call right after rt_smp_ws_reserve, which picked (or created) that slot. Never allocates during capture. */
static bool rt_smp_tpz_reserve(RtState *st, RtCudaSamplingCtx *cx, int32_t B, CUdeviceptr *tpz_out, int32_t *rows_out,
                               char *errcode, char *errbuf, size_t errsz) {
    RtSmpWorkspace *w = NULL;
    for (int i = 0; i < SMP_WS_SLOTS && !w; ++i) {
        if (cx->wss[i].used && cx->wss[i].stream == st->cu.stream) w = &cx->wss[i];
    }
    if (!w) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "sampling workspace slot missing");
    if (w->tpz && w->tpz_rows >= B) {
        *tpz_out = w->tpz;
        *rows_out = w->tpz_rows;
        return true;
    }
    if (st->cu.is_capturing) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    }
    int32_t rows = w->tpz_rows * 2 > B ? w->tpz_rows * 2 : B;
    if (rows > SMP_TP_MAX_B) rows = SMP_TP_MAX_B;
    size_t nb = (size_t)rows * SMP_TPZ_ROW;
    nb = (nb + ((size_t)1 << 20) - 1) & ~(((size_t)1 << 20) - 1);
    if (cx->n_grave == cx->cap_grave) {
        int nc = cx->cap_grave ? cx->cap_grave * 2 : 4;
        CUdeviceptr *ng = (CUdeviceptr *)realloc(cx->grave, (size_t)nc * sizeof(CUdeviceptr));
        if (!ng) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
        cx->grave = ng;
        struct RtSmpGraphUses *nu = realloc(cx->grave_uses, (size_t)nc * sizeof(*nu));
        if (!nu) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
        cx->grave_uses = nu;
        cx->cap_grave = nc;
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, nb) != CUDA_SUCCESS || !p) {
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling top-p state cuMemAlloc failed");
    }
    uint64_t nwords = (uint64_t)(nb / 4);
    void *params[2] = { &p, &nwords };
    if (!rt_smp_launch(st, cx->fn_zero, (unsigned)((nwords + 255u) / 256u), 1u, 256u, params,
                       "sampling top-p state zero", errcode, errbuf, errsz)) {
        st->cu.cuMemFree_v2(p);
        return false;
    }
    if (w->tpz) { /* the old layout may be baked into a live graph of this slot: retire it */
        cx->grave_uses[cx->n_grave] = w->uses;
        cx->grave[cx->n_grave++] = w->tpz;
    }
    w->tpz = p;
    w->tpz_bytes = nb;
    w->tpz_rows = rows;
    *tpz_out = p;
    *rows_out = rows;
    return true;
}

/* The generic graph runner does not bind streams. Bind graphs containing sampling scratch at the wire boundary. */
static bool rt_smp_replay_wrong_stream(RtState *st, const char *verb, char **toks, int ntoks) {
    int id;
    if ((strcmp(verb, "CGRAPH_RUN") && strcmp(verb, "CGRAPH_RUN_MANY")) || ntoks < 4 || !rt_parse_int(toks[3], &id))
        return false;
    int slot = rt_cgraph_lookup_slot(st, id);
    CUstream captured = slot ? st->cgraphs[slot].sampling_stream : NULL;
    return captured && captured != st->cu.stream;
}

/* Reject stream destruction while a graph still references the stream's workspace. */
static bool rt_smp_stream_has_graph(RtState *st, const char *verb, char **toks, int ntoks) {
    const RtCudaStreamsState *ss = st->streams_state;
    int sid;
    if (!ss || strcmp(verb, "STREAM_FREE") || ntoks != 4 || !rt_parse_int(toks[3], &sid) ||
        sid < 1 || sid >= RT_MAX_STREAMS || !ss->stream_used[sid]) return false;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        const RtCudaGraph *cg = &st->cgraphs[i];
        if (cg->in_use && cg->sampling_stream == ss->streams[sid]) return true;
    }
    return false;
}

static int rt_smp_dt_index(const RtSlot *s) {
    if (!s) return -1;
    if (s->dtype == DT_F32) return 0;
    if (s->dtype == DT_BF16) return 1;
    return -1;
}

static bool rt_smp_slot_ok(const RtSlot *s, int64_t min_numel) {
    return s && s->is_cuda && s->dev_ptr && s->numel >= min_numel;
}

static bool rt_smp_overlap(const RtSlot *a, int64_t na, const RtSlot *b, int64_t nb) {
    if (!a || !b || na <= 0 || nb <= 0) return false;
    uint64_t ab = (uint64_t)na * (uint64_t)rt_dtype_size(a->dtype);
    uint64_t bb = (uint64_t)nb * (uint64_t)rt_dtype_size(b->dtype);
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < ab) : ((a0 - b0) < bb);
}

static bool rt_smp_check_logits(const RtSlot *x, int32_t B, int32_t V, int *dti,
                                char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || B > SMP_MAX_B || V <= 0 || V > SMP_MAX_V) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "need 1 <= B <= 65535 and 1 <= V <= 2^31 - 2^23");
    }
    *dti = rt_smp_dt_index(x);
    if (*dti < 0 || !rt_smp_slot_ok(x, (int64_t)B * (int64_t)V)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "logits must be a CUDA f32/bf16 slot with numel >= B*V");
    }
    return true;
}

static bool rt_smp_check_i32_out(const RtSlot *o, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_smp_slot_ok(o, n) || (o->dtype != DT_I32 && o->dtype != DT_U32)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "token output must be a CUDA i32 slot with numel >= B");
    }
    return true;
}

static bool rt_sampling_argmax(RtState *st, RtSlot *x, RtSlot *out, int32_t B, int32_t V,
                               char *errcode, char *errbuf, size_t errsz) {
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    int dti = 0;
    CUdeviceptr ws = 0;
    if (!cx || !rt_smp_check_logits(x, B, V, &dti, errcode, errbuf, errsz) ||
        !rt_smp_check_i32_out(out, B, errcode, errbuf, errsz)) return false;
    if (rt_smp_overlap(out, B, x, (int64_t)B * V)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SAMPLE_ARGMAX: output must not overlap logits");
    }
    if (!rt_smp_ws_reserve(st, cx, 0, &ws, errcode, errbuf, errsz)) return false;
    int32_t L = (B >= 32) ? 8192 : 2048;
    int32_t C = (int32_t)(((int64_t)V + L - 1) / L);
    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr;
    CUdeviceptr pbest = ws + SMP_WS_ARGMAX_BEST, pcnt = ws + SMP_WS_ARGMAX_CNT;
    void *params[7] = { &px, &po, &pbest, &pcnt, &V, &L, &C };
    return rt_smp_launch(st, cx->fn_argmax[dti], (unsigned)C, (unsigned)B, 256u, params,
                         "SAMPLE_ARGMAX", errcode, errbuf, errsz);
}

/* Chunking for the candidate engine: (C, L) with C*K <= 4096 candidates, L <= 8192. */
static bool rt_smp_fast_shape(int32_t B, int32_t V, int32_t K, int32_t *pC, int32_t *pL) {
    if (V >= (1 << 24)) return false;
    int32_t L0 = (B >= 16) ? 4096 : 2048;
    int32_t cmax = SMP_FAST_MAX_CAND / K;
    int32_t C = (V + L0 - 1) / L0;
    if (C > cmax) C = cmax;
    if (C < 1) C = 1;
    int32_t L = (V + C - 1) / C;
    C = (V + L - 1) / L;
    if (L > SMP_FAST_MAX_L || C > 65535) return false;
    *pC = C;
    *pL = L;
    return true;
}

/* Mode-0 kernel limits: chunks of at most SMP_T0_MAX_L elements (every in-chunk rev < 2^16),
 * and below SMP_T0_MIN_V the chunked kernel is as fast (launch-latency bound). */
#define SMP_T0_MAX_L 16384
#define SMP_T0_MIN_V 4096

/* Chunking for the mode-0 kernel (alien_sample_topk0_*): C*K <= 4096 merge candidates. Small
 * batches get more, shorter chunks (parallelism for the one-row latency path), large batches
 * long chunks (fewer CTAs, each streaming its chunk twice). The merged top-k does not depend
 * on the chunking, so any valid shape gives the same draws. */
static bool rt_smp_t0_shape(int32_t B, int32_t V, int32_t K, int32_t *pC, int32_t *pL) {
    if (V >= (1 << 24) || K < 1 || K > SMP_FAST_MAX_K) return false;
    int32_t L0 = (B >= 16) ? 16384 : 4096;
    int32_t cmax = SMP_FAST_MAX_CAND / K;
    int32_t C = (V + L0 - 1) / L0;
    if (C > cmax) C = cmax;
    if (C < 1) C = 1;
    int32_t L = (V + C - 1) / C;
    C = (V + L - 1) / L;
    if (C > 65535 || L > SMP_T0_MAX_L || (int64_t)C * K > SMP_FAST_MAX_CAND) return false;
    *pC = C;
    *pL = L;
    return true;
}

/* Top-p-only kernels (section 6): tp2 chunking, about 1024 CTAs over the batch, chunks of 512 ..
 * 8192 elements (the draw rescans one of them; per-CTA bucket counts stay below 2^16), C2 <= 256
 * (one finalising thread per chunk). */
static void rt_smp_tp2_shape(int32_t B, int32_t V, int32_t *pC2, int32_t *pL2) {
    int32_t C2 = (1024 + B - 1) / B, cmax = (V + 511) / 512, cmin = (V + 8191) / 8192;
    if (C2 > cmax) C2 = cmax;
    if (C2 > 256) C2 = 256;
    if (C2 < cmin) C2 = cmin;
    if (C2 < 1) C2 = 1;
    int32_t L2 = (V + C2 - 1) / C2;
    *pC2 = (V + L2 - 1) / L2;
    *pL2 = L2;
}

/* Their workspace (each array 256-byte aligned): wms [B, C] x 8 B, wkf [B, C] x 16 B, per tp2 chunk the
 * mass / count of its buckets at or above each bucket (cum [B, C2, SMP_TP_NB] x 8 B, cc x 4 B), plan [B] x
 * 64 B, the chunk-local indices in bucket-descending order (srt [B, C2, L2] x 2 B). The row histogram
 * counts / masses [R, SMP_TP_NB] x 4 / 8 B must be zero when a call starts (tp2 re-zeroes it): it lives
 * in the stream slot's tpz (rt_smp_tpz_reserve), laid out for its row capacity R >= B, so calls of any B / C reuse it (growth allocates a
 * new zero-filled buffer). */
#define SMP_TP_AL(n) (((size_t)(n) + 255) & ~(size_t)255)
static size_t rt_smp_tp_bytes(int32_t B, int32_t C, int32_t C2, int32_t L2, size_t off[6]) {
    size_t sz[6] = { (size_t)B * C * 8, (size_t)B * C * 16, (size_t)B * C2 * SMP_TP_NB * 8, (size_t)B * C2 * SMP_TP_NB * 4,
                     (size_t)B * 64, (size_t)B * C2 * L2 * 2 };
    size_t o = 0;
    for (int i = 0; i < 6; ++i) {
        off[i] = o;
        o += SMP_TP_AL(sz[i]);
    }
    return o;
}

static bool rt_sampling_topk_topp(RtState *st, RtSlot *x, RtSlot *out, RtSlot *step,
                                  int32_t B, int32_t V, int32_t top_k, float top_p, float temperature,
                                  uint64_t seed, int32_t advance, RtSlot *probs, RtSlot *ids,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!isfinite(temperature)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "temperature must be finite (<= 0 means greedy)");
    }
    /* temperature so small that log2(e)/T overflows f32 is greedy decoding */
    if (!(temperature > 0.0f) || !(1.4426950408889634 / (double)temperature < (double)FLT_MAX)) {
        if (probs || ids) {
            return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "probs/ids outputs need temperature > 0");
        }
        return rt_sampling_argmax(st, x, out, B, V, errcode, errbuf, errsz); /* greedy */
    }
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    int dti = 0;
    if (!cx || !rt_smp_check_logits(x, B, V, &dti, errcode, errbuf, errsz) ||
        !rt_smp_check_i32_out(out, B, errcode, errbuf, errsz)) return false;
    if (!rt_smp_slot_ok(step, 1) || (step->dtype != DT_I64 && step->dtype != DT_U64)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "step must be a CUDA i64/u64 slot (numel >= 1)");
    }
    if (!(top_p > 0.0f) || isnan(top_p)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "top_p must be in (0, 1] (>= 1 disables)");
    }
    if ((probs == NULL) != (ids == NULL)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "probs and ids outputs go together");
    }
    int32_t keff = (top_k > 0 && top_k < V) ? top_k : 0;
    bool pon = top_p < 1.0f;
    int32_t mode = -1, K = 0, C = 1, L = V;
    bool t0 = false, tp = false;
    if (keff >= 1 && keff <= SMP_FAST_MAX_K && rt_smp_fast_shape(B, V, keff, &C, &L)) {
        /* exactly the shapes the chunked kernel takes; everything else stays on the general
         * kernel, as before. Within them the mode-0 kernel (same draws) takes all but tiny V. */
        mode = 0; K = keff;
        int32_t C0 = 0, L0 = 0;
        if (V >= SMP_T0_MIN_V && rt_smp_t0_shape(B, V, keff, &C0, &L0)) { C = C0; L = L0; t0 = true; }
    } else if (keff == 0 && pon && V > SMP_FAST_MAX_K && rt_smp_fast_shape(B, V, SMP_FAST_MAX_K, &C, &L)) {
        mode = 1; K = SMP_FAST_MAX_K;
        /* same draws as the chunked kernel + general fallback; below the crossover the chunked kernel
         * is faster (measured, bf16/f32, gaussian and LM-like rows) */
        tp = B <= SMP_TP_MAX_B && (V >= SMP_TP_MIN_V || (B <= 64 && V >= SMP_TP_MIN_V_SMALLB));
    } else if (keff == 0 && !pon && V < (1 << 30)) {
        mode = 2; K = 1;
        L = (B >= 16) ? 4096 : 2048;
        C = (int32_t)(((int64_t)V + L - 1) / L);
        if (C > SMP_FAST_MAX_L) { L = SMP_FAST_MAX_L; C = (int32_t)(((int64_t)V + L - 1) / L); }
        if (C > SMP_FAST_MAX_L) mode = -1;
    }
    if ((probs || ids) && mode != 0 && mode != 1) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "probs/ids outputs need 1 <= top_k <= 128 or top-p-only sampling");
    }
    if (probs && (!rt_smp_slot_ok(probs, (int64_t)B * K) || probs->dtype != DT_F32 ||
                  !rt_smp_slot_ok(ids, (int64_t)B * K) || (ids->dtype != DT_I32 && ids->dtype != DT_U32))) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "probs (f32) / ids (i32) need numel >= B * width (width = top_k, or 128 for top-p-only)");
    }
    {
        int64_t nlog = (int64_t)B * V, nbk = (int64_t)B * K;
        if (rt_smp_overlap(out, B, x, nlog) || rt_smp_overlap(out, B, step, 1) ||
            (advance && rt_smp_overlap(step, 1, x, nlog)) ||
            (probs && (rt_smp_overlap(probs, nbk, x, nlog) || rt_smp_overlap(probs, nbk, out, B) ||
                       rt_smp_overlap(probs, nbk, step, 1) || rt_smp_overlap(probs, nbk, ids, nbk) ||
                       rt_smp_overlap(ids, nbk, x, nlog) || rt_smp_overlap(ids, nbk, out, B) ||
                       rt_smp_overlap(ids, nbk, step, 1)))) {
            return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                               "SAMPLE_TOPK_TOPP: outputs must not overlap inputs or each other");
        }
    }
    size_t dyn = 0;
    size_t nk = (mode == 0 || mode == 1) ? (size_t)B * (size_t)C * (size_t)K : 0;
    size_t nms = (mode == 1 || mode == 2) ? (size_t)B * (size_t)C : 0;
    dyn = nk * 8 + nms * 8 + 64;
    size_t toff[6] = { 0 };
    int32_t C2 = 1, L2 = V;
    if (tp) {
        rt_smp_tp2_shape(B, V, &C2, &L2);
        dyn = rt_smp_tp_bytes(B, C, C2, L2, toff);
    }
    CUdeviceptr ws = 0, tpz = 0;
    int32_t tpz_rows = 0;
    if (!rt_smp_ws_reserve(st, cx, dyn, &ws, errcode, errbuf, errsz)) return false;
    if (tp && !rt_smp_tpz_reserve(st, cx, B, &tpz, &tpz_rows, errcode, errbuf, errsz)) return false;
    float cexp = (float)(1.4426950408889634 / (double)temperature);
    uint32_t seedlo = (uint32_t)(seed & 0xFFFFFFFFu), seedhi = (uint32_t)(seed >> 32);
    int32_t adv = advance ? 1 : 0;
    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr, ps = step->dev_ptr;
    CUdeviceptr pdone_fast = ws + SMP_WS_DONE, pdone_gen = ws + SMP_WS_DONE + 4;
    CUdeviceptr pflag = ws + SMP_WS_FLAG;
    if (mode >= 0) {
        CUdeviceptr pwk = ws + SMP_WS_DYN, pwi = pwk + nk * 4, pwm = pwk + nk * 8;
        CUdeviceptr pcnt = ws + SMP_WS_TOPK_CNT;
        CUdeviceptr pfl = (mode == 1) ? pflag : 0;
        CUdeviceptr ppr = probs ? probs->dev_ptr : 0, pid = ids ? ids->dev_ptr : 0;
        int32_t fadv = (mode == 1) ? 0 : adv;
        if (tp) {
            CUdeviceptr pw0 = ws + SMP_WS_DYN, pwms = pw0 + toff[0], pwkf = pw0 + toff[1], pcum = pw0 + toff[2];
            CUdeviceptr pcc = pw0 + toff[3], ppl = pw0 + toff[4], psrt = pw0 + toff[5], phc = tpz;
            CUdeviceptr phm = phc + (size_t)tpz_rows * SMP_TP_NB * 4;
            void *p1[7] = { &px, &pwms, &pwkf, &V, &L, &C, &cexp };
            void *p2[16] = { &px, &pwkf, &pwms, &phc, &phm, &pcum, &pcnt, &ppl, &psrt, &pcc, &V, &L2, &C2, &C, &top_p, &cexp };
            void *p4[23] = { &px, &po, &ps, &pwms, &pdone_fast, &pfl, &ppr, &pid, &V, &C, &K, &top_p, &cexp, &seedlo, &seedhi,
                             &B, &pwkf, &ppl, &psrt, &pcc, &pcum, &L2, &C2 };
            if (!rt_smp_launch(st, cx->fn_tp1[dti], (unsigned)C, (unsigned)B, 256u, p1, "SAMPLE_TOPK_TOPP(tp1)",
                               errcode, errbuf, errsz) ||
                !rt_smp_launch(st, cx->fn_tp2[dti], (unsigned)C2, (unsigned)B, 256u, p2, "SAMPLE_TOPK_TOPP(tp2)",
                               errcode, errbuf, errsz) ||
                !rt_smp_launch(st, cx->fn_tp4[dti], (unsigned)B, 1u, 1024u, p4, "SAMPLE_TOPK_TOPP(tp4)",
                               errcode, errbuf, errsz)) return false;
        } else {
            void *params[22] = { &px, &po, &ps, &pwk, &pwi, &pwm, &pcnt, &pdone_fast, &pfl, &ppr, &pid,
                                 &V, &L, &C, &K, &mode, &top_p, &cexp, &seedlo, &seedhi, &fadv, &B };
            if (!rt_smp_launch(st, t0 ? cx->fn_topk0[dti] : cx->fn_topk[dti], (unsigned)C, (unsigned)B, 256u, params,
                               "SAMPLE_TOPK_TOPP", errcode, errbuf, errsz)) return false;
        }
        if (mode != 1) return true;
    }
    /* general kernel: K > 128 / oversized vocab, or the flagged rows of mode 1 */
    int32_t spt = 1;
    while ((int64_t)spt * 512 * 512 < (int64_t)V) spt <<= 1;
    int32_t segsh = 9;
    for (int32_t t = spt; t > 1; t >>= 1) segsh++;
    CUdeviceptr pfl = (mode == 1) ? pflag : 0;
    int32_t gk = keff;
    void *params[14] = { &px, &po, &ps, &pfl, &pdone_gen, &V, &gk, &top_p, &cexp, &seedlo, &seedhi, &adv, &B, &segsh };
    return rt_smp_launch(st, cx->fn_general[dti], (unsigned)B, 1u, 512u, params,
                         "SAMPLE_TOPK_TOPP(general)", errcode, errbuf, errsz);
}

static bool rt_sampling_rep_penalty(RtState *st, RtSlot *x, RtSlot *hist, int32_t B, int32_t V, int32_t H,
                                    float rep, float presence, float frequency,
                                    char *errcode, char *errbuf, size_t errsz) {
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    int dti = 0;
    if (!cx || !rt_smp_check_logits(x, B, V, &dti, errcode, errbuf, errsz)) return false;
    /* Each active lane increments its signed PTX history index by 256 before testing again. */
    if (H > SMP_MAX_H) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "history width exceeds the CUDA index range");
    }
    if (H < 0 || (H > 0 && (!rt_smp_slot_ok(hist, (int64_t)B * H) || (hist->dtype != DT_I32 && hist->dtype != DT_U32)))) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "history must be a CUDA i32 slot with numel >= B*H");
    }
    if (!(rep > 0.0f) || !isfinite(rep) || !isfinite(presence) || !isfinite(frequency)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "need finite penalties and repetition_penalty > 0");
    }
    if (H == 0) return true;
    if (rt_smp_overlap(x, (int64_t)B * V, hist, (int64_t)B * H)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "SAMPLE_REP_PENALTY: logits must not overlap history");
    }
    CUdeviceptr px = x->dev_ptr, ph = hist->dev_ptr;
    void *params[7] = { &px, &ph, &V, &H, &rep, &presence, &frequency };
    unsigned gx = (unsigned)(((int64_t)V + 8191) / 8192);
    return rt_smp_launch(st, cx->fn_rep[dti], gx, (unsigned)B, 256u, params,
                         "SAMPLE_REP_PENALTY", errcode, errbuf, errsz);
}

static bool rt_sampling_swiglu(RtState *st, bool bwd, RtSlot *gu, RtSlot *dout, RtSlot *out,
                               int32_t M, int32_t H, int32_t layout,
                               char *errcode, char *errbuf, size_t errsz) {
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    if (!cx) return false;
    int dti = rt_smp_dt_index(gu);
    if (M <= 0 || M > INT32_MAX - 65536 || H <= 0 || (layout != 0 && layout != 1) || dti < 0 ||
        (int64_t)H * 2 > (int64_t)INT32_MAX ||
        !rt_smp_slot_ok(gu, (int64_t)M * H * 2) || !out || out->dtype != gu->dtype ||
        !rt_smp_slot_ok(out, bwd ? (int64_t)M * H * 2 : (int64_t)M * H) ||
        (bwd && (!dout || dout->dtype != gu->dtype || !rt_smp_slot_ok(dout, (int64_t)M * H)))) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "SWIGLU_SPLIT: gate_up [M,2H], out/dout same CUDA f32|bf16 dtype, layout 0|1");
    }
    {
        int64_t nmh = (int64_t)M * H, nm2h = nmh * 2;
        if (!bwd) {
            if (rt_smp_overlap(out, nmh, gu, nm2h)) {
                return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                   "SWIGLU_SPLIT_FWD: out must not overlap gate_up");
            }
        } else {
            if (rt_smp_overlap(out, nm2h, dout, nmh) ||
                (out->dev_ptr != gu->dev_ptr && rt_smp_overlap(out, nm2h, gu, nm2h))) {
                return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                   "SWIGLU_SPLIT_BWD: dgate_up must not overlap dout or partially overlap gate_up");
            }
        }
    }
    CUdeviceptr pg = gu->dev_ptr, pd = bwd ? dout->dev_ptr : 0, po = out->dev_ptr;
    int32_t vw = dti == 0 ? 4 : 8;
    bool aligned = ((pg | po | pd) & 15u) == 0;
    unsigned gy = (unsigned)(M < 65535 ? M : 65535);
    if (aligned && (H % vw) == 0) {
        unsigned gx = (unsigned)(((H / vw) + 255) / 256);
        if (bwd) {
            void *params[6] = { &pg, &pd, &po, &M, &H, &layout };
            return rt_smp_launch(st, cx->fn_swb_v[dti], gx, gy, 256u, params, "SWIGLU_SPLIT_BWD", errcode, errbuf, errsz);
        }
        void *params[5] = { &pg, &po, &M, &H, &layout };
        return rt_smp_launch(st, cx->fn_swf_v[dti], gx, gy, 256u, params, "SWIGLU_SPLIT_FWD", errcode, errbuf, errsz);
    }
    unsigned gx = (unsigned)((H + 255) / 256);
    int32_t isbf = dti;
    if (bwd) {
        void *params[7] = { &pg, &pd, &po, &M, &H, &layout, &isbf };
        return rt_smp_launch(st, cx->fn_swb_s, gx, gy, 256u, params, "SWIGLU_SPLIT_BWD", errcode, errbuf, errsz);
    }
    void *params[6] = { &pg, &po, &M, &H, &layout, &isbf };
    return rt_smp_launch(st, cx->fn_swf_s, gx, gy, 256u, params, "SWIGLU_SPLIT_FWD", errcode, errbuf, errsz);
}

static bool rt_smp_parse_f32(const char *s, float *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0') return false;
    *out = (float)v;
    return true;
}

/* Seeds are 64-bit patterns: accept unsigned decimal or a negative i64 (two's complement). */
static bool rt_smp_parse_seed(const char *s, uint64_t *out) {
    if (s && s[0] == '-') {
        int64_t v = 0;
        if (!rt_parse_i64(s, &v)) return false;
        *out = (uint64_t)v;
        return true;
    }
    return rt_parse_u64(s, out);
}

static RtSlot *rt_smp_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h) || h == 0) return NULL;
    return rt_lookup_handle(st, h);
}

/* RPC verbs. Returns 1 = handled OK, -1 = handled with error, 0 = not a sampling verb.
 *   SAMPLE_ARGMAX <logits> <out_i32> <B> <V>
 *   SAMPLE_TOPK_TOPP <logits> <out_i32> <step_i64> <B> <V> <top_k> <top_p> <temperature> <seed> <advance>
 *                    [<probs_f32> <ids_i32>]        (top_k <= 0 or >= V: off; top_p >= 1: off)
 *   SAMPLE_REP_PENALTY <logits> <hist_i32> <B> <V> <H> <repetition> <presence> <frequency>
 *   SWIGLU_SPLIT_FWD <gate_up> <out> <M> <H> <layout>
 *   SWIGLU_SPLIT_BWD <gate_up> <dout> <dgate_up> <M> <H> <layout> */
static int rt_cuda_sampling_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    if (strncmp(verb, "SAMPLE_", 7) != 0 && strncmp(verb, "SWIGLU_SPLIT_", 13) != 0) return 0;
    payload[0] = '\0';
    if (strcmp(verb, "SAMPLE_ARGMAX") == 0) {
        int B = 0, V = 0;
        if (ntoks != 7 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &V)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "SAMPLE_ARGMAX expects logits out B V"); return -1;
        }
        return rt_sampling_argmax(st, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), B, V,
                                  errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SAMPLE_TOPK_TOPP") == 0) {
        int B = 0, V = 0, k = 0, adv = 1;
        float p = 1.0f, temp = 1.0f;
        uint64_t seed = 0;
        if ((ntoks != 13 && ntoks != 15) || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &V) ||
            !rt_parse_int(toks[8], &k) || !rt_smp_parse_f32(toks[9], &p) || !rt_smp_parse_f32(toks[10], &temp) ||
            !rt_smp_parse_seed(toks[11], &seed) || !rt_parse_int(toks[12], &adv)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SAMPLE_TOPK_TOPP expects logits out step B V top_k top_p temperature seed advance [probs ids]");
            return -1;
        }
        RtSlot *pr = NULL, *id = NULL;
        if (ntoks == 15) {
            pr = rt_smp_slot(st, toks[13]);
            id = rt_smp_slot(st, toks[14]);
            if (!pr || !id) { strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad probs/ids handle"); return -1; }
        }
        return rt_sampling_topk_topp(st, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), rt_smp_slot(st, toks[5]),
                                     B, V, k, p, temp, seed, adv, pr, id, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SAMPLE_REP_PENALTY") == 0) {
        int B = 0, V = 0, H = 0;
        float rep = 1.0f, pres = 0.0f, freq = 0.0f;
        if (ntoks != 11 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &V) || !rt_parse_int(toks[7], &H) ||
            !rt_smp_parse_f32(toks[8], &rep) || !rt_smp_parse_f32(toks[9], &pres) || !rt_smp_parse_f32(toks[10], &freq)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SAMPLE_REP_PENALTY expects logits hist B V H repetition presence frequency");
            return -1;
        }
        return rt_sampling_rep_penalty(st, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), B, V, H,
                                       rep, pres, freq, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SWIGLU_SPLIT_FWD") == 0) {
        int M = 0, H = 0, layout = 0;
        if (ntoks != 8 || !rt_parse_int(toks[5], &M) || !rt_parse_int(toks[6], &H) || !rt_parse_int(toks[7], &layout)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "SWIGLU_SPLIT_FWD expects gate_up out M H layout"); return -1;
        }
        return rt_sampling_swiglu(st, false, rt_smp_slot(st, toks[3]), NULL, rt_smp_slot(st, toks[4]),
                                  M, H, layout, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SWIGLU_SPLIT_BWD") == 0) {
        int M = 0, H = 0, layout = 0;
        if (ntoks != 9 || !rt_parse_int(toks[6], &M) || !rt_parse_int(toks[7], &H) || !rt_parse_int(toks[8], &layout)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "SWIGLU_SPLIT_BWD expects gate_up dout dgate_up M H layout"); return -1;
        }
        return rt_sampling_swiglu(st, true, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), rt_smp_slot(st, toks[5]),
                                  M, H, layout, errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_SAMPLING_H */
