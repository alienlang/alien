#ifndef ALIEN_ML_RT_CUDA_LORA_H
#define ALIEN_ML_RT_CUDA_LORA_H

/* The S18 W4 format stores unsigned nibbles in [N,K/8] words and F32
 * scales and zero points in [N,ceil(K/group)]. Small or F32 projections
 * dequantize in the SIMT CTA. Tensor Core projections use session scratch. */
_Static_assert(DT_F32 == 0 && DT_F16 == 7 && DT_BF16 == 8, "LoRA PTX dtype constants");

/* Address one element of a row. All stride products use 64-bit addresses. */
#define RT_LORA_LOAD(dst, row, index, type) \
    "  { .reg .pred p32, p16; .reg .b16 half; .reg .b32 bits; .reg .b64 pa;\n" \
    "    setp.eq.u32 p32, " type ", 0; setp.eq.u32 p16, " type ", 7;\n" \
    "    @p32 mad.wide.u32 pa, " index ", 4, " row ";\n" \
    "    @!p32 mad.wide.u32 pa, " index ", 2, " row ";\n" \
    "    @p32 ld.global.f32 " dst ", [pa]; @p16 ld.global.b16 half, [pa];\n" \
    "    @p16 cvt.f32.f16 " dst ", half;\n" \
    "    or.pred p16, p32, p16;\n" \
    "    @!p16 ld.global.u16 bits, [pa]; @!p16 shl.b32 bits, bits, 16;\n" \
    "    @!p16 mov.b32 " dst ", bits; }\n"

#define RT_LORA_LOAD_AT(dst, addr, type) \
    "  { .reg .pred p32, p16; .reg .b16 half; .reg .b32 bits;\n" \
    "    setp.eq.u32 p32, " type ", 0; setp.eq.u32 p16, " type ", 7;\n" \
    "    @p32 ld.global.f32 " dst ", [" addr "]; @p16 ld.global.b16 half, [" addr "];\n" \
    "    @p16 cvt.f32.f16 " dst ", half;\n" \
    "    or.pred p16, p32, p16;\n" \
    "    @!p16 ld.global.u16 bits, [" addr "]; @!p16 shl.b32 bits, bits, 16;\n" \
    "    @!p16 mov.b32 " dst ", bits; }\n"

#define RT_LORA_LOAD64(dst, row, index64, type) \
    "  { .reg .pred p32, p16; .reg .b16 half; .reg .b32 bits; .reg .u64 pa;\n" \
    "    setp.eq.u32 p32, " type ", 0; setp.eq.u32 p16, " type ", 7;\n" \
    "    @p32 shl.b64 pa, " index64 ", 2; @!p32 shl.b64 pa, " index64 ", 1;\n" \
    "    add.u64 pa, " row ", pa;\n" \
    "    @p32 ld.global.f32 " dst ", [pa]; @p16 ld.global.b16 half, [pa];\n" \
    "    @p16 cvt.f32.f16 " dst ", half;\n" \
    "    or.pred p16, p32, p16;\n" \
    "    @!p16 ld.global.u16 bits, [pa]; @!p16 shl.b32 bits, bits, 16;\n" \
    "    @!p16 mov.b32 " dst ", bits; }\n"

#define RT_LORA_STORE(src, row, index, type) \
    "  { .reg .pred p32, p16; .reg .b16 half; .reg .b64 pa;\n" \
    "    setp.eq.u32 p32, " type ", 0; setp.eq.u32 p16, " type ", 7;\n" \
    "    @p32 mad.wide.u32 pa, " index ", 4, " row ";\n" \
    "    @!p32 mad.wide.u32 pa, " index ", 2, " row ";\n" \
    "    @p32 st.global.f32 [pa], " src ";\n" \
    "    @p16 cvt.rn.f16.f32 half, " src "; or.pred p16, p32, p16;\n" \
    "    @!p16 cvt.rn.bf16.f32 half, " src "; @!p32 st.global.b16 [pa], half; }\n"

#define RT_LORA_ROWS(r0, r1, r2, r3, ptr, length, stride) \
    "  mul.wide.u32 " r0 ", %row, " length "; shl.b64 " r0 ", " r0 ", " stride ";\n" \
    "  add.u64 " r0 ", " r0 ", " ptr ";\n" \
    "  mul.wide.u32 %skip_rows, " length ", 8; shl.b64 %skip_rows, %skip_rows, " stride ";\n" \
    "  add.u64 " r1 ", " r0 ", %skip_rows; add.u64 " r2 ", " r1 ", %skip_rows;\n" \
    "  add.u64 " r3 ", " r2 ", %skip_rows;\n"

/* The FP16 path can enqueue these kernels as a device-side range fallback. */
#define RT_LORA_IF_NEEDED \
    "  { .reg .u64 flag; .reg .u32 value; .reg .pred absent, clear;\n" \
    "    ld.param.u64 flag, [p_retry]; setp.eq.u64 absent, flag, 0;\n" \
    "    @!absent ld.global.u32 value, [flag];\n" \
    "    @!absent setp.eq.u32 clear, value, 0; @absent mov.pred clear, 0;\n" \
    "    @clear ret; }\n"

/* Each warp produces one element of H = X A^T or G = dY B. */
/* Each warp produces one element of H = X A^T or G = dY B.
 * Vectorized 128-bit fast paths handle contiguous (tr==0, depth%8==0) bf16/f32 projections. */
#define RT_LORA_BF16_FMA2(pack, a0, a1, acc0, acc1) \
    "  shl.b32 %t0, " pack ", 16; and.b32 %t1, " pack ", 0xffff0000;\n" \
    "  mov.b32 %xv, %t0; fma.rn.f32 " acc0 ", %xv, " a0 ", " acc0 ";\n" \
    "  mov.b32 %xv, %t1; fma.rn.f32 " acc1 ", %xv, " a1 ", " acc1 ";\n"

#define RT_LORA_BF16_BF16_FMA2(xp, ap, acc0, acc1) \
    "  shl.b32 %t0, " xp ", 16; shl.b32 %t1, " ap ", 16;\n" \
    "  mov.b32 %xv, %t0; mov.b32 %av, %t1; fma.rn.f32 " acc0 ", %xv, %av, " acc0 ";\n" \
    "  and.b32 %t0, " xp ", 0xffff0000; and.b32 %t1, " ap ", 0xffff0000;\n" \
    "  mov.b32 %xv, %t0; mov.b32 %av, %t1; fma.rn.f32 " acc1 ", %xv, %av, " acc1 ";\n"

#define RT_LORA_PROJECT \
    ".visible .entry lora_project(\n" \
    "  .param .u64 p_input, .param .u64 p_matrix, .param .u64 p_low,\n" \
    "  .param .u32 p_depth, .param .u32 p_rank, .param .u32 p_idt, .param .u32 p_mdt, .param .u32 p_transpose,\n" \
    "  .param .u64 p_retry)\n" \
    ".reqntid 128, 1, 1\n{\n" \
    "  .reg .pred %f32, %reverse, %more, %p_fast;\n" \
    "  .reg .u32 %d, %r, %it, %mt, %tr, %bx, %row, %col, %j, %lane, %warps, %step, %ix, %mshift;\n" \
    "  .reg .u32 %p0, %p1, %p2, %p3, %q0, %q1, %q2, %q3, %t0, %t1;\n" \
    "  .reg .u64 %x, %a, %h, %xrow, %arow, %ptr, %moff, %mstep;\n" \
    "  .reg .f32 %xv, %av, %sum, %s1, %s2, %s3, %other, %a0, %a1, %a2, %a3, %b0, %b1, %b2, %b3;\n" \
    RT_LORA_IF_NEEDED \
    "  ld.param.u64 %x, [p_input]; ld.param.u64 %a, [p_matrix]; ld.param.u64 %h, [p_low];\n" \
    "  ld.param.u32 %d, [p_depth]; ld.param.u32 %r, [p_rank]; ld.param.u32 %it, [p_idt];\n" \
    "  ld.param.u32 %mt, [p_mdt]; ld.param.u32 %tr, [p_transpose];\n" \
    "  mov.u32 %bx, %ctaid.x; mov.u32 %lane, %tid.x;\n" \
    "  shr.u32 %warps, %r, 2; div.u32 %row, %bx, %warps; rem.u32 %col, %bx, %warps;\n" \
    "  shr.u32 %j, %lane, 5; mad.lo.u32 %col, %col, 4, %j; and.b32 %lane, %lane, 31;\n" \
    "  setp.eq.u32 %f32, %it, 0; selp.u32 %ix, 2, 1, %f32;\n" \
    "  mul.wide.u32 %xrow, %row, %d; shl.b64 %xrow, %xrow, %ix; add.u64 %xrow, %x, %xrow;\n" \
    "  setp.eq.u32 %f32, %mt, 0; selp.u32 %mshift, 2, 1, %f32;\n" \
    "  setp.ne.u32 %reverse, %tr, 0;\n" \
    "  mul.wide.u32 %arow, %col, %d; @%reverse cvt.u64.u32 %arow, %col;\n" \
    "  shl.b64 %arow, %arow, %mshift; add.u64 %arow, %a, %arow;\n" \
    "  mov.f32 %sum, 0f00000000;\n" \
    "  @%reverse bra project_generic;\n" \
    "  and.b32 %t0, %d, 7; setp.ne.u32 %more, %t0, 0; @%more bra project_generic;\n" \
    "  setp.eq.u32 %p_fast, %it, 8; setp.eq.and.u32 %p_fast, %mt, 0, %p_fast; @%p_fast bra project_bf16_f32;\n" \
    "  setp.eq.u32 %p_fast, %it, 8; setp.eq.and.u32 %p_fast, %mt, 8, %p_fast; @%p_fast bra project_bf16_bf16;\n" \
    "  setp.eq.u32 %p_fast, %it, 0; setp.eq.and.u32 %p_fast, %mt, 0, %p_fast; @%p_fast bra project_f32_f32;\n" \
    "  bra project_generic;\n" \
    "project_bf16_f32:\n" \
    "  shl.b32 %j, %lane, 3; mad.wide.u32 %ptr, %j, 2, %xrow; mad.wide.u32 %arow, %j, 4, %arow;\n" \
    "  mov.f32 %s1, 0f00000000; mov.f32 %s2, 0f00000000; mov.f32 %s3, 0f00000000;\n" \
    "project_bf16_f32_loop:\n" \
    "  setp.ge.u32 %more, %j, %d; @%more bra project_v4_merge;\n" \
    "  ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%ptr];\n" \
    "  ld.global.v4.f32 {%a0,%a1,%a2,%a3}, [%arow];\n" \
    "  ld.global.v4.f32 {%b0,%b1,%b2,%b3}, [%arow + 16];\n" \
    RT_LORA_BF16_FMA2("%p0", "%a0", "%a1", "%sum", "%s1") \
    RT_LORA_BF16_FMA2("%p1", "%a2", "%a3", "%s2", "%s3") \
    RT_LORA_BF16_FMA2("%p2", "%b0", "%b1", "%sum", "%s1") \
    RT_LORA_BF16_FMA2("%p3", "%b2", "%b3", "%s2", "%s3") \
    "  add.u32 %j, %j, 256; add.u64 %ptr, %ptr, 512; add.u64 %arow, %arow, 1024; bra project_bf16_f32_loop;\n" \
    "project_bf16_bf16:\n" \
    "  shl.b32 %j, %lane, 3; mad.wide.u32 %ptr, %j, 2, %xrow; mad.wide.u32 %arow, %j, 2, %arow;\n" \
    "  mov.f32 %s1, 0f00000000; mov.f32 %s2, 0f00000000; mov.f32 %s3, 0f00000000;\n" \
    "project_bf16_bf16_loop:\n" \
    "  setp.ge.u32 %more, %j, %d; @%more bra project_v4_merge;\n" \
    "  ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%ptr];\n" \
    "  ld.global.v4.u32 {%q0,%q1,%q2,%q3}, [%arow];\n" \
    RT_LORA_BF16_BF16_FMA2("%p0", "%q0", "%sum", "%s1") \
    RT_LORA_BF16_BF16_FMA2("%p1", "%q1", "%s2", "%s3") \
    RT_LORA_BF16_BF16_FMA2("%p2", "%q2", "%sum", "%s1") \
    RT_LORA_BF16_BF16_FMA2("%p3", "%q3", "%s2", "%s3") \
    "  add.u32 %j, %j, 256; add.u64 %ptr, %ptr, 512; add.u64 %arow, %arow, 512; bra project_bf16_bf16_loop;\n" \
    "project_f32_f32:\n" \
    "  shl.b32 %j, %lane, 2; mad.wide.u32 %ptr, %j, 4, %xrow; mad.wide.u32 %arow, %j, 4, %arow;\n" \
    "  mov.f32 %s1, 0f00000000; mov.f32 %s2, 0f00000000; mov.f32 %s3, 0f00000000;\n" \
    "project_f32_f32_loop:\n" \
    "  setp.ge.u32 %more, %j, %d; @%more bra project_v4_merge;\n" \
    "  ld.global.v4.f32 {%a0,%a1,%a2,%a3}, [%ptr];\n" \
    "  ld.global.v4.f32 {%b0,%b1,%b2,%b3}, [%arow];\n" \
    "  fma.rn.f32 %sum, %a0, %b0, %sum; fma.rn.f32 %s1, %a1, %b1, %s1;\n" \
    "  fma.rn.f32 %s2, %a2, %b2, %s2; fma.rn.f32 %s3, %a3, %b3, %s3;\n" \
    "  add.u32 %j, %j, 128; add.u64 %ptr, %ptr, 512; add.u64 %arow, %arow, 512; bra project_f32_f32_loop;\n" \
    "project_v4_merge:\n" \
    "  add.f32 %sum, %sum, %s1; add.f32 %s2, %s2, %s3; add.f32 %sum, %sum, %s2; bra project_reduce;\n" \
    "project_generic:\n" \
    "  mov.u32 %j, %lane; selp.u32 %step, %r, 1, %reverse;\n" \
    "  mul.wide.u32 %moff, %j, %step; shl.b64 %moff, %moff, %mshift; add.u64 %arow, %arow, %moff;\n" \
    "  mul.wide.u32 %mstep, %step, 32; shl.b64 %mstep, %mstep, %mshift;\n" \
    "project_loop:\n" \
    "  setp.lt.u32 %more, %j, %d; @!%more bra project_reduce;\n" \
    RT_LORA_LOAD("%xv", "%xrow", "%j", "%it") \
    RT_LORA_LOAD_AT("%av", "%arow", "%mt") \
    "  fma.rn.f32 %sum, %xv, %av, %sum; add.u32 %j, %j, 32; add.u64 %arow, %arow, %mstep;\n" \
    "  bra project_loop;\n" \
    "project_reduce:\n" \
    "  shfl.sync.bfly.b32 %other, %sum, 16, 31, -1; add.f32 %sum, %sum, %other;\n" \
    "  shfl.sync.bfly.b32 %other, %sum,  8, 31, -1; add.f32 %sum, %sum, %other;\n" \
    "  shfl.sync.bfly.b32 %other, %sum,  4, 31, -1; add.f32 %sum, %sum, %other;\n" \
    "  shfl.sync.bfly.b32 %other, %sum,  2, 31, -1; add.f32 %sum, %sum, %other;\n" \
    "  shfl.sync.bfly.b32 %other, %sum,  1, 31, -1; add.f32 %sum, %sum, %other;\n" \
    "  setp.eq.u32 %more, %lane, 0; @!%more ret;\n" \
    "  mul.wide.u32 %ptr, %row, %r; shl.b64 %ptr, %ptr, 2; add.u64 %ptr, %ptr, %h;\n" \
    "  mad.wide.u32 %ptr, %col, 4, %ptr; st.global.f32 [%ptr], %sum; ret;\n}\n"

/* Stage one W coordinate. In reverse the reduction dimension is N and the
 * fastest-moving lane indexes K. The padded shared stride also permits the
 * transposing store during the forward pass without bank conflicts. */
#define RT_LORA_STAGE_W_LOOP \
    "  mov.u32 %wrow, %warp;\n" \
    "stage_w_loop:\n" \
    "  add.u32 %coord, %col0, %wrow;\n" \
    "  mov.u32 %wn, %coord; mov.u32 %wk, %jd;\n" \
    "  @%reverse add.u32 %wn, %base_d, %wrow; @%reverse mov.u32 %wk, %col;\n" \
    "  mad.lo.u32 %wi, %lane, 33, %wrow; @%reverse mad.lo.u32 %wi, %wrow, 33, %lane;\n" \
    "  mad.lo.u32 %wi, %wi, 4, %wbase;\n" \
    "  setp.ge.u32 %invalid, %wn, %n; setp.ge.or.u32 %invalid, %wk, %k, %invalid;\n" \
    "  mov.f32 %wv, 0f00000000; @%invalid bra store_w_elem;\n" \
    "  mul.wide.u32 %qwaddr, %wn, %k; shr.u64 %qwaddr, %qwaddr, 1; add.u64 %qwaddr, %qwaddr, %w;\n" \
    "  shr.u32 %word_i, %wk, 3; mad.wide.u32 %qwaddr, %word_i, 4, %qwaddr;\n" \
    "  ld.global.u32 %word, [%qwaddr]; and.b32 %bit, %wk, 7; shl.b32 %bit, %bit, 2;\n" \
    "  bfe.u32 %word, %word, %bit, 4; cvt.rn.f32.u32 %wv, %word;\n" \
    "  shr.u32 %group_i, %wk, %shift; cvt.u64.u32 %saddr, %group_i;\n" \
    "  mad.wide.u32 %saddr, %wn, %groups, %saddr; shl.b64 %saddr, %saddr, 2;\n" \
    "  add.u64 %zaddr, %z, %saddr; add.u64 %saddr, %s, %saddr;\n" \
    "  ld.global.f32 %sv, [%saddr]; ld.global.f32 %zv, [%zaddr];\n" \
    "  sub.rn.f32 %wv, %wv, %zv; mul.rn.f32 %wv, %wv, %sv;\n" \
    "store_w_elem:\n" \
    "  st.shared.f32 [%wi], %wv;\n" \
    "  add.u32 %wrow, %wrow, 8; setp.lt.u32 %more, %wrow, 32; @%more bra.uni stage_w_loop;\n"

#define RT_LORA_STAGE_X(rowptr, partial, off) \
    "  mov.f32 %lv, 0f00000000; or.pred %invalid, " partial ", %short_d;\n" \
    "  @%invalid bra stage_x" off ";\n" \
    RT_LORA_LOAD("%lv", rowptr, "%jd", "%lt") \
    "stage_x" off ":\n" \
    "  st.shared.f32 [%xs + " off "], %lv;\n"

#define RT_LORA_LINEAR_FMA(xoff, woff) \
    "  ld.shared.f32 %wv, [%wit + " woff "];\n" \
    "  ld.shared.f32 %lv, [%xit + " xoff "]; fma.rn.f32 %a0, %lv, %wv, %a0;\n" \
    "  ld.shared.f32 %lv, [%xit + 1024 + " xoff "]; fma.rn.f32 %a1, %lv, %wv, %a1;\n" \
    "  ld.shared.f32 %lv, [%xit + 2048 + " xoff "]; fma.rn.f32 %a2, %lv, %wv, %a2;\n" \
    "  ld.shared.f32 %lv, [%xit + 3072 + " xoff "]; fma.rn.f32 %a3, %lv, %wv, %a3;\n"

#define RT_LORA_LOW_FMA(acc, hr, partial) \
    "  @!" partial " mad.wide.u32 %haddr, %j, 4, " hr ";\n" \
    "  @!" partial " ld.global.f32 %lv, [%haddr];\n" \
    "  @!" partial " fma.rn.f32 " acc ", %lv, %wv, " acc ";\n"

#define RT_LORA_WRITE(dst, acc, addend, partial) \
    "  @" partial " ret;\n" \
    "  cvt.rn.f32.f64 %lv, " acc "; fma.rn.f32 %lv, %alpha, " addend ", %lv;\n" \
    RT_LORA_STORE("%lv", dst, "%col", "%ot")

/* Use one tile for both X W^T and dY W. Each thread has four F32 partials.
 * Accumulating tile sums in F64 limits rounding drift on long contractions.
 * Reuse those registers for the LoRA epilogue before the only output store. */
#define RT_LORA_LINEAR \
    ".visible .entry lora_linear(\n" \
    "  .param .u64 p_input, .param .u64 p_packed, .param .u64 p_scales, .param .u64 p_zeros, .param .u64 p_low, .param .u64 p_adapter, .param .u64 p_output,\n" \
    "  .param .u32 p_m, .param .u32 p_n, .param .u32 p_k, .param .u32 p_groups, .param .u32 p_group_shift, .param .u32 p_rank, .param .u32 p_ldt, .param .u32 p_adt, .param .u32 p_odt, .param .u32 p_transpose,\n" \
    "  .param .f32 p_alpha, .param .u64 p_retry)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .shared .align 4 .b8 xtile[4096], wtile[4224];\n" \
    "  .reg .pred %reverse, %p32, %invalid, %short_d, %t0, %t1, %t2, %t3, %more;\n" \
    "  .reg .u32 %m, %n, %k, %groups, %shift, %r, %lt, %at, %ot, %tr, %depth, %cols;\n" \
    "  .reg .u32 %thread, %warp, %lane, %bx, %tiles, %row, %col, %row0, %col0, %j, %jd, %asize, %size;\n" \
    "  .reg .u32 %base_d, %wrow, %coord, %wn, %wk, %wi, %word_i, %word, %bit, %group_i;\n" \
    "  .reg .u32 %xbase, %wbase, %xs, %x0, %w0, %xit, %wit, %wend, %adapter_step;\n" \
    "  .reg .u64 %x, %w, %s, %z, %h, %a, %y, %skip_rows, %qwaddr, %saddr, %zaddr, %arow, %astep, %haddr;\n" \
    "  .reg .u64 %lx0, %rptr, %lh0, %lh1, %lh2, %lh3;\n" \
    "  .reg .f32 %alpha, %lv, %wv, %sv, %zv, %a0, %a1, %a2, %a3;\n" \
    "  .reg .f64 %tot0, %tot1, %tot2, %tot3, %part;\n" \
    RT_LORA_IF_NEEDED \
    "  ld.param.u64 %x, [p_input]; ld.param.u64 %w, [p_packed];\n" \
    "  ld.param.u32 %m, [p_m]; ld.param.u32 %n, [p_n]; ld.param.u32 %k, [p_k];\n" \
    "  ld.param.u32 %lt, [p_ldt]; ld.param.u32 %tr, [p_transpose];\n" \
    "  setp.ne.u32 %reverse, %tr, 0;\n" \
    "  selp.u32 %depth, %n, %k, %reverse; selp.u32 %cols, %k, %n, %reverse;\n" \
    "  mov.u32 %bx, %ctaid.x; mov.u32 %thread, %tid.x;\n" \
    "  shr.u32 %warp, %thread, 5; and.b32 %lane, %thread, 31;\n" \
    "  add.u32 %tiles, %cols, 31; shr.u32 %tiles, %tiles, 5;\n" \
    "  div.u32 %row0, %bx, %tiles; rem.u32 %col0, %bx, %tiles;\n" \
    "  shl.b32 %row0, %row0, 5; shl.b32 %col0, %col0, 5;\n" \
    "  add.u32 %row, %row0, %warp; add.u32 %col, %col0, %lane;\n" \
    "  setp.eq.u32 %p32, %lt, 0; selp.u32 %size, 2, 1, %p32;\n" \
    "  mul.wide.u32 %lx0, %row, %depth; shl.b64 %lx0, %lx0, %size; add.u64 %lx0, %lx0, %x;\n" \
    "  mul.wide.u32 %skip_rows, %depth, 8; shl.b64 %skip_rows, %skip_rows, %size;\n" \
    "  setp.ge.u32 %t0, %row, %m;\n" \
    "  add.u32 %j, %row, 8; setp.ge.u32 %t1, %j, %m;\n" \
    "  add.u32 %j, %row, 16; setp.ge.u32 %t2, %j, %m;\n" \
    "  add.u32 %j, %row, 24; setp.ge.u32 %t3, %j, %m;\n" \
    "  mov.u32 %xbase, xtile; mov.u32 %wbase, wtile;\n" \
    "  mad.lo.u32 %xs, %thread, 4, %xbase; mad.lo.u32 %x0, %warp, 128, %xbase;\n" \
    "  mad.lo.u32 %w0, %lane, 4, %wbase;\n" \
    "  mov.u32 %base_d, 0;\n" \
    "  mov.f64 %tot0, 0d0000000000000000; mov.f64 %tot1, %tot0;\n" \
    "  mov.f64 %tot2, %tot0; mov.f64 %tot3, %tot0;\n" \
    "linear_tile:\n" \
    "  add.u32 %jd, %base_d, %lane; setp.ge.u32 %short_d, %jd, %depth;\n" \
    "  ld.param.u32 %lt, [p_ldt];\n" \
    "  mov.u64 %rptr, %lx0;\n" \
    RT_LORA_STAGE_X("%rptr", "%t0", "0") \
    "  add.u64 %rptr, %rptr, %skip_rows;\n" \
    RT_LORA_STAGE_X("%rptr", "%t1", "1024") \
    "  add.u64 %rptr, %rptr, %skip_rows;\n" \
    RT_LORA_STAGE_X("%rptr", "%t2", "2048") \
    "  add.u64 %rptr, %rptr, %skip_rows;\n" \
    RT_LORA_STAGE_X("%rptr", "%t3", "3072") \
    "  ld.param.u64 %s, [p_scales]; ld.param.u64 %z, [p_zeros];\n" \
    "  ld.param.u32 %groups, [p_groups]; ld.param.u32 %shift, [p_group_shift];\n" \
    RT_LORA_STAGE_W_LOOP \
    "  bar.sync 0; mov.u32 %xit, %x0; mov.u32 %wit, %w0; add.u32 %wend, %w0, 4224;\n" \
    "  mov.f32 %a0, 0f00000000; mov.f32 %a1, %a0; mov.f32 %a2, %a0; mov.f32 %a3, %a0;\n" \
    "linear_inner:\n" \
    RT_LORA_LINEAR_FMA("0", "0") RT_LORA_LINEAR_FMA("4", "132") \
    RT_LORA_LINEAR_FMA("8", "264") RT_LORA_LINEAR_FMA("12", "396") \
    "  add.u32 %xit, %xit, 16; add.u32 %wit, %wit, 528;\n" \
    "  setp.lt.u32 %more, %wit, %wend; @%more bra.uni linear_inner;\n" \
    "  cvt.f64.f32 %part, %a0; add.f64 %tot0, %tot0, %part;\n" \
    "  cvt.f64.f32 %part, %a1; add.f64 %tot1, %tot1, %part;\n" \
    "  cvt.f64.f32 %part, %a2; add.f64 %tot2, %tot2, %part;\n" \
    "  cvt.f64.f32 %part, %a3; add.f64 %tot3, %tot3, %part;\n" \
    "  bar.sync 0; add.u32 %base_d, %base_d, 32;\n" \
    "  setp.lt.u32 %more, %base_d, %depth; @%more bra.uni linear_tile;\n" \
    "  setp.ge.u32 %invalid, %col, %cols; @%invalid ret; @%t0 ret;\n" \
    "  ld.param.u64 %h, [p_low]; ld.param.u64 %a, [p_adapter]; ld.param.u64 %y, [p_output];\n" \
    "  ld.param.u32 %r, [p_rank]; ld.param.u32 %at, [p_adt]; ld.param.u32 %ot, [p_odt];\n" \
    "  ld.param.f32 %alpha, [p_alpha];\n" \
    RT_LORA_ROWS("%lh0", "%lh1", "%lh2", "%lh3", "%h", "%r", "2") \
    "  setp.eq.u32 %p32, %at, 0; selp.u32 %asize, 2, 1, %p32;\n" \
    "  mul.wide.u32 %arow, %col, %r; @%reverse cvt.u64.u32 %arow, %col;\n" \
    "  shl.b64 %arow, %arow, %asize; add.u64 %arow, %arow, %a;\n" \
    "  selp.u32 %adapter_step, %k, 1, %reverse;\n" \
    "  cvt.u64.u32 %astep, %adapter_step; shl.b64 %astep, %astep, %asize;\n" \
    "  mov.u32 %j, 0;\n" \
    "  mov.f32 %a0, 0f00000000; mov.f32 %a1, %a0; mov.f32 %a2, %a0; mov.f32 %a3, %a0;\n" \
    "linear_low:\n" \
    RT_LORA_LOAD_AT("%wv", "%arow", "%at") \
    RT_LORA_LOW_FMA("%a0", "%lh0", "%t0") RT_LORA_LOW_FMA("%a1", "%lh1", "%t1") \
    RT_LORA_LOW_FMA("%a2", "%lh2", "%t2") RT_LORA_LOW_FMA("%a3", "%lh3", "%t3") \
    "  add.u64 %arow, %arow, %astep; add.u32 %j, %j, 1;\n" \
    "  setp.lt.u32 %more, %j, %r; @%more bra.uni linear_low;\n" \
    "  setp.eq.u32 %p32, %ot, 0; selp.u32 %size, 2, 1, %p32;\n" \
    RT_LORA_ROWS("%lh0", "%lh1", "%lh2", "%lh3", "%y", "%cols", "%size") \
    RT_LORA_WRITE("%lh0", "%tot0", "%a0", "%t0") RT_LORA_WRITE("%lh1", "%tot1", "%a1", "%t1") \
    RT_LORA_WRITE("%lh2", "%tot2", "%a2", "%t2") RT_LORA_WRITE("%lh3", "%tot3", "%a3", "%t3") \
    "  ret;\n}\n"

/* Eight warps split the reduction over M. Adjacent lanes read adjacent
 * features for both gradient matrices and write each F32 element once. */
#define RT_LORA_GRAD \
    ".visible .entry lora_grad(\n" \
    "  .param .u64 p_x, .param .u64 p_dy, .param .u64 p_h, .param .u64 p_g, .param .u64 p_da, .param .u64 p_db,\n" \
    "  .param .u32 p_m, .param .u32 p_n, .param .u32 p_k, .param .u32 p_rank, .param .u32 p_xdtype, .param .u32 p_dydtype,\n" \
    "  .param .f32 p_alpha, .param .u64 p_retry)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .shared .align 4 .b8 partials[1024];\n" \
    "  .reg .pred %b, %live, %p32, %more;\n" \
    "  .reg .u32 %m, %n, %k, %r, %xt, %yt, %dt, %cols, %thread, %lane, %warp, %bx, %col, %rr;\n" \
    "  .reg .u32 %ktiles, %bxt, %row, %a, %shared, %ss, %next;\n" \
    "  .reg .u64 %x, %dy, %h, %g, %da, %db, %left, %low, %out, %rowptr, %ptr;\n" \
    "  .reg .f32 %sum, %other, %lf, %rf, %alpha;\n" \
    RT_LORA_IF_NEEDED \
    "  ld.param.u64 %x, [p_x]; ld.param.u64 %dy, [p_dy]; ld.param.u64 %h, [p_h];\n" \
    "  ld.param.u64 %g, [p_g]; ld.param.u64 %da, [p_da]; ld.param.u64 %db, [p_db];\n" \
    "  ld.param.u32 %m, [p_m]; ld.param.u32 %n, [p_n]; ld.param.u32 %k, [p_k];\n" \
    "  ld.param.u32 %r, [p_rank]; ld.param.u32 %xt, [p_xdtype]; ld.param.u32 %yt, [p_dydtype];\n" \
    "  ld.param.f32 %alpha, [p_alpha]; mov.u32 %bx, %ctaid.x; mov.u32 %rr, %ctaid.y;\n" \
    "  add.u32 %ktiles, %k, 31; shr.u32 %ktiles, %ktiles, 5;\n" \
    "  setp.ge.u32 %b, %bx, %ktiles; sub.u32 %bxt, %bx, %ktiles; @%b mov.u32 %bx, %bxt;\n" \
    "  selp.u64 %left, %dy, %x, %b; selp.u64 %low, %h, %g, %b; selp.u64 %out, %db, %da, %b;\n" \
    "  selp.u32 %cols, %n, %k, %b; selp.u32 %dt, %yt, %xt, %b;\n" \
    "  mov.u32 %thread, %tid.x; and.b32 %lane, %thread, 31; shr.u32 %warp, %thread, 5;\n" \
    "  mad.lo.u32 %col, %bx, 32, %lane; setp.lt.u32 %live, %col, %cols;\n" \
    "  setp.eq.u32 %p32, %dt, 0; selp.u32 %a, 2, 1, %p32;\n" \
    "  mad.wide.u32 %low, %rr, 4, %low; mov.u32 %row, %warp; mov.f32 %sum, 0f00000000;\n" \
    "  @!%live bra grad_stage;\n" \
    "grad_loop:\n" \
    "  setp.lt.u32 %more, %row, %m; @!%more bra grad_stage;\n" \
    "  mul.wide.u32 %rowptr, %row, %cols; shl.b64 %rowptr, %rowptr, %a;\n" \
    "  add.u64 %rowptr, %rowptr, %left;\n" \
    RT_LORA_LOAD("%lf", "%rowptr", "%col", "%dt") \
    "  mul.wide.u32 %ptr, %row, %r; shl.b64 %ptr, %ptr, 2; add.u64 %ptr, %ptr, %low;\n" \
    "  ld.global.f32 %rf, [%ptr]; fma.rn.f32 %sum, %lf, %rf, %sum;\n" \
    "  add.u32 %row, %row, 8; bra grad_loop;\n" \
    "grad_stage:\n" \
    "  mov.u32 %shared, partials; mad.lo.u32 %ss, %thread, 4, %shared;\n" \
    "  st.shared.f32 [%ss], %sum; bar.sync 0;\n" \
    "  setp.eq.and.u32 %live, %warp, 0, %live; @!%live ret;\n" \
    "  add.u32 %next, %ss, 896;\n" \
    "grad_reduce:\n" \
    "  add.u32 %ss, %ss, 128; ld.shared.f32 %other, [%ss]; add.f32 %sum, %sum, %other;\n" \
    "  setp.lt.u32 %more, %ss, %next; @%more bra.uni grad_reduce;\n" \
    "  mul.rn.f32 %sum, %sum, %alpha;\n" \
    "  mul.wide.u32 %ptr, %rr, %cols; @%b mul.wide.u32 %ptr, %col, %r;\n" \
    "  shl.b64 %ptr, %ptr, 2; add.u64 %ptr, %ptr, %out;\n" \
    "  @!%b mad.wide.u32 %ptr, %col, 4, %ptr; @%b mad.wide.u32 %ptr, %rr, 4, %ptr;\n" \
    "  st.global.f32 [%ptr], %sum; ret;\n}\n"

/* Each word contains eight weights. Build two binary16 integers at a time
 * by setting the exponent for 1024 and putting the nibbles in the mantissas.
 * Convert those exact integers to F32 before applying the F32 metadata. */
#define RT_LORA_UNPACK(word, first, second) \
    "  lop3.b32 %pair, " word ", 0x000f000f, 0x64006400, 0xea;\n" \
    "  sub.rn.f16x2 %pair, %pair, %bias; mov.b32 {%lo,%hi}, %pair;\n" \
    "  cvt.f32.f16 " first ", %lo; cvt.f32.f16 " second ", %hi;\n" \
    "  sub.rn.f32 " first ", " first ", %zero; sub.rn.f32 " second ", " second ", %zero;\n" \
    "  mul.rn.f32 " first ", " first ", %scale; mul.rn.f32 " second ", " second ", %scale;\n"

#define RT_LORA_PACK(first, second, packed) \
    "  @%bf cvt.rn.bf16x2.f32 " packed ", " second ", " first ";\n" \
    "  @!%bf cvt.rn.f16x2.f32 " packed ", " second ", " first ";\n"

/* Flag a nonzero value outside the finite FP16 range, including underflow. */
#define RT_LORA_F16_RANGE(value) \
    "  { .reg .f32 mag; .reg .pred tiny, nonzero, invalid;\n" \
    "    abs.f32 mag, " value ";\n" \
    "    setp.le.f32 tiny, mag, 0f33000000; setp.ne.f32 nonzero, mag, 0f00000000;\n" \
    "    setp.gtu.f32 invalid, mag, 0f477fe000;\n" \
    "    and.pred tiny, tiny, nonzero; or.pred invalid, invalid, tiny;\n" \
    "    @invalid red.global.or.b32 [%retry], 1; }\n"

/* Fast FP32 magic-bias nibble unpack (100% ALU/FMA pipe, zero slow XU cvt.f32.f16, bit-exact!). */
#define RT_LORA_NIB_F32(src, dst) \
    "  lop3.b32 %pair, " src ", 0x0000000f, 0x4b000000, 0xea;\n" \
    "  mov.b32 " dst ", %pair; sub.rn.f32 " dst ", " dst ", 0f4b000000;\n" \
    "  sub.rn.f32 " dst ", " dst ", %zero; mul.rn.f32 " dst ", " dst ", %scale;\n"

/* 1-word-per-thread 100%-coalesced W4 dequant (32 lanes x 4B = 128B load, 32 lanes x 16B = 512B store,
 * <= 32 regs = 100% occupancy). Fast bf16+flat path uses FP32 magic-bias (0x4B000000, zero slow XU cvt.f32.f16)
 * + streaming ld.global.cs.u32 + ld.global.nc.f32 metadata + st.global.cs.v4.b32! */
#define RT_LORA_DEQUANT \
    ".visible .entry alien_w4_dequant_to_bf16(\n" \
    "  .param .u64 p_w, .param .u64 p_s, .param .u64 p_z, .param .u64 p_dst,\n" \
    "  .param .u64 p_count, .param .u32 p_pitch, .param .u32 p_groups,\n" \
    "  .param .u32 p_shift, .param .u32 p_dtype, .param .u64 p_retry)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .reg .pred %done,%flat,%bf,%fast; .reg .b16 %lo,%hi;\n" \
    "  .reg .b32 %pitch,%groups,%shift,%dtype,%block,%lane,%blocks;\n" \
    "  .reg .b32 %word,%w1,%w2,%w3,%bias,%pair,%p0,%p1,%p2,%p3;\n" \
    "  .reg .u64 %count,%i,%step,%gi,%row,%col,%p64,%g64;\n" \
    "  .reg .b64 %w,%s,%z,%dst,%pa,%ps,%pz,%retry;\n" \
    "  .reg .f32 %scale,%zero,%q0,%q1,%q2,%q3,%q4,%q5,%q6,%q7;\n" \
    "  ld.param.u64 %count, [p_count]; ld.param.u32 %pitch, [p_pitch];\n" \
    "  ld.param.u32 %groups, [p_groups]; ld.param.u32 %shift, [p_shift];\n" \
    "  ld.param.u32 %dtype, [p_dtype]; setp.eq.u32 %bf, %dtype, 8;\n" \
    "  mov.u32 %block, %ctaid.x; mov.u32 %lane, %tid.x; mov.u32 %blocks, %nctaid.x;\n" \
    "  cvt.u64.u32 %i, %lane; mad.wide.u32 %i, %block, 256, %i; mul.wide.u32 %step, %blocks, 256;\n" \
    "  ld.param.u64 %w, [p_w]; ld.param.u64 %s, [p_s];\n" \
    "  ld.param.u64 %z, [p_z]; ld.param.u64 %dst, [p_dst];\n" \
    "  setp.eq.u32 %flat, %pitch, 0; and.pred %fast, %bf, %flat; @%fast bra dequant_fast;\n" \
    "  @!%bf ld.param.u64 %retry, [p_retry];\n" \
    "  cvt.u64.u32 %p64, %pitch; cvt.u64.u32 %g64, %groups;\n" \
    "  mov.b32 %bias, 0x64006400;\n" \
    "dequant_loop:\n" \
    "  setp.ge.u64 %done, %i, %count; @%done ret;\n" \
    "  shl.b64 %pa, %i, 2; add.u64 %pa, %w, %pa; ld.global.cs.u32 %word, [%pa];\n" \
    "  shr.u64 %gi, %i, %shift; @%flat bra dequant_meta;\n" \
    "  div.u64 %row, %i, %p64; mul.lo.u64 %col, %row, %p64; sub.u64 %col, %i, %col; shr.u64 %col, %col, %shift;\n" \
    "  mad.lo.u64 %gi, %row, %g64, %col;\n" \
    "dequant_meta:\n" \
    "  shl.b64 %ps, %gi, 2; add.u64 %pz, %z, %ps; add.u64 %ps, %s, %ps;\n" \
    "  ld.global.nc.f32 %scale, [%ps]; ld.global.nc.f32 %zero, [%pz];\n" \
    "  shr.u32 %w1, %word, 4; shr.u32 %w2, %word, 8; shr.u32 %w3, %word, 12;\n" \
    RT_LORA_UNPACK("%word", "%q0", "%q4") \
    RT_LORA_UNPACK("%w1", "%q1", "%q5") \
    RT_LORA_UNPACK("%w2", "%q2", "%q6") \
    RT_LORA_UNPACK("%w3", "%q3", "%q7") \
    "  @%bf bra dequant_store;\n" \
    RT_LORA_F16_RANGE("%q0") RT_LORA_F16_RANGE("%q1") RT_LORA_F16_RANGE("%q2") RT_LORA_F16_RANGE("%q3") \
    RT_LORA_F16_RANGE("%q4") RT_LORA_F16_RANGE("%q5") RT_LORA_F16_RANGE("%q6") RT_LORA_F16_RANGE("%q7") \
    "dequant_store:\n" \
    RT_LORA_PACK("%q0", "%q1", "%p0") RT_LORA_PACK("%q2", "%q3", "%p1") \
    RT_LORA_PACK("%q4", "%q5", "%p2") RT_LORA_PACK("%q6", "%q7", "%p3") \
    "  shl.b64 %pa, %i, 4; add.u64 %pa, %dst, %pa; st.global.cs.v4.b32 [%pa], {%p0,%p1,%p2,%p3};\n" \
    "  add.u64 %i, %i, %step; bra dequant_loop;\n" \
    "dequant_fast:\n" \
    "  setp.ge.u64 %done, %i, %count; @%done ret;\n" \
    "  shl.b64 %pa, %i, 2; add.u64 %pa, %w, %pa; ld.global.cs.u32 %word, [%pa];\n" \
    "  shr.u64 %gi, %i, %shift; shl.b64 %ps, %gi, 2; add.u64 %pz, %z, %ps; add.u64 %ps, %s, %ps;\n" \
    "  ld.global.nc.f32 %scale, [%ps]; ld.global.nc.f32 %zero, [%pz];\n" \
    "  shl.b64 %pa, %i, 4; add.u64 %pa, %dst, %pa;\n" \
    RT_LORA_NIB_F32("%word", "%q0") \
    "  shr.u32 %w1, %word, 4;\n" RT_LORA_NIB_F32("%w1", "%q1") \
    "  cvt.rn.bf16x2.f32 %p0, %q1, %q0;\n" \
    "  shr.u32 %w1, %word, 8;\n" RT_LORA_NIB_F32("%w1", "%q2") \
    "  shr.u32 %w1, %word, 12;\n" RT_LORA_NIB_F32("%w1", "%q3") \
    "  cvt.rn.bf16x2.f32 %p1, %q3, %q2;\n" \
    "  shr.u32 %w1, %word, 16;\n" RT_LORA_NIB_F32("%w1", "%q0") \
    "  shr.u32 %w1, %word, 20;\n" RT_LORA_NIB_F32("%w1", "%q1") \
    "  cvt.rn.bf16x2.f32 %p2, %q1, %q0;\n" \
    "  shr.u32 %w1, %word, 24;\n" RT_LORA_NIB_F32("%w1", "%q2") \
    "  shr.u32 %w1, %word, 28;\n" RT_LORA_NIB_F32("%w1", "%q3") \
    "  cvt.rn.bf16x2.f32 %p3, %q3, %q2;\n" \
    "  st.global.cs.v4.b32 [%pa], {%p0,%p1,%p2,%p3};\n" \
    "  add.u64 %i, %i, %step; bra dequant_fast;\n}\n"

/* Each row can hold its three components together, or the components can be
 * stored as three consecutive matrices. A single GEMM consumes either layout. */
#define RT_LORA_COMPONENT_INDEX \
    "  { .reg .pred flat; .reg .u32 shift; .reg .u64 row, skip, w64;\n" \
    "    mov.u64 %idx, %i; mov.u64 %stride, %count;\n" \
    "    setp.eq.u32 flat, %width, 0; @flat bra component_indexed;\n" \
    "    bfind.u32 shift, %width; shr.u64 row, %i, shift;\n" \
    "    cvt.u64.u32 w64, %width; shl.b64 skip, w64, 1;\n" \
    "    mad.lo.u64 %idx, row, skip, %i;\n" \
    "    mov.u64 %stride, w64;\n" \
    "component_indexed: }\n"

/* Scaling the FP16 residuals preserves small values. */
#define RT_LORA_SPLIT_COMPONENT(out) \
    "  @%bf cvt.rn.bf16.f32 " out ", %value; @!%bf cvt.rn.f16.f32 " out ", %value;\n"

#define RT_LORA_SPLIT_RESIDUAL(in) \
    "  @%bf cvt.u32.u16 %bits, " in "; @%bf shl.b32 %bits, %bits, 16;\n" \
    "  @%bf mov.b32 %rounded, %bits; @!%bf cvt.f32.f16 %rounded, " in ";\n" \
    "  testp.finite.f32 %finite, %rounded;\n" \
    "  @%finite sub.rn.f32 %value, %value, %rounded; @!%finite mov.f32 %value, 0f00000000;\n" \
    "  mul.rn.f32 %value, %value, %scale;\n"

#define RT_LORA_SPLIT_RES_BF2(v_lo, v_hi, p_reg) \
    "  shl.b32 %bits, " p_reg ", 16; mov.b32 %rounded, %bits; testp.finite.f32 %finite, %rounded;\n" \
    "  @%finite sub.rn.f32 " v_lo ", " v_lo ", %rounded; @!%finite mov.f32 " v_lo ", 0f00000000;\n" \
    "  and.b32 %bits, " p_reg ", 0xffff0000; mov.b32 %rounded, %bits; testp.finite.f32 %finite, %rounded;\n" \
    "  @%finite sub.rn.f32 " v_hi ", " v_hi ", %rounded; @!%finite mov.f32 " v_hi ", 0f00000000;\n"

#define RT_LORA_SPLIT \
    ".visible .entry lora_split(\n" \
    "  .param .u64 p_src, .param .u64 p_dst, .param .u64 p_count, .param .u32 p_width,\n" \
    "  .param .u32 p_input, .param .u32 p_output, .param .u32 p_residual, .param .f32 p_scale,\n" \
    "  .param .u64 p_retry)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .reg .pred %done,%bf,%hi_only,%finite,%v4ok; .reg .b16 %half;\n" \
    "  .reg .u32 %width,%input,%output,%residual,%block,%lane,%blocks,%bits,%rem;\n" \
    "  .reg .b32 %p0,%p1;\n" \
    "  .reg .u64 %count,%stride,%i,%i4,%idx,%gstep,%src,%dst,%ptr,%step,%retry;\n" \
    "  .reg .f32 %value,%rounded,%scale,%v0,%v1,%v2,%v3;\n" \
    "  ld.param.u64 %count, [p_count]; ld.param.u32 %width, [p_width];\n" \
    "  ld.param.u32 %input, [p_input]; ld.param.u32 %output, [p_output];\n" \
    "  ld.param.u32 %residual, [p_residual]; ld.param.f32 %scale, [p_scale];\n" \
    "  mov.u32 %block, %ctaid.x; mov.u32 %lane, %tid.x; mov.u32 %blocks, %nctaid.x;\n" \
    "  cvt.u64.u32 %i, %lane; mad.wide.u32 %i, %block, 256, %i; mul.wide.u32 %gstep, %blocks, 256;\n" \
    "  ld.param.u64 %src, [p_src]; ld.param.u64 %dst, [p_dst];\n" \
    "  setp.eq.u32 %bf, %output, 8; setp.eq.u32 %hi_only, %residual, 0;\n" \
    "  cvt.u32.u64 %rem, %count; and.b32 %rem, %rem, 3;\n" \
    "  setp.eq.u32 %v4ok, %input, 0; and.pred %v4ok, %v4ok, %bf; setp.eq.and.u32 %v4ok, %rem, 0, %v4ok;\n" \
    "  and.b32 %rem, %width, 3; setp.eq.and.u32 %v4ok, %rem, 0, %v4ok;\n" \
    "  @%v4ok bra split_v4_init;\n" \
    "  @!%bf ld.param.u64 %retry, [p_retry];\n" \
    "split_loop:\n" \
    "  setp.ge.u64 %done, %i, %count; @%done ret;\n" \
    RT_LORA_LOAD64("%value", "%src", "%i", "%input") \
    "  @%bf bra split_store;\n" \
    RT_LORA_F16_RANGE("%value") \
    "split_store:\n" \
    RT_LORA_COMPONENT_INDEX \
    "  shl.b64 %ptr, %idx, 1; add.u64 %ptr, %dst, %ptr;\n" \
    RT_LORA_SPLIT_COMPONENT("%half") \
    "  st.global.b16 [%ptr], %half; @%hi_only bra split_next;\n" \
    "  shl.b64 %step, %stride, 1; add.u64 %ptr, %ptr, %step;\n" \
    RT_LORA_SPLIT_RESIDUAL("%half") RT_LORA_SPLIT_COMPONENT("%half") \
    "  st.global.b16 [%ptr], %half; add.u64 %ptr, %ptr, %step;\n" \
    RT_LORA_SPLIT_RESIDUAL("%half") RT_LORA_SPLIT_COMPONENT("%half") \
    "  st.global.b16 [%ptr], %half;\n" \
    "split_next:\n" \
    "  add.u64 %i, %i, %gstep; bra split_loop;\n" \
    "split_v4_init:\n" \
    "  shl.b64 %i, %i, 2; shl.b64 %gstep, %gstep, 2;\n" \
    "split_v4_loop:\n" \
    "  setp.ge.u64 %done, %i, %count; @%done ret;\n" \
    "  shl.b64 %ptr, %i, 2; add.u64 %ptr, %src, %ptr; ld.global.v4.f32 {%v0,%v1,%v2,%v3}, [%ptr];\n" \
    RT_LORA_COMPONENT_INDEX \
    "  shl.b64 %ptr, %idx, 1; add.u64 %ptr, %dst, %ptr;\n" \
    "  cvt.rn.bf16x2.f32 %p0, %v1, %v0; cvt.rn.bf16x2.f32 %p1, %v3, %v2;\n" \
    "  st.global.v2.u32 [%ptr], {%p0,%p1}; @%hi_only bra split_v4_next;\n" \
    "  shl.b64 %step, %stride, 1; add.u64 %ptr, %ptr, %step;\n" \
    RT_LORA_SPLIT_RES_BF2("%v0", "%v1", "%p0") RT_LORA_SPLIT_RES_BF2("%v2", "%v3", "%p1") \
    "  cvt.rn.bf16x2.f32 %p0, %v1, %v0; cvt.rn.bf16x2.f32 %p1, %v3, %v2;\n" \
    "  st.global.v2.u32 [%ptr], {%p0,%p1}; add.u64 %ptr, %ptr, %step;\n" \
    RT_LORA_SPLIT_RES_BF2("%v0", "%v1", "%p0") RT_LORA_SPLIT_RES_BF2("%v2", "%v3", "%p1") \
    "  cvt.rn.bf16x2.f32 %p0, %v1, %v0; cvt.rn.bf16x2.f32 %p1, %v3, %v2;\n" \
    "  st.global.v2.u32 [%ptr], {%p0,%p1};\n" \
    "split_v4_next:\n" \
    "  add.u64 %i, %i, %gstep; bra split_v4_loop;\n}\n"

#define RT_LORA_COMBINE \
    ".visible .entry lora_combine(\n" \
    "  .param .u64 p_src, .param .u64 p_dst, .param .u64 p_count, .param .u32 p_width,\n" \
    "  .param .f32 p_scale, .param .f32 p_alpha)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .reg .pred %done,%v4ok; .reg .u32 %width,%block,%lane,%blocks,%rem;\n" \
    "  .reg .u64 %count,%stride,%i,%idx,%gstep,%src,%dst,%ptr,%step;\n" \
    "  .reg .f32 %hi,%mid,%lo,%scale,%alpha,%h0,%h1,%h2,%h3,%m0,%m1,%m2,%m3,%l0,%l1,%l2,%l3;\n" \
    "  ld.param.u64 %count, [p_count]; ld.param.u32 %width, [p_width];\n" \
    "  ld.param.f32 %scale, [p_scale]; ld.param.f32 %alpha, [p_alpha];\n" \
    "  mov.u32 %block, %ctaid.x; mov.u32 %lane, %tid.x; mov.u32 %blocks, %nctaid.x;\n" \
    "  cvt.u64.u32 %i, %lane; mad.wide.u32 %i, %block, 256, %i; mul.wide.u32 %gstep, %blocks, 256;\n" \
    "  ld.param.u64 %src, [p_src]; ld.param.u64 %dst, [p_dst];\n" \
    "  cvt.u32.u64 %rem, %count; or.b32 %rem, %rem, %width; and.b32 %rem, %rem, 3;\n" \
    "  setp.eq.u32 %v4ok, %rem, 0; @%v4ok bra combine_v4_init;\n" \
    "combine_loop:\n" \
    "  setp.ge.u64 %done, %i, %count; @%done ret;\n" \
    RT_LORA_COMPONENT_INDEX \
    "  shl.b64 %ptr, %idx, 2; add.u64 %ptr, %src, %ptr; shl.b64 %step, %stride, 2;\n" \
    "  ld.global.f32 %hi, [%ptr]; add.u64 %ptr, %ptr, %step;\n" \
    "  ld.global.f32 %mid, [%ptr]; add.u64 %ptr, %ptr, %step; ld.global.f32 %lo, [%ptr];\n" \
    "  fma.rn.f32 %mid, %lo, %scale, %mid; fma.rn.f32 %hi, %mid, %scale, %hi;\n" \
    "  mul.rn.f32 %hi, %hi, %alpha; shl.b64 %ptr, %i, 2; add.u64 %ptr, %dst, %ptr;\n" \
    "  st.global.f32 [%ptr], %hi;\n" \
    "  add.u64 %i, %i, %gstep; bra combine_loop;\n" \
    "combine_v4_init:\n" \
    "  shl.b64 %i, %i, 2; shl.b64 %gstep, %gstep, 2;\n" \
    "combine_v4_loop:\n" \
    "  setp.ge.u64 %done, %i, %count; @%done ret;\n" \
    RT_LORA_COMPONENT_INDEX \
    "  shl.b64 %ptr, %idx, 2; add.u64 %ptr, %src, %ptr; shl.b64 %step, %stride, 2;\n" \
    "  ld.global.v4.f32 {%h0,%h1,%h2,%h3}, [%ptr]; add.u64 %ptr, %ptr, %step;\n" \
    "  ld.global.v4.f32 {%m0,%m1,%m2,%m3}, [%ptr]; add.u64 %ptr, %ptr, %step;\n" \
    "  ld.global.v4.f32 {%l0,%l1,%l2,%l3}, [%ptr];\n" \
    "  fma.rn.f32 %m0, %l0, %scale, %m0; fma.rn.f32 %m1, %l1, %scale, %m1;\n" \
    "  fma.rn.f32 %m2, %l2, %scale, %m2; fma.rn.f32 %m3, %l3, %scale, %m3;\n" \
    "  fma.rn.f32 %h0, %m0, %scale, %h0; fma.rn.f32 %h1, %m1, %scale, %h1;\n" \
    "  fma.rn.f32 %h2, %m2, %scale, %h2; fma.rn.f32 %h3, %m3, %scale, %h3;\n" \
    "  mul.rn.f32 %h0, %h0, %alpha; mul.rn.f32 %h1, %h1, %alpha;\n" \
    "  mul.rn.f32 %h2, %h2, %alpha; mul.rn.f32 %h3, %h3, %alpha;\n" \
    "  shl.b64 %ptr, %i, 2; add.u64 %ptr, %dst, %ptr;\n" \
    "  st.global.v4.f32 [%ptr], {%h0,%h1,%h2,%h3};\n" \
    "  add.u64 %i, %i, %gstep; bra combine_v4_loop;\n}\n"

/* An overflowing base may have a finite result after adding the adapter. */
#define RT_LORA_CHECK_F16 \
    ".visible .entry lora_check_f16(.param .u64 p_y, .param .u64 p_retry, .param .u64 p_count)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .reg .pred %done,%nonfinite; .reg .b32 %block,%lane,%blocks,%bits;\n" \
    "  .reg .b64 %y,%retry,%count,%i,%step,%ptr;\n" \
    "  ld.param.u64 %y, [p_y]; ld.param.u64 %retry, [p_retry]; ld.param.u64 %count, [p_count];\n" \
    "  mov.u32 %block, %ctaid.x; mov.u32 %lane, %tid.x; mov.u32 %blocks, %nctaid.x;\n" \
    "  cvt.u64.u32 %i, %lane; mad.wide.u32 %i, %block, 256, %i; mul.wide.u32 %step, %blocks, 256;\n" \
    "check_loop:\n" \
    "  setp.ge.u64 %done, %i, %count; @%done ret;\n" \
    "  shl.b64 %ptr, %i, 1; add.u64 %ptr, %ptr, %y; ld.global.u16 %bits, [%ptr];\n" \
    "  and.b32 %bits, %bits, 0x7c00; setp.eq.u32 %nonfinite, %bits, 0x7c00;\n" \
    "  @%nonfinite red.global.or.b32 [%retry], 1; @%nonfinite ret;\n" \
    "  add.u64 %i, %i, %step; bra check_loop;\n}\n"

static const char RT_LORA_LINEAR_PTX[] =
    ".version 7.0\n.target sm_80\n.address_size 64\n"
    RT_LORA_PROJECT RT_LORA_LINEAR RT_LORA_GRAD RT_LORA_DEQUANT
    RT_LORA_SPLIT RT_LORA_COMBINE RT_LORA_CHECK_F16;

#undef RT_LORA_CHECK_F16
#undef RT_LORA_COMBINE
#undef RT_LORA_SPLIT
#undef RT_LORA_SPLIT_RES_BF2
#undef RT_LORA_SPLIT_RESIDUAL
#undef RT_LORA_SPLIT_COMPONENT
#undef RT_LORA_COMPONENT_INDEX
#undef RT_LORA_DEQUANT
#undef RT_LORA_NIB_F32
#undef RT_LORA_F16_RANGE
#undef RT_LORA_PACK
#undef RT_LORA_UNPACK
#undef RT_LORA_LOAD64
#undef RT_LORA_LOAD_AT
#undef RT_LORA_LOAD
#undef RT_LORA_STORE
#undef RT_LORA_ROWS
#undef RT_LORA_IF_NEEDED
#undef RT_LORA_PROJECT
#undef RT_LORA_BF16_BF16_FMA2
#undef RT_LORA_BF16_FMA2
#undef RT_LORA_STAGE_W_LOOP
#undef RT_LORA_STAGE_X
#undef RT_LORA_LINEAR_FMA
#undef RT_LORA_LOW_FMA
#undef RT_LORA_WRITE
#undef RT_LORA_LINEAR
#undef RT_LORA_GRAD
/* Each shrink warp handles one rank row. The expand CTA has sixteen 8-lane
 * groups, one per output row. Both read the adapter ID on the device and
 * address only that adapter's contiguous rank or output tiles. */
_Static_assert(DT_F32 == 0 && DT_F16 == 7 && DT_BF16 == 8, "SGMV PTX dtype ABI");

/* A BF16 bit pattern already contains the high 16 bits of its exact FP32 value. */
#define RT_LORA_SGMV_BF16(dst, src, bf16) \
    "  @" bf16 " cvt.u32.u16 %bf_bits, " src "; @" bf16 " shl.b32 %bf_bits, %bf_bits, 16;\n" \
    "  @" bf16 " mov.b32 " dst ", %bf_bits;\n"

#define RT_LORA_SGMV_LOAD_4(addr, f32, f16, bf16, prefix) \
    "  @" f32 " ld.global.v4.f32 {" prefix "0, " prefix "1, " prefix "2, " prefix "3}, [" addr "];\n" \
    "  @!" f32 " ld.global.v4.b16 {%q0,%q1,%q2,%q3}, [" addr "];\n" \
    "  @" f16 " cvt.f32.f16 " prefix "0, %q0; @" f16 " cvt.f32.f16 " prefix "1, %q1;\n" \
    "  @" f16 " cvt.f32.f16 " prefix "2, %q2; @" f16 " cvt.f32.f16 " prefix "3, %q3;\n" \
    RT_LORA_SGMV_BF16(prefix "0", "%q0", bf16) RT_LORA_SGMV_BF16(prefix "1", "%q1", bf16) \
    RT_LORA_SGMV_BF16(prefix "2", "%q2", bf16) RT_LORA_SGMV_BF16(prefix "3", "%q3", bf16)

#define RT_LORA_SGMV_LOAD_SCALAR(addr, f32, f16, bf16, dst) \
    "  @!" f32 " ld.global.b16 %q0, [" addr "];\n" \
    "  @" f32 " ld.global.f32 " dst ", [" addr "];\n" \
    "  @" f16 " cvt.f32.f16 " dst ", %q0;\n" \
    RT_LORA_SGMV_BF16(dst, "%q0", bf16)

#define RT_LORA_SGMV_SHUFFLE(delta, mask) \
    "  shfl.sync.bfly.b32 %other, %sum0, " delta ", " mask ", -1;\n" \
    "  add.f32 %sum0, %sum0, %other;\n"

#define RT_LORA_SGMV_DOT_4 \
    "  fma.rn.f32 %sum0, %x0, %a0, %sum0; fma.rn.f32 %sum1, %x1, %a1, %sum1;\n" \
    "  fma.rn.f32 %sum2, %x2, %a2, %sum2; fma.rn.f32 %sum3, %x3, %a3, %sum3;\n"

#define RT_LORA_SGMV_REDUCE_4 \
    "  add.f32 %sum0, %sum0, %sum1; add.f32 %sum2, %sum2, %sum3;\n" \
    "  add.f32 %sum0, %sum0, %sum2;\n"

#define RT_LORA_SGMV_BF2_FMA(xp, ap, s0, s1) \
    "  shl.b32 %t0, " xp ", 16; shl.b32 %t1, " ap ", 16;\n" \
    "  mov.b32 %x0, %t0; mov.b32 %a0, %t1; fma.rn.f32 " s0 ", %x0, %a0, " s0 ";\n" \
    "  and.b32 %t0, " xp ", 0xffff0000; and.b32 %t1, " ap ", 0xffff0000;\n" \
    "  mov.b32 %x0, %t0; mov.b32 %a0, %t1; fma.rn.f32 " s1 ", %x0, %a0, " s1 ";\n"

#define RT_LORA_SGMV_BF2_SH_FMA(bp, h0, h1, s0, s1) \
    "  shl.b32 %t0, " bp ", 16; and.b32 %t1, " bp ", 0xffff0000;\n" \
    "  mov.b32 %a0, %t0; fma.rn.f32 " s0 ", " h0 ", %a0, " s0 ";\n" \
    "  mov.b32 %a0, %t1; fma.rn.f32 " s1 ", " h1 ", %a0, " s1 ";\n"

#define RT_LORA_SGMV_F16_2_SH_FMA(bp, h0, h1, s0, s1) \
    "  mov.b32 {%q0,%q1}, " bp "; cvt.f32.f16 %a0, %q0; cvt.f32.f16 %a1, %q1;\n" \
    "  fma.rn.f32 " s0 ", " h0 ", %a0, " s0 "; fma.rn.f32 " s1 ", " h1 ", %a1, " s1 ";\n"

static const char RT_LORA_SGMV_PTX[] =
    ".version 7.0\n.target sm_80\n.address_size 64\n"
    ".visible .entry lora_sgmv_shrink(\n"
    "  .param .u64 x, .param .u64 a, .param .u64 ids, .param .u64 h,\n"
    "  .param .u32 batch, .param .u32 adapters, .param .u32 k, .param .u32 rank,\n"
    "  .param .u32 xdtype, .param .u32 adtype)\n"
    ".reqntid 128, 1, 1\n{\n"
    "  .reg .pred %end, %invalid, %leader, %tail, %fast, %xf32, %xf16, %xbf16, %af32, %af16, %abf16;\n"
    "  .reg .b16 %q0, %q1, %q2, %q3;\n"
    "  .reg .u32 %thread, %lane, %warp, %tile, %row, %col, %id, %adapters, %k, %rank, %batch;\n"
    "  .reg .u32 %xdtype, %adtype, %xs, %as, %rem, %j, %bf_bits, %t0, %t1;\n"
    "  .reg .u32 %p0, %p1, %p2, %p3, %r0, %r1, %r2, %r3;\n"
    "  .reg .u64 %x, %a, %ids, %h, %xrow, %arow, %xp, %ap, %hp, %ip, %offset, %stride;\n"
    "  .reg .f32 %sum0, %sum1, %sum2, %sum3, %other, %x0, %x1, %x2, %x3, %a0, %a1, %a2, %a3;\n"
    "  ld.param.u32 %batch, [batch]; ld.param.u32 %rank, [rank];\n"
    "  mov.u32 %row, %ctaid.y; mov.u32 %tile, %ctaid.x; mov.u32 %thread, %tid.x;\n"
    "  and.b32 %lane, %thread, 31; shr.u32 %warp, %thread, 5;\n"
    "  mad.lo.u32 %col, %tile, 4, %warp;\n"
    "  setp.ge.u32 %end, %row, %batch; setp.ge.or.u32 %end, %col, %rank, %end; @%end ret;\n"
    "  ld.param.u64 %ids, [ids]; ld.param.u64 %h, [h];\n"
    "  ld.param.u32 %adapters, [adapters];\n"
    "  mad.wide.u32 %ip, %row, 4, %ids; ld.global.u32 %id, [%ip];\n"
    "  mul.wide.u32 %offset, %row, %rank; shl.b64 %offset, %offset, 2;\n"
    "  mad.wide.u32 %hp, %col, 4, %h; add.u64 %hp, %hp, %offset;\n"
    "  setp.eq.u32 %leader, %lane, 0; mov.f32 %sum0, 0f00000000;\n"
    "  setp.ge.u32 %invalid, %id, %adapters; @%invalid bra.uni shrink_store;\n"
    "  ld.param.u32 %k, [k]; ld.param.u32 %xdtype, [xdtype]; ld.param.u32 %adtype, [adtype];\n"
    "  ld.param.u64 %x, [x]; ld.param.u64 %a, [a];\n"
    "  setp.eq.u32 %xf32, %xdtype, 0; setp.eq.u32 %xf16, %xdtype, 7; setp.eq.u32 %xbf16, %xdtype, 8;\n"
    "  setp.eq.u32 %af32, %adtype, 0; setp.eq.u32 %af16, %adtype, 7; setp.eq.u32 %abf16, %adtype, 8;\n"
    "  selp.u32 %xs, 2, 1, %xf32; selp.u32 %as, 2, 1, %af32;\n"
    "  mul.wide.u32 %offset, %row, %k; shl.b64 %offset, %offset, %xs; add.u64 %xrow, %x, %offset;\n"
    "  mul.wide.u32 %stride, %k, %rank; cvt.u64.u32 %offset, %id; mul.lo.u64 %offset, %offset, %stride;\n"
    "  mad.wide.u32 %stride, %col, %k, %offset; shl.b64 %stride, %stride, %as; add.u64 %arow, %a, %stride;\n"
    "  and.b32 %rem, %k, 7; setp.eq.u32 %fast, %rem, 0; @!%fast bra shrink_vec_check;\n"
    "  and.pred %tail, %xbf16, %abf16; @%tail bra shrink_bf16_v8;\n"
    "  and.pred %tail, %xf32, %af32; @%tail bra shrink_f32_v4;\n"
    "shrink_vec_check:\n"
    "  and.b32 %rem, %k, 3; setp.ne.u32 %tail, %rem, 0; @%tail bra.uni shrink_scalar_init;\n"
    "  shl.b32 %j, %lane, 2;\n"
    "  mov.f32 %sum1, 0f00000000; mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n"
    "shrink_vec:\n"
    "  setp.ge.u32 %end, %j, %k; @%end bra shrink_vec_end;\n"
    "  cvt.u64.u32 %xp, %j; shl.b64 %ap, %xp, %as; shl.b64 %xp, %xp, %xs;\n"
    "  add.u64 %xp, %xrow, %xp; add.u64 %ap, %arow, %ap;\n"
    RT_LORA_SGMV_LOAD_4("%xp", "%xf32", "%xf16", "%xbf16", "%x")
    RT_LORA_SGMV_LOAD_4("%ap", "%af32", "%af16", "%abf16", "%a")
    RT_LORA_SGMV_DOT_4
    "  add.u32 %j, %j, 128; bra shrink_vec;\n"
    "shrink_bf16_v8:\n"
    "  shl.b32 %j, %lane, 3; mad.wide.u32 %xp, %j, 2, %xrow; mad.wide.u32 %ap, %j, 2, %arow;\n"
    "  mov.f32 %sum1, 0f00000000; mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n"
    "shrink_bf16_loop:\n"
    "  setp.ge.u32 %end, %j, %k; @%end bra shrink_vec_end;\n"
    "  ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%xp];\n"
    "  ld.global.v4.u32 {%r0,%r1,%r2,%r3}, [%ap];\n"
    RT_LORA_SGMV_BF2_FMA("%p0", "%r0", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_FMA("%p1", "%r1", "%sum2", "%sum3")
    RT_LORA_SGMV_BF2_FMA("%p2", "%r2", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_FMA("%p3", "%r3", "%sum2", "%sum3")
    "  add.u32 %j, %j, 256; add.u64 %xp, %xp, 512; add.u64 %ap, %ap, 512; bra shrink_bf16_loop;\n"
    "shrink_f32_v4:\n"
    "  shl.b32 %j, %lane, 2; mad.wide.u32 %xp, %j, 4, %xrow; mad.wide.u32 %ap, %j, 4, %arow;\n"
    "  mov.f32 %sum1, 0f00000000; mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n"
    "shrink_f32_loop:\n"
    "  setp.ge.u32 %end, %j, %k; @%end bra shrink_vec_end;\n"
    "  ld.global.v4.f32 {%x0,%x1,%x2,%x3}, [%xp];\n"
    "  ld.global.v4.f32 {%a0,%a1,%a2,%a3}, [%ap];\n"
    RT_LORA_SGMV_DOT_4
    "  add.u32 %j, %j, 128; add.u64 %xp, %xp, 512; add.u64 %ap, %ap, 512; bra shrink_f32_loop;\n"
    "shrink_vec_end:\n"
    RT_LORA_SGMV_REDUCE_4
    "  bra shrink_reduce;\n"
    "shrink_scalar_init:\n"
    "  mov.u32 %j, %lane;\n"
    "shrink_scalar:\n"
    "  setp.ge.u32 %end, %j, %k; @%end bra shrink_reduce;\n"
    "  cvt.u64.u32 %xp, %j; shl.b64 %ap, %xp, %as; shl.b64 %xp, %xp, %xs;\n"
    "  add.u64 %xp, %xrow, %xp; add.u64 %ap, %arow, %ap;\n"
    RT_LORA_SGMV_LOAD_SCALAR("%xp", "%xf32", "%xf16", "%xbf16", "%x0")
    RT_LORA_SGMV_LOAD_SCALAR("%ap", "%af32", "%af16", "%abf16", "%a0")
    "  fma.rn.f32 %sum0, %x0, %a0, %sum0; add.u32 %j, %j, 32; bra shrink_scalar;\n"
    "shrink_reduce:\n"
    RT_LORA_SGMV_SHUFFLE("16", "31") RT_LORA_SGMV_SHUFFLE("8", "31")
    RT_LORA_SGMV_SHUFFLE("4", "31") RT_LORA_SGMV_SHUFFLE("2", "31") RT_LORA_SGMV_SHUFFLE("1", "31")
    "shrink_store:\n"
    "  @%leader st.global.f32 [%hp], %sum0; ret;\n}\n"
    /* Warp-private SMEM-transposed SGMV expand: 128 threads = 4 warps own 64 output cols (16 cols/warp).
     * Stages h[row, 0..rank-1] once in sh[64], reads b_pool with 100% coalesced 128-bit v4 loads,
     * stages 64 outputs in sy[64], and writes y with 100% coalesced 128-bit v4 stores + cvt.rn.bf16x2! */
    ".visible .entry lora_sgmv_expand(\n"
    "  .param .u64 h, .param .u64 b, .param .u64 ids, .param .u64 base, .param .u64 y,\n"
    "  .param .u32 batch, .param .u32 adapters, .param .u32 n, .param .u32 rank,\n"
    "  .param .u32 bdtype, .param .u32 ydtype, .param .f32 alpha)\n"
    ".reqntid 128, 1, 1\n{\n"
    "  .shared .align 16 .b8 sh[256], sy[256];\n"
    "  .reg .pred %end, %invalid, %hasbase, %live, %r8, %full, %bf32, %bf16, %bbf16, %yf32, %yf16, %ybf16;\n"
    "  .reg .b16 %q0, %q1;\n"
    "  .reg .u32 %thread, %lane, %warp, %tile, %row, %col0, %wcol0, %col, %lcol, %sub, %pass;\n"
    "  .reg .u32 %id, %adapters, %n, %rank, %batch, %bdtype, %ydtype, %bs, %ys, %j, %t0, %t1, %bf_bits;\n"
    "  .reg .u32 %saddr, %sh_base, %sy_base;\n"
    "  .reg .b32 %p0, %p1, %p2, %p3;\n"
    "  .reg .u64 %h, %b, %ids, %base, %y, %hrow, %b_ad, %brow, %bp, %yp, %ip, %offset, %stride;\n"
    "  .reg .f32 %sum0, %sum1, %sum2, %sum3, %other, %alpha, %old;\n"
    "  .reg .f32 %x0, %x1, %x2, %x3, %x4, %x5, %x6, %x7, %a0, %a1, %a2, %a3, %b0, %b1, %b2, %b3;\n"
    "  ld.param.u32 %batch, [batch]; ld.param.u32 %n, [n];\n"
    "  mov.u32 %row, %ctaid.y; mov.u32 %tile, %ctaid.x; mov.u32 %thread, %tid.x;\n"
    "  shl.b32 %col0, %tile, 6;\n"
    "  setp.ge.u32 %end, %row, %batch; setp.ge.or.u32 %end, %col0, %n, %end; @%end ret;\n"
    "  ld.param.u64 %ids, [ids]; ld.param.u32 %adapters, [adapters];\n"
    "  mad.wide.u32 %ip, %row, 4, %ids; ld.global.u32 %id, [%ip];\n"
    "  setp.ge.u32 %invalid, %id, %adapters; @%invalid bra.uni expand_copy;\n"
    "  ld.param.u32 %rank, [rank]; ld.param.u32 %bdtype, [bdtype];\n"
    "  ld.param.u64 %h, [h]; ld.param.u64 %b, [b];\n"
    "  mov.u32 %sh_base, sh; mov.u32 %sy_base, sy;\n"
    "  setp.lt.u32 %live, %thread, %rank;\n"
    "  mul.wide.u32 %offset, %row, %rank; shl.b64 %offset, %offset, 2; add.u64 %hrow, %h, %offset;\n"
    "  @%live mad.wide.u32 %ip, %thread, 4, %hrow; @%live ld.global.f32 %x0, [%ip];\n"
    "  @%live mad.lo.u32 %saddr, %thread, 4, %sh_base; @%live st.shared.f32 [%saddr], %x0;\n"
    "  bar.sync 0;\n"
    "  and.b32 %lane, %thread, 31; shr.u32 %warp, %thread, 5;\n"
    "  mad.lo.u32 %wcol0, %warp, 16, %col0;\n"
    "  setp.eq.u32 %bf32, %bdtype, 0; setp.eq.u32 %bf16, %bdtype, 7; setp.eq.u32 %bbf16, %bdtype, 8;\n"
    "  selp.u32 %bs, 2, 1, %bf32;\n"
    "  mul.wide.u32 %stride, %n, %rank; cvt.u64.u32 %offset, %id; mul.lo.u64 %offset, %offset, %stride;\n"
    "  shl.b64 %offset, %offset, %bs; add.u64 %b_ad, %b, %offset;\n"
    "  setp.eq.u32 %r8, %rank, 8;\n"
    "  @%bf32 bra exp_f32;\n"
    "  @%bbf16 bra exp_bf16;\n"
    /* --- F16 B-pool path (128-bit v4.u32 = 8 f16 per lane, 4-way pairwise accum!) --- */
    "  @%r8 bra exp_f16_r8;\n"
    "  and.b32 %sub, %lane, 1; shr.u32 %lcol, %lane, 1; add.u32 %col, %wcol0, %lcol;\n"
    "  setp.lt.u32 %live, %col, %n;\n"
    "  mov.f32 %sum0, 0f00000000; mov.f32 %sum1, 0f00000000; mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n"
    "  @!%live bra exp_f16_red;\n"
    "  mul.wide.u32 %offset, %col, %rank; shl.b64 %offset, %offset, 1; add.u64 %brow, %b_ad, %offset;\n"
    "  shl.b32 %j, %sub, 3;\n"
    "exp_f16_loop:\n"
    "  setp.ge.u32 %end, %j, %rank; @%end bra exp_f16_red;\n"
    "  mad.wide.u32 %ip, %j, 2, %brow; ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%ip];\n"
    "  mad.lo.u32 %saddr, %j, 4, %sh_base;\n"
    "  ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%saddr]; ld.shared.v4.f32 {%x4,%x5,%x6,%x7}, [%saddr + 16];\n"
    RT_LORA_SGMV_F16_2_SH_FMA("%p0", "%x0", "%x1", "%sum0", "%sum1")
    RT_LORA_SGMV_F16_2_SH_FMA("%p1", "%x2", "%x3", "%sum2", "%sum3")
    RT_LORA_SGMV_F16_2_SH_FMA("%p2", "%x4", "%x5", "%sum0", "%sum1")
    RT_LORA_SGMV_F16_2_SH_FMA("%p3", "%x6", "%x7", "%sum2", "%sum3")
    "  add.u32 %j, %j, 16; bra exp_f16_loop;\n"
    "exp_f16_red:\n"
    RT_LORA_SGMV_REDUCE_4
    "  shfl.sync.bfly.b32 %other, %sum0, 1, 31, -1; add.f32 %sum0, %sum0, %other;\n"
    "  setp.eq.u32 %live, %sub, 0; @!%live bra exp_epilogue;\n"
    "  mad.lo.u32 %t0, %warp, 16, %lcol; mad.lo.u32 %saddr, %t0, 4, %sy_base;\n"
    "  st.shared.f32 [%saddr], %sum0; bra exp_epilogue;\n"
    "exp_f16_r8:\n"
    "  add.u32 %col, %wcol0, %lane; setp.lt.u32 %live, %lane, 16; setp.lt.and.u32 %live, %col, %n, %live;\n"
    "  @!%live bra exp_epilogue;\n"
    "  mul.wide.u32 %offset, %col, 16; add.u64 %ip, %b_ad, %offset;\n"
    "  ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%ip];\n"
    "  ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%sh_base]; ld.shared.v4.f32 {%x4,%x5,%x6,%x7}, [%sh_base + 16];\n"
    "  mov.f32 %sum0, 0f00000000; mov.f32 %sum1, 0f00000000;\n"
    RT_LORA_SGMV_F16_2_SH_FMA("%p0", "%x0", "%x1", "%sum0", "%sum1")
    RT_LORA_SGMV_F16_2_SH_FMA("%p1", "%x2", "%x3", "%sum0", "%sum1")
    RT_LORA_SGMV_F16_2_SH_FMA("%p2", "%x4", "%x5", "%sum0", "%sum1")
    RT_LORA_SGMV_F16_2_SH_FMA("%p3", "%x6", "%x7", "%sum0", "%sum1")
    "  add.f32 %sum0, %sum0, %sum1;\n"
    "  mad.lo.u32 %t0, %warp, 16, %lane; mad.lo.u32 %saddr, %t0, 4, %sy_base;\n"
    "  st.shared.f32 [%saddr], %sum0; bra exp_epilogue;\n"
    /* --- BF16 B-pool path (128-bit v4.u32 = 8 bf16 per lane, zero XU cvt!) --- */
    "exp_bf16:\n"
    "  @%r8 bra exp_bf16_r8;\n"
    "  and.b32 %sub, %lane, 1; shr.u32 %lcol, %lane, 1; add.u32 %col, %wcol0, %lcol;\n"
    "  setp.lt.u32 %live, %col, %n; mov.f32 %sum0, 0f00000000; mov.f32 %sum1, 0f00000000;\n"
    "  @!%live bra exp_bf16_red;\n"
    "  mul.wide.u32 %offset, %col, %rank; shl.b64 %offset, %offset, 1; add.u64 %brow, %b_ad, %offset;\n"
    "  shl.b32 %j, %sub, 3;\n"
    "exp_bf16_loop:\n"
    "  setp.ge.u32 %end, %j, %rank; @%end bra exp_bf16_red;\n"
    "  mad.wide.u32 %ip, %j, 2, %brow; ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%ip];\n"
    "  mad.lo.u32 %saddr, %j, 4, %sh_base;\n"
    "  ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%saddr]; ld.shared.v4.f32 {%x4,%x5,%x6,%x7}, [%saddr + 16];\n"
    RT_LORA_SGMV_BF2_SH_FMA("%p0", "%x0", "%x1", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_SH_FMA("%p1", "%x2", "%x3", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_SH_FMA("%p2", "%x4", "%x5", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_SH_FMA("%p3", "%x6", "%x7", "%sum0", "%sum1")
    "  add.u32 %j, %j, 16; bra exp_bf16_loop;\n"
    "exp_bf16_red:\n"
    "  add.f32 %sum0, %sum0, %sum1;\n"
    "  shfl.sync.bfly.b32 %other, %sum0, 1, 31, -1; add.f32 %sum0, %sum0, %other;\n"
    "  setp.eq.u32 %live, %sub, 0; @!%live bra exp_epilogue;\n"
    "  mad.lo.u32 %t0, %warp, 16, %lcol; mad.lo.u32 %saddr, %t0, 4, %sy_base;\n"
    "  st.shared.f32 [%saddr], %sum0; bra exp_epilogue;\n"
    "exp_bf16_r8:\n"
    "  add.u32 %col, %wcol0, %lane; setp.lt.u32 %live, %lane, 16; setp.lt.and.u32 %live, %col, %n, %live;\n"
    "  @!%live bra exp_epilogue;\n"
    "  mul.wide.u32 %offset, %col, 16; add.u64 %ip, %b_ad, %offset;\n"
    "  ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%ip];\n"
    "  ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%sh_base]; ld.shared.v4.f32 {%x4,%x5,%x6,%x7}, [%sh_base + 16];\n"
    "  mov.f32 %sum0, 0f00000000; mov.f32 %sum1, 0f00000000;\n"
    RT_LORA_SGMV_BF2_SH_FMA("%p0", "%x0", "%x1", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_SH_FMA("%p1", "%x2", "%x3", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_SH_FMA("%p2", "%x4", "%x5", "%sum0", "%sum1")
    RT_LORA_SGMV_BF2_SH_FMA("%p3", "%x6", "%x7", "%sum0", "%sum1")
    "  add.f32 %sum0, %sum0, %sum1;\n"
    "  mad.lo.u32 %t0, %warp, 16, %lane; mad.lo.u32 %saddr, %t0, 4, %sy_base;\n"
    "  st.shared.f32 [%saddr], %sum0; bra exp_epilogue;\n"
    /* --- F32 B-pool path (128-bit v4.f32 = 4 f32 per lane!) --- */
    "exp_f32:\n"
    "  @%r8 bra exp_f32_r8;\n"
    "  and.b32 %sub, %lane, 3; shr.u32 %lcol, %lane, 2; mov.u32 %pass, 0;\n"
    "exp_f32_pass:\n"
    "  mad.lo.u32 %t0, %pass, 8, %lcol; add.u32 %col, %wcol0, %t0;\n"
    "  setp.lt.u32 %live, %col, %n;\n"
    "  mov.f32 %sum0, 0f00000000; mov.f32 %sum1, 0f00000000; mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n"
    "  @!%live bra exp_f32_red;\n"
    "  mul.wide.u32 %offset, %col, %rank; shl.b64 %offset, %offset, 2; add.u64 %brow, %b_ad, %offset;\n"
    "  shl.b32 %j, %sub, 2;\n"
    "exp_f32_loop:\n"
    "  setp.ge.u32 %end, %j, %rank; @%end bra exp_f32_red;\n"
    "  mad.wide.u32 %ip, %j, 4, %brow; ld.global.v4.f32 {%a0,%a1,%a2,%a3}, [%ip];\n"
    "  mad.lo.u32 %saddr, %j, 4, %sh_base; ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%saddr];\n"
    RT_LORA_SGMV_DOT_4
    "  add.u32 %j, %j, 16; bra exp_f32_loop;\n"
    "exp_f32_red:\n"
    RT_LORA_SGMV_REDUCE_4
    "  shfl.sync.bfly.b32 %other, %sum0, 2, 31, -1; add.f32 %sum0, %sum0, %other;\n"
    "  shfl.sync.bfly.b32 %other, %sum0, 1, 31, -1; add.f32 %sum0, %sum0, %other;\n"
    "  setp.eq.u32 %live, %sub, 0;\n"
    "  @%live mad.lo.u32 %t1, %warp, 16, %t0; @%live mad.lo.u32 %saddr, %t1, 4, %sy_base;\n"
    "  @%live st.shared.f32 [%saddr], %sum0;\n"
    "  add.u32 %pass, %pass, 1; setp.lt.u32 %live, %pass, 2; @%live bra exp_f32_pass;\n"
    "  bra exp_epilogue;\n"
    "exp_f32_r8:\n"
    "  and.b32 %sub, %lane, 1; shr.u32 %lcol, %lane, 1; add.u32 %col, %wcol0, %lcol;\n"
    "  setp.lt.u32 %live, %col, %n; mov.f32 %sum0, 0f00000000;\n"
    "  @!%live bra exp_f32_r8_red;\n"
    "  mul.wide.u32 %offset, %col, 32; add.u64 %ip, %b_ad, %offset; mad.wide.u32 %ip, %sub, 16, %ip;\n"
    "  ld.global.v4.f32 {%a0,%a1,%a2,%a3}, [%ip];\n"
    "  mad.lo.u32 %saddr, %sub, 16, %sh_base; ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%saddr];\n"
    "  mov.f32 %sum1, 0f00000000; mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n"
    RT_LORA_SGMV_DOT_4
    RT_LORA_SGMV_REDUCE_4
    "exp_f32_r8_red:\n"
    "  shfl.sync.bfly.b32 %other, %sum0, 1, 31, -1; add.f32 %sum0, %sum0, %other;\n"
    "  setp.eq.u32 %live, %sub, 0; @!%live bra exp_epilogue;\n"
    "  mad.lo.u32 %t0, %warp, 16, %lcol; mad.lo.u32 %saddr, %t0, 4, %sy_base;\n"
    "  st.shared.f32 [%saddr], %sum0;\n"
    /* --- 100%-coalesced 128-bit epilogue (all 64 outputs in sy[0..63]) --- */
    "exp_epilogue:\n"
    "  bar.sync 0;\n"
    "  ld.param.u64 %base, [base]; ld.param.u64 %y, [y]; ld.param.u32 %ydtype, [ydtype]; ld.param.f32 %alpha, [alpha];\n"
    "  setp.ne.u64 %hasbase, %base, 0;\n"
    "  setp.eq.u32 %yf32, %ydtype, 0; setp.eq.u32 %yf16, %ydtype, 7; setp.eq.u32 %ybf16, %ydtype, 8;\n"
    "  add.u32 %t0, %col0, 64; setp.le.u32 %full, %t0, %n;\n"
    "  and.b32 %t1, %n, 3; setp.eq.and.u32 %live, %t1, 0, %full; and.pred %live, %live, %yf32; @%live bra exp_out_f32_v4;\n"
    "  and.b32 %t1, %n, 7; setp.eq.and.u32 %live, %t1, 0, %full; and.pred %live, %live, %ybf16; @%live bra exp_out_bf16_v8;\n"
    /* General / tail / f16 coalesced 64-thread epilogue */
    "  setp.lt.u32 %live, %thread, 64; add.u32 %col, %col0, %thread; setp.lt.and.u32 %live, %col, %n, %live; @!%live ret;\n"
    "  mad.lo.u32 %saddr, %thread, 4, %sy_base; ld.shared.f32 %sum0, [%saddr];\n"
    "  selp.u32 %ys, 2, 1, %yf32;\n"
    "  mul.wide.u32 %offset, %row, %n; cvt.u64.u32 %yp, %col; add.u64 %offset, %offset, %yp;\n"
    "  shl.b64 %offset, %offset, %ys; add.u64 %bp, %base, %offset; add.u64 %yp, %y, %offset;\n"
    "  mov.f32 %old, 0f00000000; @!%hasbase bra exp_tail_st;\n"
    RT_LORA_SGMV_LOAD_SCALAR("%bp", "%yf32", "%yf16", "%ybf16", "%old")
    "exp_tail_st:\n"
    "  fma.rn.f32 %sum0, %sum0, %alpha, %old;\n"
    "  @%yf32 st.global.f32 [%yp], %sum0;\n"
    "  @%yf16 cvt.rn.f16.f32 %q0, %sum0; @%ybf16 cvt.rn.bf16.f32 %q0, %sum0;\n"
    "  @!%yf32 st.global.b16 [%yp], %q0; ret;\n"
    /* Coalesced 128-bit F32 epilogue: 16 threads x 4 f32 = 256B = 2 full cache lines! */
    "exp_out_f32_v4:\n"
    "  setp.lt.u32 %live, %thread, 16; @!%live ret;\n"
    "  mad.lo.u32 %saddr, %thread, 16, %sy_base; ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%saddr];\n"
    "  mad.lo.u32 %col, %thread, 4, %col0;\n"
    "  mul.wide.u32 %offset, %row, %n; cvt.u64.u32 %yp, %col; add.u64 %offset, %offset, %yp; shl.b64 %offset, %offset, 2;\n"
    "  add.u64 %bp, %base, %offset; add.u64 %yp, %y, %offset;\n"
    "  mov.f32 %b0, 0f00000000; mov.f32 %b1, 0f00000000; mov.f32 %b2, 0f00000000; mov.f32 %b3, 0f00000000;\n"
    "  @%hasbase ld.global.v4.f32 {%b0,%b1,%b2,%b3}, [%bp];\n"
    "  fma.rn.f32 %b0, %x0, %alpha, %b0; fma.rn.f32 %b1, %x1, %alpha, %b1;\n"
    "  fma.rn.f32 %b2, %x2, %alpha, %b2; fma.rn.f32 %b3, %x3, %alpha, %b3;\n"
    "  st.global.v4.f32 [%yp], {%b0,%b1,%b2,%b3}; ret;\n"
    /* Coalesced 128-bit BF16 epilogue: 8 threads x 8 bf16 = 128B = 1 exact full cache line + cvt.rn.bf16x2! */
    "exp_out_bf16_v8:\n"
    "  setp.lt.u32 %live, %thread, 8; @!%live ret;\n"
    "  mad.lo.u32 %saddr, %thread, 32, %sy_base;\n"
    "  ld.shared.v4.f32 {%x0,%x1,%x2,%x3}, [%saddr]; ld.shared.v4.f32 {%x4,%x5,%x6,%x7}, [%saddr + 16];\n"
    "  mad.lo.u32 %col, %thread, 8, %col0;\n"
    "  mul.wide.u32 %offset, %row, %n; cvt.u64.u32 %yp, %col; add.u64 %offset, %offset, %yp; shl.b64 %offset, %offset, 1;\n"
    "  add.u64 %bp, %base, %offset; add.u64 %yp, %y, %offset;\n"
    "  @!%hasbase bra exp_out_bf16_nobase;\n"
    "  ld.global.v4.u32 {%p0,%p1,%p2,%p3}, [%bp];\n"
    "  shl.b32 %t0, %p0, 16; and.b32 %t1, %p0, 0xffff0000; mov.b32 %a0, %t0; mov.b32 %a1, %t1;\n"
    "  fma.rn.f32 %x0, %x0, %alpha, %a0; fma.rn.f32 %x1, %x1, %alpha, %a1;\n"
    "  shl.b32 %t0, %p1, 16; and.b32 %t1, %p1, 0xffff0000; mov.b32 %a0, %t0; mov.b32 %a1, %t1;\n"
    "  fma.rn.f32 %x2, %x2, %alpha, %a0; fma.rn.f32 %x3, %x3, %alpha, %a1;\n"
    "  shl.b32 %t0, %p2, 16; and.b32 %t1, %p2, 0xffff0000; mov.b32 %a0, %t0; mov.b32 %a1, %t1;\n"
    "  fma.rn.f32 %x4, %x4, %alpha, %a0; fma.rn.f32 %x5, %x5, %alpha, %a1;\n"
    "  shl.b32 %t0, %p3, 16; and.b32 %t1, %p3, 0xffff0000; mov.b32 %a0, %t0; mov.b32 %a1, %t1;\n"
    "  fma.rn.f32 %x6, %x6, %alpha, %a0; fma.rn.f32 %x7, %x7, %alpha, %a1;\n"
    "  bra exp_out_bf16_pack;\n"
    "exp_out_bf16_nobase:\n"
    "  mul.rn.f32 %x0, %x0, %alpha; mul.rn.f32 %x1, %x1, %alpha; mul.rn.f32 %x2, %x2, %alpha; mul.rn.f32 %x3, %x3, %alpha;\n"
    "  mul.rn.f32 %x4, %x4, %alpha; mul.rn.f32 %x5, %x5, %alpha; mul.rn.f32 %x6, %x6, %alpha; mul.rn.f32 %x7, %x7, %alpha;\n"
    "exp_out_bf16_pack:\n"
    "  cvt.rn.bf16x2.f32 %p0, %x1, %x0; cvt.rn.bf16x2.f32 %p1, %x3, %x2;\n"
    "  cvt.rn.bf16x2.f32 %p2, %x5, %x4; cvt.rn.bf16x2.f32 %p3, %x7, %x6;\n"
    "  st.global.v4.u32 [%yp], {%p0,%p1,%p2,%p3}; ret;\n"
    /* Invalid adapter ID: copy base (or zero) across 64 consecutive threads */
    "expand_copy:\n"
    "  setp.lt.u32 %live, %thread, 64; add.u32 %col, %col0, %thread; setp.lt.and.u32 %live, %col, %n, %live; @!%live ret;\n"
    "  ld.param.u64 %base, [base]; ld.param.u64 %y, [y]; ld.param.u32 %ydtype, [ydtype];\n"
    "  setp.ne.u64 %hasbase, %base, 0; setp.eq.u32 %yf32, %ydtype, 0; selp.u32 %ys, 2, 1, %yf32;\n"
    "  mul.wide.u32 %offset, %row, %n; cvt.u64.u32 %yp, %col; add.u64 %offset, %offset, %yp;\n"
    "  shl.b64 %offset, %offset, %ys; add.u64 %bp, %base, %offset; add.u64 %yp, %y, %offset;\n"
    "  mov.b16 %q0, 0; mov.b32 %j, 0;\n"
    "  @!%hasbase bra expand_copy_store;\n"
    "  @%yf32 ld.global.b32 %j, [%bp]; @!%yf32 ld.global.b16 %q0, [%bp];\n"
    "expand_copy_store:\n"
    "  @%yf32 st.global.b32 [%yp], %j; @!%yf32 st.global.b16 [%yp], %q0; ret;\n}\n";

#undef RT_LORA_SGMV_F16_2_SH_FMA
#undef RT_LORA_SGMV_BF2_SH_FMA
#undef RT_LORA_SGMV_BF2_FMA

#undef RT_LORA_SGMV_REDUCE_4
#undef RT_LORA_SGMV_DOT_4
#undef RT_LORA_SGMV_SHUFFLE
#undef RT_LORA_SGMV_LOAD_SCALAR
#undef RT_LORA_SGMV_LOAD_4
#undef RT_LORA_SGMV_BF16

typedef enum {
    RT_LORA_PROJECT_FN, RT_LORA_LINEAR_FN, RT_LORA_GRAD_FN,
    RT_LORA_DEQUANT_FN, RT_LORA_SPLIT_FN, RT_LORA_COMBINE_FN, RT_LORA_CHECK_F16_FN,
    RT_LORA_SHRINK_FN, RT_LORA_EXPAND_FN, RT_LORA_FN_COUNT
} RtLoraFn;

_Static_assert(RT_LORA_FN_COUNT == sizeof(((CudaApi *)0)->lora_fn) / sizeof(CUfunction),
               "LoRA kernel table size");

static const char *const rt_lora_entries[] = {
    [RT_LORA_PROJECT_FN] = "lora_project",
    [RT_LORA_LINEAR_FN] = "lora_linear",
    [RT_LORA_GRAD_FN] = "lora_grad",
    [RT_LORA_DEQUANT_FN] = "alien_w4_dequant_to_bf16",
    [RT_LORA_SPLIT_FN] = "lora_split",
    [RT_LORA_COMBINE_FN] = "lora_combine",
    [RT_LORA_CHECK_F16_FN] = "lora_check_f16",
    [RT_LORA_SHRINK_FN] = "lora_sgmv_shrink",
    [RT_LORA_EXPAND_FN] = "lora_sgmv_expand",
};

static int rt_lora_error(char *code, char *error, size_t size, const char *msg) {
    strcpy(code, "ERR_INVALID_ARG");
    snprintf(error, size, "%s", msg);
    return -1;
}

static bool rt_lora_load(RtState *st, char *code, char *error, size_t size) {
    if (st->cu.lora_mod[0]) return true;
    if (st->cu.is_capturing) {
        rt_lora_error(code, error, size, "run LORA_WARMUP before CUDA Graph capture");
        return false;
    }
    const char *const ptx[] = {RT_LORA_LINEAR_PTX, RT_LORA_SGMV_PTX};
    CUmodule mods[2] = {NULL, NULL};
    CUfunction fn[RT_LORA_FN_COUNT];
    CUresult rc = CUDA_SUCCESS;
    for (size_t i = 0; i < sizeof(mods) / sizeof(mods[0]); ++i) {
        rc = st->cu.cuModuleLoadDataEx(&mods[i], ptx[i], 0, NULL, NULL);
        if (rc != CUDA_SUCCESS) {
            snprintf(error, size, "LoRA module %zu load failed: %d", i, rc);
            goto failed;
        }
    }
    for (size_t i = 0; i < RT_LORA_FN_COUNT; ++i) {
        rc = st->cu.cuModuleGetFunction(&fn[i], mods[i >= RT_LORA_SHRINK_FN], rt_lora_entries[i]);
        if (rc != CUDA_SUCCESS) {
            snprintf(error, size, "LoRA entry %s lookup failed: %d", rt_lora_entries[i], rc);
            goto failed;
        }
    }
    memcpy(st->cu.lora_mod, mods, sizeof(mods));
    memcpy(st->cu.lora_fn, fn, sizeof(fn));
    return true;

failed:
    for (size_t i = 0; i < sizeof(mods) / sizeof(mods[0]); ++i) {
        if (mods[i]) st->cu.cuModuleUnload(mods[i]);
    }
    strcpy(code, "ERR_CUDA");
    return false;
}

static void rt_cuda_lora_teardown(RtState *st) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded) {
        if (st->cu.lora_scratch && st->cu.cuMemFree_v2 && !cap_blocked) {
            st->cu.cuMemFree_v2(st->cu.lora_scratch);
        }
        if (st->cu.lora_scratch_done) {
            if (!cap_blocked && st->cu.cuEventDestroy_v2) st->cu.cuEventDestroy_v2(st->cu.lora_scratch_done);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.lora_scratch_done);
        }
    }
    st->cu.lora_scratch = 0;
    st->cu.lora_scratch_bytes = 0;
    st->cu.lora_scratch_done = NULL;
    st->cu.lora_scratch_stream = NULL;
    for (size_t i = 0; i < sizeof(st->cu.lora_mod) / sizeof(st->cu.lora_mod[0]); ++i) {
        if (st->cu.loaded && st->cu.lora_mod[i]) {
            if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(st->cu.lora_mod[i]);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)st->cu.lora_mod[i]);
        }
        st->cu.lora_mod[i] = NULL;
    }
    memset(st->cu.lora_fn, 0, sizeof(st->cu.lora_fn));
}

static int rt_lora_launch(RtState *st, RtLoraFn fn, uint32_t gx, uint32_t gy, uint32_t bx,
                          void **args, char *code, char *error, size_t size) {
    CUresult rc = st->cu.cuLaunchKernel(st->cu.lora_fn[fn], gx, gy, 1, bx, 1, 1,
                                        0, st->cu.stream, args, NULL);
    if (rc == CUDA_SUCCESS) {
        st->cuda_launches++;
        return 1;
    }
    strcpy(code, "ERR_CUDA");
    snprintf(error, size, "%s launch failed: %d", rt_lora_entries[fn], rc);
    return -1;
}

static bool rt_lora_rank(const char *token, uint32_t *rank) {
    return rt_quant_dim(token, rank) && (*rank == 8 || *rank == 16 || *rank == 32 || *rank == 64);
}

/* The slot table owns non-overlapping buffers. Check write/read and
 * write/write pairs before any launch so malformed RPCs never mutate inputs. */
static bool rt_lora_disjoint(RtSlot *const *slots, size_t first_write, size_t count) {
    for (size_t i = first_write; i < count; ++i) {
        for (size_t j = 0; j < i; ++j) {
            if (slots[j] && slots[i]->dev_ptr == slots[j]->dev_ptr) return false;
        }
    }
    return true;
}

#define RT_LORA_SCRATCH_MAX ((size_t)118 * 1024 * 1024)

/* Eager calls share one allocation. A stream change needs an ordering edge;
 * a resize waits for the last submission before releasing the previous buffer. */
static bool rt_lora_scratch_edge(RtState *st, bool record, char *code, char *error, size_t size) {
    CudaApi *cu = &st->cu;
    const RtCudaStreamsState *ss = st->streams_state;
    CUresult rc;
    if (record) {
        rc = cu->cuEventRecord(cu->lora_scratch_done, cu->stream);
        if (rc == CUDA_SUCCESS) cu->lora_scratch_stream = cu->stream;
    } else {
        if (!cu->lora_scratch_stream || cu->lora_scratch_stream == cu->stream) return true;
        rc = ss && ss->cuStreamWaitEvent ? ss->cuStreamWaitEvent(cu->stream, cu->lora_scratch_done, 0)
                                        : cu->cuEventSynchronize(cu->lora_scratch_done);
    }
    if (rc == CUDA_SUCCESS) return true;
    st->poisoned = true;
    strcpy(code, "ERR_SESSION_POISONED");
    snprintf(error, size, "LoRA scratch %s failed: %d", record ? "record" : "wait", rc);
    return false;
}

/* Caps the eager allocation, independently of graph-private buffers. */
static int rt_lora_reserve(RtState *st, uint64_t bytes, char *code, char *error, size_t size) {
    if (!st->cublas.loaded || !st->cublas.handle || !st->cublas.cublasGemmEx ||
        bytes > RT_LORA_SCRATCH_MAX) return 0;
    if (bytes <= st->cu.lora_scratch_bytes) return 1;
    if (st->cu.is_capturing) return 0;
    if (!st->cu.lora_scratch_done &&
        st->cu.cuEventCreate(&st->cu.lora_scratch_done, 0x2u /* CU_EVENT_DISABLE_TIMING */) != CUDA_SUCCESS) {
        return 0;
    }
    CUdeviceptr ptr = 0;
    if (st->cu.cuMemAlloc_v2(&ptr, (size_t)bytes) != CUDA_SUCCESS || !ptr) return 0;
    if (st->cu.lora_scratch) {
        CUresult rc = st->cu.cuEventSynchronize(st->cu.lora_scratch_done);
        if (rc == CUDA_SUCCESS) rc = st->cu.cuMemFree_v2(st->cu.lora_scratch);
        if (rc != CUDA_SUCCESS) {
            st->poisoned = true;
            strcpy(code, "ERR_SESSION_POISONED");
            snprintf(error, size, "LoRA scratch release failed: %d", rc);
            (void)st->cu.cuMemFree_v2(ptr);
            return -1;
        }
        st->cu.lora_scratch_stream = NULL;
    }
    st->cu.lora_scratch = ptr;
    st->cu.lora_scratch_bytes = (size_t)bytes;
    st->cuda_allocs++;
    return 1;
}

typedef struct {
    RtState *st;
    uint32_t dtype;
    cudaDataType_t cublas_dtype;
    CUdeviceptr scratch, retry;
    char *code, *error;
    size_t size;
} RtLoraTc;

/* Row-major C[M,N] = alpha op(A) op(B) + beta C. cuBLAS sees C^T. */
static bool rt_lora_gemm(const RtLoraTc *tc, uint32_t m, uint32_t n, uint32_t k,
                         CUdeviceptr a, bool ta, CUdeviceptr b, bool tb, CUdeviceptr c,
                         cudaDataType_t ct, float alpha, float beta) {
    RtState *st = tc->st;
    cublasStatus_t rc = st->cublas.cublasGemmEx(
        st->cublas.handle, tb ? CUBLAS_OP_T : CUBLAS_OP_N, ta ? CUBLAS_OP_T : CUBLAS_OP_N,
        (int)n, (int)m, (int)k, &alpha,
        (const void *)(uintptr_t)b, tc->cublas_dtype, (int)(tb ? k : n),
        (const void *)(uintptr_t)a, tc->cublas_dtype, (int)(ta ? m : k), &beta,
        (void *)(uintptr_t)c, ct, (int)n, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (rc != CUBLAS_STATUS_SUCCESS) {
        strcpy(tc->code, "ERR_CUDA");
        snprintf(tc->error, tc->size, "LoRA cublasGemmEx failed for %ux%ux%u: %d", m, n, k, rc);
        return false;
    }
    st->cublas_calls++;
    return true;
}

static uint32_t rt_lora_grid256(uint64_t count) {
    uint64_t blocks = (count + 255u) / 256u;
    if (blocks > 16777216u) blocks = 16777216u;
    return (uint32_t)blocks;
}

static bool rt_lora_split(const RtLoraTc *tc, const RtSlot *src, CUdeviceptr dst,
                           bool residual, uint32_t width) {
    uint64_t count = (uint64_t)src->numel;
    uint32_t input = src->dtype, output = tc->dtype, has_residual = residual;
    float scale = output == DT_F16 ? 2048.0f : 1.0f;
    CUdeviceptr ptr = src->dev_ptr, retry = tc->retry;
    bool v4 = (input == DT_F32 && output == DT_BF16 && (count & 3u) == 0 && (width & 3u) == 0);
    void *args[] = {&ptr, &dst, &count, &width, &input, &output, &has_residual, &scale, &retry};
    return rt_lora_launch(tc->st, RT_LORA_SPLIT_FN, rt_lora_grid256(v4 ? (count >> 2) : count), 1, 256,
                          args, tc->code, tc->error, tc->size) > 0;
}

/* A full-precision adapter participates in H and G without dropping its low
 * bits. Gradients likewise use the FP32 H/G via three 16-bit components. */
static bool rt_lora_rank_gemm(const RtLoraTc *tc, uint32_t m, uint32_t n, uint32_t k,
                              const RtSlot *a, bool ta, const RtSlot *b, bool tb,
                              CUdeviceptr c, float alpha) {
    bool split_left = a->dtype != tc->dtype;
    if (!split_left && b->dtype == tc->dtype) {
        return rt_lora_gemm(tc, m, n, k, a->dev_ptr, ta, b->dev_ptr, tb, c, CUDA_R_32F, alpha, 0.0f);
    }
    const RtSlot *split = split_left ? a : b;
    CUdeviceptr part = tc->scratch;
    /* Every staged extent includes the rank, a multiple of eight. */
    CUdeviceptr out = part + (size_t)split->numel * 6;
    uint32_t source_width = split_left ? m : tb ? 0 : n;
    if (!rt_lora_split(tc, split, part, true, source_width) ||
        !rt_lora_gemm(tc, split_left ? m * 3 : m, split_left ? n : n * 3, k,
                       split_left ? part : a->dev_ptr, ta, split_left ? b->dev_ptr : part, tb,
                       out, CUDA_R_32F, 1.0f, 0.0f)) return false;
    float unscale = tc->dtype == DT_F16 ? 1.0f / 2048.0f : 1.0f;
    uint64_t count = (uint64_t)m * n;
    uint32_t output_width = split_left ? 0 : n;
    bool v4 = ((count & 3u) == 0 && (output_width & 3u) == 0);
    void *args[] = {&out, &c, &count, &output_width, &unscale, &alpha};
    return rt_lora_launch(tc->st, RT_LORA_COMBINE_FN, rt_lora_grid256(v4 ? (count >> 2) : count), 1, 256,
                          args, tc->code, tc->error, tc->size) > 0;
}

static bool rt_lora_tc_linear(const RtLoraTc *tc, uint32_t m, uint32_t n, uint32_t k,
                               uint32_t groups, uint32_t shift, uint32_t r, float alpha,
                               RtSlot *x, RtSlot *dy, RtSlot *const *weight,
                               RtSlot *g, RtSlot *y, RtSlot *da, RtSlot *db) {
    RtState *st = tc->st;
    RtSlot *w = weight[0], *s = weight[1], *z = weight[2], *a = weight[3], *b = weight[4], *h = weight[5];
    CUdeviceptr scratch = tc->scratch, retry = tc->retry;
    uint64_t count = (uint64_t)w->numel;
    uint32_t group_shift = shift - 3;
    uint32_t pitch = k % (1u << shift) ? k / 8 : 0, dtype = tc->dtype;
    void *dequant[] = {&w->dev_ptr, &s->dev_ptr, &z->dev_ptr, &scratch,
                       &count, &pitch, &groups, &group_shift, &dtype, &retry};
    if (rt_lora_launch(st, RT_LORA_DEQUANT_FN, rt_lora_grid256(count), 1, 256,
                        dequant, tc->code, tc->error, tc->size) < 0) return false;
    if (!rt_lora_gemm(tc, m, dy ? k : n, dy ? n : k, (dy ? dy : x)->dev_ptr, false,
                       scratch, !dy, y->dev_ptr, tc->cublas_dtype, 1.0f, 0.0f)) return false;

    /* Fast path when alpha == 0 (e.g. reference policy / frozen projections):
     * base GEMM already wrote y (or dx); da and db are mathematically zero. */
    if (alpha == 0.0f) {
        if (!dy) return true;
        if (st->cu.cuMemsetD32Async(db->dev_ptr, 0, (size_t)db->numel, st->cu.stream) != CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(da->dev_ptr, 0, (size_t)da->numel, st->cu.stream) != CUDA_SUCCESS) {
            strcpy(tc->code, "ERR_CUDA");
            snprintf(tc->error, tc->size, "LoRA zero-alpha grad memset failed");
            return false;
        }
        return true;
    }

    /* The stream is done reading dequantized W when these rank GEMMs reuse it. */
    if (!rt_lora_rank_gemm(tc, m, r, k, x, false, a, true, h->dev_ptr, 1.0f)) return false;
    if (dy && !rt_lora_rank_gemm(tc, m, r, n, dy, false, b, false, g->dev_ptr, 1.0f)) return false;
    {
        RtSlot *low = dy ? g : h, *adapter = dy ? a : b;
        CUdeviceptr adapter_ptr = adapter->dev_ptr;
        if (!rt_lora_split(tc, low, scratch, false, 0)) return false;
        if (adapter->dtype != dtype) {
            adapter_ptr = scratch + (size_t)low->numel * 2;
            if (!rt_lora_split(tc, adapter, adapter_ptr, false, 0)) return false;
        }
        if (!rt_lora_gemm(tc, m, dy ? k : n, r, scratch, false, adapter_ptr, !dy, y->dev_ptr,
                           tc->cublas_dtype, alpha, 1.0f)) return false;
    }
    return !dy ||
        (rt_lora_rank_gemm(tc, n, r, m, dy, true, h, false, db->dev_ptr, alpha) &&
         rt_lora_rank_gemm(tc, r, k, m, g, true, x, false, da->dev_ptr, alpha));
}

static int rt_lora_simt_linear(RtState *st, uint32_t m, uint32_t n, uint32_t k,
                                uint32_t groups, uint32_t shift, uint32_t r, float alpha,
                                RtSlot *x, RtSlot *dy, RtSlot *const *weight,
                                RtSlot *g, RtSlot *y, RtSlot *da, RtSlot *db, CUdeviceptr retry,
                                char *code, char *error, size_t size) {
    RtSlot *w = weight[0], *s = weight[1], *z = weight[2], *a = weight[3], *b = weight[4], *h = weight[5];
    uint32_t project_grid = (uint32_t)((uint64_t)m * r / 4);
    uint32_t nt = (n + 31) / 32, kt = (k + 31) / 32;
    uint32_t base_grid = ((m + 31) / 32) * (dy ? kt : nt);
    uint32_t xt = x->dtype, at = a->dtype, bt = b->dtype, forward = 0, backward = 1;
    void *proj_h[] = {&x->dev_ptr, &a->dev_ptr, &h->dev_ptr, &k, &r, &xt, &at, &forward, &retry};
    int result = rt_lora_launch(st, RT_LORA_PROJECT_FN, project_grid, 1, 128,
                                proj_h, code, error, size);
    if (result < 0) return result;

    RtSlot *left = x, *low = h, *adapter = b;
    uint32_t lt = xt, adt = bt, mode = forward;
    if (dy) {
        lt = dy->dtype;
        void *proj_g[] = {&dy->dev_ptr, &b->dev_ptr, &g->dev_ptr, &n, &r, &lt, &bt, &backward, &retry};
        result = rt_lora_launch(st, RT_LORA_PROJECT_FN, project_grid, 1, 128,
                                proj_g, code, error, size);
        if (result < 0) return result;
        void *grad[] = {&x->dev_ptr, &dy->dev_ptr, &h->dev_ptr, &g->dev_ptr, &da->dev_ptr,
                        &db->dev_ptr, &m, &n, &k, &r, &xt, &lt, &alpha, &retry};
        result = rt_lora_launch(st, RT_LORA_GRAD_FN, kt + nt, r, 256, grad, code, error, size);
        if (result < 0) return result;
        left = dy;
        low = g;
        adapter = a;
        adt = at;
        mode = backward;
    }

    void *linear[] = {&left->dev_ptr, &w->dev_ptr, &s->dev_ptr, &z->dev_ptr, &low->dev_ptr,
                      &adapter->dev_ptr, &y->dev_ptr, &m, &n, &k, &groups, &shift, &r,
                      &lt, &adt, &xt, &mode, &alpha, &retry};
    return rt_lora_launch(st, RT_LORA_LINEAR_FN, base_grid, 1, 256,
                          linear, code, error, size);
}

static int rt_lora_qlora(RtState *st, char **arg, int nargs, bool reverse,
                         char *code, char *error, size_t size) {
    int nslots = reverse ? 12 : 8;
    uint32_t m, n, k, group, r;
    float alpha;
    if (nargs != nslots + 6 ||
        !rt_quant_dim(arg[nslots], &m) || !rt_quant_dim(arg[nslots + 1], &n) ||
        !rt_quant_dim(arg[nslots + 2], &k) || !rt_quant_group(arg[nslots + 3], k, &group) ||
        !rt_lora_rank(arg[nslots + 4], &r) ||
        !rt_ext_parse_f32(arg[nslots + 5], &alpha) || !isfinite(alpha)) {
        return rt_lora_error(code, error, size, reverse
            ? "QLORA_LINEAR_BWD expects x dy packed scale zero a b h g dx da db M N K group rank alpha"
            : "QLORA_LINEAR_FWD expects x packed scale zero a b h y M N K group rank alpha");
    }

    uint32_t groups = (k + group - 1) / group;
    uint32_t shift = group == 32 ? 5 : group == 64 ? 6 : 7;
    uint64_t x_len = (uint64_t)m * k, dy_len = (uint64_t)m * n, w_len = (uint64_t)n * k / 8;
    uint64_t meta_len = (uint64_t)n * groups, h_len = (uint64_t)m * r;
    uint64_t a_len = (uint64_t)r * k, b_len = (uint64_t)n * r;
    uint32_t nt = (n + 31) / 32, kt = (k + 31) / 32;
    uint64_t project_grid = h_len / 4;
    uint64_t base_grid = (uint64_t)((m + 31) / 32) * (reverse ? kt : nt);
    if (project_grid > INT32_MAX || base_grid > INT32_MAX) {
        return rt_lora_error(code, error, size, "QLoRA shape exceeds kernel indexing or grid limits");
    }

    RtSlot *slots[12];
    for (int i = 0; i < nslots; ++i) slots[i] = rt_ext_slot(st, arg[i]);
    RtSlot *x = slots[0], *dy = reverse ? slots[1] : NULL;
    RtSlot **weight = slots + (reverse ? 2 : 1);
    RtSlot *w = weight[0], *s = weight[1], *z = weight[2], *a = weight[3], *b = weight[4], *h = weight[5];
    RtSlot *g = reverse ? slots[8] : NULL, *y = reverse ? slots[9] : slots[7];
    RtSlot *da = reverse ? slots[10] : NULL, *db = reverse ? slots[11] : NULL;
    if (!rt_quant_float_slot(x, x_len) || !rt_quant_packed_slot(w, w_len, true) ||
        !rt_quant_f32_slot(s, meta_len) || !rt_quant_f32_slot(z, meta_len) ||
        !rt_quant_float_slot(a, a_len) || !rt_quant_float_slot(b, b_len) ||
        !rt_quant_f32_slot(h, h_len) || !rt_quant_extent(y, reverse ? x_len : dy_len) ||
        y->dtype != x->dtype ||
        (reverse && (!rt_quant_float_slot(dy, dy_len) || !rt_quant_f32_slot(g, h_len) ||
                     !rt_quant_f32_slot(da, a_len) || !rt_quant_f32_slot(db, b_len))) ||
        !rt_lora_disjoint(slots, reverse ? 7 : 6, nslots)) {
        return rt_lora_error(code, error, size, "QLoRA needs device buffers matching dtype, size and write alias rules");
    }
    if (!rt_lora_load(st, code, error, size)) return -1;

    /* Mixed X/dY formats have no direct GemmEx configuration. F32 and
     * decode-sized projections retain their original FP32 SIMT contractions. */
    if (m >= 16 && x->dtype != DT_F32 && (!reverse || dy->dtype == x->dtype)) {
        uint64_t biggest = a_len > b_len ? a_len : b_len;
        if (h_len > biggest) biggest = h_len;
        uint64_t bytes = biggest * 18;
        if (bytes < w_len * 16) bytes = w_len * 16;
        bool f16 = x->dtype == DT_F16;
        uint64_t need = bytes + (f16 ? 16 : 0);
        CublasApi *cb = &st->cublas;
        CUdeviceptr scratch = 0, graph_ws = 0;
        if (st->cu.is_capturing) {
            int gid = st->cu.capturing_gid;
            /* A capture never depends on eager scratch. SIMT is the fallback if either lease fails. */
            if (cb->loaded && cb->handle && cb->cublasGemmEx && need <= RT_LORA_SCRATCH_MAX &&
                gid > 0 && gid < RT_MAX_CGRAPHS) {
                graph_ws = rt_cublaslt_classic_graph_workspace(st);
                if (graph_ws) {
                    scratch = rt_cg_capture_stream_ws(st, gid, &st->cgraphs[gid].lora_ws, st->cu.stream, (size_t)need);
                    if (st->poisoned) {
                        strcpy(code, "ERR_SESSION_POISONED");
                        snprintf(error, size, "LoRA capture workspace allocation poisoned session");
                        return -1;
                    }
                }
            }
        } else {
            int ready = rt_lora_reserve(st, need, code, error, size);
            if (ready < 0) return -1;
            if (ready) scratch = st->cu.lora_scratch;
        }
        if (scratch) {
            if (!graph_ws) {
                rt_lt_warm_graph_workspace(st);
                if (!rt_lora_scratch_edge(st, false, code, error, size)) return -1;
            }
            cublasStatus_t mode = cb->cublasSetMathMode(cb->handle, CUBLAS_DEFAULT_MATH);
            if (mode != CUBLAS_STATUS_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "LoRA could not enable cuBLAS Tensor Core math: %d", mode);
                return -1;
            }
            CUdeviceptr original = 0;
            cublasStatus_t workspace = CUBLAS_STATUS_SUCCESS;
            if (graph_ws) {
                original = rt_cublas_stream_workspace(cb, st->cu.stream);
                workspace = cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)graph_ws,
                                                      RT_CUBLAS_WORKSPACE_BYTES);
                if (workspace != CUBLAS_STATUS_SUCCESS) {
                    strcpy(code, "ERR_CUDA");
                    snprintf(error, size, "LoRA could not bind cuBLAS graph workspace: %d", workspace);
                }
            }
            CUdeviceptr retry = f16 ? scratch + bytes : 0;
            RtLoraTc tc = {st, x->dtype, f16 ? CUDA_R_16F : CUDA_R_16BF, scratch, retry, code, error, size};
            CUresult cleared = f16 && workspace == CUBLAS_STATUS_SUCCESS
                ? st->cu.cuMemsetD32Async(retry, 0, 1, st->cu.stream) : CUDA_SUCCESS;
            if (cleared != CUDA_SUCCESS) {
                strcpy(code, "ERR_CUDA");
                snprintf(error, size, "LoRA FP16 range flag reset failed: %d", cleared);
            }
            bool ok = workspace == CUBLAS_STATUS_SUCCESS && cleared == CUDA_SUCCESS &&
                rt_lora_tc_linear(&tc, m, n, k, groups, shift, r, alpha, x, dy, weight, g, y, da, db);
            if (ok && f16) {
                uint64_t count = (uint64_t)y->numel;
                uint32_t grid = count > 262144 ? 1024 : (uint32_t)((count + 255) / 256);
                void *args[] = {&y->dev_ptr, &retry, &count};
                ok = rt_lora_launch(st, RT_LORA_CHECK_F16_FN, grid, 1, 256, args, code, error, size) > 0 &&
                    rt_lora_simt_linear(st, m, n, k, groups, shift, r, alpha, x, dy, weight,
                                         g, y, da, db, retry, code, error, size) > 0;
            }
            if (!graph_ws && !rt_lora_scratch_edge(st, true, code, error, size)) ok = false;
            bool restored = !graph_ws || cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)original,
                                                                  RT_CUBLAS_WORKSPACE_BYTES) == CUBLAS_STATUS_SUCCESS;
            if (cb->cublasSetMathMode(cb->handle, CUBLAS_PEDANTIC_MATH) != CUBLAS_STATUS_SUCCESS || !restored) {
                st->poisoned = true;
                strcpy(code, "ERR_SESSION_POISONED");
                snprintf(error, size, "LoRA could not restore cuBLAS handle state");
                return -1;
            }
            return ok ? 1 : -1;
        }
    }

    return rt_lora_simt_linear(st, m, n, k, groups, shift, r, alpha, x, dy, weight,
                               g, y, da, db, 0, code, error, size);
}

static int rt_lora_sgmv(RtState *st, char **arg, int nargs, bool expand,
                        char *code, char *error, size_t size) {
    int dims = expand ? 5 : 4;
    uint32_t batch, adapters, width, rank;
    float alpha = 0;
    if (nargs != (expand ? 10 : 8) ||
        !rt_quant_dim(arg[dims], &batch) || batch > 65535 ||
        !rt_quant_dim(arg[dims + 1], &adapters) || !rt_quant_dim(arg[dims + 2], &width) ||
        !rt_lora_rank(arg[dims + 3], &rank) ||
        (expand && (!rt_ext_parse_f32(arg[9], &alpha) || !isfinite(alpha)))) {
        return rt_lora_error(code, error, size, expand
            ? "LORA_SGMV_EXPAND expects h b_pool ids base y batch adapters N rank alpha"
            : "LORA_SGMV_SHRINK expects x a_pool ids h batch adapters K rank");
    }
    uint64_t pool_stride = (uint64_t)width * rank;
    if (pool_stride > (RT_MAX_SLOT_BYTES / 2) / adapters) {
        return rt_lora_error(code, error, size, "SGMV adapter pool exceeds device slot limits");
    }

    uint64_t low_len = (uint64_t)batch * rank, dense_len = (uint64_t)batch * width;
    RtSlot *in = rt_ext_slot(st, arg[0]), *pool = rt_ext_slot(st, arg[1]);
    RtSlot *ids = rt_ext_slot(st, arg[2]), *out = rt_ext_slot(st, arg[dims - 1]);
    if (!rt_quant_float_slot(pool, pool_stride * adapters) ||
        !rt_quant_extent(ids, batch) || ids->dtype != DT_I32 ||
        !(expand ? rt_quant_f32_slot(in, low_len) : rt_quant_float_slot(in, dense_len)) ||
        !(expand ? rt_quant_float_slot(out, dense_len) : rt_quant_f32_slot(out, low_len))) {
        return rt_lora_error(code, error, size, "SGMV needs device buffers matching dtype and size");
    }
    RtSlot *slots[] = {in, pool, ids, out};
    if (!rt_lora_disjoint(slots, 3, 4)) {
        return rt_lora_error(code, error, size, "SGMV output can alias only the expand base");
    }

    CUdeviceptr base_ptr = 0;
    if (expand) {
        uint64_t base_id;
        if (!rt_parse_u64(arg[3], &base_id)) {
            return rt_lora_error(code, error, size, "SGMV expand needs a base handle or 0");
        }
        if (base_id) {
            RtSlot *base = rt_lookup_handle(st, base_id);
            if (!rt_quant_extent(base, dense_len) || base->dtype != out->dtype) {
                return rt_lora_error(code, error, size, "SGMV base must have the same size and dtype as output");
            }
            base_ptr = base->dev_ptr;
        }
    }
    if (!rt_lora_load(st, code, error, size)) return -1;

    uint32_t it = in->dtype, pt = pool->dtype, ot = out->dtype;
    if (expand) {
        void *args[] = {&in->dev_ptr, &pool->dev_ptr, &ids->dev_ptr, &base_ptr, &out->dev_ptr,
                        &batch, &adapters, &width, &rank, &pt, &ot, &alpha};
        return rt_lora_launch(st, RT_LORA_EXPAND_FN, (width + 63) / 64, batch, 128,
                              args, code, error, size);
    }
    void *args[] = {&in->dev_ptr, &pool->dev_ptr, &ids->dev_ptr, &out->dev_ptr,
                    &batch, &adapters, &width, &rank, &it, &pt};
    return rt_lora_launch(st, RT_LORA_SHRINK_FN, rank / 4, batch, 128, args, code, error, size);
}

static int rt_cuda_lora_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *code, char *error, size_t size) {
    bool fwd = strcmp(verb, "QLORA_LINEAR_FWD") == 0;
    bool bwd = strcmp(verb, "QLORA_LINEAR_BWD") == 0;
    bool shrink = strcmp(verb, "LORA_SGMV_SHRINK") == 0;
    bool expand = strcmp(verb, "LORA_SGMV_EXPAND") == 0;
    bool warmup = strcmp(verb, "LORA_WARMUP") == 0;
    if (!fwd && !bwd && !shrink && !expand && !warmup) return 0;
    int arch;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock ||
        strncmp(st->sm_arch, "sm_", 3) != 0 || !rt_parse_int(st->sm_arch + 3, &arch) || arch < 80) {
        strcpy(code, "ERR_UNSUPPORTED");
        snprintf(error, size, "LoRA requires a CUDA device with sm_80 or later");
        return -1;
    }
    if (warmup) {
        uint64_t bytes = 0;
        if (ntoks != 3 && (ntoks != 4 || !rt_parse_u64(toks[3], &bytes) ||
                           bytes < 16 || bytes > RT_LORA_SCRATCH_MAX)) {
            return rt_lora_error(code, error, size, "LORA_WARMUP takes optional scratch bytes (16 to 118 MiB)");
        }
        if (!rt_lora_load(st, code, error, size)) return -1;
        if (bytes) {
            int result = rt_lora_reserve(st, bytes, code, error, size);
            if (result < 0) return result;
            if (!result) return rt_lora_error(code, error, size, "LoRA scratch unavailable for the requested size");
        }
        return 1;
    }
    if (fwd || bwd) return rt_lora_qlora(st, toks + 3, ntoks - 3, bwd, code, error, size);
    return rt_lora_sgmv(st, toks + 3, ntoks - 3, expand, code, error, size);
}

#endif /* ALIEN_ML_RT_CUDA_LORA_H */
