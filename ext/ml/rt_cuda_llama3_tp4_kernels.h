#ifndef ALIEN_ML_RT_CUDA_LLAMA3_TP4_KERNELS_H
#define ALIEN_ML_RT_CUDA_LLAMA3_TP4_KERNELS_H

#include "rt_common.h"

/* The serving path reuses the W4T, Transformer, PagedAttention, and sampling
 * modules. These kernels handle weight fixtures and the vocab shard layout. */
static const char rt_llama3_tp4_ptx[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    /*
     * Each thread writes the eight unsigned INT4 codes for one row-major U32
     * word. Hashing global coordinates lets each rank generate its own slice
     * of the same matrix without materializing the unsharded weight.
     */
    ".visible .entry alien_llama3_fill_words(\n"
    "    .param .u64 weights, .param .u32 row_stride,\n"
    "    .param .u32 row_offset, .param .u32 word_offset, .param .u32 seed\n"
    ") {\n"
    "    .reg .pred %outside;\n"
    "    .reg .b32 %row, %word, %cols, %off, %a, %b, %hash, %shift;\n"
    "    .reg .b64 %dst, %row_idx, %col_idx;\n"
    "    mov.u32 %row, %ctaid.y;\n"
    "    mov.u32 %word, %ctaid.x;\n"
    "    mov.u32 %shift, %tid.x;\n"
    "    shl.b32 %word, %word, 8;\n"
    "    add.u32 %word, %word, %shift;\n"
    "    ld.param.u32 %cols, [row_stride];\n"
    "    setp.ge.u32 %outside, %word, %cols;\n"
    "    @%outside ret;\n"
    "    ld.param.u32 %off, [row_offset];\n"
    "    add.u32 %a, %row, %off;\n"
    "    mul.lo.u32 %a, %a, 0x9e3779b9;\n"
    "    ld.param.u32 %off, [word_offset];\n"
    "    add.u32 %b, %word, %off;\n"
    "    mul.lo.u32 %b, %b, 0x85ebca6b;\n"
    "    ld.param.u32 %hash, [seed];\n"
    "    xor.b32 %hash, %hash, %a;\n"
    "    xor.b32 %hash, %hash, %b;\n"
    "    shr.u32 %shift, %hash, 16;\n"
    "    xor.b32 %hash, %hash, %shift;\n"
    "    mul.lo.u32 %hash, %hash, 0x7feb352d;\n"
    "    shr.u32 %shift, %hash, 15;\n"
    "    xor.b32 %hash, %hash, %shift;\n"
    "    mul.lo.u32 %hash, %hash, 0x846ca68b;\n"
    "    shr.u32 %shift, %hash, 16;\n"
    "    xor.b32 %hash, %hash, %shift;\n"
    "    ld.param.u64 %dst, [weights];\n"
    "    mul.wide.u32 %row_idx, %row, %cols;\n"
    "    mul.wide.u32 %col_idx, %word, 4;\n"
    "    shl.b64 %row_idx, %row_idx, 2;\n"
    "    add.u64 %dst, %dst, %row_idx;\n"
    "    add.u64 %dst, %dst, %col_idx;\n"
    "    st.global.u32 [%dst], %hash;\n"
    "    ret;\n"
    "}\n"
    /*
     * Only the rank owning a token writes a nonzero embedding row. Decode
     * one nibble per BF16 output using the scale of the corresponding group.
     */
    ".visible .entry alien_llama3_embed(\n"
    "    .param .u64 output, .param .u64 weights, .param .u64 scales, .param .u64 tokens,\n"
    "    .param .u32 dim, .param .u32 local_vocab, .param .u32 vocab_offset,\n"
    "    .param .u32 weight_stride, .param .u32 scale_stride\n"
    ") {\n"
    "    .reg .pred %outside, %other_rank;\n"
    "    .reg .b16 %result;\n"
    "    .reg .b32 %row, %col, %width, %token, %vocab, %voff, %stride, %pos, %raw, %shift;\n"
    "    .reg .b64 %dst, %src, %row_idx, %col_idx;\n"
    "    .reg .f32 %scale, %value;\n"
    "    mov.u32 %row, %ctaid.y;\n"
    "    mov.u32 %col, %ctaid.x;\n"
    "    mov.u32 %token, %tid.x;\n"
    "    shl.b32 %col, %col, 8;\n"
    "    add.u32 %col, %col, %token;\n"
    "    ld.param.u32 %width, [dim];\n"
    "    setp.ge.u32 %outside, %col, %width;\n"
    "    @%outside ret;\n"
    "    ld.param.u64 %src, [tokens];\n"
    "    mul.wide.u32 %row_idx, %row, 4;\n"
    "    add.u64 %src, %src, %row_idx;\n"
    "    ld.global.u32 %token, [%src];\n"
    "    ld.param.u32 %voff, [vocab_offset];\n"
    "    ld.param.u32 %vocab, [local_vocab];\n"
    "    setp.lt.s32 %other_rank, %token, 0;\n"
    "    sub.u32 %token, %token, %voff;\n"
    "    setp.ge.or.u32 %other_rank, %token, %vocab, %other_rank;\n"
    "    mov.b16 %result, 0;\n"
    "    @%other_rank bra store_embedding;\n"
    "    ld.param.u64 %src, [weights];\n"
    "    ld.param.u32 %stride, [weight_stride];\n"
    "    mul.wide.u32 %row_idx, %token, %stride;\n"
    "    shr.u32 %pos, %col, 3;\n"
    "    mul.wide.u32 %col_idx, %pos, 4;\n"
    "    shl.b64 %row_idx, %row_idx, 2;\n"
    "    add.u64 %src, %src, %row_idx;\n"
    "    add.u64 %src, %src, %col_idx;\n"
    "    ld.global.u32 %raw, [%src];\n"
    "    and.b32 %shift, %col, 7;\n"
    "    shl.b32 %shift, %shift, 2;\n"
    "    bfe.u32 %raw, %raw, %shift, 4;\n"
    "    sub.s32 %raw, %raw, 8;\n"
    "    cvt.rn.f32.s32 %value, %raw;\n"
    "    ld.param.u64 %src, [scales];\n"
    "    ld.param.u32 %stride, [scale_stride];\n"
    "    mul.wide.u32 %row_idx, %token, %stride;\n"
    "    shr.u32 %pos, %col, 7;\n"
    "    mul.wide.u32 %col_idx, %pos, 4;\n"
    "    shl.b64 %row_idx, %row_idx, 2;\n"
    "    add.u64 %src, %src, %row_idx;\n"
    "    add.u64 %src, %src, %col_idx;\n"
    "    ld.global.f32 %scale, [%src];\n"
    "    mul.rn.f32 %value, %value, %scale;\n"
    "    cvt.rn.bf16.f32 %result, %value;\n"
    "store_embedding:\n"
    "    ld.param.u64 %dst, [output];\n"
    "    mul.wide.u32 %row_idx, %row, %width;\n"
    "    mul.wide.u32 %col_idx, %col, 2;\n"
    "    shl.b64 %row_idx, %row_idx, 1;\n"
    "    add.u64 %dst, %dst, %row_idx;\n"
    "    add.u64 %dst, %dst, %col_idx;\n"
    "    st.global.b16 [%dst], %result;\n"
    "    ret;\n"
    "}\n"
    /* Move [rank,batch,local_vocab] into [batch,rank,local_vocab] for S14. */
    ".visible .entry alien_llama3_transpose_logits(\n"
    "    .param .u64 output, .param .u64 input, .param .u32 local_vocab\n"
    ") {\n"
    "    .reg .pred %outside;\n"
    "    .reg .b16 %logit;\n"
    "    .reg .b32 %col, %row, %rank, %vocab, %batch, %world, %src_slab, %dst_slab;\n"
    "    .reg .b64 %src, %dst, %src_idx, %dst_idx, %col_idx;\n"
    "    mov.u32 %col, %ctaid.x;\n"
    "    mov.u32 %row, %tid.x;\n"
    "    shl.b32 %col, %col, 8;\n"
    "    add.u32 %col, %col, %row;\n"
    "    ld.param.u32 %vocab, [local_vocab];\n"
    "    setp.ge.u32 %outside, %col, %vocab;\n"
    "    @%outside ret;\n"
    "    mov.u32 %row, %ctaid.y;\n"
    "    mov.u32 %rank, %ctaid.z;\n"
    "    mov.u32 %batch, %nctaid.y;\n"
    "    mov.u32 %world, %nctaid.z;\n"
    "    mad.lo.u32 %src_slab, %rank, %batch, %row;\n"
    "    mad.lo.u32 %dst_slab, %row, %world, %rank;\n"
    "    ld.param.u64 %src, [input];\n"
    "    ld.param.u64 %dst, [output];\n"
    "    mul.wide.u32 %src_idx, %src_slab, %vocab;\n"
    "    mul.wide.u32 %dst_idx, %dst_slab, %vocab;\n"
    "    mul.wide.u32 %col_idx, %col, 2;\n"
    "    shl.b64 %src_idx, %src_idx, 1;\n"
    "    shl.b64 %dst_idx, %dst_idx, 1;\n"
    "    add.u64 %src, %src, %src_idx;\n"
    "    add.u64 %src, %src, %col_idx;\n"
    "    add.u64 %dst, %dst, %dst_idx;\n"
    "    add.u64 %dst, %dst, %col_idx;\n"
    "    ld.global.b16 %logit, [%src];\n"
    "    st.global.b16 [%dst], %logit;\n"
    "    ret;\n"
    "}\n"
    /* Refresh graph-stable scalar position and the per-sequence paged KV inputs. */
    ".visible .entry alien_llama3_metadata(\n"
    "    .param .u64 pos, .param .u64 ctx, .param .u64 slots,\n"
    "    .param .u32 step, .param .u32 batch, .param .u32 capacity\n"
    ") .maxntid 256, 1, 1 {\n"
    "    .reg .u32 %b, %tmp, %step, %batch, %capacity;\n"
    "    .reg .u64 %pos, %ctx, %slots, %byte_offset;\n"
    "    .reg .pred %outside, %first;\n"
    "    mov.u32 %b, %ctaid.x;\n"
    "    mov.u32 %tmp, %tid.x;\n"
    "    shl.b32 %b, %b, 8;\n"
    "    add.u32 %b, %b, %tmp;\n"
    "    ld.param.u32 %batch, [batch];\n"
    "    setp.ge.u32 %outside, %b, %batch;\n"
    "    @%outside ret;\n"
    "    ld.param.u32 %step, [step];\n"
    "    ld.param.u32 %capacity, [capacity];\n"
    "    ld.param.u64 %pos, [pos];\n"
    "    setp.eq.u32 %first, %b, 0;\n"
    "    @%first st.global.u32 [%pos], %step;\n"
    "    ld.param.u64 %ctx, [ctx];\n"
    "    ld.param.u64 %slots, [slots];\n"
    "    mul.wide.u32 %byte_offset, %b, 4;\n"
    "    add.u64 %ctx, %ctx, %byte_offset;\n"
    "    add.u64 %slots, %slots, %byte_offset;\n"
    "    add.u32 %tmp, %step, 1;\n"
    "    st.global.u32 [%ctx], %tmp;\n"
    "    mad.lo.u32 %tmp, %b, %capacity, %step;\n"
    "    st.global.u32 [%slots], %tmp;\n"
    "    ret;\n"
    "}\n"
    /*
     * Device-resident variant for the whole-step CUDA Graph (persist-dist C5): the step lives in device
     * memory, so one captured graph replays every decode step. One CTA: every thread reads the step and
     * the barrier orders those reads before thread 0 advances it for the next replay. The step is clamped
     * to capacity - 1, so a host bookkeeping error can never write outside the paged cache.
     */
    ".visible .entry alien_llama3_metadata_dev(\n"
    "    .param .u64 pos, .param .u64 ctx, .param .u64 slots,\n"
    "    .param .u64 step_ptr, .param .u32 batch, .param .u32 capacity\n"
    ") .maxntid 256, 1, 1 {\n"
    "    .reg .u32 %b, %tmp, %step, %batch, %capacity;\n"
    "    .reg .u64 %pos, %ctx, %slots, %sp, %byte_offset;\n"
    "    .reg .pred %outside, %first;\n"
    "    mov.u32 %b, %tid.x;\n"
    "    ld.param.u64 %sp, [step_ptr];\n"
    "    ld.param.u32 %capacity, [capacity];\n"
    "    ld.global.u32 %step, [%sp];\n"
    "    sub.u32 %tmp, %capacity, 1;\n"
    "    min.u32 %step, %step, %tmp;\n"
    "    bar.sync 0;\n"
    "    setp.eq.u32 %first, %b, 0;\n"
    "    add.u32 %tmp, %step, 1;\n"
    "    @%first st.global.u32 [%sp], %tmp;\n"
    "    ld.param.u64 %pos, [pos];\n"
    "    @%first st.global.u32 [%pos], %step;\n"
    "    ld.param.u32 %batch, [batch];\n"
    "    setp.ge.u32 %outside, %b, %batch;\n"
    "    @%outside ret;\n"
    "    ld.param.u64 %ctx, [ctx];\n"
    "    ld.param.u64 %slots, [slots];\n"
    "    mul.wide.u32 %byte_offset, %b, 4;\n"
    "    add.u64 %ctx, %ctx, %byte_offset;\n"
    "    add.u64 %slots, %slots, %byte_offset;\n"
    "    st.global.u32 [%ctx], %tmp;\n"
    "    mad.lo.u32 %tmp, %b, %capacity, %step;\n"
    "    st.global.u32 [%slots], %tmp;\n"
    "    ret;\n"
    "}\n"
    /*
     * W5 speculative verify metadata: bc = the broadcast f32 record {p, t_0 .. t_{rows-1}} (rank 0's values, exact
     * integers). Row j is position p + j of ONE sequence (every row of the block table names the same pages):
     * tokens[j] = t_j (clamped to the vocabulary), ctx[j] = p + j + 1, slots[j] = p + j; the scalar RoPE base pos = p.
     * p is clamped to [0, capacity - rows], so a bad record can never write outside the paged cache. One CTA.
     */
    ".visible .entry alien_llama3_spec_unpack(\n"
    "    .param .u64 bc, .param .u64 tokens, .param .u64 pos, .param .u64 ctx, .param .u64 slots,\n"
    "    .param .u32 rows, .param .u32 capacity, .param .u32 vocab\n"
    ") .maxntid 256, 1, 1 {\n"
    "    .reg .u32 %b, %tmp, %rows, %capacity, %vocab, %tok;\n"
    "    .reg .s32 %p, %hi, %st;\n"
    "    .reg .f32 %f;\n"
    "    .reg .u64 %bc, %tokens, %pos, %ctx, %slots, %off;\n"
    "    .reg .pred %outside, %first;\n"
    "    mov.u32 %b, %tid.x;\n"
    "    ld.param.u64 %bc, [bc];\n"
    "    ld.param.u32 %rows, [rows];\n"
    "    ld.param.u32 %capacity, [capacity];\n"
    "    ld.param.u32 %vocab, [vocab];\n"
    "    ld.global.f32 %f, [%bc];\n"
    "    cvt.rzi.s32.f32 %p, %f;\n"
    "    sub.u32 %tmp, %capacity, %rows;\n"
    "    mov.b32 %hi, %tmp;\n"
    "    min.s32 %p, %p, %hi;\n"
    "    max.s32 %p, %p, 0;\n"
    "    setp.eq.u32 %first, %b, 0;\n"
    "    ld.param.u64 %pos, [pos];\n"
    "    @%first st.global.s32 [%pos], %p;\n"
    "    setp.ge.u32 %outside, %b, %rows;\n"
    "    @%outside ret;\n"
    "    mul.wide.u32 %off, %b, 4;\n"
    "    add.u64 %bc, %bc, %off;\n"
    "    ld.global.f32 %f, [%bc+4];\n"
    "    cvt.rzi.u32.f32 %tok, %f;\n"
    "    sub.u32 %tmp, %vocab, 1;\n"
    "    min.u32 %tok, %tok, %tmp;\n"
    "    ld.param.u64 %tokens, [tokens];\n"
    "    ld.param.u64 %ctx, [ctx];\n"
    "    ld.param.u64 %slots, [slots];\n"
    "    add.u64 %tokens, %tokens, %off;\n"
    "    add.u64 %ctx, %ctx, %off;\n"
    "    add.u64 %slots, %slots, %off;\n"
    "    st.global.u32 [%tokens], %tok;\n"
    "    mov.b32 %st, %b;\n"
    "    add.s32 %st, %st, %p;\n"
    "    st.global.s32 [%slots], %st;\n"
    "    add.s32 %st, %st, 1;\n"
    "    st.global.s32 [%ctx], %st;\n"
    "    ret;\n"
    "}\n"
    /* persist-dist C6: alien_llama3_add_rmsnorm (fused residual add + RMSNorm, one 16-byte chunk per thread) and
     * alien_llama3_qkv_split, generated from the CUDA C source in the #if 0 block below
     * (nvcc 12.8 -arch=sm_80 -ptx -O3, ".version" pinned to 7.0; ptxas sm_80 / sm_90: 0 B stack, 0 spills). */
    "\n"
    "\n"
    ".visible .entry alien_llama3_add_rmsnorm(\n"
    "    .param .u64 alien_llama3_add_rmsnorm_param_0,\n"
    "    .param .u64 alien_llama3_add_rmsnorm_param_1,\n"
    "    .param .u64 alien_llama3_add_rmsnorm_param_2,\n"
    "    .param .u64 alien_llama3_add_rmsnorm_param_3,\n"
    "    .param .u64 alien_llama3_add_rmsnorm_param_4,\n"
    "    .param .u32 alien_llama3_add_rmsnorm_param_5,\n"
    "    .param .u32 alien_llama3_add_rmsnorm_param_6,\n"
    "    .param .f32 alien_llama3_add_rmsnorm_param_7\n"
    ")\n"
    ".maxntid 1024, 1, 1\n"
    "{\n"
    "    .reg .pred     %p<9>;\n"
    "    .reg .b16     %rs<17>;\n"
    "    .reg .f32     %f<181>;\n"
    "    .reg .b32     %r<86>;\n"
    "    .reg .b64     %rd<26>;\n"
    "    .shared .align 4 .b8 _ZZ24alien_llama3_add_rmsnormE2sh[128];\n"
    "\n"
    "    ld.param.u64     %rd2, [alien_llama3_add_rmsnorm_param_0];\n"
    "    ld.param.u64     %rd3, [alien_llama3_add_rmsnorm_param_1];\n"
    "    ld.param.u64     %rd4, [alien_llama3_add_rmsnorm_param_2];\n"
    "    ld.param.u64     %rd5, [alien_llama3_add_rmsnorm_param_3];\n"
    "    ld.param.u64     %rd6, [alien_llama3_add_rmsnorm_param_4];\n"
    "    ld.param.u32     %r2, [alien_llama3_add_rmsnorm_param_5];\n"
    "    ld.param.u32     %r3, [alien_llama3_add_rmsnorm_param_6];\n"
    "    ld.param.f32     %f56, [alien_llama3_add_rmsnorm_param_7];\n"
    "    mov.u32 %r4, %tid.x;\n"
    "    mov.u32 %r5, %ctaid.x;\n"
    "    cvt.u64.u32     %rd7, %r5;\n"
    "    cvt.s64.s32     %rd8, %r2;\n"
    "    mul.lo.s64     %rd9, %rd7, %rd8;\n"
    "    cvt.s64.s32     %rd10, %r4;\n"
    "    add.s64     %rd1, %rd9, %rd10;\n"
    "    setp.ge.s32     %p1, %r4, %r2;\n"
    "    mov.f32     %f163, 0f00000000;\n"
    "    mov.f32     %f164, %f163;\n"
    "    mov.f32     %f165, %f163;\n"
    "    mov.f32     %f166, %f163;\n"
    "    mov.f32     %f167, %f163;\n"
    "    mov.f32     %f168, %f163;\n"
    "    mov.f32     %f169, %f163;\n"
    "    mov.f32     %f170, %f163;\n"
    "    mov.f32     %f155, %f163;\n"
    "    mov.f32     %f156, %f163;\n"
    "    mov.f32     %f157, %f163;\n"
    "    mov.f32     %f158, %f163;\n"
    "    mov.f32     %f159, %f163;\n"
    "    mov.f32     %f160, %f163;\n"
    "    mov.f32     %f161, %f163;\n"
    "    mov.f32     %f162, %f163;\n"
    "    mov.f32     %f179, %f163;\n"
    "    @%p1 bra     $L__BB0_5;\n"
    "\n"
    "    cvta.to.global.u64     %rd11, %rd2;\n"
    "    shl.b64     %rd12, %rd1, 4;\n"
    "    add.s64     %rd13, %rd11, %rd12;\n"
    "    ld.global.nc.v4.u32     {%r14, %r15, %r16, %r17}, [%rd13];\n"
    "    shl.b32     %r6, %r14, 16;\n"
    "    mov.b32 %f155, %r6;\n"
    "    and.b32      %r7, %r14, -65536;\n"
    "    mov.b32 %f156, %r7;\n"
    "    shl.b32     %r8, %r15, 16;\n"
    "    mov.b32 %f157, %r8;\n"
    "    and.b32      %r9, %r15, -65536;\n"
    "    mov.b32 %f158, %r9;\n"
    "    shl.b32     %r10, %r16, 16;\n"
    "    mov.b32 %f159, %r10;\n"
    "    and.b32      %r11, %r16, -65536;\n"
    "    mov.b32 %f160, %r11;\n"
    "    shl.b32     %r12, %r17, 16;\n"
    "    mov.b32 %f161, %r12;\n"
    "    and.b32      %r13, %r17, -65536;\n"
    "    mov.b32 %f162, %r13;\n"
    "    setp.eq.s64     %p2, %rd3, 0;\n"
    "    @%p2 bra     $L__BB0_4;\n"
    "\n"
    "    cvta.to.global.u64     %rd14, %rd3;\n"
    "    add.s64     %rd16, %rd14, %rd12;\n"
    "    ld.global.nc.v4.u32     {%r30, %r31, %r32, %r33}, [%rd16];\n"
    "    shl.b32     %r22, %r30, 16;\n"
    "    mov.b32 %f82, %r22;\n"
    "    and.b32      %r23, %r30, -65536;\n"
    "    mov.b32 %f83, %r23;\n"
    "    shl.b32     %r24, %r31, 16;\n"
    "    mov.b32 %f84, %r24;\n"
    "    and.b32      %r25, %r31, -65536;\n"
    "    mov.b32 %f85, %r25;\n"
    "    shl.b32     %r26, %r32, 16;\n"
    "    mov.b32 %f86, %r26;\n"
    "    and.b32      %r27, %r32, -65536;\n"
    "    mov.b32 %f87, %r27;\n"
    "    shl.b32     %r28, %r33, 16;\n"
    "    mov.b32 %f88, %r28;\n"
    "    and.b32      %r29, %r33, -65536;\n"
    "    mov.b32 %f89, %r29;\n"
    "    add.f32     %f155, %f82, %f155;\n"
    "    add.f32     %f156, %f83, %f156;\n"
    "    add.f32     %f157, %f84, %f157;\n"
    "    add.f32     %f158, %f85, %f158;\n"
    "    add.f32     %f159, %f86, %f159;\n"
    "    add.f32     %f160, %f87, %f160;\n"
    "    add.f32     %f161, %f88, %f161;\n"
    "    add.f32     %f162, %f89, %f162;\n"
    "    setp.eq.s64     %p3, %rd5, 0;\n"
    "    @%p3 bra     $L__BB0_4;\n"
    "\n"
    "    cvt.rn.bf16.f32 %rs1, %f155;\n"
    "    cvt.rn.bf16.f32 %rs2, %f156;\n"
    "    cvt.rn.bf16.f32 %rs3, %f157;\n"
    "    cvt.rn.bf16.f32 %rs4, %f158;\n"
    "    cvt.rn.bf16.f32 %rs5, %f159;\n"
    "    cvt.rn.bf16.f32 %rs6, %f160;\n"
    "    cvt.rn.bf16.f32 %rs7, %f161;\n"
    "    cvt.rn.bf16.f32 %rs8, %f162;\n"
    "    cvta.to.global.u64     %rd17, %rd5;\n"
    "    add.s64     %rd19, %rd17, %rd12;\n"
    "    mov.b32     %r38, {%rs7, %rs8};\n"
    "    mov.b32     %r39, {%rs5, %rs6};\n"
    "    mov.b32     %r40, {%rs3, %rs4};\n"
    "    mov.b32     %r41, {%rs1, %rs2};\n"
    "    st.global.v4.u32     [%rd19], {%r41, %r40, %r39, %r38};\n"
    "\n"
    "$L__BB0_4:\n"
    "    cvta.to.global.u64     %rd20, %rd4;\n"
    "    mul.wide.s32     %rd21, %r4, 16;\n"
    "    add.s64     %rd22, %rd20, %rd21;\n"
    "    ld.global.nc.v4.u32     {%r50, %r51, %r52, %r53}, [%rd22];\n"
    "    shl.b32     %r42, %r50, 16;\n"
    "    mov.b32 %f163, %r42;\n"
    "    and.b32      %r43, %r50, -65536;\n"
    "    mov.b32 %f164, %r43;\n"
    "    shl.b32     %r44, %r51, 16;\n"
    "    mov.b32 %f165, %r44;\n"
    "    and.b32      %r45, %r51, -65536;\n"
    "    mov.b32 %f166, %r45;\n"
    "    shl.b32     %r46, %r52, 16;\n"
    "    mov.b32 %f167, %r46;\n"
    "    and.b32      %r47, %r52, -65536;\n"
    "    mov.b32 %f168, %r47;\n"
    "    shl.b32     %r48, %r53, 16;\n"
    "    mov.b32 %f169, %r48;\n"
    "    and.b32      %r49, %r53, -65536;\n"
    "    mov.b32 %f170, %r49;\n"
    "    fma.rn.f32     %f106, %f155, %f155, 0f00000000;\n"
    "    fma.rn.f32     %f107, %f156, %f156, %f106;\n"
    "    fma.rn.f32     %f108, %f157, %f157, %f107;\n"
    "    fma.rn.f32     %f109, %f158, %f158, %f108;\n"
    "    fma.rn.f32     %f110, %f159, %f159, %f109;\n"
    "    fma.rn.f32     %f111, %f160, %f160, %f110;\n"
    "    fma.rn.f32     %f112, %f161, %f161, %f111;\n"
    "    fma.rn.f32     %f179, %f162, %f162, %f112;\n"
    "\n"
    "$L__BB0_5:\n"
    "    mov.u32     %r58, 16;\n"
    "    shfl.sync.bfly.b32 %f113, %f179, %r58, 0x1f, 0xffffffff;\n"
    "    add.f32     %f116, %f179, %f113;\n"
    "    mov.u32     %r59, 8;\n"
    "    shfl.sync.bfly.b32 %f115, %f116, %r59, 0x1f, 0xffffffff;\n"
    "    add.f32     %f118, %f116, %f115;\n"
    "    mov.u32     %r60, 4;\n"
    "    shfl.sync.bfly.b32 %f117, %f118, %r60, 0x1f, 0xffffffff;\n"
    "    add.f32     %f120, %f118, %f117;\n"
    "    mov.u32     %r61, 2;\n"
    "    shfl.sync.bfly.b32 %f119, %f120, %r61, 0x1f, 0xffffffff;\n"
    "    add.f32     %f122, %f120, %f119;\n"
    "    mov.u32     %r62, 1;\n"
    "    shfl.sync.bfly.b32 %f121, %f122, %r62, 0x1f, 0xffffffff;\n"
    "    add.f32     %f51, %f122, %f121;\n"
    "    and.b32      %r63, %r4, 31;\n"
    "    setp.ne.s32     %p4, %r63, 0;\n"
    "    @%p4 bra     $L__BB0_7;\n"
    "\n"
    "    shr.s32     %r64, %r4, 5;\n"
    "    shl.b32     %r65, %r64, 2;\n"
    "    mov.u32     %r66, _ZZ24alien_llama3_add_rmsnormE2sh;\n"
    "    add.s32     %r67, %r66, %r65;\n"
    "    st.shared.f32     [%r67], %f51;\n"
    "\n"
    "$L__BB0_7:\n"
    "    bar.sync 0;\n"
    "    shr.s32     %r68, %r4, 5;\n"
    "    setp.ne.s32     %p5, %r68, 0;\n"
    "    @%p5 bra     $L__BB0_12;\n"
    "\n"
    "    mov.u32 %r69, %ntid.x;\n"
    "    shr.u32     %r70, %r69, 5;\n"
    "    setp.ge.u32     %p6, %r63, %r70;\n"
    "    mov.f32     %f180, 0f00000000;\n"
    "    @%p6 bra     $L__BB0_10;\n"
    "\n"
    "    shl.b32     %r72, %r4, 2;\n"
    "    and.b32      %r73, %r72, 124;\n"
    "    mov.u32     %r74, _ZZ24alien_llama3_add_rmsnormE2sh;\n"
    "    add.s32     %r75, %r74, %r73;\n"
    "    ld.shared.f32     %f180, [%r75];\n"
    "\n"
    "$L__BB0_10:\n"
    "    mov.u32     %r76, 16;\n"
    "    shfl.sync.bfly.b32 %f124, %f180, %r76, 0x1f, 0xffffffff;\n"
    "    add.f32     %f127, %f180, %f124;\n"
    "    mov.u32     %r77, 8;\n"
    "    shfl.sync.bfly.b32 %f126, %f127, %r77, 0x1f, 0xffffffff;\n"
    "    add.f32     %f129, %f127, %f126;\n"
    "    mov.u32     %r78, 4;\n"
    "    shfl.sync.bfly.b32 %f128, %f129, %r78, 0x1f, 0xffffffff;\n"
    "    add.f32     %f131, %f129, %f128;\n"
    "    mov.u32     %r79, 2;\n"
    "    shfl.sync.bfly.b32 %f130, %f131, %r79, 0x1f, 0xffffffff;\n"
    "    add.f32     %f133, %f131, %f130;\n"
    "    mov.u32     %r80, 1;\n"
    "    shfl.sync.bfly.b32 %f132, %f133, %r80, 0x1f, 0xffffffff;\n"
    "    add.f32     %f54, %f133, %f132;\n"
    "    @%p4 bra     $L__BB0_12;\n"
    "\n"
    "    st.shared.f32     [_ZZ24alien_llama3_add_rmsnormE2sh], %f54;\n"
    "\n"
    "$L__BB0_12:\n"
    "    bar.sync 0;\n"
    "    cvt.rn.f32.s32     %f136, %r3;\n"
    "    ld.shared.f32     %f137, [_ZZ24alien_llama3_add_rmsnormE2sh];\n"
    "    div.rn.f32     %f138, %f137, %f136;\n"
    "    add.f32     %f135, %f138, %f56;\n"
    "    rsqrt.approx.f32 %f134, %f135;\n"
    "    @%p1 bra     $L__BB0_14;\n"
    "\n"
    "    mul.f32     %f147, %f134, %f155;\n"
    "    mul.f32     %f139, %f147, %f163;\n"
    "    mul.f32     %f148, %f134, %f156;\n"
    "    mul.f32     %f140, %f148, %f164;\n"
    "    mul.f32     %f149, %f134, %f157;\n"
    "    mul.f32     %f141, %f149, %f165;\n"
    "    mul.f32     %f150, %f134, %f158;\n"
    "    mul.f32     %f142, %f150, %f166;\n"
    "    mul.f32     %f151, %f134, %f159;\n"
    "    mul.f32     %f143, %f151, %f167;\n"
    "    mul.f32     %f152, %f134, %f160;\n"
    "    mul.f32     %f144, %f152, %f168;\n"
    "    mul.f32     %f153, %f134, %f161;\n"
    "    mul.f32     %f145, %f153, %f169;\n"
    "    mul.f32     %f154, %f134, %f162;\n"
    "    mul.f32     %f146, %f154, %f170;\n"
    "    cvt.rn.bf16.f32 %rs9, %f139;\n"
    "    cvt.rn.bf16.f32 %rs10, %f140;\n"
    "    cvt.rn.bf16.f32 %rs11, %f141;\n"
    "    cvt.rn.bf16.f32 %rs12, %f142;\n"
    "    cvt.rn.bf16.f32 %rs13, %f143;\n"
    "    cvt.rn.bf16.f32 %rs14, %f144;\n"
    "    cvt.rn.bf16.f32 %rs15, %f145;\n"
    "    cvt.rn.bf16.f32 %rs16, %f146;\n"
    "    cvta.to.global.u64     %rd23, %rd6;\n"
    "    shl.b64     %rd24, %rd1, 4;\n"
    "    add.s64     %rd25, %rd23, %rd24;\n"
    "    mov.b32     %r82, {%rs15, %rs16};\n"
    "    mov.b32     %r83, {%rs13, %rs14};\n"
    "    mov.b32     %r84, {%rs11, %rs12};\n"
    "    mov.b32     %r85, {%rs9, %rs10};\n"
    "    st.global.v4.u32     [%rd25], {%r85, %r84, %r83, %r82};\n"
    "\n"
    "$L__BB0_14:\n"
    "    ret;\n"
    "\n"
    "}\n"
    ".visible .entry alien_llama3_qkv_split(\n"
    "    .param .u64 alien_llama3_qkv_split_param_0,\n"
    "    .param .u64 alien_llama3_qkv_split_param_1,\n"
    "    .param .u64 alien_llama3_qkv_split_param_2,\n"
    "    .param .u64 alien_llama3_qkv_split_param_3,\n"
    "    .param .u32 alien_llama3_qkv_split_param_4,\n"
    "    .param .u32 alien_llama3_qkv_split_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "    .reg .pred     %p<5>;\n"
    "    .reg .b32     %r<26>;\n"
    "    .reg .b64     %rd<27>;\n"
    "\n"
    "\n"
    "    ld.param.u64     %rd8, [alien_llama3_qkv_split_param_0];\n"
    "    ld.param.u64     %rd9, [alien_llama3_qkv_split_param_1];\n"
    "    ld.param.u64     %rd10, [alien_llama3_qkv_split_param_2];\n"
    "    ld.param.u64     %rd11, [alien_llama3_qkv_split_param_3];\n"
    "    ld.param.u32     %r12, [alien_llama3_qkv_split_param_4];\n"
    "    ld.param.u32     %r13, [alien_llama3_qkv_split_param_5];\n"
    "    mov.u32 %r14, %ctaid.x;\n"
    "    shl.b32     %r16, %r13, 1;\n"
    "    add.s32     %r2, %r16, %r12;\n"
    "    mov.u32 %r25, %tid.x;\n"
    "    setp.ge.s32     %p1, %r25, %r2;\n"
    "    @%p1 bra     $L__BB1_8;\n"
    "\n"
    "    mul.wide.s32     %rd1, %r14, %r12;\n"
    "    add.s32     %r4, %r13, %r12;\n"
    "    mul.wide.s32     %rd2, %r14, %r13;\n"
    "    mul.wide.s32     %rd3, %r14, %r2;\n"
    "    cvta.to.global.u64     %rd4, %rd8;\n"
    "    cvta.to.global.u64     %rd5, %rd11;\n"
    "    cvta.to.global.u64     %rd6, %rd10;\n"
    "    cvta.to.global.u64     %rd24, %rd9;\n"
    "    mov.u32 %r23, %ntid.x;\n"
    "\n"
    "$L__BB1_2:\n"
    "    cvt.s64.s32     %rd7, %r25;\n"
    "    add.s64     %rd12, %rd3, %rd7;\n"
    "    shl.b64     %rd13, %rd12, 4;\n"
    "    add.s64     %rd14, %rd4, %rd13;\n"
    "    ld.global.nc.v4.u32     {%r17, %r18, %r19, %r20}, [%rd14];\n"
    "    setp.lt.s32     %p2, %r25, %r12;\n"
    "    @%p2 bra     $L__BB1_6;\n"
    "    bra.uni     $L__BB1_3;\n"
    "\n"
    "$L__BB1_6:\n"
    "    add.s64     %rd23, %rd1, %rd7;\n"
    "    shl.b64     %rd25, %rd23, 4;\n"
    "    add.s64     %rd26, %rd24, %rd25;\n"
    "    st.global.v4.u32     [%rd26], {%r17, %r18, %r19, %r20};\n"
    "    bra.uni     $L__BB1_7;\n"
    "\n"
    "$L__BB1_3:\n"
    "    cvt.u32.u64     %r21, %rd7;\n"
    "    setp.lt.s32     %p3, %r21, %r4;\n"
    "    sub.s32     %r10, %r21, %r12;\n"
    "    @%p3 bra     $L__BB1_5;\n"
    "    bra.uni     $L__BB1_4;\n"
    "\n"
    "$L__BB1_5:\n"
    "    cvt.s64.s32     %rd19, %r10;\n"
    "    add.s64     %rd20, %rd2, %rd19;\n"
    "    shl.b64     %rd21, %rd20, 4;\n"
    "    add.s64     %rd22, %rd6, %rd21;\n"
    "    st.global.v4.u32     [%rd22], {%r17, %r18, %r19, %r20};\n"
    "    bra.uni     $L__BB1_7;\n"
    "\n"
    "$L__BB1_4:\n"
    "    sub.s32     %r22, %r10, %r13;\n"
    "    cvt.s64.s32     %rd15, %r22;\n"
    "    add.s64     %rd16, %rd2, %rd15;\n"
    "    shl.b64     %rd17, %rd16, 4;\n"
    "    add.s64     %rd18, %rd5, %rd17;\n"
    "    st.global.v4.u32     [%rd18], {%r17, %r18, %r19, %r20};\n"
    "\n"
    "$L__BB1_7:\n"
    "    cvt.u32.u64     %r24, %rd7;\n"
    "    add.s32     %r25, %r23, %r24;\n"
    "    setp.lt.s32     %p4, %r25, %r2;\n"
    "    @%p4 bra     $L__BB1_2;\n"
    "\n"
    "$L__BB1_8:\n"
    "    ret;\n"
    "\n"
    "}\n"
    /* Wave 4: Fold RMSNorm gain [cols] into BF16 weight [rows, cols] before W4 quantization. */
    ".visible .entry alien_llama3_fold_gain_bf16(\n"
    "    .param .u64 mat, .param .u64 gain, .param .u32 cols\n"
    ") .maxntid 256, 1, 1 {\n"
    "    .reg .pred %outside;\n"
    "    .reg .b16 %w16, %g16, %o16;\n"
    "    .reg .b32 %row, %col, %n, %wu, %gu;\n"
    "    .reg .f32 %wf, %gf;\n"
    "    .reg .b64 %pmat, %pgain, %roff, %coff;\n"
    "    mov.u32 %col, %ctaid.x;\n"
    "    mov.u32 %n, %tid.x;\n"
    "    shl.b32 %col, %col, 8;\n"
    "    add.u32 %col, %col, %n;\n"
    "    ld.param.u32 %n, [cols];\n"
    "    setp.ge.u32 %outside, %col, %n;\n"
    "    @%outside ret;\n"
    "    mov.u32 %row, %ctaid.y;\n"
    "    ld.param.u64 %pgain, [gain];\n"
    "    mul.wide.u32 %coff, %col, 2;\n"
    "    add.u64 %pgain, %pgain, %coff;\n"
    "    ld.global.nc.u16 %g16, [%pgain];\n"
    "    cvt.u32.u16 %gu, %g16;\n"
    "    shl.b32 %gu, %gu, 16;\n"
    "    mov.b32 %gf, %gu;\n"
    "    ld.param.u64 %pmat, [mat];\n"
    "    mul.wide.u32 %roff, %row, %n;\n"
    "    shl.b64 %roff, %roff, 1;\n"
    "    add.u64 %pmat, %pmat, %roff;\n"
    "    add.u64 %pmat, %pmat, %coff;\n"
    "    ld.global.u16 %w16, [%pmat];\n"
    "    cvt.u32.u16 %wu, %w16;\n"
    "    shl.b32 %wu, %wu, 16;\n"
    "    mov.b32 %wf, %wu;\n"
    "    mul.rn.f32 %wf, %wf, %gf;\n"
    "    cvt.rn.bf16.f32 %o16, %wf;\n"
    "    st.global.u16 [%pmat], %o16;\n"
    "    ret;\n"
    "}\n";

#if 0 /* CUDA C reference source of the C6 entries above */
// persist-dist C6: decode-step kernels for the TP=4 Llama-3 engine (rt_cuda_llama3_tp4.h).
// nvcc 12.8 -arch=sm_80 -ptx -O3 (fmad=true), ".version" pinned to 7.0 like the xform pack.
typedef unsigned short u16;
typedef unsigned int u32;
typedef long long i64;
struct __align__(16) uint4 { u32 x, y, z, w; };
__device__ __forceinline__ uint4 make_uint4(u32 a, u32 b, u32 c, u32 d) { uint4 r; r.x = a; r.y = b; r.z = c; r.w = d; return r; }
__device__ __forceinline__ float __uint_as_float(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
__device__ __forceinline__ float shfl_xor(float v, int o) {
    float r; asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 0x1f, 0xffffffff;" : "=f"(r) : "f"(v), "r"(o)); return r;
}
__device__ __forceinline__ void bar_sync() { asm volatile("bar.sync 0;" ::: "memory"); }
__device__ __forceinline__ u32 tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
__device__ __forceinline__ u32 ntid_x() { u32 r; asm("mov.u32 %0, %%ntid.x;" : "=r"(r)); return r; }
__device__ __forceinline__ u32 ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
__device__ __forceinline__ float rsqrt_approx(float x) { float r; asm("rsqrt.approx.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }

__device__ __forceinline__ float bf_lo(u32 w) { return __uint_as_float(w << 16); }
__device__ __forceinline__ float bf_hi(u32 w) { return __uint_as_float(w & 0xffff0000u); }
__device__ __forceinline__ u32 f2bf(float x) {
    u16 r;
    asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x));
    return (u32)r;
}
__device__ __forceinline__ u32 pack2(float lo, float hi) { return f2bf(lo) | (f2bf(hi) << 16); }
__device__ __forceinline__ void unpack8(uint4 a, float *f) {
    f[0] = bf_lo(a.x); f[1] = bf_hi(a.x); f[2] = bf_lo(a.y); f[3] = bf_hi(a.y);
    f[4] = bf_lo(a.z); f[5] = bf_hi(a.z); f[6] = bf_lo(a.w); f[7] = bf_hi(a.w);
}
__device__ __forceinline__ uint4 pack8(const float *f) {
    return make_uint4(pack2(f[0], f[1]), pack2(f[2], f[3]), pack2(f[4], f[5]), pack2(f[6], f[7]));
}

// Fused residual add + RMSNorm, bf16 in / out, f32 math (the XFORM_RESIDUAL_RMSNORM_FWD contract):
//   s = x (+ r);  xsum = bf16(s) (optional);  y = bf16((s * rsqrt(sum(s^2) / D + eps)) * w)
// One CTA per row, one 16-byte chunk (8 values) per thread: blockDim.x >= D/8, D % 8 == 0, D/8 <= 1024.
// Vector loads, one block reduction (2 bar.sync), registers only; no per-element dtype dispatch.
extern "C" __global__ void __launch_bounds__(1024) alien_llama3_add_rmsnorm(
    const uint4 *__restrict__ x, const uint4 *__restrict__ r, const uint4 *__restrict__ w,
    uint4 *__restrict__ xsum, uint4 *__restrict__ y, int d8, int d, float eps) {
    __shared__ float sh[32];
    const int t = (int)tid_x(), lane = t & 31, warp = t >> 5;
    const i64 at = (i64)ctaid_x() * d8 + t;
    const bool on = t < d8;
    float v[8], g[8];
    float ss = 0.f;
#pragma unroll
    for (int k = 0; k < 8; ++k) { v[k] = 0.f; g[k] = 0.f; }
    if (on) {
        unpack8(x[at], v);
        if (r) {
            float b[8];
            unpack8(r[at], b);
#pragma unroll
            for (int k = 0; k < 8; ++k) v[k] += b[k];
            if (xsum) xsum[at] = pack8(v);
        }
        unpack8(w[t], g);
#pragma unroll
        for (int k = 0; k < 8; ++k) ss += v[k] * v[k];
    }
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) ss += shfl_xor(ss, o);
    if (lane == 0) sh[warp] = ss;
    bar_sync();
    if (warp == 0) {
        float s = lane < (int)(ntid_x() >> 5) ? sh[lane] : 0.f;
#pragma unroll
        for (int o = 16; o > 0; o >>= 1) s += shfl_xor(s, o);
        if (lane == 0) sh[0] = s;
    }
    bar_sync();
    const float inv = rsqrt_approx(sh[0] / (float)d + eps);
    if (on) {
        float o[8];
#pragma unroll
        for (int k = 0; k < 8; ++k) o[k] = (v[k] * inv) * g[k];
        y[at] = pack8(o);
    }
}

// Splits the fused QKV projection output [B, nq + 2 nk] (bf16) into contiguous q [B, nq], k [B, nk], v [B, nk].
// Units are 16-byte chunks (nq8 = nq / 8, nk8 = nk / 8). Grid = B rows, any blockDim (grid-stride over a row).
extern "C" __global__ void __launch_bounds__(256) alien_llama3_qkv_split(
    const uint4 *__restrict__ qkv, uint4 *__restrict__ q, uint4 *__restrict__ k, uint4 *__restrict__ v,
    int nq8, int nk8) {
    const int row = (int)ctaid_x(), width = nq8 + 2 * nk8;
    const uint4 *src = qkv + (i64)row * width;
    for (int c = (int)tid_x(); c < width; c += (int)ntid_x()) {
        uint4 val = src[c];
        if (c < nq8) q[(i64)row * nq8 + c] = val;
        else if (c < nq8 + nk8) k[(i64)row * nk8 + (c - nq8)] = val;
        else v[(i64)row * nk8 + (c - nq8 - nk8)] = val;
    }
}
#endif

typedef struct {
    CUmodule mod;
    CUfunction fill, embed, transpose, metadata, metadata_dev, add_rmsnorm, qkv_split, fold_gain_bf16, spec_unpack;
} RtLlama3Kernels;

static bool rt_llama3_kernel_error(CUresult result, const char *op, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "%s failed: %d", op, result);
    return false;
}

static void rt_llama3_kernels_destroy(RtState *st, RtLlama3Kernels *ops) {
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool cu_ok = st && st->cu.loaded && !st->poisoned && !cap_blocked;
    if (ops->mod) {
        if (cu_ok && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(ops->mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)ops->mod);
    }
    *ops = (RtLlama3Kernels){0};
}

static bool rt_llama3_kernels_init(RtState *st, RtLlama3Kernels *ops, char *errcode, char *errbuf, size_t errsz) {
    if (ops->mod) return true;
    CUresult result = st->cu.cuModuleLoadDataEx(&ops->mod, rt_llama3_tp4_ptx, 0, NULL, NULL);
    if (result != CUDA_SUCCESS) {
        ops->mod = NULL;
        return rt_llama3_kernel_error(result, "cuModuleLoadDataEx(Llama 3)", errcode, errbuf, errsz);
    }
    const char *const names[] = {
        "alien_llama3_fill_words", "alien_llama3_embed", "alien_llama3_transpose_logits",
        "alien_llama3_metadata", "alien_llama3_metadata_dev", "alien_llama3_add_rmsnorm", "alien_llama3_qkv_split",
        "alien_llama3_fold_gain_bf16", "alien_llama3_spec_unpack"
    };
    CUfunction *const functions[] = {&ops->fill, &ops->embed, &ops->transpose, &ops->metadata, &ops->metadata_dev,
                                     &ops->add_rmsnorm, &ops->qkv_split, &ops->fold_gain_bf16, &ops->spec_unpack};
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        result = st->cu.cuModuleGetFunction(functions[i], ops->mod, names[i]);
        if (result != CUDA_SUCCESS) {
            rt_llama3_kernels_destroy(st, ops);
            return rt_llama3_kernel_error(result, names[i], errcode, errbuf, errsz);
        }
    }
    return true;
}

/* All entries use 256 threads along their contiguous dimension. */
static bool rt_llama3_launch_helper(RtState *st, CUfunction fn, const char *op,
                                   unsigned cols, unsigned gy, unsigned gz, void **args,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!cols || !gy || gy > 65535u || !gz || gz > 65535u) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s exceeds CUDA grid limits", op);
        return false;
    }
    unsigned gx = cols / 256u + (cols % 256u != 0);
    CUresult result = st->cu.cuLaunchKernel(fn, gx, gy, gz, 256, 1, 1, 0, st->cu.stream, args, NULL);
    if (result != CUDA_SUCCESS) return rt_llama3_kernel_error(result, op, errcode, errbuf, errsz);
    st->cuda_launches++;
    return true;
}

static bool rt_llama3_fill_words(RtState *st, RtLlama3Kernels *ops, CUdeviceptr out,
                                unsigned rows, unsigned word_cols, unsigned row_off, unsigned col_words_off,
                                uint32_t seed, char *errcode, char *errbuf, size_t errsz) {
    void *args[] = {&out, &word_cols, &row_off, &col_words_off, &seed};
    return rt_llama3_launch_helper(st, ops->fill, "alien_llama3_fill_words", word_cols, rows, 1, args,
                                  errcode, errbuf, errsz);
}

static bool rt_llama3_embed(RtState *st, RtLlama3Kernels *ops, CUdeviceptr out, CUdeviceptr weights,
                           CUdeviceptr scales, CUdeviceptr tokens, unsigned batch, unsigned dim,
                           unsigned local_vocab, unsigned vocab_off, char *errcode, char *errbuf, size_t errsz) {
    unsigned weight_stride = dim / 8u + (dim % 8u != 0);
    unsigned scale_stride = dim / 128u + (dim % 128u != 0);
    void *args[] = {&out, &weights, &scales, &tokens, &dim, &local_vocab, &vocab_off, &weight_stride, &scale_stride};
    return rt_llama3_launch_helper(st, ops->embed, "alien_llama3_embed", dim, batch, 1, args, errcode, errbuf, errsz);
}

static bool rt_llama3_transpose_logits(RtState *st, RtLlama3Kernels *ops, CUdeviceptr out, CUdeviceptr in,
                                       unsigned world, unsigned batch, unsigned local_vocab,
                                       char *errcode, char *errbuf, size_t errsz) {
    void *args[] = {&out, &in, &local_vocab};
    return rt_llama3_launch_helper(st, ops->transpose, "alien_llama3_transpose_logits", local_vocab, batch, world,
                                  args, errcode, errbuf, errsz);
}

static bool rt_llama3_metadata(RtState *st, RtLlama3Kernels *ops, CUdeviceptr pos,
                               CUdeviceptr ctx, CUdeviceptr slots, unsigned step,
                               unsigned batch, unsigned capacity_rounded,
                               char *errcode, char *errbuf, size_t errsz) {
    if (!batch || step >= capacity_rounded || step >= INT32_MAX ||
        (uint64_t)(batch - 1u) * capacity_rounded + step > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3 metadata exceeds I32 slot or context limits");
        return false;
    }
    void *args[] = {&pos, &ctx, &slots, &step, &batch, &capacity_rounded};
    return rt_llama3_launch_helper(st, ops->metadata, "alien_llama3_metadata", batch, 1u, 1u, args,
                                  errcode, errbuf, errsz);
}

/* C5 whole-step graph: the step is read from (and advanced in) the device word at step_ptr. */
static bool rt_llama3_metadata_dev(RtState *st, RtLlama3Kernels *ops, CUdeviceptr pos,
                                   CUdeviceptr ctx, CUdeviceptr slots, CUdeviceptr step_ptr,
                                   unsigned batch, unsigned capacity_rounded,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!batch || batch > 256u || !capacity_rounded ||
        (uint64_t)batch * capacity_rounded > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3 device metadata exceeds one CTA or I32 slot limits");
        return false;
    }
    void *args[] = {&pos, &ctx, &slots, &step_ptr, &batch, &capacity_rounded};
    return rt_llama3_launch_helper(st, ops->metadata_dev, "alien_llama3_metadata_dev", batch, 1u, 1u, args,
                                  errcode, errbuf, errsz);
}

/* C6: y = RMSNorm(x (+ r)) * w with xsum = x + r (r, xsum optional), bf16, one CTA per row. Requires D % 256 == 0 and
 * D <= 8192 (one 16-byte chunk per thread, whole warps) and 16-byte aligned rows. */
static bool rt_llama3_add_rmsnorm(RtState *st, RtLlama3Kernels *ops, CUdeviceptr x, CUdeviceptr r, CUdeviceptr w,
                                  CUdeviceptr xsum, CUdeviceptr y, unsigned rows, unsigned dim, float eps,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!rows || rows > 65535u || dim % 256u || dim > 8192u || ((x | r | w | xsum | y) & 15u)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "Llama-3 fused RMSNorm needs D %% 256 == 0, D <= 8192 and aligned rows");
        return false;
    }
    int d8 = (int)(dim / 8u), d = (int)dim;
    void *args[] = {&x, &r, &w, &xsum, &y, &d8, &d, &eps};
    CUresult result = st->cu.cuLaunchKernel(ops->add_rmsnorm, rows, 1, 1, (unsigned)d8, 1, 1, 0, st->cu.stream,
                                            args, NULL);
    if (result != CUDA_SUCCESS) return rt_llama3_kernel_error(result, "alien_llama3_add_rmsnorm", errcode, errbuf, errsz);
    st->cuda_launches++;
    return true;
}

/* C6: fused QKV output [rows, nq + 2 nk] -> contiguous q, k, v (nq, nk multiples of 8, 16-byte aligned). */
static bool rt_llama3_qkv_split(RtState *st, RtLlama3Kernels *ops, CUdeviceptr qkv, CUdeviceptr q, CUdeviceptr k,
                                CUdeviceptr v, unsigned rows, unsigned nq, unsigned nk,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!rows || rows > 65535u || nq % 8u || nk % 8u || ((qkv | q | k | v) & 15u)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "Llama-3 QKV split needs 8-column multiples and aligned rows");
        return false;
    }
    int nq8 = (int)(nq / 8u), nk8 = (int)(nk / 8u);
    void *args[] = {&qkv, &q, &k, &v, &nq8, &nk8};
    CUresult result = st->cu.cuLaunchKernel(ops->qkv_split, rows, 1, 1, 256, 1, 1, 0, st->cu.stream, args, NULL);
    if (result != CUDA_SUCCESS) return rt_llama3_kernel_error(result, "alien_llama3_qkv_split", errcode, errbuf, errsz);
    st->cuda_launches++;
    return true;
}

/* Wave 4: in-place BF16 column-wise multiplication mat[rows, cols] *= gain[cols] prior to W4 quantization. */
static bool rt_llama3_fold_gain_bf16(RtState *st, RtLlama3Kernels *ops, CUdeviceptr mat, CUdeviceptr gain,
                                     unsigned rows, unsigned cols, char *errcode, char *errbuf, size_t errsz) {
    void *args[] = {&mat, &gain, &cols};
    return rt_llama3_launch_helper(st, ops->fold_gain_bf16, "alien_llama3_fold_gain_bf16", cols, rows, 1u, args,
                                   errcode, errbuf, errsz);
}

/* W5: speculative verify metadata from the broadcast record bc = {p, t_0 .. t_{rows-1}} (see the PTX comment). */
static bool rt_llama3_spec_unpack(RtState *st, RtLlama3Kernels *ops, CUdeviceptr bc, CUdeviceptr tokens, CUdeviceptr pos,
                                  CUdeviceptr ctx, CUdeviceptr slots, unsigned rows, unsigned capacity, unsigned vocab,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!rows || rows > 256u || rows > capacity || capacity > INT32_MAX || !vocab) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3 speculative metadata exceeds one CTA or the cache");
        return false;
    }
    void *args[] = {&bc, &tokens, &pos, &ctx, &slots, &rows, &capacity, &vocab};
    return rt_llama3_launch_helper(st, ops->spec_unpack, "alien_llama3_spec_unpack", rows, 1u, 1u, args,
                                  errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_TP4_KERNELS_H */
