#ifndef ALIEN_ML_RT_CUDA_QUANT_H
#define ALIEN_ML_RT_CUDA_QUANT_H

#include "rt_common.h"
#include "rt_cuda_quant_mma.h"

/* These PTX fragments share the decode and epilogue across the W4 and W8
 * entry points. Slots hold dense row-major tensors. W8 stores signed bytes
 * in u8 slots. W4 stores the first element in the low nibble of each word. */
#define RT_QUANT_F32_AT(dst, base, elt) \
    "  mad.wide.u32 %load_addr, " elt ", 4, " base ";\n" \
    "  @%xf32 ld.global.f32 " dst ", [%load_addr];\n" \
    "  mad.wide.u32 %load_addr, " elt ", 2, " base ";\n" \
    "  @!%xf32 ld.global.b16 %half, [%load_addr];\n" \
    "  @%xf16 cvt.f32.f16 " dst ", %half;\n" \
    "  @%xbf16 cvt.u32.u16 %bf_bits, %half; @%xbf16 shl.b32 %bf_bits, %bf_bits, 16;\n" \
    "  @%xbf16 mov.b32 " dst ", %bf_bits;\n"

#define RT_QUANT_EPILOGUE(row, col, acc) \
    "  mad.wide.u32 %out_index, " row ", %n, %col64;\n" \
    "  shl.b64 %out_offset, %out_index, 2;\n" \
    "  mad.wide.u32 %out_addr, " col ", 4, %bias;\n" \
    "  @%with_bias ld.global.f32 %bias_value, [%out_addr];\n" \
    "  @%with_bias add.f32 " acc ", " acc ", %bias_value;\n" \
    "  add.u64 %out_addr, %residual, %out_offset;\n" \
    "  @%with_residual ld.global.f32 %residual_value, [%out_addr];\n" \
    "  @%with_residual add.f32 " acc ", " acc ", %residual_value;\n" \
    "  add.u64 %out_addr, %out, %out_offset;\n" \
    "  st.global.f32 [%out_addr], " acc ";\n"

#define RT_QUANT_LINEAR_PARAMS \
    "  .param .u64 p_x, .param .u64 p_w, .param .u64 p_scale, .param .u64 p_zero,\n" \
    "  .param .u64 p_out, .param .u64 p_bias, .param .u64 p_residual,\n" \
    "  .param .u32 p_m, .param .u32 p_n, .param .u32 p_k,\n" \
    "  .param .u32 p_groups, .param .u32 p_group_shift, .param .u32 p_dtype\n"

#define RT_QUANT_LINEAR_REGS \
    "  .reg .pred %xf32, %xf16, %xbf16, %with_bias, %with_residual;\n" \
    "  .reg .u32 %m, %n, %k, %dtype, %groups, %group_shift;\n" \
    "  .reg .b16 %half; .reg .u32 %bf_bits; .reg .u64 %x, %w, %scale, %zero, %out, %bias, %residual;\n" \
    "  .reg .u64 %load_addr, %out_index, %out_offset, %out_addr, %col64;\n" \
    "  .reg .f32 %bias_value, %residual_value;\n"

#define RT_QUANT_LINEAR_LOAD_PARAMS \
    "  ld.param.u64 %x, [p_x]; ld.param.u64 %w, [p_w];\n" \
    "  ld.param.u64 %scale, [p_scale]; ld.param.u64 %zero, [p_zero];\n" \
    "  ld.param.u64 %out, [p_out]; ld.param.u64 %bias, [p_bias];\n" \
    "  ld.param.u64 %residual, [p_residual];\n" \
    "  ld.param.u32 %m, [p_m]; ld.param.u32 %n, [p_n]; ld.param.u32 %k, [p_k];\n" \
    "  ld.param.u32 %groups, [p_groups]; ld.param.u32 %group_shift, [p_group_shift];\n" \
    "  ld.param.u32 %dtype, [p_dtype];\n" \
    "  setp.eq.u32 %xf32, %dtype, 0; setp.eq.u32 %xf16, %dtype, 7;\n" \
    "  setp.eq.u32 %xbf16, %dtype, 8;\n" \
    "  setp.ne.u64 %with_bias, %bias, 0; setp.ne.u64 %with_residual, %residual, 0;\n"

/* A warp reads one output row of weights. The aligned path consumes 16 packed
 * bytes per lane and vector-loads groups of four activations. The scalar path
 * covers arbitrary W8 row widths and W4 rows in units of one packed word. */
#define RT_QUANT_SUBWORD(dst, src, bit, nbits, sign) \
    "  bfe." sign "32 %bits, " src ", " bit ", " nbits ";\n" \
    "  cvt.rn.f32." sign "32 " dst ", %bits;\n"

#define RT_QUANT_GEMV_X4_F32(off) \
    "  ld.global.ca.v4.f32 {%x0, %x1, %x2, %x3}, [%x4_addr + " off "*16];\n"

#define RT_QUANT_GEMV_X4_F16(off) \
    "  ld.global.ca.v2.b32 {%a01, %a23}, [%x4_addr + " off "*8];\n" \
    "  mov.b32 {%a0, %a1}, %a01; mov.b32 {%a2, %a3}, %a23;\n" \
    "  cvt.f32.f16 %x0, %a0; cvt.f32.f16 %x1, %a1;\n" \
    "  cvt.f32.f16 %x2, %a2; cvt.f32.f16 %x3, %a3;\n"

#define RT_QUANT_GEMV_X4_BF16(off) \
    "  ld.global.ca.v2.b32 {%a01, %a23}, [%x4_addr + " off "*8];\n" \
    "  shl.b32 %bf_bits, %a01, 16; mov.b32 %x0, %bf_bits;\n" \
    "  and.b32 %bf_bits, %a01, 0xffff0000; mov.b32 %x1, %bf_bits;\n" \
    "  shl.b32 %bf_bits, %a23, 16; mov.b32 %x2, %bf_bits;\n" \
    "  and.b32 %bf_bits, %a23, 0xffff0000; mov.b32 %x3, %bf_bits;\n"

#define RT_QUANT_GEMV_DOT(load, word, off, nbits, sign, b0, b1, b2, b3, dequant) \
    load(off) \
    RT_QUANT_SUBWORD("%q0", word, b0, nbits, sign) \
    RT_QUANT_SUBWORD("%q1", word, b1, nbits, sign) \
    RT_QUANT_SUBWORD("%q2", word, b2, nbits, sign) \
    RT_QUANT_SUBWORD("%q3", word, b3, nbits, sign) \
    dequant \
    "  fma.rn.f32 %sum0, %q0, %x0, %sum0; fma.rn.f32 %sum1, %q1, %x1, %sum1;\n" \
    "  fma.rn.f32 %sum2, %q2, %x2, %sum2; fma.rn.f32 %sum3, %q3, %x3, %sum3;\n"

#define RT_QUANT_W4_SUB_ZERO \
    "  sub.f32 %q0, %q0, %zero_value; sub.f32 %q1, %q1, %zero_value;\n" \
    "  sub.f32 %q2, %q2, %zero_value; sub.f32 %q3, %q3, %zero_value;\n" \
    "  mul.f32 %q0, %q0, %scale_value; mul.f32 %q1, %q1, %scale_value;\n" \
    "  mul.f32 %q2, %q2, %scale_value; mul.f32 %q3, %q3, %scale_value;\n"

#define RT_QUANT_W4_DOT(load, word, lo, hi) \
    RT_QUANT_GEMV_DOT(load, word, lo, "4", "u", "0", "4", "8", "12", RT_QUANT_W4_SUB_ZERO) \
    RT_QUANT_GEMV_DOT(load, word, hi, "4", "u", "16", "20", "24", "28", RT_QUANT_W4_SUB_ZERO)

#define RT_QUANT_W8_MUL_SCALE \
    "  mul.f32 %q0, %q0, %scale_value; mul.f32 %q1, %q1, %scale_value;\n" \
    "  mul.f32 %q2, %q2, %scale_value; mul.f32 %q3, %q3, %scale_value;\n"

#define RT_QUANT_W8_DOT(load, word, off) \
    RT_QUANT_GEMV_DOT(load, word, off, "8", "s", "0", "8", "16", "24", RT_QUANT_W8_MUL_SCALE)

#define RT_QUANT_W4_META_AT(elt) \
    "  shr.u32 %g, " elt ", %group_shift;\n" \
    "  mad.wide.u32 %g_addr, %g, 4, %scale_row; ld.global.f32 %scale_value, [%g_addr];\n" \
    "  mad.wide.u32 %g_addr, %g, 4, %zero_row; ld.global.f32 %zero_value, [%g_addr];\n"

#define RT_QUANT_GEMV_W4_META_ROW \
    "  mul.wide.u32 %g_stride, %col, %groups; shl.b64 %g_stride, %g_stride, 2;\n" \
    "  add.u64 %scale_row, %scale, %g_stride; add.u64 %zero_row, %zero, %g_stride;\n"

#define RT_QUANT_GEMV_W4_SCALAR \
    "  shr.u32 %word_index, %j, 3; and.b32 %bit_index, %j, 7; shl.b32 %bit_index, %bit_index, 2;\n" \
    "  mad.wide.u32 %w_addr, %word_index, 4, %w_row; ld.global.u32 %w0, [%w_addr];\n" \
    RT_QUANT_SUBWORD("%q0", "%w0", "%bit_index", "4", "u") \
    RT_QUANT_W4_META_AT("%j") \
    "  sub.f32 %q0, %q0, %zero_value; mul.f32 %q0, %q0, %scale_value;\n"

#define RT_QUANT_GEMV_W8_SCALAR \
    "  cvt.u64.u32 %w_addr, %j; add.u64 %w_addr, %w_row, %w_addr;\n" \
    "  ld.global.s8 %bits, [%w_addr]; cvt.rn.f32.s32 %q0, %bits;\n" \
    "  mul.f32 %q0, %q0, %scale_value;\n"

#define RT_QUANT_GEMV_SHUFFLE(delta) \
    "  shfl.sync.bfly.b32 %other, %sum0, " delta ", 31, -1;\n" \
    "  add.f32 %sum0, %sum0, %other;\n"

#define RT_QUANT_GEMV_W4_WORDS(load) \
    RT_QUANT_W4_DOT(load, "%w0", "0", "1") RT_QUANT_W4_DOT(load, "%w1", "2", "3") \
    RT_QUANT_W4_DOT(load, "%w2", "4", "5") RT_QUANT_W4_DOT(load, "%w3", "6", "7")

#define RT_QUANT_GEMV_W8_WORDS(load) \
    RT_QUANT_W8_DOT(load, "%w0", "0") RT_QUANT_W8_DOT(load, "%w1", "1") \
    RT_QUANT_W8_DOT(load, "%w2", "2") RT_QUANT_W8_DOT(load, "%w3", "3")

#define RT_QUANT_GEMV_VECTOR(label, width, weight_shift, vec_meta, dots, load) \
    label ":\n" \
    "  setp.ge.u32 %done, %j, %k; @%done bra reduce;\n" \
    "  shr.u32 %word_index, %j, " weight_shift ";\n" \
    "  cvt.u64.u32 %w_addr, %word_index; add.u64 %w_addr, %w_row, %w_addr;\n" \
    "  ld.global.cg.v4.u32 {%w0, %w1, %w2, %w3}, [%w_addr];\n" \
    "  cvt.u64.u32 %x4_addr, %j; shl.b64 %x4_addr, %x4_addr, %xsize;\n" \
    "  add.u64 %x4_addr, %x_row, %x4_addr;\n" \
    vec_meta dots(load) \
    "  add.u32 %j, %j, 32*" width "; bra " label ";\n"

#define RT_QUANT_GEMV(name, width, mask, weight_shift, meta_row, vec_meta, dots, scalar) \
    ".visible .entry " name "(\n" RT_QUANT_LINEAR_PARAMS ")\n" \
    ".reqntid 128, 1, 1\n{\n" \
    RT_QUANT_LINEAR_REGS \
    "  .reg .pred %done, %scalar, %last_lane;\n" \
    "  .reg .u32 %thread, %lane, %warp, %bx, %row, %col, %j, %tail, %bits, %g;\n" \
    "  .reg .u32 %xsize, %word_index, %bit_index, %w0, %w1, %w2, %w3, %a01, %a23;\n" \
    "  .reg .b16 %a0, %a1, %a2, %a3;\n" \
    "  .reg .u64 %x_row, %x4_addr, %w_row, %w_addr, %g_stride, %g_addr, %scale_row, %zero_row;\n" \
    "  .reg .f32 %scale_value, %zero_value, %q0, %q1, %q2, %q3, %x0, %x1, %x2, %x3;\n" \
    "  .reg .f32 %sum0, %sum1, %sum2, %sum3, %other;\n" \
    RT_QUANT_LINEAR_LOAD_PARAMS \
    "  mov.u32 %thread, %tid.x; mov.u32 %bx, %ctaid.x; mov.u32 %row, %ctaid.y;\n" \
    "  and.b32 %lane, %thread, 31; shr.u32 %warp, %thread, 5; mad.lo.u32 %col, %bx, 4, %warp;\n" \
    "  setp.ge.u32 %done, %col, %n; @%done ret;\n" \
    "  cvt.u64.u32 %col64, %col;\n" \
    "  mul.wide.u32 %x_row, %row, %k; selp.u32 %xsize, 2, 1, %xf32;\n" \
    "  shl.b64 %x_row, %x_row, %xsize; add.u64 %x_row, %x, %x_row;\n" \
    "  mul.wide.u32 %w_row, %col, %k; shr.u64 %w_row, %w_row, " weight_shift ";\n" \
    "  add.u64 %w_row, %w, %w_row;\n" \
    meta_row \
    "  mov.f32 %sum0, 0f00000000; mov.f32 %sum1, 0f00000000;\n" \
    "  mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n" \
    "  and.b32 %tail, %k, " mask "; setp.ne.u32 %scalar, %tail, 0;\n" \
    "  @%scalar bra.uni scalar_init;\n" \
    "  mul.lo.u32 %j, %lane, " width ";\n" \
    "  @%xf32 bra.uni vector_f32; @%xf16 bra.uni vector_f16;\n" \
    RT_QUANT_GEMV_VECTOR("vector_bf16", width, weight_shift, vec_meta, dots, RT_QUANT_GEMV_X4_BF16) \
    RT_QUANT_GEMV_VECTOR("vector_f16", width, weight_shift, vec_meta, dots, RT_QUANT_GEMV_X4_F16) \
    RT_QUANT_GEMV_VECTOR("vector_f32", width, weight_shift, vec_meta, dots, RT_QUANT_GEMV_X4_F32) \
    "scalar_init:\n" \
    "  mov.u32 %j, %lane;\n" \
    "scalar_loop:\n" \
    "  setp.ge.u32 %done, %j, %k; @%done bra reduce;\n" \
    scalar RT_QUANT_F32_AT("%x0", "%x_row", "%j") \
    "  fma.rn.f32 %sum0, %q0, %x0, %sum0; add.u32 %j, %j, 32; bra scalar_loop;\n" \
    "reduce:\n" \
    "  add.f32 %sum0, %sum0, %sum1; add.f32 %sum2, %sum2, %sum3; add.f32 %sum0, %sum0, %sum2;\n" \
    RT_QUANT_GEMV_SHUFFLE("16") RT_QUANT_GEMV_SHUFFLE("8") RT_QUANT_GEMV_SHUFFLE("4") \
    RT_QUANT_GEMV_SHUFFLE("2") RT_QUANT_GEMV_SHUFFLE("1") \
    "  setp.ne.u32 %last_lane, %lane, 0; @%last_lane ret;\n" \
    RT_QUANT_EPILOGUE("%row", "%col", "%sum0") \
    "  ret;\n}\n"

/* GEMM computes a 16x32 output tile over 32 consecutive K coordinates.
 * Each thread computes two rows. Staging W as [K][33] allows coalesced
 * output-column reads and avoids bank conflicts when loading by weight row. */
#define RT_QUANT_GEMM_W4 \
    "  shr.u32 %word_index, %w_j, 3; and.b32 %bit_index, %w_j, 7; shl.b32 %bit_index, %bit_index, 2;\n" \
    "  mad.wide.u32 %w_addr, %word_index, 4, %w_row; ld.global.u32 %word, [%w_addr];\n" \
    RT_QUANT_SUBWORD("%q", "%word", "%bit_index", "4", "u") \
    RT_QUANT_W4_META_AT("%w_j") \
    "  sub.f32 %q, %q, %zero_value; mul.f32 %q, %q, %scale_value;\n"

#define RT_QUANT_GEMM_W8 \
    "  cvt.u64.u32 %w_addr, %w_j; add.u64 %w_addr, %w_row, %w_addr;\n" \
    "  ld.global.s8 %bits, [%w_addr]; cvt.rn.f32.s32 %q, %bits;\n" \
    "  mul.f32 %q, %q, %scale_value;\n"

#define RT_QUANT_GEMM_W4_META \
    "  mul.wide.u32 %g_stride, %w_col, %groups; shl.b64 %g_stride, %g_stride, 2;\n" \
    "  add.u64 %scale_row, %scale, %g_stride; add.u64 %zero_row, %zero, %g_stride;\n"

#define RT_QUANT_GEMM_W8_META \
    "  mad.wide.u32 %g_addr, %w_col, 4, %scale;\n" \
    "  @!%skip_w ld.global.f32 %scale_value, [%g_addr];\n"

#define RT_QUANT_GEMM_FMA(t, xoff, woff) \
    "  ld.shared.f32 %xval0, [%a_iter + " xoff "];\n" \
    "  ld.shared.f32 %xval1, [%a_iter + 1024 + " xoff "];\n" \
    "  ld.shared.f32 %wval, [%b_iter + " woff "];\n" \
    "  fma.rn.f32 %sum0" t ", %xval0, %wval, %sum0" t ";\n" \
    "  fma.rn.f32 %sum1" t ", %xval1, %wval, %sum1" t ";\n"

#define RT_QUANT_GEMM_INIT_SUM(t) \
    "  mov.f32 %sum0" t ", 0f00000000; mov.f32 %sum1" t ", 0f00000000;\n"

#define RT_QUANT_GEMM_ROW_SUM(r) \
    "  add.f32 %sum" r "0, %sum" r "0, %sum" r "1;\n" \
    "  add.f32 %sum" r "2, %sum" r "2, %sum" r "3;\n" \
    "  add.f32 %sum" r "0, %sum" r "0, %sum" r "2;\n"

/* Reduce the four F32 lanes per row within each K tile, then accumulate tile
 * sums in F64. This keeps long inner dimensions from amplifying F32 roundoff. */
#define RT_QUANT_GEMM_ACCUM(r) \
    RT_QUANT_GEMM_ROW_SUM(r) \
    "  cvt.f64.f32 %tile_sum, %sum" r "0; add.f64 %total" r ", %total" r ", %tile_sum;\n"

#define RT_QUANT_GEMM(name, weight_shift, w_meta, dequant) \
    ".visible .entry " name "(\n" RT_QUANT_LINEAR_PARAMS ")\n" \
    ".reqntid 256, 1, 1\n{\n" \
    RT_QUANT_LINEAR_REGS \
    "  .shared .align 4 .b8 x_tile[2048], w_tile[4224];\n" \
    "  .reg .pred %done, %skip_a, %skip_w, %skip_k, %tail_a, %tail_b;\n" \
    "  .reg .u32 %thread, %lane, %warp, %bx, %tiles, %tile_m, %tile_n, %col, %row0, %row1;\n" \
    "  .reg .u32 %base_k, %j, %ai, %wi, %xs, %ws, %word_index, %bit_index, %word, %bits, %g;\n" \
    "  .reg .u32 %w_col, %w_j, %ai0, %wi0, %a_iter, %b_iter, %b_end, %xsize, %a_base, %b_base;\n" \
    "  .reg .u64 %xrow0, %xrow1, %w_row, %w_addr, %g_stride, %g_addr, %scale_row, %zero_row;\n" \
    "  .reg .f32 %q, %wval, %xval0, %xval1, %scale_value, %zero_value;\n" \
    "  .reg .f32 %sum00, %sum01, %sum02, %sum03, %sum10, %sum11, %sum12, %sum13;\n" \
    "  .reg .f64 %total0, %total1, %tile_sum;\n" \
    RT_QUANT_LINEAR_LOAD_PARAMS \
    "  mov.u32 %thread, %tid.x; mov.u32 %bx, %ctaid.x;\n" \
    "  and.b32 %lane, %thread, 31; shr.u32 %warp, %thread, 5;\n" \
    "  add.u32 %tiles, %n, 31; shr.u32 %tiles, %tiles, 5;\n" \
    "  div.u32 %tile_m, %bx, %tiles; rem.u32 %tile_n, %bx, %tiles;\n" \
    "  shl.b32 %tile_n, %tile_n, 5; shl.b32 %tile_m, %tile_m, 4;\n" \
    "  add.u32 %row0, %tile_m, %warp; add.u32 %row1, %row0, 8;\n" \
    "  add.u32 %col, %tile_n, %lane; cvt.u64.u32 %col64, %col;\n" \
    "  selp.u32 %xsize, 2, 1, %xf32;\n" \
    "  mul.wide.u32 %xrow0, %row0, %k; shl.b64 %xrow0, %xrow0, %xsize; add.u64 %xrow0, %x, %xrow0;\n" \
    "  mul.wide.u32 %xrow1, %row1, %k; shl.b64 %xrow1, %xrow1, %xsize; add.u64 %xrow1, %x, %xrow1;\n" \
    "  setp.ge.u32 %tail_a, %row0, %m; setp.ge.u32 %tail_b, %row1, %m;\n" \
    "  mov.u32 %a_base, x_tile; mov.u32 %b_base, w_tile;\n" \
    "  mad.lo.u32 %xs, %thread, 4, %a_base; mad.lo.u32 %ws, %lane, 132, %b_base;\n" \
    "  mad.lo.u32 %ai0, %warp, 128, %a_base; mad.lo.u32 %wi0, %lane, 4, %b_base;\n" \
    "  add.u32 %b_end, %wi0, 4224;\n" \
    "  mov.f64 %total0, 0d0000000000000000; mov.f64 %total1, 0d0000000000000000;\n" \
    "  mov.u32 %base_k, 0;\n" \
    "tile_loop:\n" \
    RT_QUANT_GEMM_INIT_SUM("0") RT_QUANT_GEMM_INIT_SUM("1") \
    RT_QUANT_GEMM_INIT_SUM("2") RT_QUANT_GEMM_INIT_SUM("3") \
    "  add.u32 %j, %base_k, %lane; setp.ge.u32 %skip_k, %j, %k;\n" \
    "  mov.f32 %xval0, 0f00000000; mov.f32 %xval1, 0f00000000;\n" \
    "  or.pred %skip_a, %tail_a, %skip_k; @%skip_a bra load_x1;\n" \
    RT_QUANT_F32_AT("%xval0", "%xrow0", "%j") \
    "load_x1:\n" \
    "  or.pred %skip_a, %tail_b, %skip_k; @%skip_a bra store_x;\n" \
    RT_QUANT_F32_AT("%xval1", "%xrow1", "%j") \
    "store_x:\n" \
    "  st.shared.f32 [%xs], %xval0; st.shared.f32 [%xs + 1024], %xval1;\n" \
    "  mov.u32 %w_j, %j; add.u32 %w_col, %tile_n, %warp;\n" \
    "  mad.lo.u32 %wi, %warp, 4, %ws; add.u32 %ai, %wi, 128;\n" \
    "load_weights:\n" \
    "  setp.ge.u32 %skip_w, %w_col, %n; or.pred %skip_w, %skip_w, %skip_k;\n" \
    "  mov.f32 %q, 0f00000000; @%skip_w bra store_weight;\n" \
    "  mul.wide.u32 %w_row, %w_col, %k; shr.u64 %w_row, %w_row, " weight_shift ";\n" \
    "  add.u64 %w_row, %w, %w_row;\n" \
    w_meta dequant \
    "store_weight:\n" \
    "  st.shared.f32 [%wi], %q; add.u32 %wi, %wi, 32; add.u32 %w_col, %w_col, 8;\n" \
    "  setp.lt.u32 %done, %wi, %ai; @%done bra.uni load_weights;\n" \
    "  bar.sync 0; mov.u32 %a_iter, %ai0; mov.u32 %b_iter, %wi0;\n" \
    "inner_loop:\n" \
    RT_QUANT_GEMM_FMA("0", "0", "0") RT_QUANT_GEMM_FMA("1", "4", "132") \
    RT_QUANT_GEMM_FMA("2", "8", "264") RT_QUANT_GEMM_FMA("3", "12", "396") \
    "  add.u32 %a_iter, %a_iter, 16; add.u32 %b_iter, %b_iter, 528;\n" \
    "  setp.lt.u32 %done, %b_iter, %b_end; @%done bra.uni inner_loop;\n" \
    RT_QUANT_GEMM_ACCUM("0") RT_QUANT_GEMM_ACCUM("1") \
    "  bar.sync 0; add.u32 %base_k, %base_k, 32;\n" \
    "  setp.lt.u32 %done, %base_k, %k; @%done bra.uni tile_loop;\n" \
    "  setp.ge.u32 %done, %col, %n; @%done ret; @%tail_a ret;\n" \
    "  cvt.rn.f32.f64 %sum00, %total0;\n" \
    RT_QUANT_EPILOGUE("%row0", "%col", "%sum00") \
    "  @%tail_b ret;\n" \
    "  cvt.rn.f32.f64 %sum10, %total1;\n" \
    RT_QUANT_EPILOGUE("%row1", "%col", "%sum10") \
    "  ret;\n}\n"

/* A raw-code tensor-core dot can overflow before multiplication by its small
 * weight scale. Recompute that output by dequantizing before multiplying. */
#define RT_QUANT_EXACT_DOT \
    ".func (.reg .f32 %sum) quant_exact_half_dot(\n" \
    "  .reg .u64 %x, .reg .u64 %w, .reg .u64 %scale, .reg .u64 %zero,\n" \
    "  .reg .u32 %row, .reg .u32 %col, .reg .u32 %k,\n" \
    "  .reg .u32 %groups, .reg .u32 %shift, .reg .u32 %dtype) {\n" \
    "  .reg .pred %w4, %f16, %again;\n" \
    "  .reg .u32 %j, %word_index, %bit_index, %bits, %word, %group;\n" \
    "  .reg .u64 %xrow, %wrow, %srow, %zrow, %addr;\n" \
    "  .reg .b16 %half;\n" \
    "  .reg .f32 %s, %z, %q, %v; .reg .f64 %weight64, %act64, %total;\n" \
    "  setp.ne.u32 %w4, %shift, 0; setp.eq.u32 %f16, %dtype, 7;\n" \
    "  mad.wide.u32 %xrow, %row, %k, 0; shl.b64 %xrow, %xrow, 1; add.u64 %xrow, %x, %xrow;\n" \
    "  mul.wide.u32 %wrow, %col, %k; @%w4 shr.u64 %wrow, %wrow, 1; add.u64 %wrow, %w, %wrow;\n" \
    "  @%w4 bra metadata4;\n" \
    "  mad.wide.u32 %addr, %col, 4, %scale; ld.global.f32 %s, [%addr]; bra start_dot;\n" \
    "metadata4:\n" \
    "  mul.wide.u32 %addr, %col, %groups; shl.b64 %addr, %addr, 2;\n" \
    "  add.u64 %srow, %scale, %addr; add.u64 %zrow, %zero, %addr;\n" \
    "start_dot:\n" \
    "  mov.u32 %j, 0; mov.f64 %total, 0d0000000000000000;\n" \
    "exact_loop:\n" \
    "  @%w4 bra exact_w4;\n" \
    "  mad.wide.u32 %addr, %j, 1, %wrow; ld.global.s8 %bits, [%addr];\n" \
    "  cvt.rn.f32.s32 %q, %bits; bra exact_dequant;\n" \
    "exact_w4:\n" \
    "  shr.u32 %word_index, %j, 3; and.b32 %bit_index, %j, 7; shl.b32 %bit_index, %bit_index, 2;\n" \
    "  mad.wide.u32 %addr, %word_index, 4, %wrow; ld.global.u32 %word, [%addr];\n" \
    "  bfe.u32 %bits, %word, %bit_index, 4; cvt.rn.f32.u32 %q, %bits;\n" \
    "  shr.u32 %group, %j, %shift;\n" \
    "  mad.wide.u32 %addr, %group, 4, %srow; ld.global.f32 %s, [%addr];\n" \
    "  mad.wide.u32 %addr, %group, 4, %zrow; ld.global.f32 %z, [%addr]; sub.f32 %q, %q, %z;\n" \
    "exact_dequant:\n" \
    "  mul.f32 %q, %q, %s; mad.wide.u32 %addr, %j, 2, %xrow;\n" \
    "  @%f16 ld.global.b16 %half, [%addr]; @%f16 cvt.f32.f16 %v, %half;\n" \
    "  @!%f16 ld.global.u16 %bits, [%addr]; @!%f16 shl.b32 %bits, %bits, 16; @!%f16 mov.b32 %v, %bits;\n" \
    "  cvt.f64.f32 %weight64, %q; cvt.f64.f32 %act64, %v;\n" \
    "  fma.rn.f64 %total, %weight64, %act64, %total;\n" \
    "  add.u32 %j, %j, 1; setp.lt.u32 %again, %j, %k; @%again bra exact_loop;\n" \
    "  cvt.rn.f32.f64 %sum, %total; ret;\n}\n"

#define RT_QUANT_TENSOR_EPILOGUE(row, col, acc, label) \
    "  testp.finite.f32 %again, " acc "; @%again bra " label ";\n" \
    "  call (" acc "), quant_exact_half_dot, (%x,%w,%scale,%zero," row "," col ",%k,%groups,%group_shift,%dtype);\n" \
    label ":\n" \
    RT_QUANT_EPILOGUE(row, col, acc)

/* Stage 128 K values per row with aligned, coalesced global vector loads.
 * Shared rows are padded by 16 bytes to separate the lanes' weight rows
 * across banks during the tensor core fragment loads. */
#define RT_QUANT_MMA_STAGE_ROW(pred, row, more, pad) \
    "  mov.b32 %v0, 0; mov.b32 %v1, 0; mov.b32 %v2, 0; mov.b32 %v3, 0;\n" \
    "  @!" pred " ld.global.cg.v4.b32 {%v0,%v1,%v2,%v3}, [%waddr" row more "];\n" \
    "  st.shared.v4.b32 [%sload" row pad "], {%v0,%v1,%v2,%v3};\n"

#define RT_QUANT_MMA_W4_STAGE \
    RT_QUANT_MMA_STAGE_ROW("%tail_w0", "0", "", "") \
    RT_QUANT_MMA_STAGE_ROW("%tail_w1", "1", "", "")

#define RT_QUANT_MMA_W8_STAGE \
    RT_QUANT_MMA_STAGE_ROW("%tail_w0", "0", "", "") \
    RT_QUANT_MMA_STAGE_ROW("%tail_w1", "1", "", "") \
    RT_QUANT_MMA_STAGE_ROW("%tail_w0", "0", " + 64", " + 64") \
    RT_QUANT_MMA_STAGE_ROW("%tail_w1", "1", " + 64", " + 64")

#define RT_QUANT_MMA_W4_PAIR(dst, addr, z, base, kind) \
    "  ld.shared.u32 %bits, [" addr "]; shr.u32 %bits, %bits, %qshift;\n" \
    "  shl.b32 %upper, %bits, 12; and.b32 %upper, %upper, 0x000f0000;\n" \
    "  lop3.b32 %bits, %bits, 0x0000000f, " base ", 0xea; or.b32 %bits, %bits, %upper;\n" \
    "  fma.rn." kind "x2 " dst ", %bits, %pair_one, " z ";\n"

#define RT_QUANT_MMA_W8_PAIR(dst, addr, kind) \
    "  ld.shared.u16 %bits, [" addr "];\n" \
    "  bfe.s32 %signed_lo, %bits, 0, 8; bfe.s32 %signed_hi, %bits, 8, 8;\n" \
    "  cvt.rn.f32.s32 %code_lo, %signed_lo; cvt.rn.f32.s32 %code_hi, %signed_hi;\n" \
    "  cvt.rn." kind "x2.f32 " dst ", %code_hi, %code_lo;\n"

#define RT_QUANT_MMA_W4_A(kind, base) \
    RT_QUANT_MMA_W4_PAIR("%a0", "%frag0", "%negative0", base, kind) \
    RT_QUANT_MMA_W4_PAIR("%a2", "%frag0 + 4", "%negative0", base, kind) \
    RT_QUANT_MMA_W4_PAIR("%a1", "%frag1", "%negative1", base, kind) \
    RT_QUANT_MMA_W4_PAIR("%a3", "%frag1 + 4", "%negative1", base, kind)

#define RT_QUANT_MMA_W8_A(kind, base) \
    RT_QUANT_MMA_W8_PAIR("%a0", "%frag0", kind) \
    RT_QUANT_MMA_W8_PAIR("%a2", "%frag0 + 8", kind) \
    RT_QUANT_MMA_W8_PAIR("%a1", "%frag1", kind) \
    RT_QUANT_MMA_W8_PAIR("%a3", "%frag1 + 8", kind)

/* A nonfinite partial travels through the K reduction and requests the F32
 * dequantization path for that output. Packed integer zero points take the
 * tensor core path, including symmetric zero point 8. */
#define RT_QUANT_MMA_MARK_UNSAFE(p, a, b) \
    "  @" p " mov.f32 %sum" a ", 0f7fc00000; @" p " mov.f32 %sum" b ", 0f7fc00000;\n"

#define RT_QUANT_MMA_CHECK_ZERO(r) \
    "  cvt.rn.f32.u32 %float_zero, %negative" r ";\n" \
    "  setp.neu.f32 %unsafe, %float_zero, %zeroval" r ";\n" \
    "  setp.gt.or.u32 %unsafe, %negative" r ", 15, %unsafe;\n" \
    "  or.pred %bad" r ", %bad" r ", %unsafe;\n"

#define RT_QUANT_MMA_CHECK_SCALE(r) \
    "  abs.f32 %float_scale, %scale" r "; setp.gtu.f32 %unsafe, %float_scale, 0f67800000;\n" \
    "  or.pred %bad" r ", %bad" r ", %unsafe;\n"

#define RT_QUANT_MMA_W4_META(kind, neg) \
    "  mad.wide.u32 %meta0, %jgroup, 4, %zrow0; mad.wide.u32 %meta1, %jgroup, 4, %zrow1;\n" \
    "  @!%tail_w0 ld.global.f32 %zeroval0, [%meta0]; @!%tail_w1 ld.global.f32 %zeroval1, [%meta1];\n" \
    "  cvt.rni.u32.f32 %negative0, %zeroval0; cvt.rni.u32.f32 %negative1, %zeroval1;\n" \
    RT_QUANT_MMA_CHECK_ZERO("0") \
    RT_QUANT_MMA_CHECK_ZERO("1") \
    "  mad.lo.u32 %negative0, %negative0, 0x00010001, " neg ";\n" \
    "  mad.lo.u32 %negative1, %negative1, 0x00010001, " neg ";\n" \
    "  mad.wide.u32 %meta0, %jgroup, 4, %srow0; mad.wide.u32 %meta1, %jgroup, 4, %srow1;\n" \
    "  @!%tail_w0 ld.global.f32 %scale0, [%meta0]; @!%tail_w1 ld.global.f32 %scale1, [%meta1];\n" \
    RT_QUANT_MMA_CHECK_SCALE("0") RT_QUANT_MMA_CHECK_SCALE("1")

#define RT_QUANT_MMA_W8_META(kind, neg)

#define RT_QUANT_MMA_W4_SETUP \
    "  mul.wide.u32 %meta0, %col0, %groups; mul.wide.u32 %meta1, %col1, %groups;\n" \
    "  shl.b64 %meta0, %meta0, 2; shl.b64 %meta1, %meta1, 2;\n" \
    "  add.u64 %srow0, %scale, %meta0; add.u64 %srow1, %scale, %meta1;\n" \
    "  add.u64 %zrow0, %zero, %meta0; add.u64 %zrow1, %zero, %meta1;\n" \
    "  shl.b32 %qshift, %tid4, 3; mov.u32 %frag_offset, 0;\n"

#define RT_QUANT_MMA_W8_SETUP \
    "  mad.wide.u32 %meta0, %col0, 4, %scale; mad.wide.u32 %meta1, %col1, 4, %scale;\n" \
    "  @!%tail_w0 ld.global.f32 %scale0, [%meta0]; @!%tail_w1 ld.global.f32 %scale1, [%meta1];\n" \
    "  shl.b32 %frag_offset, %tid4, 1;\n" \
    RT_QUANT_MMA_CHECK_SCALE("0") RT_QUANT_MMA_CHECK_SCALE("1")

#define RT_QUANT_MMA_LOOP(kind, base, neg, one, shift, a, meta, stage) \
    "  mov.u32 %jgroup, %warp; shl.b32 %j, %warp, 7; mov.b32 %pair_one, " one ";\n" \
    "  setp.ge.u32 %again, %j, %k; @%again bra.uni split_reduce;\n" \
    "group_" kind ":\n" \
    "  shr.u32 %qj, %j, " shift "; cvt.u64.u32 %woff, %qj;\n" \
    "  add.u64 %waddr0, %wrow0, %woff; add.u64 %waddr1, %wrow1, %woff;\n" \
    stage \
    "  bar.warp.sync -1;\n" \
    meta(kind, neg) \
    "  mov.f32 %d0, 0f00000000; mov.f32 %d1, 0f00000000;\n" \
    "  mov.f32 %d2, 0f00000000; mov.f32 %d3, 0f00000000;\n" \
    "  add.u32 %jend, %j, 128;\n" \
    "  add.u32 %frag0, %srow_weight0, %frag_offset; add.u32 %frag1, %srow_weight1, %frag_offset;\n" \
    "dot_" kind ":\n" \
    a(kind, base) \
    "  mad.wide.u32 %xaddr, %j, 2, %xrow;\n" \
    "  mov.b32 %b0, 0; mov.b32 %b1, 0;\n" \
    "  @!%tail_x ld.global.ca.b32 %b0, [%xaddr]; @!%tail_x ld.global.ca.b32 %b1, [%xaddr + 16];\n" \
    "  mma.sync.aligned.m16n8k16.row.col.f32." kind "." kind ".f32\n" \
    "      {%d0,%d1,%d2,%d3}, {%a0,%a1,%a2,%a3}, {%b0,%b1}, {%d0,%d1,%d2,%d3};\n" \
    "  add.u32 %frag0, %frag0, 16>>" shift "; add.u32 %frag1, %frag1, 16>>" shift ";\n" \
    "  add.u32 %j, %j, 16; setp.lt.u32 %again, %j, %jend; @%again bra.uni dot_" kind ";\n" \
    "  bar.warp.sync -1;\n" \
    "  fma.rn.f32 %sum0, %d0, %scale0, %sum0; fma.rn.f32 %sum1, %d1, %scale0, %sum1;\n" \
    "  fma.rn.f32 %sum2, %d2, %scale1, %sum2; fma.rn.f32 %sum3, %d3, %scale1, %sum3;\n" \
    "  add.u32 %jgroup, %jgroup, %split_warps; add.u32 %j, %j, %k_skip;\n" \
    "  setp.lt.u32 %again, %j, %k; @%again bra.uni group_" kind "; bra.uni split_reduce;\n"

#define RT_QUANT_MMA_ADD_SPLIT \
    "  add.f32 %sum0, %sum0, %d0; add.f32 %sum1, %sum1, %d1;\n" \
    "  add.f32 %sum2, %sum2, %d2; add.f32 %sum3, %sum3, %d3;\n"

/* Each warp computes a 16-weight-row by 8-token tensor core tile. Four or
 * eight warps cover disjoint K groups, then reduce in shared memory. The
 * integer codes are exactly representable as FP16 and BF16. Scaling and
 * accumulation use F32. */
#define RT_QUANT_MMA(name, shift, stride, tile_bytes, setup, a, meta, stage) \
    ".visible .entry " name "(\n" RT_QUANT_LINEAR_PARAMS ")\n" \
    ".maxntid 256, 1, 1\n{\n" \
    RT_QUANT_LINEAR_REGS \
    "  .reg .pred %again, %tail_w0, %tail_w1, %tail_x, %tail_y0, %tail_y1, %unsafe, %bad0, %bad1;\n" \
    "  .reg .u32 %saddr, %srow_weight0, %srow_weight1, %sload0, %sload1, %split_warps, %k_skip, %partials, %partial_end;\n" \
    "  .reg .u32 %frag0, %frag1, %frag_offset, %v0, %v1, %v2, %v3;\n" \
    "  .reg .u32 %thread, %warp, %block, %lane, %gid, %tid4, %col0, %col1;\n" \
    "  .reg .u32 %m0, %m1, %j, %jgroup, %qj, %jend, %qshift;\n" \
    "  .reg .u64 %wrow0, %wrow1, %srow0, %srow1, %zrow0, %zrow1, %woff, %xrow;\n" \
    "  .reg .u64 %waddr0, %waddr1, %xaddr, %meta0, %meta1;\n" \
    "  .reg .b32 %a0, %a1, %a2, %a3, %b0, %b1, %bits, %upper, %pair_one, %negative0, %negative1;\n" \
    "  .reg .s32 %signed_lo, %signed_hi; .reg .f32 %code_lo, %code_hi;\n" \
    "  .reg .f32 %zeroval0, %zeroval1, %scale0, %scale1, %float_zero, %float_scale;\n" \
    "  .reg .f32 %d0, %d1, %d2, %d3, %sum0, %sum1, %sum2, %sum3;\n" \
    RT_QUANT_LINEAR_LOAD_PARAMS \
    "  mov.u32 %thread, %tid.x; mov.u32 %block, %ctaid.x; mov.u32 %split_warps, %ntid.x;\n" \
    "  shl.b32 %k_skip, %split_warps, 2; sub.u32 %k_skip, %k_skip, 128;\n" \
    "  shr.u32 %split_warps, %split_warps, 5;\n" \
    "  shr.u32 %warp, %thread, 5; and.b32 %lane, %thread, 31;\n" \
    "  shr.u32 %gid, %lane, 2; and.b32 %tid4, %lane, 3;\n" \
    "  mad.lo.u32 %col0, %block, 16, %gid;\n" \
    "  add.u32 %col1, %col0, 8;\n" \
    "  setp.ge.u32 %tail_w0, %col0, %n; setp.ge.u32 %tail_w1, %col1, %n;\n" \
    "  setp.ge.u32 %tail_x, %gid, %m;\n" \
    "  shl.b32 %m0, %tid4, 1; add.u32 %m1, %m0, 1;\n" \
    "  setp.ge.u32 %tail_y0, %m0, %m; setp.ge.u32 %tail_y1, %m1, %m;\n" \
    "  mul.wide.u32 %xrow, %gid, %k; shl.b64 %xrow, %xrow, 1; add.u64 %xrow, %x, %xrow;\n" \
    "  mad.wide.u32 %xrow, %tid4, 4, %xrow;\n" \
    "  mul.wide.u32 %wrow0, %col0, %k; shr.u64 %wrow0, %wrow0, " shift ";\n" \
    "  mul.wide.u32 %wrow1, %col1, %k; shr.u64 %wrow1, %wrow1, " shift ";\n" \
    "  add.u64 %wrow0, %w, %wrow0; add.u64 %wrow1, %w, %wrow1;\n" \
    "  mad.wide.u32 %wrow0, %tid4, 16, %wrow0; mad.wide.u32 %wrow1, %tid4, 16, %wrow1;\n" \
    "  mov.u32 %saddr, quant_shared; mad.lo.u32 %partials, %split_warps, " tile_bytes ", %saddr;\n" \
    "  mad.lo.u32 %saddr, %warp, " tile_bytes ", %saddr;\n" \
    "  mad.lo.u32 %srow_weight0, %gid, " stride ", %saddr;\n" \
    "  add.u32 %srow_weight1, %srow_weight0, 8*" stride ";\n" \
    "  mad.lo.u32 %sload0, %tid4, 16, %srow_weight0; mad.lo.u32 %sload1, %tid4, 16, %srow_weight1;\n" \
    "  mov.f32 %zeroval0, 0f00000000; mov.f32 %zeroval1, 0f00000000;\n" \
    "  mov.f32 %scale0, 0f00000000; mov.f32 %scale1, 0f00000000;\n" \
    "  mov.pred %bad0, 0; mov.pred %bad1, 0;\n" \
    setup \
    "  mov.f32 %sum0, 0f00000000; mov.f32 %sum1, 0f00000000;\n" \
    "  mov.f32 %sum2, 0f00000000; mov.f32 %sum3, 0f00000000;\n" \
    "  @%xf16 bra.uni half_loop;\n" \
    RT_QUANT_MMA_LOOP("bf16", "0x43004300", "0xc300c300", "0x3f803f80", shift, a, meta, stage) \
    "half_loop:\n" \
    RT_QUANT_MMA_LOOP("f16", "0x64006400", "0xe400e400", "0x3c003c00", shift, a, meta, stage) \
    "split_reduce:\n" \
    RT_QUANT_MMA_MARK_UNSAFE("%bad0", "0", "1") \
    RT_QUANT_MMA_MARK_UNSAFE("%bad1", "2", "3") \
    "  mad.lo.u32 %saddr, %thread, 16, %partials;\n" \
    "  st.shared.v4.f32 [%saddr], {%sum0,%sum1,%sum2,%sum3}; bar.sync 0;\n" \
    "  setp.ne.u32 %again, %warp, 0; @%again ret;\n" \
    "  mad.lo.u32 %partial_end, %split_warps, 512, %saddr; add.u32 %saddr, %saddr, 512;\n" \
    "reduce_splits:\n" \
    "  ld.shared.v4.f32 {%d0,%d1,%d2,%d3}, [%saddr];\n" \
    RT_QUANT_MMA_ADD_SPLIT \
    "  add.u32 %saddr, %saddr, 512; setp.lt.u32 %again, %saddr, %partial_end; @%again bra.uni reduce_splits;\n" \
    "  @%tail_y0 ret; @%tail_w0 bra row_1;\n" \
    "  cvt.u64.u32 %col64, %col0;\n" \
    RT_QUANT_TENSOR_EPILOGUE("%m0", "%col0", "%sum0", "tensor_epilogue_0") \
    "  @%tail_y1 bra row_1;\n" \
    RT_QUANT_TENSOR_EPILOGUE("%m1", "%col0", "%sum1", "tensor_epilogue_1") \
    "row_1:\n" \
    "  @%tail_w1 ret; cvt.u64.u32 %col64, %col1;\n" \
    RT_QUANT_TENSOR_EPILOGUE("%m0", "%col1", "%sum2", "tensor_epilogue_2") \
    "  @%tail_y1 ret;\n" \
    RT_QUANT_TENSOR_EPILOGUE("%m1", "%col1", "%sum3", "tensor_epilogue_3") \
    "  ret;\n}\n"

static const char RT_CUDA_QUANT_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".extern .shared .align 16 .b8 quant_shared[];\n"
    RT_QUANT_EXACT_DOT
    "// One 128-thread block owns an INT8 row. Four warp leaders publish their maxima.\n"
    ".visible .entry quant_pack_w8(\n"
    "    .param .u64 p_w, .param .u64 p_packed, .param .u64 p_scale,\n"
    "    .param .u32 p_n, .param .u32 p_k, .param .u32 p_dtype\n"
    ") {\n"
    "    .reg .pred %done, %leader, %f32, %bf16, %f16, %zero, %tiny;\n"
    "    .reg .u32 %row, %n, %k, %dtype, %thread, %lane, %warp, %col, %step, %elem;\n"
    "    .reg .s32 %q;\n"
    "    .reg .b16 %half;\n"
    "    .reg .b32 %bf16_bits;\n"
    "    .reg .u64 %w, %packed, %scales, %row_start, %addr, %shbase, %shslot;\n"
    "    .reg .f32 %v, %peak, %other, %sv<4>, %scale;\n"
    "    .shared .align 16 .b8 w8_warp_peaks[16];\n"
    "\n"
    "    ld.param.u64 %w, [p_w];\n"
    "    ld.param.u64 %packed, [p_packed];\n"
    "    ld.param.u64 %scales, [p_scale];\n"
    "    ld.param.u32 %n, [p_n];\n"
    "    ld.param.u32 %k, [p_k];\n"
    "    ld.param.u32 %dtype, [p_dtype];\n"
    "    mov.u32 %row, %ctaid.x;\n"
    "    mov.u32 %thread, %tid.x;\n"
    "    setp.ge.u32 %done, %row, %n;\n"
    "    @%done bra.uni W8_DONE;\n"
    "\n"
    "    and.b32 %lane, %thread, 31;\n"
    "    shr.u32 %warp, %thread, 5;\n"
    "    setp.eq.u32 %f32, %dtype, 0;\n"
    "    setp.eq.u32 %bf16, %dtype, 8;\n"
    "    setp.eq.u32 %f16, %dtype, 7;\n"
    "    selp.u32 %elem, 4, 2, %f32;\n"
    "    mul.wide.u32 %row_start, %row, %k;\n"
    "    add.u64 %packed, %packed, %row_start;\n"
    "    cvt.u64.u32 %addr, %elem;\n"
    "    mad.lo.u64 %w, %row_start, %addr, %w;\n"
    "    mov.f32 %peak, 0f00000000;\n"
    "    mov.u32 %col, %thread;\n"
    "\n"
    "W8_SCAN:\n"
    "    setp.ge.u32 %done, %col, %k;\n"
    "    @%done bra W8_REDUCE;\n"
    "    mad.wide.u32 %addr, %col, %elem, %w;\n"
    "    @%f32 ld.global.f32 %v, [%addr];\n"
    "    @%f16 ld.global.b16 %half, [%addr];\n"
    "    @%bf16 ld.global.u16 %bf16_bits, [%addr];\n"
    "    @%f16 cvt.f32.f16 %v, %half;\n"
    "    @%bf16 shl.b32 %bf16_bits, %bf16_bits, 16;\n"
    "    @%bf16 mov.b32 %v, %bf16_bits;\n"
    "    abs.f32 %v, %v;\n"
    "    max.f32 %peak, %peak, %v;\n"
    "    add.u32 %col, %col, 128;\n"
    "    bra W8_SCAN;\n"
    "\n"
    "W8_REDUCE:\n"
    "    mov.u32 %step, 16;\n"
    "W8_WARP_MAX:\n"
    "    shfl.sync.bfly.b32 %other, %peak, %step, 31, 0xffffffff;\n"
    "    max.f32 %peak, %peak, %other;\n"
    "    shr.u32 %step, %step, 1;\n"
    "    setp.ne.u32 %done, %step, 0;\n"
    "    @%done bra.uni W8_WARP_MAX;\n"
    "    setp.eq.u32 %leader, %lane, 0;\n"
    "    mov.u64 %shbase, w8_warp_peaks;\n"
    "    mad.wide.u32 %shslot, %warp, 4, %shbase;\n"
    "    @%leader st.shared.f32 [%shslot], %peak;\n"
    "    bar.sync 0;\n"
    "    ld.shared.v4.f32 {%sv0, %sv1, %sv2, %sv3}, [%shbase];\n"
    "    max.f32 %sv0, %sv0, %sv1;\n"
    "    max.f32 %sv2, %sv2, %sv3;\n"
    "    max.f32 %peak, %sv0, %sv2;\n"
    "    div.rn.f32 %scale, %peak, 0f42FE0000;\n"
    "    // floor_f32(FLT_MAX / 127) keeps both extreme codes finite.\n"
    "    min.f32 %scale, %scale, 0f7C010203;\n"
    "    setp.eq.f32 %tiny, %scale, 0f00000000;\n"
    "    setp.eq.f32 %zero, %peak, 0f00000000;\n"
    "    @%tiny mov.f32 %scale, 0f00000001;\n"
    "    @%zero mov.f32 %scale, 0f3F800000;\n"
    "    setp.eq.u32 %leader, %thread, 0;\n"
    "    mad.wide.u32 %addr, %row, 4, %scales;\n"
    "    @%leader st.global.f32 [%addr], %scale;\n"
    "    mov.u32 %col, %thread;\n"
    "\n"
    "W8_QUANT:\n"
    "    setp.ge.u32 %done, %col, %k;\n"
    "    @%done bra W8_DONE;\n"
    "    mad.wide.u32 %addr, %col, %elem, %w;\n"
    "    @%f32 ld.global.f32 %v, [%addr];\n"
    "    @%f16 ld.global.b16 %half, [%addr];\n"
    "    @%bf16 ld.global.u16 %bf16_bits, [%addr];\n"
    "    @%f16 cvt.f32.f16 %v, %half;\n"
    "    @%bf16 shl.b32 %bf16_bits, %bf16_bits, 16;\n"
    "    @%bf16 mov.b32 %v, %bf16_bits;\n"
    "    div.rn.f32 %v, %v, %scale;\n"
    "    cvt.rni.s32.f32 %q, %v;\n"
    "    max.s32 %q, %q, -127;\n"
    "    min.s32 %q, %q, 127;\n"
    "    cvt.u64.u32 %addr, %col;\n"
    "    add.u64 %addr, %packed, %addr;\n"
    "    st.global.u8 [%addr], %q;\n"
    "    add.u32 %col, %col, 128;\n"
    "    bra W8_QUANT;\n"
    "W8_DONE:\n"
    "    ret;\n"
    "}\n"
    "\n"
    "// Four warps per block. Each warp owns one group and writes contiguous U32 words.\n"
    ".visible .entry quant_pack_w4(\n"
    "    .param .u64 p_w, .param .u64 p_packed, .param .u64 p_scale, .param .u64 p_zero,\n"
    "    .param .u32 p_n, .param .u32 p_k, .param .u32 p_group, .param .u32 p_symmetric,\n"
    "    .param .u32 p_dtype\n"
    ") {\n"
    "    .reg .pred %done, %valid, %leader, %word_leader, %store, %sym, %f32, %bf16, %f16;\n"
    "    .reg .pred %zero_range, %tiny_scale, %finite_span, %large_scale;\n"
    "    .reg .u32 %n, %k, %group, %group_shift, %groups, %symmetric, %dtype, %elem;\n"
    "    .reg .u32 %block, %thread, %lane, %warp, %id, %row, %group_col, %first, %count;\n"
    "    .reg .u32 %col, %step, %chunk, %nibble, %bit_shift, %word, %other_word;\n"
    "    .reg .s32 %q, %zero, %lower, %extreme;\n"
    "    .reg .b16 %half;\n"
    "    .reg .b32 %bf16_bits;\n"
    "    .reg .u64 %w, %packed, %scales, %zeros, %group_start, %offset, %addr;\n"
    "    .reg .f32 %v, %peak_hi, %peak_lo, %other, %span, %scale;\n"
    "\n"
    "    ld.param.u64 %w, [p_w];\n"
    "    ld.param.u64 %packed, [p_packed];\n"
    "    ld.param.u64 %scales, [p_scale];\n"
    "    ld.param.u64 %zeros, [p_zero];\n"
    "    ld.param.u32 %n, [p_n];\n"
    "    ld.param.u32 %k, [p_k];\n"
    "    ld.param.u32 %group, [p_group];\n"
    "    ld.param.u32 %symmetric, [p_symmetric];\n"
    "    ld.param.u32 %dtype, [p_dtype];\n"
    "    mov.u32 %block, %ctaid.x;\n"
    "    mov.u32 %thread, %tid.x;\n"
    "    and.b32 %lane, %thread, 31;\n"
    "    shr.u32 %warp, %thread, 5;\n"
    "    mad.lo.u32 %id, %block, 4, %warp;\n"
    "    bfind.u32 %group_shift, %group;\n"
    "    sub.u32 %groups, %k, 1;\n"
    "    shr.u32 %groups, %groups, %group_shift;\n"
    "    add.u32 %groups, %groups, 1;\n"
    "    div.u32 %row, %id, %groups;\n"
    "    setp.ge.u32 %done, %row, %n;\n"
    "    @%done bra.uni W4_DONE;\n"
    "    mul.lo.u32 %group_col, %row, %groups;\n"
    "    sub.u32 %group_col, %id, %group_col;\n"
    "    shl.b32 %first, %group_col, %group_shift;\n"
    "    sub.u32 %count, %k, %first;\n"
    "    min.u32 %count, %count, %group;\n"
    "\n"
    "    setp.eq.u32 %f32, %dtype, 0;\n"
    "    setp.eq.u32 %bf16, %dtype, 8;\n"
    "    setp.eq.u32 %f16, %dtype, 7;\n"
    "    selp.u32 %elem, 4, 2, %f32;\n"
    "    cvt.u64.u32 %offset, %first;\n"
    "    mad.wide.u32 %group_start, %row, %k, %offset;\n"
    "    shr.u64 %offset, %group_start, 1;\n"
    "    add.u64 %packed, %packed, %offset;\n"
    "    cvt.u64.u32 %offset, %elem;\n"
    "    mad.lo.u64 %w, %group_start, %offset, %w;\n"
    "    mov.f32 %peak_hi, 0f00000000;\n"
    "    mov.f32 %peak_lo, 0f00000000;\n"
    "    mov.u32 %col, %lane;\n"
    "\n"
    "W4_SCAN:\n"
    "    setp.ge.u32 %done, %col, %count;\n"
    "    @%done bra W4_REDUCE;\n"
    "    mad.wide.u32 %addr, %col, %elem, %w;\n"
    "    @%f32 ld.global.f32 %v, [%addr];\n"
    "    @%f16 ld.global.b16 %half, [%addr];\n"
    "    @%bf16 ld.global.u16 %bf16_bits, [%addr];\n"
    "    @%f16 cvt.f32.f16 %v, %half;\n"
    "    @%bf16 shl.b32 %bf16_bits, %bf16_bits, 16;\n"
    "    @%bf16 mov.b32 %v, %bf16_bits;\n"
    "    max.f32 %peak_hi, %peak_hi, %v;\n"
    "    min.f32 %peak_lo, %peak_lo, %v;\n"
    "    add.u32 %col, %col, 32;\n"
    "    bra W4_SCAN;\n"
    "\n"
    "W4_REDUCE:\n"
    "    mov.u32 %step, 16;\n"
    "W4_WARP_MINMAX:\n"
    "    shfl.sync.bfly.b32 %other, %peak_hi, %step, 31, 0xffffffff;\n"
    "    max.f32 %peak_hi, %peak_hi, %other;\n"
    "    shfl.sync.bfly.b32 %other, %peak_lo, %step, 31, 0xffffffff;\n"
    "    min.f32 %peak_lo, %peak_lo, %other;\n"
    "    shr.u32 %step, %step, 1;\n"
    "    setp.ne.u32 %done, %step, 0;\n"
    "    @%done bra.uni W4_WARP_MINMAX;\n"
    "    neg.f32 %peak_lo, %peak_lo;\n"
    "    setp.ne.u32 %sym, %symmetric, 0;\n"
    "    @%sym bra.uni W4_SYMMETRIC;\n"
    "\n"
    "    add.f32 %span, %peak_hi, %peak_lo;\n"
    "    testp.finite.f32 %finite_span, %span;\n"
    "    @!%finite_span bra.uni W4_LARGE_SPAN;\n"
    "    div.rn.f32 %scale, %span, 0f41700000;\n"
    "    bra.uni W4_ASYM_ZERO;\n"
    "W4_LARGE_SPAN:\n"
    "    // Halve both finite extrema before addition if their sum overflows F32.\n"
    "    mul.f32 %other, %peak_hi, 0f3F000000;\n"
    "    fma.rn.f32 %other, %peak_lo, 0f3F000000, %other;\n"
    "    div.rn.f32 %scale, %other, 0f40F00000;\n"
    "W4_ASYM_ZERO:\n"
    "    setp.eq.f32 %zero_range, %span, 0f00000000;\n"
    "    setp.eq.f32 %tiny_scale, %scale, 0f00000000;\n"
    "    @%tiny_scale mov.f32 %scale, 0f00000001;\n"
    "    @%zero_range mov.f32 %scale, 0f3F800000;\n"
    "    div.rn.f32 %v, %peak_lo, %scale;\n"
    "    cvt.rni.s32.f32 %zero, %v;\n"
    "    max.s32 %zero, %zero, 0;\n"
    "    min.s32 %zero, %zero, 15;\n"
    "    mov.s32 %lower, 0;\n"
    "    // Above floor_f32(FLT_MAX / 15), cap for the largest code offset.\n"
    "    setp.gt.f32 %large_scale, %scale, 0f7D888888;\n"
    "    @!%large_scale bra.uni W4_META;\n"
    "    sub.s32 %extreme, 15, %zero;\n"
    "    max.s32 %extreme, %extreme, %zero;\n"
    "    cvt.rn.f32.s32 %other, %extreme;\n"
    "    div.rm.f32 %other, 0f7F7FFFFF, %other;\n"
    "    min.f32 %scale, %scale, %other;\n"
    "    bra.uni W4_META;\n"
    "W4_SYMMETRIC:\n"
    "    max.f32 %span, %peak_hi, %peak_lo;\n"
    "    div.rn.f32 %scale, %span, 0f40E00000;\n"
    "    // floor_f32(FLT_MAX / 7) keeps both extreme codes finite.\n"
    "    min.f32 %scale, %scale, 0f7E124924;\n"
    "    setp.eq.f32 %zero_range, %span, 0f00000000;\n"
    "    setp.eq.f32 %tiny_scale, %scale, 0f00000000;\n"
    "    @%tiny_scale mov.f32 %scale, 0f00000001;\n"
    "    @%zero_range mov.f32 %scale, 0f3F800000;\n"
    "    mov.s32 %zero, 8;\n"
    "    mov.s32 %lower, 1;\n"
    "\n"
    "W4_META:\n"
    "    setp.eq.u32 %leader, %lane, 0;\n"
    "    mad.wide.u32 %addr, %id, 4, %scales;\n"
    "    @%leader st.global.f32 [%addr], %scale;\n"
    "    mad.wide.u32 %addr, %id, 4, %zeros;\n"
    "    cvt.rn.f32.s32 %v, %zero;\n"
    "    @%leader st.global.f32 [%addr], %v;\n"
    "    and.b32 %nibble, %lane, 7;\n"
    "    setp.eq.u32 %word_leader, %nibble, 0;\n"
    "    shl.b32 %bit_shift, %nibble, 2;\n"
    "    mov.u32 %chunk, 0;\n"
    "\n"
    "W4_QUANT:\n"
    "    add.u32 %col, %chunk, %lane;\n"
    "    setp.lt.u32 %valid, %col, %count;\n"
    "    mov.s32 %q, 0;\n"
    "    @!%valid bra W4_WORD;\n"
    "    mad.wide.u32 %addr, %col, %elem, %w;\n"
    "    @%f32 ld.global.f32 %v, [%addr];\n"
    "    @%f16 ld.global.b16 %half, [%addr];\n"
    "    @%bf16 ld.global.u16 %bf16_bits, [%addr];\n"
    "    @%f16 cvt.f32.f16 %v, %half;\n"
    "    @%bf16 shl.b32 %bf16_bits, %bf16_bits, 16;\n"
    "    @%bf16 mov.b32 %v, %bf16_bits;\n"
    "    div.rn.f32 %v, %v, %scale;\n"
    "    cvt.rni.s32.f32 %q, %v;\n"
    "    add.s32 %q, %q, %zero;\n"
    "    max.s32 %q, %q, %lower;\n"
    "    min.s32 %q, %q, 15;\n"
    "W4_WORD:\n"
    "    // Shift nibbles into their positions, then combine each eight-lane set.\n"
    "    shl.b32 %word, %q, %bit_shift;\n"
    "    shfl.sync.bfly.b32 %other_word, %word, 4, 31, 0xffffffff;\n"
    "    or.b32 %word, %word, %other_word;\n"
    "    shfl.sync.bfly.b32 %other_word, %word, 2, 31, 0xffffffff;\n"
    "    or.b32 %word, %word, %other_word;\n"
    "    shfl.sync.bfly.b32 %other_word, %word, 1, 31, 0xffffffff;\n"
    "    or.b32 %word, %word, %other_word;\n"
    "    and.pred %store, %valid, %word_leader;\n"
    "    shr.u32 %col, %col, 1;\n"
    "    cvt.u64.u32 %offset, %col;\n"
    "    add.u64 %addr, %packed, %offset;\n"
    "    @%store st.global.u32 [%addr], %word;\n"
    "    add.u32 %chunk, %chunk, 32;\n"
    "    setp.lt.u32 %done, %chunk, %count;\n"
    "    @%done bra.uni W4_QUANT;\n"
    "W4_DONE:\n"
    "    ret;\n"
    "}\n"

    RT_QUANT_GEMV("quant_w4a16_gemv", "32", "31", "1",
        RT_QUANT_GEMV_W4_META_ROW, RT_QUANT_W4_META_AT("%j"),
        RT_QUANT_GEMV_W4_WORDS,
        RT_QUANT_GEMV_W4_SCALAR)
    RT_QUANT_GEMV("quant_w8a16_gemv", "16", "15", "0",
        "  mad.wide.u32 %g_addr, %col, 4, %scale; ld.global.f32 %scale_value, [%g_addr];\n", "",
        RT_QUANT_GEMV_W8_WORDS,
        RT_QUANT_GEMV_W8_SCALAR)
    RT_QUANT_MMA("quant_w4a16_mma", "1", "80", "1280",
        RT_QUANT_MMA_W4_SETUP, RT_QUANT_MMA_W4_A, RT_QUANT_MMA_W4_META, RT_QUANT_MMA_W4_STAGE)
    RT_QUANT_MMA("quant_w8a16_mma", "0", "144", "2304",
        RT_QUANT_MMA_W8_SETUP, RT_QUANT_MMA_W8_A, RT_QUANT_MMA_W8_META, RT_QUANT_MMA_W8_STAGE)
    RT_QUANT_GEMM("quant_w4a16_gemm", "1", RT_QUANT_GEMM_W4_META, RT_QUANT_GEMM_W4)
    RT_QUANT_GEMM("quant_w8a16_gemm", "0", RT_QUANT_GEMM_W8_META, RT_QUANT_GEMM_W8)
    RT_QUANT_MMA_PTX;

#undef RT_QUANT_F32_AT
#undef RT_QUANT_EPILOGUE
#undef RT_QUANT_LINEAR_PARAMS
#undef RT_QUANT_LINEAR_REGS
#undef RT_QUANT_LINEAR_LOAD_PARAMS
#undef RT_QUANT_SUBWORD
#undef RT_QUANT_GEMV_X4_F32
#undef RT_QUANT_GEMV_X4_F16
#undef RT_QUANT_GEMV_X4_BF16
#undef RT_QUANT_GEMV_DOT
#undef RT_QUANT_W4_SUB_ZERO
#undef RT_QUANT_W4_DOT
#undef RT_QUANT_W8_MUL_SCALE
#undef RT_QUANT_W8_DOT
#undef RT_QUANT_W4_META_AT
#undef RT_QUANT_GEMV_W4_META_ROW
#undef RT_QUANT_GEMV_W4_SCALAR
#undef RT_QUANT_GEMV_W8_SCALAR
#undef RT_QUANT_GEMV_SHUFFLE
#undef RT_QUANT_GEMV_W4_WORDS
#undef RT_QUANT_GEMV_W8_WORDS
#undef RT_QUANT_GEMV_VECTOR
#undef RT_QUANT_GEMV
#undef RT_QUANT_GEMM_W4
#undef RT_QUANT_GEMM_W8
#undef RT_QUANT_GEMM_W4_META
#undef RT_QUANT_GEMM_W8_META
#undef RT_QUANT_GEMM_FMA
#undef RT_QUANT_GEMM_INIT_SUM
#undef RT_QUANT_GEMM_ROW_SUM
#undef RT_QUANT_GEMM_ACCUM
#undef RT_QUANT_GEMM

#undef RT_QUANT_EXACT_DOT
#undef RT_QUANT_TENSOR_EPILOGUE
#undef RT_QUANT_MMA_STAGE_ROW
#undef RT_QUANT_MMA_W4_STAGE
#undef RT_QUANT_MMA_W8_STAGE
#undef RT_QUANT_MMA_W4_PAIR
#undef RT_QUANT_MMA_W8_PAIR
#undef RT_QUANT_MMA_W4_A
#undef RT_QUANT_MMA_W8_A
#undef RT_QUANT_MMA_MARK_UNSAFE
#undef RT_QUANT_MMA_CHECK_ZERO
#undef RT_QUANT_MMA_CHECK_SCALE
#undef RT_QUANT_MMA_W4_META
#undef RT_QUANT_MMA_W8_META
#undef RT_QUANT_MMA_W4_SETUP
#undef RT_QUANT_MMA_W8_SETUP
#undef RT_QUANT_MMA_LOOP
#undef RT_QUANT_MMA_ADD_SPLIT
#undef RT_QUANT_MMA

typedef enum {
    RT_QUANT_PACK_W8, RT_QUANT_PACK_W4,
    RT_QUANT_W8_GEMV, RT_QUANT_W4_GEMV,
    RT_QUANT_W8_GEMM, RT_QUANT_W4_GEMM,
    RT_QUANT_W4_MMA, RT_QUANT_W8_MMA,
    RT_QUANT_NUM_KERNELS
} RtQuantOp;

_Static_assert(RT_QUANT_NUM_KERNELS == sizeof(((CudaApi *)0)->quant_fn) / sizeof(CUfunction),
               "quantized kernel table size mismatch");

static const struct {
    const char *verb;
    const char *entry;
} rt_quant_ops[] = {
    [RT_QUANT_PACK_W8] = { "QUANT_PACK_W8", "quant_pack_w8" },
    [RT_QUANT_PACK_W4] = { "QUANT_PACK_W4", "quant_pack_w4" },
    [RT_QUANT_W8_GEMV] = { "QUANT_W8A16_GEMV", "quant_w8a16_gemv" },
    [RT_QUANT_W4_GEMV] = { "QUANT_W4A16_GEMV", "quant_w4a16_gemv" },
    [RT_QUANT_W8_GEMM] = { "QUANT_W8A16_GEMM", "quant_w8a16_gemm" },
    [RT_QUANT_W4_GEMM] = { "QUANT_W4A16_GEMM", "quant_w4a16_gemm" },
    [RT_QUANT_W4_MMA] = { "QUANT_W4A16_GEMV", "quant_w4a16_mma" },
    [RT_QUANT_W8_MMA] = { "QUANT_W8A16_GEMV", "quant_w8a16_mma" },
};

static bool rt_quant_load(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.quant_mod) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "run QUANT_WARMUP before CUDA Graph capture");
        return false;
    }
    CUmodule mod = NULL;
    CUresult result = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_QUANT_PTX, 0, NULL, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuModuleLoadDataEx(quant) failed: %d", result);
        return false;
    }
    CUfunction fn[RT_QUANT_NUM_KERNELS];
    for (int i = 0; i < RT_QUANT_NUM_KERNELS; ++i) {
        result = st->cu.cuModuleGetFunction(&fn[i], mod, rt_quant_ops[i].entry);
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed: %d", rt_quant_ops[i].entry, result);
            return false;
        }
    }
    /* Resolve every tensor-core GEMM entry now so lazy module loading never
     * happens inside a CUDA Graph capture. Launches look them up by name. */
    CUresult (*set_attr)(CUfunction, int, int) = NULL;
    if (st->cu.dl_handle) {
        void *sym = dlsym(st->cu.dl_handle, "cuFuncSetAttribute");
        memcpy(&set_attr, &sym, sizeof(set_attr));
    }
    for (int i = 0; i < RT_QMMA_COUNT * 2; ++i) {
        CUfunction probe = NULL;
        const char *entry = rt_qmma_specs[i / 2].entry[i % 2];
        uint32_t smem = rt_qmma_specs[i / 2].smem;
        result = st->cu.cuModuleGetFunction(&probe, mod, entry);
        const char *what = "cuModuleGetFunction";
        /* 8 == CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES: opt in above 48 KB. */
        if (result == CUDA_SUCCESS && smem > 49152u) {
            what = "cuFuncSetAttribute";
            result = set_attr ? set_attr(probe, 8, (int)smem) : (CUresult)801; /* CUDA_ERROR_NOT_SUPPORTED */
        }
        if (result != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "%s(%s) failed: %d", what, entry, result);
            return false;
        }
    }
    memcpy(st->cu.quant_fn, fn, sizeof(fn));
    st->cu.quant_mod = mod;
    return true;
}

static int rt_quant_launch(RtState *st, RtQuantOp op, uint32_t gx, uint32_t gy, uint32_t bx,
                           uint32_t smem, void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gx > INT32_MAX) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s grid exceeds CUDA grid limits", rt_quant_ops[op].verb);
        return -1;
    }
    if (!rt_quant_load(st, errcode, errbuf, errsz)) return -1;
    CUresult result = st->cu.cuLaunchKernel(st->cu.quant_fn[op], gx, gy, 1u, bx, 1u, 1u,
                                          smem, st->cu.stream, params, NULL);
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", rt_quant_ops[op].verb, result);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static bool rt_quant_dim(const char *token, uint32_t *dim) {
    uint64_t value;
    if (!rt_parse_u64(token, &value) || value == 0 || value > INT32_MAX) return false;
    *dim = (uint32_t)value;
    return true;
}

static bool rt_quant_extent(const RtSlot *slot, uint64_t items) {
    return slot && slot->is_cuda && slot->dev_ptr && (uint64_t)slot->numel == items;
}

static bool rt_quant_ptr_overlap(CUdeviceptr a0, uint64_t ab, CUdeviceptr b0, uint64_t bb) {
    if (!a0 || !b0 || ab == 0 || bb == 0) return false;
    return (a0 <= b0) ? ((uint64_t)(b0 - a0) < ab) : ((uint64_t)(a0 - b0) < bb);
}

static bool rt_quant_overlap(const RtSlot *a, uint64_t na, const RtSlot *b, uint64_t nb) {
    if (!a || !b || na == 0 || nb == 0) return false;
    return rt_quant_ptr_overlap(a->dev_ptr, na * (uint64_t)rt_dtype_size(a->dtype),
                                b->dev_ptr, nb * (uint64_t)rt_dtype_size(b->dtype));
}

static bool rt_quant_f32_slot(const RtSlot *slot, uint64_t items) {
    return rt_quant_extent(slot, items) && slot->dtype == DT_F32;
}

static bool rt_quant_float_slot(const RtSlot *slot, uint64_t items) {
    return rt_quant_extent(slot, items) &&
        (slot->dtype == DT_F32 || slot->dtype == DT_F16 || slot->dtype == DT_BF16);
}

static bool rt_quant_packed_slot(const RtSlot *slot, uint64_t items, bool w4) {
    return rt_quant_extent(slot, items) &&
        (w4 ? (slot->dtype == DT_I32 || slot->dtype == DT_U32) : slot->dtype == DT_U8);
}

static bool rt_quant_optional(RtState *st, const char *token, uint64_t items, CUdeviceptr *ptr) {
    uint64_t id;
    if (!rt_parse_u64(token, &id)) return false;
    if (id == 0) {
        *ptr = 0;
        return true;
    }
    RtSlot *slot = rt_lookup_handle(st, id);
    if (!rt_quant_f32_slot(slot, items)) return false;
    *ptr = slot->dev_ptr;
    return true;
}

static bool rt_quant_group(const char *token, uint32_t k, uint32_t *group) {
    return (k % 8 == 0) && rt_quant_dim(token, group) && (*group == 32 || *group == 64 || *group == 128);
}

static int rt_quant_pack(RtState *st, RtQuantOp op, char **arg, int count,
                         char *errcode, char *errbuf, size_t errsz) {
    bool w4 = op == RT_QUANT_PACK_W4;
    uint32_t n, k, group = 0, symmetric = 0;
    uint64_t mode;
    int dims = w4 ? 4 : 3;
    if (count != (w4 ? 8 : 5) || !rt_quant_dim(arg[dims], &n) || !rt_quant_dim(arg[dims + 1], &k) ||
        (w4 && (!rt_quant_group(arg[6], k, &group) || !rt_parse_u64(arg[7], &mode) || mode > 1))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s expects W packed scale %s", rt_quant_ops[op].verb,
                 w4 ? "zero N K group(32|64|128) symmetric(0|1), with K divisible by eight" : "N K");
        return -1;
    }
    if (w4) symmetric = (uint32_t)mode;
    uint64_t weights = (uint64_t)n * k;
    uint64_t metadata = w4 ? (uint64_t)n * ((k + group - 1) / group) : n;
    RtSlot *input = rt_ext_slot(st, arg[0]);
    RtSlot *packed = rt_ext_slot(st, arg[1]);
    RtSlot *scale = rt_ext_slot(st, arg[2]);
    RtSlot *zero = w4 ? rt_ext_slot(st, arg[3]) : NULL;
    uint64_t pitems = w4 ? weights / 8 : weights;
    if (!rt_quant_float_slot(input, weights) ||
        !rt_quant_packed_slot(packed, pitems, w4) ||
        !rt_quant_f32_slot(scale, metadata) ||
        rt_quant_overlap(packed, pitems, input, weights) ||
        rt_quant_overlap(scale, metadata, input, weights) ||
        rt_quant_overlap(packed, pitems, scale, metadata) ||
        (w4 && (!rt_quant_f32_slot(zero, metadata) ||
                rt_quant_overlap(zero, metadata, input, weights) ||
                rt_quant_overlap(zero, metadata, packed, pitems) ||
                rt_quant_overlap(zero, metadata, scale, metadata)))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s needs distinct CUDA slots with matching dtype and element counts",
                 rt_quant_ops[op].verb);
        return -1;
    }
    uint32_t dtype = (uint32_t)input->dtype;
    if (!w4) {
        void *params[] = { &input->dev_ptr, &packed->dev_ptr, &scale->dev_ptr, &n, &k, &dtype };
        return rt_quant_launch(st, op, n, 1, 128, 0, params, errcode, errbuf, errsz);
    }
    void *params[] = { &input->dev_ptr, &packed->dev_ptr, &scale->dev_ptr, &zero->dev_ptr,
                       &n, &k, &group, &symmetric, &dtype };
    return rt_quant_launch(st, op, (uint32_t)((metadata + 3) / 4), 1, 128, 0,
                           params, errcode, errbuf, errsz);
}

/* Launches one tensor-core spec. GEMM specs tile M x N by BM x BN; decode specs
 * (threads == 0) tile N by 16 rows and M by BM tokens, splitting K over up to
 * eight warps with at least two 128-K chunks each. Returns 0 when the grid
 * does not fit, leaving the caller's fallback path. */
static int rt_qmma_launch(RtState *st, RtQmmaKernel kid, bool f16, const char *verb, uint32_t m, uint32_t n,
                          uint32_t k, void **params, char *errcode, char *errbuf, size_t errsz) {
    const RtQmmaSpec *spec = &rt_qmma_specs[kid];
    uint32_t threads = spec->threads, smem = spec->smem;
    uint32_t gx = (m - 1u) / spec->bm + 1u, gy = (n - 1u) / spec->bn + 1u;
    if (threads == 0) {
        uint32_t warps = k / 256u;
        warps = warps < 1u ? 1u : (warps > 8u ? 8u : warps);
        threads = 32u * warps;
        smem = warps * (spec->bm / 8u) * 512u;
        uint32_t tmp = gx;
        gx = gy;
        gy = tmp;
    }
    if (gy > 65535u || k % spec->bk != 0) return 0;
    if (!rt_quant_load(st, errcode, errbuf, errsz)) return -1;
    CUfunction fn = NULL;
    CUresult result = st->cu.cuModuleGetFunction(&fn, st->cu.quant_mod, spec->entry[f16 ? 1 : 0]);
    if (result == CUDA_SUCCESS) {
        result = st->cu.cuLaunchKernel(fn, gx, gy, 1u, threads, 1u, 1u, smem, st->cu.stream, params, NULL);
    }
    if (result != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s tensor-core launch failed: %d", verb, result);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Picks the tensor-core kernel for M >= 2 half-precision activations with K a
 * multiple of 32 and 16-byte aligned X and W, or returns RT_QMMA_COUNT. The
 * shape rules come from A100 sweeps over Llama projection shapes: decode
 * sizes stream weights through registers, M <= 32 splits K inside the CTA,
 * mid-size M uses 64 x 32 split-K tiles and prefill-size M uses 128 x 64
 * tiles at three CTAs per SM unless N is too narrow to fill the SMs. */
static RtQmmaKernel rt_qmma_select(bool w4, uint32_t dtype, uint32_t m, uint32_t n, uint32_t k,
                                   uint32_t groups, uint32_t group_shift, CUdeviceptr x, CUdeviceptr w) {
    if ((dtype != DT_BF16 && dtype != DT_F16) || m < 2 || k % 32 != 0 || (x | w) % 16 != 0 ||
        (w4 && (uint64_t)n * groups > UINT32_MAX)) {
        return RT_QMMA_COUNT;
    }
    if (m <= 16 && k % 128 == 0 && (!w4 || group_shift == 7)) {
        if (m <= 8) return w4 ? RT_QMMV_w4_t1 : RT_QMMV_w8_t1;
        return w4 ? RT_QMMV_w4_t2 : RT_QMMV_w8_t2;
    }
    if (w4) {
        if (m <= 32) return RT_QMMA_w4_skinny;
        return m >= 256 && n >= 5120 && k <= 4096 ? RT_QMMA_w4_wide : RT_QMMA_w4_mid;
    }
    if (m <= 32) return n >= 4096 && k % 128 == 0 ? RT_QMMA_w8_m32 : RT_QMMA_w8_skinny;
    return m < 256 || n <= 2048 ? RT_QMMA_w8_mid : RT_QMMA_w8_wide;
}

static int rt_quant_linear(RtState *st, RtQuantOp op, char **arg, int count,
                           char *errcode, char *errbuf, size_t errsz) {
    bool w4 = op == RT_QUANT_W4_GEMV || op == RT_QUANT_W4_GEMM;
    bool gemv = op == RT_QUANT_W4_GEMV || op == RT_QUANT_W8_GEMV;
    uint32_t m, n, k, group = 0, groups = 0, group_shift = 0;
    int out_arg = w4 ? 4 : 3;
    int epilogue = w4 ? 9 : 7;
    if (count != epilogue + 2 || !rt_quant_dim(arg[out_arg + 1], &m) ||
        !rt_quant_dim(arg[out_arg + 2], &n) || !rt_quant_dim(arg[out_arg + 3], &k) ||
        (gemv && m > 8) || (w4 && !rt_quant_group(arg[8], k, &group))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s expects X packed scale %s",
                 rt_quant_ops[op].verb, w4 ? "zero Y M N K group bias residual" : "Y M N K bias residual");
        return -1;
    }
    if (w4) {
        groups = (k + group - 1) / group;
        group_shift = group == 32 ? 5 : (group == 64 ? 6 : 7);
    }
    uint64_t weights = (uint64_t)n * k;
    uint64_t outputs = (uint64_t)m * n;
    uint64_t metadata = w4 ? (uint64_t)n * groups : n;
    RtSlot *x = rt_ext_slot(st, arg[0]);
    RtSlot *packed = rt_ext_slot(st, arg[1]);
    RtSlot *scale = rt_ext_slot(st, arg[2]);
    RtSlot *zero = w4 ? rt_ext_slot(st, arg[3]) : NULL;
    RtSlot *out = rt_ext_slot(st, arg[out_arg]);
    CUdeviceptr bias, residual;
    uint64_t pitems = w4 ? weights / 8 : weights;
    uint64_t out_bytes = outputs * 4u;
    if (!rt_quant_float_slot(x, (uint64_t)m * k) ||
        !rt_quant_packed_slot(packed, pitems, w4) ||
        !rt_quant_f32_slot(scale, metadata) ||
        (w4 && !rt_quant_f32_slot(zero, metadata)) ||
        !rt_quant_f32_slot(out, outputs) ||
        rt_quant_overlap(out, outputs, x, (uint64_t)m * k) ||
        rt_quant_overlap(out, outputs, packed, pitems) ||
        rt_quant_overlap(out, outputs, scale, metadata) ||
        (w4 && rt_quant_overlap(out, outputs, zero, metadata)) ||
        !rt_quant_optional(st, arg[epilogue], n, &bias) ||
        rt_quant_ptr_overlap(out->dev_ptr, out_bytes, bias, (uint64_t)n * 4u) ||
        !rt_quant_optional(st, arg[epilogue + 1], outputs, &residual) ||
        (residual && residual != out->dev_ptr && rt_quant_ptr_overlap(out->dev_ptr, out_bytes, residual, out_bytes))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s needs CUDA slots with matching dtype, element counts, and no output alias except residual",
                 rt_quant_ops[op].verb);
        return -1;
    }
    uint32_t dtype = (uint32_t)x->dtype;
    CUdeviceptr zero_ptr = w4 ? zero->dev_ptr : 0;
    void *params[] = { &x->dev_ptr, &packed->dev_ptr, &scale->dev_ptr, &zero_ptr, &out->dev_ptr,
                       &bias, &residual, &m, &n, &k, &groups, &group_shift, &dtype };
    RtQmmaKernel tc = rt_qmma_select(w4, dtype, m, n, k, groups, group_shift, x->dev_ptr, packed->dev_ptr);
    if (tc != RT_QMMA_COUNT) {
        int launched = rt_qmma_launch(st, tc, dtype == DT_F16, rt_quant_ops[op].verb, m, n, k, params,
                                      errcode, errbuf, errsz);
        if (launched != 0) return launched;
    }
    /* A single token favors vector GEMV. Batch small aligned tiles to share
     * each packed load across activation rows. */
    if (gemv && m > 1 && dtype != DT_F32 && k % 128 == 0 && (!w4 || group == 128)) {
        uint32_t threads = k > 4096 && n <= 4096 ? 256 : 128;
        /* Match the staged sixteen weight rows and four FP32 partials per lane. */
        uint32_t weight_stride = w4 ? 80 : 144;
        uint32_t smem = (threads / 32) * (16 * weight_stride + 512);
        return rt_quant_launch(st, w4 ? RT_QUANT_W4_MMA : RT_QUANT_W8_MMA, (n + 15) / 16,
                               1, threads, smem, params, errcode, errbuf, errsz);
    }
    if (gemv) {
        return rt_quant_launch(st, op, (n + 3) / 4, m, 128, 0, params, errcode, errbuf, errsz);
    }
    uint64_t tiles = (uint64_t)((n + 31) / 32) * ((m + 15) / 16);
    uint32_t grid = tiles > INT32_MAX ? 0 : (uint32_t)tiles;
    return rt_quant_launch(st, op, grid, 1, 256, 0, params, errcode, errbuf, errsz);
}

/* Returns 0 for an unrelated verb, 1 on success, and -1 on an RPC error. */
static int rt_cuda_quant_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "QUANT_", 6) != 0) return 0;
    bool warmup = strcmp(verb, "QUANT_WARMUP") == 0;
    RtQuantOp op = RT_QUANT_NUM_KERNELS;
    if (!warmup) {
        for (int i = 0; i < RT_QUANT_W4_MMA; ++i) {
            if (strcmp(verb, rt_quant_ops[i].verb) == 0) {
                op = (RtQuantOp)i;
                break;
            }
        }
        if (op == RT_QUANT_NUM_KERNELS) return 0;
    }
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "%s requires a CUDA device with sm_80 or later", verb);
        return -1;
    }
    if (warmup) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "QUANT_WARMUP takes no args");
            return -1;
        }
        return rt_quant_load(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (op == RT_QUANT_PACK_W4 || op == RT_QUANT_PACK_W8) {
        return rt_quant_pack(st, op, toks + 3, ntoks - 3, errcode, errbuf, errsz);
    }
    return rt_quant_linear(st, op, toks + 3, ntoks - 3, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_H */
