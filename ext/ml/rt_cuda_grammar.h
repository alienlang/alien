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
 * RT_GRAMMAR_PTX is generated from the CUDA C reference source kept in `#if 0` below
 * (nvcc -ptx -arch=sm_80 -std=c++17 -O3, ".version" pinned to 7.0; regenerate with
 * tools/scripts/verify-ptx-repro.aln --write rt_cuda_grammar, checked by make ptx-check).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if 0
---- grammar_kernels.cu (CUDA C reference source of RT_GRAMMAR_PTX) ----
// Alien-ML GPU-native constrained structured decoding kernels (CUDA C source of RT_GRAMMAR_PTX).
// Compiles with 0 stack frame and 0 spills on sm_80 and sm_90.

typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned long long u64;
typedef int i32;

struct __align__(16) GrU4 { u32 x, y, z, w; };

#define GR_DEV static __device__ __forceinline__
#define GR_F32_NINF 0xff800000u
#define GR_BF16_NINF 0xff80u
#define GR_BF16_NINF2 0xff80ff80u

GR_DEV u32 gr_tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
GR_DEV u32 gr_ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
GR_DEV u32 gr_ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
GR_DEV u32 gr_nctaid_x() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
GR_DEV void gr_bar() { asm volatile("bar.sync 0;" ::: "memory"); }
GR_DEV void gr_atom_or(u32 *p, u32 v) {
    u32 old;
    asm volatile("atom.global.or.b32 %0, [%1], %2;" : "=r"(old) : "l"(p), "r"(v) : "memory");
}
GR_DEV u32 gr_mask_bf2(u32 w, u32 bits2) {
    u32 lo = (bits2 & 1u) ? (w & 0x0000ffffu) : 0x0000ff80u;
    u32 hi = (bits2 & 2u) ? (w & 0xffff0000u) : 0xff800000u;
    return lo | hi;
}

extern "C" __global__ void __launch_bounds__(256) grammar_apply_mask_f32(
    u32 * __restrict__ logits,
    const i32 * __restrict__ states,
    const u32 * __restrict__ bitmask,
    const i32 * __restrict__ row_map,
    u32 B, u32 V, u32 words, u32 num_states, u32 max_seqs,
    u32 * __restrict__ err_out) {
    const u32 row = gr_ctaid_y();
    if (row >= B) return;
    const u32 tid = gr_tid_x();
    const u32 bx = gr_ctaid_x();
    const i32 seq = row_map ? row_map[row] : (i32)row;
    if (row_map && seq == -1) return;
    if (seq < 0 || (u32)seq >= max_seqs) {
        if (tid == 0u && bx == 0u && err_out) gr_atom_or(err_out, 1u);
        return;
    }
    const i32 sid = states[seq];
    if (sid < 0 || (u32)sid >= num_states) {
        if (tid == 0u && bx == 0u && err_out) gr_atom_or(err_out, 1u);
        return;
    }
    u32 *row_lg = logits + (u64)row * (u64)V;
    const u32 *row_bm = bitmask + (u64)(u32)sid * (u64)words;
    const u64 stride = (u64)gr_nctaid_x() * 256ull;
    if ((V & 3u) == 0u) {
        const u64 nvec = (u64)(V >> 2);
        GrU4 *lg4 = (GrU4 *)row_lg;
        for (u64 vi = (u64)bx * 256ull + (u64)tid; vi < nvec; vi += stride) {
            const u32 mw = row_bm[vi >> 3];
            const u32 nib = (mw >> (((u32)vi & 7u) << 2)) & 0xfu;
            if (nib == 0xfu) continue;
            if (nib == 0u) {
                GrU4 z;
                z.x = GR_F32_NINF; z.y = GR_F32_NINF; z.z = GR_F32_NINF; z.w = GR_F32_NINF;
                lg4[vi] = z;
                continue;
            }
            GrU4 v = lg4[vi];
            if (!(nib & 1u)) v.x = GR_F32_NINF;
            if (!(nib & 2u)) v.y = GR_F32_NINF;
            if (!(nib & 4u)) v.z = GR_F32_NINF;
            if (!(nib & 8u)) v.w = GR_F32_NINF;
            lg4[vi] = v;
        }
    } else {
        for (u64 t = (u64)bx * 256ull + (u64)tid; t < (u64)V; t += stride) {
            const u32 mw = row_bm[t >> 5];
            if (!((mw >> ((u32)t & 31u)) & 1u)) row_lg[t] = GR_F32_NINF;
        }
    }
}

extern "C" __global__ void __launch_bounds__(256) grammar_apply_mask_bf16(
    u16 * __restrict__ logits,
    const i32 * __restrict__ states,
    const u32 * __restrict__ bitmask,
    const i32 * __restrict__ row_map,
    u32 B, u32 V, u32 words, u32 num_states, u32 max_seqs,
    u32 * __restrict__ err_out) {
    const u32 row = gr_ctaid_y();
    if (row >= B) return;
    const u32 tid = gr_tid_x();
    const u32 bx = gr_ctaid_x();
    const i32 seq = row_map ? row_map[row] : (i32)row;
    if (row_map && seq == -1) return;
    if (seq < 0 || (u32)seq >= max_seqs) {
        if (tid == 0u && bx == 0u && err_out) gr_atom_or(err_out, 1u);
        return;
    }
    const i32 sid = states[seq];
    if (sid < 0 || (u32)sid >= num_states) {
        if (tid == 0u && bx == 0u && err_out) gr_atom_or(err_out, 1u);
        return;
    }
    u16 *row_lg = logits + (u64)row * (u64)V;
    const u32 *row_bm = bitmask + (u64)(u32)sid * (u64)words;
    const u64 stride = (u64)gr_nctaid_x() * 256ull;
    if ((V & 7u) == 0u) {
        const u64 nvec = (u64)(V >> 3);
        GrU4 *lg4 = (GrU4 *)row_lg;
        for (u64 vi = (u64)bx * 256ull + (u64)tid; vi < nvec; vi += stride) {
            const u32 mw = row_bm[vi >> 2];
            const u32 bm = (mw >> (((u32)vi & 3u) << 3)) & 0xffu;
            if (bm == 0xffu) continue;
            if (bm == 0u) {
                GrU4 z;
                z.x = GR_BF16_NINF2; z.y = GR_BF16_NINF2; z.z = GR_BF16_NINF2; z.w = GR_BF16_NINF2;
                lg4[vi] = z;
                continue;
            }
            GrU4 v = lg4[vi];
            v.x = gr_mask_bf2(v.x, bm);
            v.y = gr_mask_bf2(v.y, bm >> 2);
            v.z = gr_mask_bf2(v.z, bm >> 4);
            v.w = gr_mask_bf2(v.w, bm >> 6);
            lg4[vi] = v;
        }
    } else {
        for (u64 t = (u64)bx * 256ull + (u64)tid; t < (u64)V; t += stride) {
            const u32 mw = row_bm[t >> 5];
            if (!((mw >> ((u32)t & 31u)) & 1u)) row_lg[t] = GR_BF16_NINF;
        }
    }
}

extern "C" __global__ void __launch_bounds__(256) grammar_advance_state(
    i32 * __restrict__ states,
    const i32 * __restrict__ sampled,
    const i32 * __restrict__ next_tab,
    const i32 * __restrict__ row_map,
    u32 B, u32 V, u32 num_states, u32 max_seqs,
    u32 * __restrict__ err_out) {
    const u64 row = (u64)gr_ctaid_x() * 256ull + (u64)gr_tid_x();
    if (row >= (u64)B) return;
    const i32 seq = row_map ? row_map[row] : (i32)row;
    if (row_map && seq == -1) return;
    if (seq < 0 || (u32)seq >= max_seqs) {
        if (err_out) gr_atom_or(err_out, 1u);
        return;
    }
    const i32 sid = states[seq];
    if (sid < 0 || (u32)sid >= num_states) {
        if (err_out) gr_atom_or(err_out, 1u);
        return;
    }
    const i32 tok = sampled[row];
    if (tok < 0 || (u32)tok >= V) {
        if (err_out) gr_atom_or(err_out, 2u);
        return;
    }
    const i32 ns = next_tab[(u64)(u32)sid * (u64)V + (u64)(u32)tok];
    if (ns < 0 || (u32)ns >= num_states) {
        if (err_out) gr_atom_or(err_out, 4u);
        return;
    }
    states[seq] = ns;
}

extern "C" __global__ void __launch_bounds__(256) grammar_decode_feed(
    const i32 * __restrict__ sampled,
    i32 * __restrict__ meta_ids,
    i32 * __restrict__ meta_pos0,
    i32 * __restrict__ history,
    u32 * __restrict__ step_ctr,
    u32 B, u32 max_steps) {
    const u32 b = gr_tid_x();
    const u32 st = step_ctr ? step_ctr[0] : 0u;
    if (b < B) {
        const i32 tk = sampled[b];
        meta_ids[b] = tk;
        meta_pos0[b] = meta_pos0[b] + 1;
        if (history && step_ctr && st < max_steps) {
            history[(u64)st * (u64)B + (u64)b] = tk;
        }
    }
    gr_bar();
    if (b == 0u && step_ctr) {
        step_ctr[0] = st + 1u;
    }
}
#endif

static const char RT_GRAMMAR_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry grammar_apply_mask_f32(\n"
    "  .param .u64 grammar_apply_mask_f32_param_0,\n"
    "  .param .u64 grammar_apply_mask_f32_param_1,\n"
    "  .param .u64 grammar_apply_mask_f32_param_2,\n"
    "  .param .u64 grammar_apply_mask_f32_param_3,\n"
    "  .param .u32 grammar_apply_mask_f32_param_4,\n"
    "  .param .u32 grammar_apply_mask_f32_param_5,\n"
    "  .param .u32 grammar_apply_mask_f32_param_6,\n"
    "  .param .u32 grammar_apply_mask_f32_param_7,\n"
    "  .param .u32 grammar_apply_mask_f32_param_8,\n"
    "  .param .u64 grammar_apply_mask_f32_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<30>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .b32   %r<55>;\n"
    "  .reg .b64   %rd<52>;\n"
    "  ld.param.u64   %rd11, [grammar_apply_mask_f32_param_0];\n"
    "  ld.param.u64   %rd12, [grammar_apply_mask_f32_param_1];\n"
    "  ld.param.u64   %rd13, [grammar_apply_mask_f32_param_2];\n"
    "  ld.param.u64   %rd14, [grammar_apply_mask_f32_param_3];\n"
    "  ld.param.u32   %r13, [grammar_apply_mask_f32_param_4];\n"
    "  ld.param.u32   %r8, [grammar_apply_mask_f32_param_5];\n"
    "  ld.param.u32   %r9, [grammar_apply_mask_f32_param_6];\n"
    "  ld.param.u32   %r10, [grammar_apply_mask_f32_param_7];\n"
    "  ld.param.u32   %r11, [grammar_apply_mask_f32_param_8];\n"
    "  ld.param.u64   %rd15, [grammar_apply_mask_f32_param_9];\n"
    "  mov.u32 %r12, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r12, %r13;\n"
    "  @%p1 bra   $L__BB0_23;\n"
    "  mov.u32 %r14, %tid.x;\n"
    "  mov.u32 %r15, %ctaid.x;\n"
    "  setp.eq.s64   %p2, %rd14, 0;\n"
    "  mov.u32   %r54, %r12;\n"
    "  @%p2 bra   $L__BB0_3;\n"
    "  cvta.to.global.u64   %rd16, %rd14;\n"
    "  mul.wide.u32   %rd17, %r12, 4;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  ld.global.nc.u32   %r54, [%rd18];\n"
    "$L__BB0_3:\n"
    "  setp.eq.s32   %p3, %r54, -1;\n"
    "  setp.ne.s64   %p4, %rd14, 0;\n"
    "  and.pred    %p5, %p4, %p3;\n"
    "  @%p5 bra   $L__BB0_23;\n"
    "  bra.uni   $L__BB0_4;\n"
    "$L__BB0_23:\n"
    "  ret;\n"
    "$L__BB0_4:\n"
    "  setp.lt.s32   %p6, %r54, 0;\n"
    "  setp.ge.u32   %p7, %r54, %r11;\n"
    "  or.pred    %p8, %p6, %p7;\n"
    "  @%p8 bra   $L__BB0_21;\n"
    "  bra.uni   $L__BB0_5;\n"
    "$L__BB0_21:\n"
    "  or.b32    %r51, %r15, %r14;\n"
    "  setp.ne.s32   %p27, %r51, 0;\n"
    "  setp.eq.s64   %p28, %rd15, 0;\n"
    "  or.pred    %p29, %p28, %p27;\n"
    "  @%p29 bra   $L__BB0_23;\n"
    "  mov.u32   %r53, 1;\n"
    "  atom.global.or.b32 %r52, [%rd15], %r53;\n"
    "  bra.uni   $L__BB0_23;\n"
    "$L__BB0_5:\n"
    "  cvta.to.global.u64   %rd19, %rd12;\n"
    "  mul.wide.s32   %rd20, %r54, 4;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  ld.global.nc.u32   %r6, [%rd21];\n"
    "  setp.lt.s32   %p9, %r6, 0;\n"
    "  setp.ge.u32   %p10, %r6, %r10;\n"
    "  or.pred    %p11, %p9, %p10;\n"
    "  @%p11 bra   $L__BB0_19;\n"
    "  bra.uni   $L__BB0_6;\n"
    "$L__BB0_19:\n"
    "  or.b32    %r48, %r15, %r14;\n"
    "  setp.ne.s32   %p24, %r48, 0;\n"
    "  setp.eq.s64   %p25, %rd15, 0;\n"
    "  or.pred    %p26, %p25, %p24;\n"
    "  @%p26 bra   $L__BB0_23;\n"
    "  mov.u32   %r50, 1;\n"
    "  atom.global.or.b32 %r49, [%rd15], %r50;\n"
    "  bra.uni   $L__BB0_23;\n"
    "$L__BB0_6:\n"
    "  mul.wide.u32   %rd22, %r12, %r8;\n"
    "  cvta.to.global.u64   %rd23, %rd11;\n"
    "  shl.b64   %rd24, %rd22, 2;\n"
    "  add.s64   %rd1, %rd23, %rd24;\n"
    "  mul.wide.u32   %rd2, %r6, %r9;\n"
    "  mov.u32 %r16, %nctaid.x;\n"
    "  mul.wide.u32   %rd3, %r16, 256;\n"
    "  and.b32    %r17, %r8, 3;\n"
    "  setp.eq.s32   %p12, %r17, 0;\n"
    "  @%p12 bra   $L__BB0_12;\n"
    "  mul.wide.u32   %rd25, %r15, 256;\n"
    "  cvt.u64.u32   %rd26, %r14;\n"
    "  add.s64   %rd50, %rd25, %rd26;\n"
    "  cvt.u64.u32   %rd27, %r8;\n"
    "  setp.ge.u64   %p13, %rd50, %rd27;\n"
    "  @%p13 bra   $L__BB0_23;\n"
    "  cvta.to.global.u64   %rd5, %rd13;\n"
    "$L__BB0_9:\n"
    "  shr.u64   %rd28, %rd50, 5;\n"
    "  add.s64   %rd29, %rd28, %rd2;\n"
    "  shl.b64   %rd30, %rd29, 2;\n"
    "  add.s64   %rd31, %rd5, %rd30;\n"
    "  cvt.u32.u64   %r18, %rd50;\n"
    "  and.b32    %r19, %r18, 31;\n"
    "  mov.u32   %r20, 1;\n"
    "  shl.b32   %r21, %r20, %r19;\n"
    "  ld.global.nc.u32   %r22, [%rd31];\n"
    "  and.b32    %r23, %r22, %r21;\n"
    "  setp.ne.s32   %p14, %r23, 0;\n"
    "  @%p14 bra   $L__BB0_11;\n"
    "  shl.b64   %rd32, %rd50, 2;\n"
    "  add.s64   %rd33, %rd1, %rd32;\n"
    "  mov.u32   %r24, -8388608;\n"
    "  st.global.u32   [%rd33], %r24;\n"
    "$L__BB0_11:\n"
    "  add.s64   %rd50, %rd50, %rd3;\n"
    "  setp.lt.u64   %p15, %rd50, %rd27;\n"
    "  @%p15 bra   $L__BB0_9;\n"
    "  bra.uni   $L__BB0_23;\n"
    "$L__BB0_12:\n"
    "  shr.u32   %r25, %r8, 2;\n"
    "  cvt.u64.u32   %rd35, %r25;\n"
    "  mul.wide.u32   %rd36, %r15, 256;\n"
    "  cvt.u64.u32   %rd37, %r14;\n"
    "  add.s64   %rd51, %rd36, %rd37;\n"
    "  setp.ge.u64   %p16, %rd51, %rd35;\n"
    "  @%p16 bra   $L__BB0_23;\n"
    "  cvta.to.global.u64   %rd40, %rd13;\n"
    "$L__BB0_14:\n"
    "  shr.u64   %rd38, %rd51, 3;\n"
    "  add.s64   %rd39, %rd38, %rd2;\n"
    "  shl.b64   %rd41, %rd39, 2;\n"
    "  add.s64   %rd42, %rd40, %rd41;\n"
    "  cvt.u32.u64   %r26, %rd51;\n"
    "  shl.b32   %r27, %r26, 2;\n"
    "  and.b32    %r28, %r27, 28;\n"
    "  ld.global.nc.u32   %r29, [%rd42];\n"
    "  shr.u32   %r7, %r29, %r28;\n"
    "  cvt.u16.u32   %rs2, %r7;\n"
    "  and.b16    %rs1, %rs2, 15;\n"
    "  setp.eq.s16   %p17, %rs1, 15;\n"
    "  @%p17 bra   $L__BB0_18;\n"
    "  setp.ne.s16   %p18, %rs1, 0;\n"
    "  @%p18 bra   $L__BB0_17;\n"
    "  shl.b64   %rd43, %rd51, 4;\n"
    "  add.s64   %rd44, %rd1, %rd43;\n"
    "  mov.u32   %r30, -8388608;\n"
    "  st.global.v4.u32   [%rd44], {%r30, %r30, %r30, %r30};\n"
    "  bra.uni   $L__BB0_18;\n"
    "$L__BB0_17:\n"
    "  shl.b64   %rd45, %rd51, 4;\n"
    "  add.s64   %rd46, %rd1, %rd45;\n"
    "  ld.global.v4.u32   {%r31, %r32, %r33, %r34}, [%rd46];\n"
    "  and.b32    %r39, %r7, 1;\n"
    "  setp.eq.b32   %p19, %r39, 1;\n"
    "  and.b32    %r40, %r7, 2;\n"
    "  setp.eq.s32   %p20, %r40, 0;\n"
    "  and.b32    %r41, %r7, 4;\n"
    "  setp.eq.s32   %p21, %r41, 0;\n"
    "  and.b32    %r42, %r7, 8;\n"
    "  setp.eq.s32   %p22, %r42, 0;\n"
    "  selp.b32   %r43, -8388608, %r34, %p22;\n"
    "  selp.b32   %r44, -8388608, %r33, %p21;\n"
    "  selp.b32   %r45, -8388608, %r32, %p20;\n"
    "  selp.b32   %r46, %r31, -8388608, %p19;\n"
    "  st.global.v4.u32   [%rd46], {%r46, %r45, %r44, %r43};\n"
    "$L__BB0_18:\n"
    "  add.s64   %rd51, %rd51, %rd3;\n"
    "  setp.lt.u64   %p23, %rd51, %rd35;\n"
    "  @%p23 bra   $L__BB0_14;\n"
    "  bra.uni   $L__BB0_23;\n"
    "}\n"
    ".visible .entry grammar_apply_mask_bf16(\n"
    "  .param .u64 grammar_apply_mask_bf16_param_0,\n"
    "  .param .u64 grammar_apply_mask_bf16_param_1,\n"
    "  .param .u64 grammar_apply_mask_bf16_param_2,\n"
    "  .param .u64 grammar_apply_mask_bf16_param_3,\n"
    "  .param .u32 grammar_apply_mask_bf16_param_4,\n"
    "  .param .u32 grammar_apply_mask_bf16_param_5,\n"
    "  .param .u32 grammar_apply_mask_bf16_param_6,\n"
    "  .param .u32 grammar_apply_mask_bf16_param_7,\n"
    "  .param .u32 grammar_apply_mask_bf16_param_8,\n"
    "  .param .u64 grammar_apply_mask_bf16_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<34>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .b32   %r<73>;\n"
    "  .reg .b64   %rd<48>;\n"
    "  ld.param.u64   %rd14, [grammar_apply_mask_bf16_param_0];\n"
    "  ld.param.u64   %rd15, [grammar_apply_mask_bf16_param_1];\n"
    "  ld.param.u64   %rd16, [grammar_apply_mask_bf16_param_2];\n"
    "  ld.param.u64   %rd17, [grammar_apply_mask_bf16_param_3];\n"
    "  ld.param.u32   %r13, [grammar_apply_mask_bf16_param_4];\n"
    "  ld.param.u32   %r8, [grammar_apply_mask_bf16_param_5];\n"
    "  ld.param.u32   %r9, [grammar_apply_mask_bf16_param_6];\n"
    "  ld.param.u32   %r10, [grammar_apply_mask_bf16_param_7];\n"
    "  ld.param.u32   %r11, [grammar_apply_mask_bf16_param_8];\n"
    "  ld.param.u64   %rd18, [grammar_apply_mask_bf16_param_9];\n"
    "  mov.u32 %r12, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r12, %r13;\n"
    "  @%p1 bra   $L__BB1_23;\n"
    "  mov.u32 %r14, %tid.x;\n"
    "  mov.u32 %r15, %ctaid.x;\n"
    "  setp.eq.s64   %p2, %rd17, 0;\n"
    "  mov.u32   %r72, %r12;\n"
    "  @%p2 bra   $L__BB1_3;\n"
    "  cvta.to.global.u64   %rd19, %rd17;\n"
    "  mul.wide.u32   %rd20, %r12, 4;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  ld.global.nc.u32   %r72, [%rd21];\n"
    "$L__BB1_3:\n"
    "  setp.eq.s32   %p3, %r72, -1;\n"
    "  setp.ne.s64   %p4, %rd17, 0;\n"
    "  and.pred    %p5, %p4, %p3;\n"
    "  @%p5 bra   $L__BB1_23;\n"
    "  bra.uni   $L__BB1_4;\n"
    "$L__BB1_23:\n"
    "  ret;\n"
    "$L__BB1_4:\n"
    "  setp.lt.s32   %p6, %r72, 0;\n"
    "  setp.ge.u32   %p7, %r72, %r11;\n"
    "  or.pred    %p8, %p6, %p7;\n"
    "  @%p8 bra   $L__BB1_21;\n"
    "  bra.uni   $L__BB1_5;\n"
    "$L__BB1_21:\n"
    "  or.b32    %r69, %r15, %r14;\n"
    "  setp.ne.s32   %p31, %r69, 0;\n"
    "  setp.eq.s64   %p32, %rd18, 0;\n"
    "  or.pred    %p33, %p32, %p31;\n"
    "  @%p33 bra   $L__BB1_23;\n"
    "  mov.u32   %r71, 1;\n"
    "  atom.global.or.b32 %r70, [%rd18], %r71;\n"
    "  bra.uni   $L__BB1_23;\n"
    "$L__BB1_5:\n"
    "  cvta.to.global.u64   %rd22, %rd15;\n"
    "  mul.wide.s32   %rd23, %r72, 4;\n"
    "  add.s64   %rd24, %rd22, %rd23;\n"
    "  ld.global.nc.u32   %r6, [%rd24];\n"
    "  setp.lt.s32   %p9, %r6, 0;\n"
    "  setp.ge.u32   %p10, %r6, %r10;\n"
    "  or.pred    %p11, %p9, %p10;\n"
    "  @%p11 bra   $L__BB1_19;\n"
    "  bra.uni   $L__BB1_6;\n"
    "$L__BB1_19:\n"
    "  or.b32    %r66, %r15, %r14;\n"
    "  setp.ne.s32   %p28, %r66, 0;\n"
    "  setp.eq.s64   %p29, %rd18, 0;\n"
    "  or.pred    %p30, %p29, %p28;\n"
    "  @%p30 bra   $L__BB1_23;\n"
    "  mov.u32   %r68, 1;\n"
    "  atom.global.or.b32 %r67, [%rd18], %r68;\n"
    "  bra.uni   $L__BB1_23;\n"
    "$L__BB1_6:\n"
    "  cvt.u64.u32   %rd1, %r8;\n"
    "  mul.wide.u32   %rd25, %r12, %r8;\n"
    "  cvta.to.global.u64   %rd26, %rd14;\n"
    "  shl.b64   %rd27, %rd25, 1;\n"
    "  add.s64   %rd2, %rd26, %rd27;\n"
    "  mul.wide.u32   %rd3, %r6, %r9;\n"
    "  mov.u32 %r16, %nctaid.x;\n"
    "  mul.wide.u32   %rd4, %r16, 256;\n"
    "  and.b32    %r17, %r8, 7;\n"
    "  setp.eq.s32   %p12, %r17, 0;\n"
    "  @%p12 bra   $L__BB1_12;\n"
    "  mul.wide.u32   %rd28, %r15, 256;\n"
    "  cvt.u64.u32   %rd29, %r14;\n"
    "  add.s64   %rd46, %rd28, %rd29;\n"
    "  setp.ge.u64   %p13, %rd46, %rd1;\n"
    "  @%p13 bra   $L__BB1_23;\n"
    "  cvta.to.global.u64   %rd6, %rd16;\n"
    "$L__BB1_9:\n"
    "  shr.u64   %rd30, %rd46, 5;\n"
    "  add.s64   %rd31, %rd30, %rd3;\n"
    "  shl.b64   %rd32, %rd31, 2;\n"
    "  add.s64   %rd33, %rd6, %rd32;\n"
    "  cvt.u32.u64   %r18, %rd46;\n"
    "  and.b32    %r19, %r18, 31;\n"
    "  mov.u32   %r20, 1;\n"
    "  shl.b32   %r21, %r20, %r19;\n"
    "  ld.global.nc.u32   %r22, [%rd33];\n"
    "  and.b32    %r23, %r22, %r21;\n"
    "  setp.ne.s32   %p14, %r23, 0;\n"
    "  @%p14 bra   $L__BB1_11;\n"
    "  shl.b64   %rd34, %rd46, 1;\n"
    "  add.s64   %rd35, %rd2, %rd34;\n"
    "  mov.u16   %rs1, -128;\n"
    "  st.global.u16   [%rd35], %rs1;\n"
    "$L__BB1_11:\n"
    "  add.s64   %rd46, %rd46, %rd4;\n"
    "  setp.lt.u64   %p15, %rd46, %rd1;\n"
    "  @%p15 bra   $L__BB1_9;\n"
    "  bra.uni   $L__BB1_23;\n"
    "$L__BB1_12:\n"
    "  shr.u32   %r24, %r8, 3;\n"
    "  cvt.u64.u32   %rd9, %r24;\n"
    "  mul.wide.u32   %rd36, %r15, 256;\n"
    "  cvt.u64.u32   %rd37, %r14;\n"
    "  add.s64   %rd47, %rd36, %rd37;\n"
    "  setp.ge.u64   %p16, %rd47, %rd9;\n"
    "  @%p16 bra   $L__BB1_23;\n"
    "  cvta.to.global.u64   %rd40, %rd16;\n"
    "$L__BB1_14:\n"
    "  shr.u64   %rd38, %rd47, 2;\n"
    "  add.s64   %rd39, %rd38, %rd3;\n"
    "  shl.b64   %rd41, %rd39, 2;\n"
    "  add.s64   %rd42, %rd40, %rd41;\n"
    "  cvt.u32.u64   %r25, %rd47;\n"
    "  shl.b32   %r26, %r25, 3;\n"
    "  and.b32    %r27, %r26, 24;\n"
    "  ld.global.nc.u32   %r28, [%rd42];\n"
    "  shr.u32   %r7, %r28, %r27;\n"
    "  cvt.u16.u32   %rs3, %r7;\n"
    "  and.b16    %rs2, %rs3, 255;\n"
    "  shl.b64   %rd43, %rd47, 4;\n"
    "  add.s64   %rd12, %rd2, %rd43;\n"
    "  setp.eq.s16   %p17, %rs2, 255;\n"
    "  @%p17 bra   $L__BB1_18;\n"
    "  setp.ne.s16   %p18, %rs2, 0;\n"
    "  @%p18 bra   $L__BB1_17;\n"
    "  mov.u32   %r29, -8323200;\n"
    "  st.global.v4.u32   [%rd12], {%r29, %r29, %r29, %r29};\n"
    "  bra.uni   $L__BB1_18;\n"
    "$L__BB1_17:\n"
    "  and.b32    %r30, %r7, 128;\n"
    "  ld.global.v4.u32   {%r31, %r32, %r33, %r34}, [%rd12];\n"
    "  and.b32    %r39, %r7, 1;\n"
    "  setp.eq.b32   %p19, %r39, 1;\n"
    "  and.b32    %r40, %r31, 65535;\n"
    "  selp.b32   %r41, %r40, 65408, %p19;\n"
    "  and.b32    %r42, %r7, 2;\n"
    "  setp.eq.s32   %p20, %r42, 0;\n"
    "  and.b32    %r43, %r31, -65536;\n"
    "  selp.b32   %r44, -8388608, %r43, %p20;\n"
    "  and.b32    %r45, %r7, 4;\n"
    "  setp.eq.s32   %p21, %r45, 0;\n"
    "  and.b32    %r46, %r32, 65535;\n"
    "  selp.b32   %r47, 65408, %r46, %p21;\n"
    "  and.b32    %r48, %r7, 8;\n"
    "  setp.eq.s32   %p22, %r48, 0;\n"
    "  and.b32    %r49, %r32, -65536;\n"
    "  selp.b32   %r50, -8388608, %r49, %p22;\n"
    "  and.b32    %r51, %r7, 16;\n"
    "  setp.eq.s32   %p23, %r51, 0;\n"
    "  and.b32    %r52, %r33, 65535;\n"
    "  selp.b32   %r53, 65408, %r52, %p23;\n"
    "  and.b32    %r54, %r7, 32;\n"
    "  setp.eq.s32   %p24, %r54, 0;\n"
    "  and.b32    %r55, %r33, -65536;\n"
    "  selp.b32   %r56, -8388608, %r55, %p24;\n"
    "  and.b32    %r57, %r7, 64;\n"
    "  setp.eq.s32   %p25, %r57, 0;\n"
    "  and.b32    %r58, %r34, 65535;\n"
    "  selp.b32   %r59, 65408, %r58, %p25;\n"
    "  setp.eq.s32   %p26, %r30, 0;\n"
    "  and.b32    %r60, %r34, -65536;\n"
    "  selp.b32   %r61, -8388608, %r60, %p26;\n"
    "  or.b32    %r62, %r59, %r61;\n"
    "  or.b32    %r63, %r53, %r56;\n"
    "  or.b32    %r64, %r47, %r50;\n"
    "  or.b32    %r65, %r41, %r44;\n"
    "  st.global.v4.u32   [%rd12], {%r65, %r64, %r63, %r62};\n"
    "$L__BB1_18:\n"
    "  add.s64   %rd47, %rd47, %rd4;\n"
    "  setp.lt.u64   %p27, %rd47, %rd9;\n"
    "  @%p27 bra   $L__BB1_14;\n"
    "  bra.uni   $L__BB1_23;\n"
    "}\n"
    ".visible .entry grammar_advance_state(\n"
    "  .param .u64 grammar_advance_state_param_0,\n"
    "  .param .u64 grammar_advance_state_param_1,\n"
    "  .param .u64 grammar_advance_state_param_2,\n"
    "  .param .u64 grammar_advance_state_param_3,\n"
    "  .param .u32 grammar_advance_state_param_4,\n"
    "  .param .u32 grammar_advance_state_param_5,\n"
    "  .param .u32 grammar_advance_state_param_6,\n"
    "  .param .u32 grammar_advance_state_param_7,\n"
    "  .param .u64 grammar_advance_state_param_8\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<22>;\n"
    "  .reg .b32   %r<21>;\n"
    "  .reg .b64   %rd<29>;\n"
    "  ld.param.u64   %rd3, [grammar_advance_state_param_0];\n"
    "  ld.param.u64   %rd4, [grammar_advance_state_param_1];\n"
    "  ld.param.u64   %rd5, [grammar_advance_state_param_2];\n"
    "  ld.param.u64   %rd6, [grammar_advance_state_param_3];\n"
    "  ld.param.u32   %rd8, [grammar_advance_state_param_4];\n"
    "  ld.param.u32   %r7, [grammar_advance_state_param_5];\n"
    "  ld.param.u32   %r8, [grammar_advance_state_param_6];\n"
    "  ld.param.u32   %r9, [grammar_advance_state_param_7];\n"
    "  ld.param.u64   %rd7, [grammar_advance_state_param_8];\n"
    "  mov.u32 %r10, %ctaid.x;\n"
    "  mul.wide.u32   %rd9, %r10, 256;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  cvt.u64.u32   %rd10, %r11;\n"
    "  add.s64   %rd1, %rd9, %rd10;\n"
    "  setp.ge.u64   %p1, %rd1, %rd8;\n"
    "  @%p1 bra   $L__BB2_18;\n"
    "  setp.eq.s64   %p2, %rd6, 0;\n"
    "  @%p2 bra   $L__BB2_3;\n"
    "  cvta.to.global.u64   %rd11, %rd6;\n"
    "  shl.b64   %rd12, %rd1, 2;\n"
    "  add.s64   %rd13, %rd11, %rd12;\n"
    "  ld.global.nc.u32   %r20, [%rd13];\n"
    "  bra.uni   $L__BB2_4;\n"
    "$L__BB2_3:\n"
    "  cvt.u32.u64   %r20, %rd1;\n"
    "$L__BB2_4:\n"
    "  setp.eq.s32   %p3, %r20, -1;\n"
    "  setp.ne.s64   %p4, %rd6, 0;\n"
    "  and.pred    %p5, %p4, %p3;\n"
    "  @%p5 bra   $L__BB2_18;\n"
    "  setp.lt.s32   %p6, %r20, 0;\n"
    "  setp.ge.u32   %p7, %r20, %r9;\n"
    "  or.pred    %p8, %p6, %p7;\n"
    "  @%p8 bra   $L__BB2_16;\n"
    "  bra.uni   $L__BB2_6;\n"
    "$L__BB2_16:\n"
    "  setp.eq.s64   %p21, %rd7, 0;\n"
    "  @%p21 bra   $L__BB2_18;\n"
    "  mov.u32   %r19, 1;\n"
    "  atom.global.or.b32 %r18, [%rd7], %r19;\n"
    "  bra.uni   $L__BB2_18;\n"
    "$L__BB2_6:\n"
    "  cvta.to.global.u64   %rd14, %rd3;\n"
    "  mul.wide.s32   %rd15, %r20, 4;\n"
    "  add.s64   %rd2, %rd14, %rd15;\n"
    "  ld.global.u32   %r4, [%rd2];\n"
    "  setp.lt.s32   %p9, %r4, 0;\n"
    "  setp.ge.u32   %p10, %r4, %r8;\n"
    "  or.pred    %p11, %p9, %p10;\n"
    "  @%p11 bra   $L__BB2_14;\n"
    "  bra.uni   $L__BB2_7;\n"
    "$L__BB2_14:\n"
    "  setp.eq.s64   %p20, %rd7, 0;\n"
    "  @%p20 bra   $L__BB2_18;\n"
    "  mov.u32   %r17, 1;\n"
    "  atom.global.or.b32 %r16, [%rd7], %r17;\n"
    "  bra.uni   $L__BB2_18;\n"
    "$L__BB2_7:\n"
    "  cvta.to.global.u64   %rd16, %rd4;\n"
    "  shl.b64   %rd17, %rd1, 2;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  ld.global.nc.u32   %r5, [%rd18];\n"
    "  setp.lt.s32   %p12, %r5, 0;\n"
    "  setp.ge.u32   %p13, %r5, %r7;\n"
    "  or.pred    %p14, %p12, %p13;\n"
    "  @%p14 bra   $L__BB2_12;\n"
    "  bra.uni   $L__BB2_8;\n"
    "$L__BB2_12:\n"
    "  setp.eq.s64   %p19, %rd7, 0;\n"
    "  @%p19 bra   $L__BB2_18;\n"
    "  mov.u32   %r15, 2;\n"
    "  atom.global.or.b32 %r14, [%rd7], %r15;\n"
    "  bra.uni   $L__BB2_18;\n"
    "$L__BB2_8:\n"
    "  mul.wide.u32   %rd19, %r4, %r7;\n"
    "  cvt.u64.u32   %rd20, %r5;\n"
    "  add.s64   %rd21, %rd19, %rd20;\n"
    "  cvta.to.global.u64   %rd22, %rd5;\n"
    "  shl.b64   %rd23, %rd21, 2;\n"
    "  add.s64   %rd24, %rd22, %rd23;\n"
    "  ld.global.nc.u32   %r6, [%rd24];\n"
    "  setp.lt.s32   %p15, %r6, 0;\n"
    "  setp.ge.u32   %p16, %r6, %r8;\n"
    "  or.pred    %p17, %p15, %p16;\n"
    "  @%p17 bra   $L__BB2_10;\n"
    "  bra.uni   $L__BB2_9;\n"
    "$L__BB2_10:\n"
    "  setp.eq.s64   %p18, %rd7, 0;\n"
    "  @%p18 bra   $L__BB2_18;\n"
    "  mov.u32   %r13, 4;\n"
    "  atom.global.or.b32 %r12, [%rd7], %r13;\n"
    "  bra.uni   $L__BB2_18;\n"
    "$L__BB2_9:\n"
    "  st.global.u32   [%rd2], %r6;\n"
    "$L__BB2_18:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry grammar_decode_feed(\n"
    "  .param .u64 grammar_decode_feed_param_0,\n"
    "  .param .u64 grammar_decode_feed_param_1,\n"
    "  .param .u64 grammar_decode_feed_param_2,\n"
    "  .param .u64 grammar_decode_feed_param_3,\n"
    "  .param .u64 grammar_decode_feed_param_4,\n"
    "  .param .u32 grammar_decode_feed_param_5,\n"
    "  .param .u32 grammar_decode_feed_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<11>;\n"
    "  .reg .b32   %r<13>;\n"
    "  .reg .b64   %rd<20>;\n"
    "  ld.param.u64   %rd3, [grammar_decode_feed_param_0];\n"
    "  ld.param.u64   %rd4, [grammar_decode_feed_param_1];\n"
    "  ld.param.u64   %rd5, [grammar_decode_feed_param_2];\n"
    "  ld.param.u64   %rd6, [grammar_decode_feed_param_3];\n"
    "  ld.param.u64   %rd7, [grammar_decode_feed_param_4];\n"
    "  ld.param.u32   %r5, [grammar_decode_feed_param_5];\n"
    "  ld.param.u32   %r6, [grammar_decode_feed_param_6];\n"
    "  cvta.to.global.u64   %rd1, %rd7;\n"
    "  mov.u32 %r7, %tid.x;\n"
    "  setp.eq.s64   %p1, %rd7, 0;\n"
    "  mov.u32   %r12, 0;\n"
    "  @%p1 bra   $L__BB3_2;\n"
    "  ld.global.u32   %r12, [%rd1];\n"
    "$L__BB3_2:\n"
    "  setp.ge.u32   %p2, %r7, %r5;\n"
    "  @%p2 bra   $L__BB3_5;\n"
    "  cvt.u64.u32   %rd2, %r7;\n"
    "  cvta.to.global.u64   %rd8, %rd3;\n"
    "  mul.wide.u32   %rd9, %r7, 4;\n"
    "  add.s64   %rd10, %rd8, %rd9;\n"
    "  ld.global.nc.u32   %r4, [%rd10];\n"
    "  cvta.to.global.u64   %rd11, %rd4;\n"
    "  add.s64   %rd12, %rd11, %rd9;\n"
    "  st.global.u32   [%rd12], %r4;\n"
    "  cvta.to.global.u64   %rd13, %rd5;\n"
    "  add.s64   %rd14, %rd13, %rd9;\n"
    "  ld.global.u32   %r9, [%rd14];\n"
    "  add.s32   %r10, %r9, 1;\n"
    "  st.global.u32   [%rd14], %r10;\n"
    "  setp.eq.s64   %p4, %rd6, 0;\n"
    "  or.pred    %p5, %p4, %p1;\n"
    "  setp.ge.u32   %p6, %r12, %r6;\n"
    "  or.pred    %p7, %p5, %p6;\n"
    "  @%p7 bra   $L__BB3_5;\n"
    "  mul.wide.u32   %rd15, %r12, %r5;\n"
    "  add.s64   %rd16, %rd15, %rd2;\n"
    "  cvta.to.global.u64   %rd17, %rd6;\n"
    "  shl.b64   %rd18, %rd16, 2;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  st.global.u32   [%rd19], %r4;\n"
    "$L__BB3_5:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p9, %r7, 0;\n"
    "  or.pred    %p10, %p1, %p9;\n"
    "  @%p10 bra   $L__BB3_7;\n"
    "  add.s32   %r11, %r12, 1;\n"
    "  st.global.u32   [%rd1], %r11;\n"
    "$L__BB3_7:\n"
    "  ret;\n"
    "}\n";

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
    RtSlot *s;
    CUdeviceptr p;
    uint64_t bytes;
} RtGrArg;

static bool rt_gr_u32(const char *s, uint32_t lo, uint32_t hi, uint32_t *out) {
    uint64_t v = 0;
    if (!rt_parse_u64(s, &v) || v < lo || v > hi) return false;
    *out = (uint32_t)v;
    return true;
}

/* Parses handle[+elem_offset]; accepts 0 when optional is true; dt1/dt2 allow two dtypes (-1 = unused). */
static bool rt_gr_arg(RtState *st, const char *tok, bool optional, int dt1, int dt2, uint64_t need, RtGrArg *out) {
    out->s = NULL;
    out->p = 0;
    out->bytes = 0;
    if (strcmp(tok, "0") == 0) return optional;
    const char *plus = strchr(tok, '+');
    char hb[64];
    uint64_t h = 0, off = 0;
    if (plus) {
        size_t n = (size_t)(plus - tok);
        if (n == 0 || n >= sizeof(hb)) return false;
        memcpy(hb, tok, n);
        hb[n] = '\0';
        if (!rt_parse_u64(hb, &h) || !rt_parse_u64(plus + 1, &off)) return false;
    } else if (!rt_parse_u64(tok, &h)) {
        return false;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    bool dt_ok = (dt1 < 0) || ((int)s->dtype == dt1) || (dt2 >= 0 && (int)s->dtype == dt2);
    if (!dt_ok) return false;
    size_t es = rt_dtype_size(s->dtype);
    if (es == 0) return false;
    uint64_t end_elem = 0;
    if (__builtin_add_overflow(off, need, &end_elem) || end_elem > (uint64_t)s->numel) return false;
    uint64_t byte_off = 0, byte_len = 0;
    if (__builtin_mul_overflow(off, (uint64_t)es, &byte_off)) return false;
    if (__builtin_mul_overflow(need, (uint64_t)es, &byte_len)) return false;
    out->s = s;
    out->p = s->dev_ptr + byte_off;
    out->bytes = byte_len;
    return true;
}

static bool rt_gr_overlap(const RtGrArg *a, const RtGrArg *b) {
    if (!a->s || !b->s || a->bytes == 0 || b->bytes == 0) return false;
    return a->p < b->p + b->bytes && b->p < a->p + a->bytes;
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
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_GRAMMAR_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR module load failed (%d)", (int)r);
        return false;
    }
    static const char *const names[RT_GR_FN_COUNT] = {
        "grammar_apply_mask_f32",
        "grammar_apply_mask_bf16",
        "grammar_advance_state",
        "grammar_decode_feed",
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
}

static void rt_cuda_grammar_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->cu.grammar_mod) return;
    char ec[64] = {0}, eb[256] = {0};
    (void)rt_cuda_grammar_ensure_module(st, ec, eb, sizeof(eb));
}

static int rt_gr_apply_mask(RtState *st, char **a, bool is_bf16, char *errcode, char *errbuf, size_t errsz) {
    uint32_t B = 0, V = 0, num_states = 0, max_seqs = 0;
    if (!rt_gr_u32(a[4], 1u, 65535u, &B) || !rt_gr_u32(a[5], 1u, 1u << 24, &V) ||
        !rt_gr_u32(a[6], 1u, 1u << 20, &num_states) || !rt_gr_u32(a[7], 1u, 65536u, &max_seqs))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: bad scalar bounds (B, V, num_states, max_seqs)");
    uint32_t words = (V + 31u) / 32u;
    uint64_t lg_n = 0, bm_n = 0;
    if (__builtin_mul_overflow((uint64_t)B, (uint64_t)V, &lg_n) ||
        __builtin_mul_overflow((uint64_t)num_states, (uint64_t)words, &bm_n))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: dimension overflow");
    RtGrArg lg, states, bm, rmap, errout;
    if (!rt_gr_arg(st, a[0], false, is_bf16 ? DT_BF16 : DT_F32, -1, lg_n, &lg))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid logits tensor or bounds");
    if (!rt_gr_arg(st, a[1], false, DT_I32, -1, (uint64_t)max_seqs, &states))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid state_ids tensor or bounds");
    if (!rt_gr_arg(st, a[2], false, DT_U32, DT_I32, bm_n, &bm))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid bitmask tensor or bounds");
    if (!rt_gr_arg(st, a[3], true, DT_I32, -1, (uint64_t)B, &rmap))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid row_map tensor or bounds");
    if (!rt_gr_arg(st, a[8], true, DT_I32, DT_U32, 1u, &errout))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid err_out tensor");
    if (!rmap.s && max_seqs < B)
        RT_GR_BAD("GRAMMAR_APPLY_MASK: max_seqs must be >= B when row_map is 0");
    /* 16-byte alignment required for vectorized uint4 path */
    if (((is_bf16 && (V & 7u) == 0u) || (!is_bf16 && (V & 3u) == 0u)) && ((lg.p & 15u) != 0u))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: logits pointer must be 16-byte aligned for vectorized path");
    if ((bm.p & 3u) != 0u || (states.p & 3u) != 0u || (rmap.s && (rmap.p & 3u) != 0u) || (errout.s && (errout.p & 3u) != 0u))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: misaligned auxiliary buffer");
    /* Strict aliasing checks */
    if (rt_gr_overlap(&lg, &states) || rt_gr_overlap(&lg, &bm) || rt_gr_overlap(&lg, &rmap) || rt_gr_overlap(&lg, &errout))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: logits aliases auxiliary buffer");
    if (rt_gr_overlap(&errout, &states) || rt_gr_overlap(&errout, &bm) || rt_gr_overlap(&errout, &rmap))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: err_out aliases input buffer");
    if (!rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t work = is_bf16 ? ((V & 7u) == 0u ? (V >> 3) : V) : ((V & 3u) == 0u ? (V >> 2) : V);
    uint32_t gx = (work + 255u) / 256u;
    if (gx == 0u) gx = 1u;
    if (gx > 128u) gx = 128u;
    void *params[] = { &lg.p, &states.p, &bm.p, &rmap.p, &B, &V, &words, &num_states, &max_seqs, &errout.p };
    CUfunction fn = st->cu.grammar_fn[is_bf16 ? RT_GR_FN_MASK_BF16 : RT_GR_FN_MASK_F32];
    CUresult r = st->cu.cuLaunchKernel(fn, gx, B, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_APPLY_MASK launch failed (%d)", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_gr_advance_state(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t B = 0, V = 0, num_states = 0, max_seqs = 0;
    if (!rt_gr_u32(a[4], 1u, 65535u, &B) || !rt_gr_u32(a[5], 1u, 1u << 24, &V) ||
        !rt_gr_u32(a[6], 1u, 1u << 20, &num_states) || !rt_gr_u32(a[7], 1u, 65536u, &max_seqs))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: bad scalar bounds");
    uint64_t nt_n = 0;
    if (__builtin_mul_overflow((uint64_t)num_states, (uint64_t)V, &nt_n))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: next_state table overflow");
    RtGrArg states, sampled, next_tab, rmap, errout;
    if (!rt_gr_arg(st, a[0], false, DT_I32, -1, (uint64_t)max_seqs, &states))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid state_ids tensor");
    if (!rt_gr_arg(st, a[1], false, DT_I32, -1, (uint64_t)B, &sampled))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid sampled_tok tensor");
    if (!rt_gr_arg(st, a[2], false, DT_I32, -1, nt_n, &next_tab))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid next_state tensor");
    if (!rt_gr_arg(st, a[3], true, DT_I32, -1, (uint64_t)B, &rmap))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid row_map tensor");
    if (!rt_gr_arg(st, a[8], true, DT_I32, DT_U32, 1u, &errout))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid err_out tensor");
    if (!rmap.s && max_seqs < B)
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: max_seqs must be >= B when row_map is 0");
    if (rt_gr_overlap(&states, &sampled) || rt_gr_overlap(&states, &next_tab) ||
        rt_gr_overlap(&states, &rmap) || rt_gr_overlap(&states, &errout))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: state_ids aliases input/err buffer");
    if (rt_gr_overlap(&errout, &sampled) || rt_gr_overlap(&errout, &next_tab) || rt_gr_overlap(&errout, &rmap))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: err_out aliases input buffer");
    if (!rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t gx = (B + 255u) / 256u;
    void *params[] = { &states.p, &sampled.p, &next_tab.p, &rmap.p, &B, &V, &num_states, &max_seqs, &errout.p };
    CUresult r = st->cu.cuLaunchKernel(st->cu.grammar_fn[RT_GR_FN_ADVANCE], gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_ADVANCE_STATE launch failed (%d)", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_gr_decode_feed(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t B = 0, max_steps = 0;
    if (!rt_gr_u32(a[5], 1u, 256u, &B) || !rt_gr_u32(a[6], 1u, 65536u, &max_steps))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: bad scalar bounds (1 <= B <= 256, 1 <= max_steps <= 65536)");
    uint64_t hist_n = 0;
    if (__builtin_mul_overflow((uint64_t)max_steps, (uint64_t)B, &hist_n))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: history size overflow");
    RtGrArg sampled, meta_ids, meta_pos0, hist, ctr;
    if (!rt_gr_arg(st, a[0], false, DT_I32, -1, (uint64_t)B, &sampled) ||
        !rt_gr_arg(st, a[1], false, DT_I32, -1, (uint64_t)B, &meta_ids) ||
        !rt_gr_arg(st, a[2], false, DT_I32, -1, (uint64_t)B, &meta_pos0) ||
        !rt_gr_arg(st, a[3], true, DT_I32, -1, hist_n, &hist) ||
        !rt_gr_arg(st, a[4], true, DT_U32, DT_I32, 1u, &ctr))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: invalid tensor argument");
    if (rt_gr_overlap(&sampled, &meta_ids) || rt_gr_overlap(&sampled, &meta_pos0) ||
        rt_gr_overlap(&meta_ids, &meta_pos0) || rt_gr_overlap(&hist, &sampled) ||
        rt_gr_overlap(&hist, &meta_ids) || rt_gr_overlap(&hist, &meta_pos0) ||
        rt_gr_overlap(&ctr, &sampled) || rt_gr_overlap(&ctr, &meta_ids) ||
        rt_gr_overlap(&ctr, &meta_pos0) || rt_gr_overlap(&ctr, &hist))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: overlapping buffers");
    if (!rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz)) return -1;
    void *params[] = { &sampled.p, &meta_ids.p, &meta_pos0.p, &hist.p, &ctr.p, &B, &max_steps };
    CUresult r = st->cu.cuLaunchKernel(st->cu.grammar_fn[RT_GR_FN_FEED], 1u, 1u, 1u, 256u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_DECODE_FEED launch failed (%d)", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_gr_set_states(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) RT_GR_BAD("GRAMMAR_SET_STATES cannot run during CUDA Graph capture");
    uint32_t num_states = 0;
    if (!rt_gr_u32(a[2], 1u, 1u << 20, &num_states))
        RT_GR_BAD("GRAMMAR_SET_STATES: invalid num_states");
    const char *csv = a[1];
    if (!csv || !csv[0]) RT_GR_BAD("GRAMMAR_SET_STATES: empty state list");
    uint32_t count = 1u;
    for (const char *p = csv; *p; ++p) if (*p == ',') count++;
    if (count > 65536u) RT_GR_BAD("GRAMMAR_SET_STATES: too many states");
    RtGrArg dst;
    if (!rt_gr_arg(st, a[0], false, DT_I32, -1, (uint64_t)count, &dst))
        RT_GR_BAD("GRAMMAR_SET_STATES: invalid dst slot or insufficient capacity");
    int32_t *host = (int32_t *)malloc((size_t)count * sizeof(int32_t));
    if (!host) {
        RT_GR_ERR("ERR_OOM", "GRAMMAR_SET_STATES: host allocation failed");
        return -1;
    }
    const char *p = csv;
    uint32_t idx = 0u;
    while (idx < count) {
        const char *c = strchr(p, ',');
        size_t n = c ? (size_t)(c - p) : strlen(p);
        char tb[32];
        if (n == 0 || n >= sizeof(tb)) { free(host); RT_GR_BAD("GRAMMAR_SET_STATES: malformed integer"); }
        memcpy(tb, p, n);
        tb[n] = '\0';
        int64_t v = 0;
        if (!rt_parse_i64(tb, &v) || v < 0 || v >= (int64_t)num_states) {
            free(host);
            RT_GR_BAD("GRAMMAR_SET_STATES: state_id %" PRId64 " out of range [0, %u)", v, num_states);
        }
        host[idx++] = (int32_t)v;
        if (!c) break;
        p = c + 1;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(dst.p, host, (size_t)count * sizeof(int32_t)) != CUDA_SUCCESS) {
        free(host);
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_SET_STATES HtoD failed");
        return -1;
    }
    free(host);
    return 1;
}

static int rt_gr_check_err(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) RT_GR_BAD("GRAMMAR_CHECK_ERR cannot run during CUDA Graph capture");
    RtGrArg errout;
    if (!rt_gr_arg(st, a[0], false, DT_I32, DT_U32, 1u, &errout))
        RT_GR_BAD("GRAMMAR_CHECK_ERR: invalid err_out tensor");
    uint32_t flag = 0u;
    if (rt_cuda_sync(st) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&flag, errout.p, sizeof(flag)) != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_CHECK_ERR DtoH failed");
        return -1;
    }
    if (flag != 0u) {
        uint32_t zero = 0u;
        (void)st->cu.cuMemcpyHtoD_v2(errout.p, &zero, sizeof(zero));
        RT_GR_BAD("GRAMMAR_CHECK_ERR: device OOB fault (mask=0x%x: %s%s%s)", flag,
                  (flag & 1u) ? "oob_state_or_seq " : "",
                  (flag & 2u) ? "oob_token " : "",
                  (flag & 4u) ? "invalid_transition" : "");
    }
    return 1;
}

static int rt_cuda_grammar_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                        char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "GRAMMAR_", 8) != 0) return 0;
    (void)psz;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"GRAMMAR_PREPARE", 0},
        {"GRAMMAR_APPLY_MASK_F32", 9},
        {"GRAMMAR_APPLY_MASK_BF16", 9},
        {"GRAMMAR_ADVANCE_STATE", 9},
        {"GRAMMAR_DECODE_FEED", 7},
        {"GRAMMAR_SET_STATES", 3},
        {"GRAMMAR_CHECK_ERR", 1},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) { vi = i; break; }
    }
    if (vi < 0) {
        RT_GR_ERR("ERR_PARSE", "unknown GRAMMAR verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_GR_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!st->is_cuda || !st->cu.loaded) {
        RT_GR_ERR("ERR_UNSUPPORTED", "GRAMMAR kernels require a live CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_gr_apply_mask(st, a, false, errcode, errbuf, errsz);
        case 2: return rt_gr_apply_mask(st, a, true, errcode, errbuf, errsz);
        case 3: return rt_gr_advance_state(st, a, errcode, errbuf, errsz);
        case 4: return rt_gr_decode_feed(st, a, errcode, errbuf, errsz);
        case 5: return rt_gr_set_states(st, a, errcode, errbuf, errsz);
        case 6: return rt_gr_check_err(st, a, errcode, errbuf, errsz);
        default: return -1;
    }
}

#undef RT_GR_ERR
#undef RT_GR_BAD

#endif /* ALIEN_ML_RT_CUDA_GRAMMAR_H */
