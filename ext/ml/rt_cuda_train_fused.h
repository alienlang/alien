#ifndef ALIEN_ML_RT_CUDA_TRAIN_FUSED_H
#define ALIEN_ML_RT_CUDA_TRAIN_FUSED_H

/* CUDA_CROSS_ENTROPY_FWD_BWD logits targets loss dlogits scratch N V ignore_index grad_scale [ld]
 *
 * The optional row stride ld defaults to V and may extend to the end of the last tile.
 * Padding is excluded from the loss and counts and is written as zero in dlogits. This lets
 * callers align the head projection's GEMM dimensions without adding any target classes.
 *
 * Read each 1,024-column tile once into registers and reduce it to a (max, sumexp) pair.
 * Merge the pairs with stable max rescaling, then reduce the row losses and valid counts.
 * A second logits read writes final dlogits directly, possibly over logits. Writing final
 * gradients on the first read would require retaining the entire row until its denominator
 * is known. No full-size FP32 log-probability or probability buffer is used.
 *
 * Scratch: 2*N*ceil(V/1024) FP32 tile scalars, 3*N FP32 row scalars, and 1 FP32 reciprocal
 * valid count. All are written before use on the compute stream, including on replay. A
 * target equal to ignore_index masks its entire row, even if it contains NaNs; all ignored
 * yields zero loss and gradient. An invalid non-ignored target yields NaN for that row and
 * loss without an out-of-bounds read. NaN, +inf and all -inf logits poison their valid row.
 */
#define RT_TRAIN_TILE 1024u
#define RT_TRAIN_THREADS 256u
#define TR_ZERO "0f00000000"
#define TR_NINF "0fFF800000"
#define TR_PINF "0f7F800000"
#define TR_NAN  "0f7FC00000"

/* Dtype bits: 0 = bf16 logits, 1 = i64 targets, 2 = bf16 dlogits.
 * Bits 3 and 4 enable packed BF16 pairs for tile reads and gradient writes. */
#define TR_TARGET \
    "  and.b32 %tmp, %dt, 2; setp.ne.u32 %i64, %tmp, 0;\n" \
    "  @%i64 mad.wide.u32 %ta, %row, 8, %targets;\n" \
    "  @%i64 ld.global.s64 %target, [%ta];\n" \
    "  @!%i64 mad.wide.u32 %ta, %row, 4, %targets;\n" \
    "  @!%i64 ld.global.s32 %target32, [%ta]; @!%i64 cvt.s64.s32 %target, %target32;\n" \
    "  setp.eq.s64 %ignored, %target, %ignore;\n"

#define TR_LOGITS_DTYPE \
    "  and.b32 %tmp, %dt, 1; setp.ne.u32 %bf, %tmp, 0; selp.u32 %ls, 1, 2, %bf;\n"

/* Each thread holds four columns from its tile. Predicating the loads makes the
 * last tile safe at arbitrary V and keeps out-of-range lanes at -inf. */
#define TR_LOAD(J, DELTA) \
    "  add.u32 %col, %base, " DELTA "; setp.lt.u32 %ok" J ", %col, %v;\n" \
    "  cvt.u64.u32 %e, %col; mad.wide.u32 %e, %row, %ld, %e;\n" \
    "  shl.b64 %addr, %e, %ls; add.u64 %addr, %addr, %logits;\n" \
    "  mov.f32 %x" J ", " TR_NINF ";\n" \
    "  and.pred %pbf, %ok" J ", %bf; and.pred %pf, %ok" J ", %fb;\n" \
    "  @%pbf ld.global.b16 %bits, [%addr]; @%pbf cvt.f32.bf16 %x" J ", %bits;\n" \
    "  @%pf ld.global.f32 %x" J ", [%addr];\n"

/* With an even physical stride each lane can read two contiguous pairs.
 * For odd logical V the high half of the last pair is padding, not a class. */
#define TR_LOAD_BF16_PAIR(J, K, DELTA) \
    "  add.u32 %col, %base, " DELTA "; setp.lt.u32 %pf, %col, %v;\n" \
    "  cvt.u64.u32 %e, %col; mad.wide.u32 %e, %row, %ld, %e;\n" \
    "  shl.b64 %addr, %e, 1; add.u64 %addr, %addr, %logits;\n" \
    "  mov.f32 %x" J ", " TR_NINF "; mov.f32 %x" K ", " TR_NINF ";\n" \
    "  @%pf ld.global.b32 %packed, [%addr]; @%pf mov.b32 {%bits, %hi}, %packed;\n" \
    "  add.u32 %tmp, %col, 1; setp.lt.u32 %valid_hi, %tmp, %v;\n" \
    "  @%pf cvt.f32.bf16 %x" J ", %bits; @%valid_hi cvt.f32.bf16 %x" K ", %hi;\n"

#define TR_EXP(D, X, M) \
    "  sub.rn.f32 " D ", " X ", " M ";\n" \
    "  mul.rn.f32 " D ", " D ", 0f3FB8AA3B; ex2.approx.f32 " D ", " D ";\n"

#define TR_SHFL(OP, R, OFFSET) \
    "  shfl.sync.bfly.b32 %shuffle, " R ", " OFFSET ", 31, 0xffffffff;\n" \
    "  " OP " " R ", " R ", %shuffle;\n"
#define TR_WARP(OP, R) \
    TR_SHFL(OP, R, "16") TR_SHFL(OP, R, "8") TR_SHFL(OP, R, "4") \
    TR_SHFL(OP, R, "2") TR_SHFL(OP, R, "1")

/* Fixed 256-thread CTA reduction, with a separate array for each use in an entry.
 * Every lane gets the result; .bfly also reproduces it across the active warp. */
#define TR_REDUCE_F32(SH, OP, R, ID, NEUTRAL) \
    TR_WARP(OP, R) \
    "  mov.u32 %sa, " SH "; mad.lo.u32 %sw, %warp, 4, %sa;\n" \
    "  @%first st.shared.f32 [%sw], " R "; bar.sync 0;\n" \
    "  @!%warp0 bra RED_" ID ";\n" \
    "  mad.lo.u32 %sw, %lane, 4, %sa; mov.f32 " R ", " NEUTRAL ";\n" \
    "  setp.lt.u32 %p8, %lane, 8; @%p8 ld.shared.f32 " R ", [%sw];\n" \
    TR_WARP(OP, R) \
    "  @%first st.shared.f32 [%sa], " R ";\n" \
    "RED_" ID ":\n" \
    "  bar.sync 0; ld.shared.f32 " R ", [%sa];\n"
#define TR_REDUCE_REGS \
    "  .reg .b32 %thid, %warp, %lane, %sa, %sw, %shuffle;\n" \
    "  .reg .pred %first, %warp0, %p8;\n"
#define TR_REDUCE_INIT \
    "  mov.u32 %thid, %tid.x; shr.u32 %warp, %thid, 5; and.b32 %lane, %thid, 31;\n" \
    "  setp.eq.u32 %warp0, %warp, 0; setp.eq.u32 %first, %lane, 0;\n"
#define TR_TARGET_REGS \
    "  .reg .pred %i64, %ignored; .reg .s32 %target32;\n" \
    "  .reg .b64 %targets, %ta, %target, %ignore; .reg .b32 %dt, %tmp, %row;\n"
#define TR_TILE_INIT \
    "  mov.u32 %block, %ctaid.x; ld.param.u32 %tiles, [p_tiles];\n" \
    "  div.u32 %row, %block, %tiles; rem.u32 %tile, %block, %tiles;\n" \
    "  ld.param.u32 %v, [p_v]; ld.param.u32 %ld, [p_ld]; ld.param.u32 %dt, [p_dt];\n" \
    "  ld.param.u64 %targets, [p_targets]; ld.param.s64 %ignore, [p_ignore];\n" \
    TR_TARGET

#define TR_TILE_STATS \
    ".visible .entry alien_train_xent_tiles(\n" \
    "  .param .u64 p_logits, .param .u64 p_targets, .param .u64 p_stats,\n" \
    "  .param .u32 p_v, .param .u32 p_ld, .param .u32 p_tiles, .param .u32 p_dt, .param .s64 p_ignore)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .shared .align 4 .b8 s_max[32], s_sum[32];\n" \
    TR_REDUCE_REGS TR_TARGET_REGS \
    "  .reg .b32 %v, %ld, %block, %tile, %tiles, %ls, %base, %col, %packed;\n" \
    "  .reg .pred %tid0, %fb, %bf, %pf, %pbf, %ok<4>, %nonfinite, %pair, %valid_hi;\n" \
    "  .reg .b64 %logits, %stats, %addr, %e; .reg .b16 %bits, %hi;\n" \
    "  .reg .f32 %x<4>, %max, %sum, %part<4>;\n" \
    TR_TILE_INIT TR_REDUCE_INIT \
    "  setp.eq.u32 %tid0, %thid, 0; mov.f32 %max, " TR_NINF "; mov.f32 %sum, " TR_ZERO ";\n" \
    "  @%ignored bra TILE_WRITE;\n" \
    "  ld.param.u64 %logits, [p_logits];\n" \
    "  and.b32 %tmp, %dt, 8; setp.ne.u32 %pair, %tmp, 0; @%pair bra TILE_PAIR;\n" \
    TR_LOGITS_DTYPE \
    "  not.pred %fb, %bf; mad.lo.u32 %base, %tile, 1024, %thid;\n" \
    TR_LOAD("0", "0") TR_LOAD("1", "256") TR_LOAD("2", "512") TR_LOAD("3", "768") \
    "  bra TILE_REDUCE;\n" \
    "TILE_PAIR:\n" \
    "  shl.b32 %base, %thid, 1; mad.lo.u32 %base, %tile, 1024, %base;\n" \
    TR_LOAD_BF16_PAIR("0", "1", "0") TR_LOAD_BF16_PAIR("2", "3", "512") \
    "TILE_REDUCE:\n" \
    "  max.NaN.f32 %max, %x0, %x1; max.NaN.f32 %sum, %x2, %x3; max.NaN.f32 %max, %max, %sum;\n" \
    TR_REDUCE_F32("s_max", "max.NaN.f32", "%max", "TM", TR_NINF) \
    "  mov.f32 %sum, " TR_ZERO ";\n" \
    "  abs.f32 %part0, %max; setp.geu.f32 %nonfinite, %part0, " TR_PINF ";\n" \
    "  @%nonfinite bra TILE_WRITE;\n" \
    TR_EXP("%part0", "%x0", "%max") TR_EXP("%part1", "%x1", "%max") \
    TR_EXP("%part2", "%x2", "%max") TR_EXP("%part3", "%x3", "%max") \
    "  add.rn.f32 %part0, %part0, %part1; add.rn.f32 %part2, %part2, %part3;\n" \
    "  add.rn.f32 %sum, %part0, %part2;\n" \
    TR_REDUCE_F32("s_sum", "add.rn.f32", "%sum", "TS", TR_ZERO) \
    "TILE_WRITE:\n" \
    "  @!%tid0 ret; ld.param.u64 %stats, [p_stats];\n" \
    "  mad.wide.u32 %addr, %block, 8, %stats;\n" \
    "  st.global.f32 [%addr], %max; st.global.f32 [%addr+4], %sum; ret;\n}\n"

/* One CTA per row. One thread per tile up to 256 tiles, then a strided loop.
 * Combine all tile maxima before rescaling their partial sums, so an empty
 * tile (all -inf, sum=0) contributes zero even if other tiles are finite. */
#define TR_ROW_STATS \
    ".visible .entry alien_train_xent_rows(\n" \
    "  .param .u64 p_logits, .param .u64 p_targets, .param .u64 p_stats, .param .u64 p_rows,\n" \
    "  .param .u32 p_v, .param .u32 p_ld, .param .u32 p_tiles, .param .u32 p_dt, .param .s64 p_ignore)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .shared .align 4 .b8 r_max[32], r_sum[32];\n" \
    TR_REDUCE_REGS TR_TARGET_REGS \
    "  .reg .pred %tid0, %bf, %end, %bad, %oob; .reg .b32 %v, %ld, %tile, %tiles, %ls;\n" \
    "  .reg .b64 %logits, %stats, %rows, %addr, %col64, %elem; .reg .b16 %bits;\n" \
    "  .reg .f32 %max, %sum, %x, %s, %loss, %inv;\n" \
    TR_REDUCE_INIT \
    "  mov.u32 %row, %ctaid.x; ld.param.u32 %dt, [p_dt]; ld.param.u32 %v, [p_v];\n" \
    "  ld.param.u64 %targets, [p_targets]; ld.param.s64 %ignore, [p_ignore];\n" \
    TR_TARGET \
    "  setp.eq.u32 %tid0, %thid, 0;\n" \
    "  mov.f32 %loss, " TR_ZERO "; mov.f32 %inv, " TR_ZERO "; mov.f32 %max, " TR_NINF ";\n" \
    "  @%ignored bra ROW_WRITE;\n" \
    "  cvt.u64.u32 %col64, %v; setp.ge.u64 %oob, %target, %col64; @%oob bra ROW_BAD;\n" \
    "  ld.param.u32 %tiles, [p_tiles]; ld.param.u64 %stats, [p_stats];\n" \
    "  mul.wide.u32 %addr, %row, %tiles; shl.b64 %addr, %addr, 3; add.u64 %stats, %stats, %addr;\n" \
    "  mov.u32 %tile, %thid;\n" \
    "ROW_MAX:\n" \
    "  setp.ge.u32 %end, %tile, %tiles; @%end bra ROW_MAX_END;\n" \
    "  mad.wide.u32 %addr, %tile, 8, %stats; ld.global.f32 %x, [%addr];\n" \
    "  max.NaN.f32 %max, %max, %x; add.u32 %tile, %tile, 256; bra ROW_MAX;\n" \
    "ROW_MAX_END:\n" \
    TR_REDUCE_F32("r_max", "max.NaN.f32", "%max", "RM", TR_NINF) \
    "  abs.f32 %x, %max; setp.geu.f32 %bad, %x, " TR_PINF "; @%bad bra ROW_BAD;\n" \
    "  mov.f32 %sum, " TR_ZERO "; mov.u32 %tile, %thid;\n" \
    "ROW_SUM:\n" \
    "  setp.ge.u32 %end, %tile, %tiles; @%end bra ROW_SUM_END;\n" \
    "  mad.wide.u32 %addr, %tile, 8, %stats;\n" \
    "  ld.global.f32 %x, [%addr]; ld.global.f32 %s, [%addr+4];\n" \
    TR_EXP("%x", "%x", "%max") \
    "  fma.rn.f32 %sum, %s, %x, %sum; add.u32 %tile, %tile, 256; bra ROW_SUM;\n" \
    "ROW_SUM_END:\n" \
    TR_REDUCE_F32("r_sum", "add.rn.f32", "%sum", "RS", TR_ZERO) \
    "  @!%tid0 ret; ld.param.u64 %logits, [p_logits];\n" \
    TR_LOGITS_DTYPE \
    "  ld.param.u32 %ld, [p_ld]; mad.wide.u32 %elem, %row, %ld, %target;\n" \
    "  shl.b64 %addr, %elem, %ls; add.u64 %addr, %addr, %logits;\n" \
    "  @%bf ld.global.b16 %bits, [%addr]; @%bf cvt.f32.bf16 %x, %bits; @!%bf ld.global.f32 %x, [%addr];\n" \
    "  sub.rn.f32 %loss, %max, %x; lg2.approx.f32 %s, %sum;\n" \
    "  fma.rn.f32 %loss, %s, 0f3F317218, %loss; rcp.rn.f32 %inv, %sum; bra ROW_WRITE;\n" \
    "ROW_BAD:\n" \
    "  mov.f32 %loss, " TR_NAN "; mov.f32 %inv, " TR_NAN ";\n" \
    "ROW_WRITE:\n" \
    "  @!%tid0 ret; ld.param.u64 %rows, [p_rows]; mad.wide.u32 %addr, %row, 12, %rows;\n" \
    "  st.global.f32 [%addr], %max; st.global.f32 [%addr+4], %inv; st.global.f32 [%addr+8], %loss; ret;\n}\n"

#define TR_SHFL_F64(OFFSET) \
    "  mov.b64 {%lo, %hi}, %sum;\n" \
    "  shfl.sync.bfly.b32 %lo, %lo, " OFFSET ", 31, 0xffffffff;\n" \
    "  shfl.sync.bfly.b32 %hi, %hi, " OFFSET ", 31, 0xffffffff;\n" \
    "  mov.b64 %peer, {%lo, %hi}; add.rn.f64 %sum, %sum, %peer;\n"
#define TR_WARP_F64 TR_SHFL_F64("16") TR_SHFL_F64("8") TR_SHFL_F64("4") TR_SHFL_F64("2") TR_SHFL_F64("1")
#define TR_MEAN \
    ".visible .entry alien_train_xent_mean(\n" \
    "  .param .u64 p_targets, .param .u64 p_rows, .param .u64 p_loss, .param .u64 p_inv,\n" \
    "  .param .u32 p_n, .param .u32 p_dt, .param .s64 p_ignore)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    "  .shared .align 8 .b8 s_acc[64]; .shared .align 4 .b8 s_count[32];\n" \
    TR_REDUCE_REGS TR_TARGET_REGS \
    "  .reg .pred %end, %zero; .reg .b32 %n, %lo, %hi, %count, %ca, %cw;\n" \
    "  .reg .b64 %rows, %addr, %loss, %inv; .reg .f32 %x, %out, %recip;\n" \
    "  .reg .f64 %sum, %peer, %count64, %inv64;\n" \
    TR_REDUCE_INIT \
    "  ld.param.u32 %n, [p_n]; ld.param.u32 %dt, [p_dt]; ld.param.u64 %targets, [p_targets];\n" \
    "  ld.param.s64 %ignore, [p_ignore]; ld.param.u64 %rows, [p_rows];\n" \
    "  mov.u32 %row, %thid; mov.u32 %count, 0; mov.f64 %sum, 0d0000000000000000;\n" \
    "MEAN_LOOP:\n" \
    "  setp.ge.u32 %end, %row, %n; @%end bra MEAN_REDUCE;\n" \
    TR_TARGET \
    "  @!%ignored add.u32 %count, %count, 1;\n" \
    "  mad.wide.u32 %addr, %row, 12, %rows; ld.global.f32 %x, [%addr+8];\n" \
    "  cvt.f64.f32 %peer, %x; add.rn.f64 %sum, %sum, %peer;\n" \
    "  add.u32 %row, %row, 256; bra MEAN_LOOP;\n" \
    "MEAN_REDUCE:\n" \
    TR_WARP_F64 TR_WARP("add.u32", "%count") \
    "  mov.u32 %sa, s_acc; mov.u32 %ca, s_count;\n" \
    "  mad.lo.u32 %sw, %warp, 8, %sa; mad.lo.u32 %cw, %warp, 4, %ca;\n" \
    "  @%first st.shared.f64 [%sw], %sum; @%first st.shared.u32 [%cw], %count; bar.sync 0;\n" \
    "  @!%warp0 ret; setp.lt.u32 %p8, %lane, 8;\n" \
    "  mov.f64 %sum, 0d0000000000000000; mov.u32 %count, 0;\n" \
    "  mad.lo.u32 %sw, %lane, 8, %sa; mad.lo.u32 %cw, %lane, 4, %ca;\n" \
    "  @%p8 ld.shared.f64 %sum, [%sw]; @%p8 ld.shared.u32 %count, [%cw];\n" \
    TR_WARP_F64 TR_WARP("add.u32", "%count") \
    "  @!%first ret; mov.f32 %out, " TR_ZERO "; mov.f32 %recip, " TR_ZERO ";\n" \
    "  setp.eq.u32 %zero, %count, 0; @%zero bra MEAN_WRITE;\n" \
    "  cvt.rn.f64.u32 %count64, %count; rcp.rn.f64 %inv64, %count64;\n" \
    "  mul.rn.f64 %sum, %sum, %inv64; cvt.rn.f32.f64 %out, %sum; cvt.rn.f32.f64 %recip, %inv64;\n" \
    "MEAN_WRITE:\n" \
    "  ld.param.u64 %loss, [p_loss]; ld.param.u64 %inv, [p_inv];\n" \
    "  st.global.f32 [%loss], %out; st.global.f32 [%inv], %recip; ret;\n}\n"

#define TR_GRAD_VALUE(OUT, X) \
    TR_EXP(OUT, X, "%max") \
    "  mul.rn.f32 " OUT ", " OUT ", %inv; setp.eq.u32 %positive, %col, %class;\n" \
    "  @%positive sub.rn.f32 " OUT ", " OUT ", 0f3F800000; mul.rn.f32 " OUT ", " OUT ", %scale;\n"

#define TR_GRAD_ELEM(J, DELTA) \
    "  add.u32 %col, %base, " DELTA "; setp.ge.u32 %end, %col, %ld; @%end bra GRAD_NEXT_" J ";\n" \
    "  cvt.u64.u32 %elem, %col; mad.wide.u32 %elem, %row, %ld, %elem;\n" \
    "  mov.f32 %dx, " TR_ZERO "; setp.ge.or.u32 %pad, %col, %v, %ignored; @%pad bra GRAD_WRITE_" J ";\n" \
    "  shl.b64 %addr, %elem, %ls; add.u64 %addr, %addr, %logits;\n" \
    "  @%bf ld.global.b16 %bits, [%addr]; @%bf cvt.f32.bf16 %x, %bits; @!%bf ld.global.f32 %x, [%addr];\n" \
    TR_GRAD_VALUE("%dx", "%x") \
    "GRAD_WRITE_" J ":\n" \
    "  shl.b64 %addr, %elem, %os; add.u64 %addr, %addr, %grad;\n" \
    "  @%obf cvt.rn.bf16.f32 %bits, %dx; @%obf st.global.b16 [%addr], %bits;\n" \
    "  @!%obf st.global.f32 [%addr], %dx;\n" \
    "GRAD_NEXT_" J ":\n"
/* Pack both stores after reading the pair, including when the slots alias. */
#define TR_GRAD_BF16_PAIR(J, DELTA) \
    "  add.u32 %col, %base, " DELTA "; setp.ge.u32 %end, %col, %ld; @%end bra PAIR_NEXT_" J ";\n" \
    "  cvt.u64.u32 %elem, %col; mad.wide.u32 %elem, %row, %ld, %elem; shl.b64 %elem, %elem, 1;\n" \
    "  mov.b32 %packed, 0; setp.ge.or.u32 %pad, %col, %v, %ignored; @%pad bra PAIR_WRITE_" J ";\n" \
    "  add.u64 %addr, %logits, %elem; ld.global.b32 %packed, [%addr];\n" \
    "  mov.b32 {%bits, %hi}, %packed; cvt.f32.bf16 %x, %bits; cvt.f32.bf16 %y, %hi;\n" \
    TR_GRAD_VALUE("%dx", "%x") \
    "  add.u32 %col, %col, 1;\n" \
    TR_GRAD_VALUE("%dy", "%y") \
    "  setp.ge.u32 %pad, %col, %v; @%pad mov.f32 %dy, " TR_ZERO ";\n" \
    "  cvt.rn.bf16x2.f32 %packed, %dy, %dx;\n" \
    "PAIR_WRITE_" J ":\n" \
    "  add.u64 %addr, %grad, %elem; st.global.b32 [%addr], %packed;\n" \
    "PAIR_NEXT_" J ":\n"

#define TR_GRAD \
    ".visible .entry alien_train_xent_grad(\n" \
    "  .param .u64 p_logits, .param .u64 p_targets, .param .u64 p_rows, .param .u64 p_inv, .param .u64 p_grad,\n" \
    "  .param .u32 p_v, .param .u32 p_ld, .param .u32 p_tiles, .param .u32 p_dt, .param .s64 p_ignore,\n" \
    "  .param .f32 p_scale)\n" \
    ".reqntid 256, 1, 1\n{\n" \
    TR_TARGET_REGS \
    "  .reg .pred %bf, %obf, %end, %positive, %pair, %pad; .reg .b16 %bits, %hi;\n" \
    "  .reg .b32 %ls, %os, %thid, %block, %base, %col, %tile, %class, %tiles, %v, %ld, %packed;\n" \
    "  .reg .b64 %logits, %rows, %grad, %addr, %elem, %ip;\n" \
    "  .reg .f32 %x, %y, %max, %inv, %scale, %dx, %dy, %recip;\n" \
    TR_TILE_INIT TR_LOGITS_DTYPE \
    "  cvt.u32.u64 %class, %target;\n" \
    "  and.b32 %tmp, %dt, 4; setp.ne.u32 %obf, %tmp, 0; selp.u32 %os, 1, 2, %obf;\n" \
    "  ld.param.u64 %logits, [p_logits]; ld.param.u64 %grad, [p_grad];\n" \
    "  mov.u32 %thid, %tid.x;\n" \
    "  @%ignored bra GRAD_ELEMS;\n" \
    "  ld.param.u64 %rows, [p_rows]; mad.wide.u32 %addr, %row, 12, %rows;\n" \
    "  ld.global.f32 %max, [%addr]; ld.global.f32 %inv, [%addr+4];\n" \
    "  ld.param.u64 %ip, [p_inv]; ld.global.f32 %recip, [%ip];\n" \
    "  ld.param.f32 %scale, [p_scale]; mul.rn.f32 %scale, %scale, %recip;\n" \
    "GRAD_ELEMS:\n" \
    "  and.b32 %tmp, %dt, 16; setp.ne.u32 %pair, %tmp, 0; @%pair bra GRAD_PAIRS;\n" \
    "  mad.lo.u32 %base, %tile, 1024, %thid;\n" \
    TR_GRAD_ELEM("0", "0") TR_GRAD_ELEM("1", "256") \
    TR_GRAD_ELEM("2", "512") TR_GRAD_ELEM("3", "768") \
    "  ret;\n" \
    "GRAD_PAIRS:\n" \
    "  shl.b32 %base, %thid, 1; mad.lo.u32 %base, %tile, 1024, %base;\n" \
    TR_GRAD_BF16_PAIR("0", "0") TR_GRAD_BF16_PAIR("1", "512") \
    "  ret;\n}\n"

static const char RT_CUDA_TRAIN_FUSED_PTX[] =
    ".version 7.1\n.target sm_80\n.address_size 64\n" TR_TILE_STATS TR_ROW_STATS TR_MEAN TR_GRAD;

#undef TR_GRAD
#undef TR_GRAD_BF16_PAIR
#undef TR_GRAD_ELEM
#undef TR_GRAD_VALUE
#undef TR_MEAN
#undef TR_WARP_F64
#undef TR_SHFL_F64
#undef TR_ROW_STATS
#undef TR_TILE_STATS
#undef TR_TILE_INIT
#undef TR_TARGET_REGS
#undef TR_REDUCE_INIT
#undef TR_REDUCE_REGS
#undef TR_REDUCE_F32
#undef TR_WARP
#undef TR_SHFL
#undef TR_EXP
#undef TR_LOAD_BF16_PAIR
#undef TR_LOAD
#undef TR_LOGITS_DTYPE
#undef TR_TARGET
#undef TR_ZERO
#undef TR_NINF
#undef TR_PINF
#undef TR_NAN

/* Host code shares pointer parsing, alias checks and capture failure handling
 * with the XFORM kernels (included before this header by the runtime). */
#define TR_ERR(code, ...)                                          \
    do {                                                           \
        if (errcode) snprintf(errcode, 64, "%s", (code));            \
        if (errbuf && errsz) snprintf(errbuf, errsz, __VA_ARGS__);    \
    } while (0)

enum { TR_TILES, TR_ROWS, TR_BATCH_MEAN, TR_WRITE_GRAD, TR_FN_COUNT };
typedef struct {
    CUmodule mod;
    CUfunction fn[TR_FN_COUNT];
} RtTrainFused;

/* Lazy loading must happen outside stream capture. No graph owns the module. */
static bool rt_train_ensure(RtState *st, RtTrainFused *tf, char *errcode, char *errbuf, size_t errsz) {
    static const char *const names[TR_FN_COUNT] = {
        "alien_train_xent_tiles", "alien_train_xent_rows", "alien_train_xent_mean", "alien_train_xent_grad"
    };
    if (tf->mod) return true;
    if (st->cu.is_capturing) {
        TR_ERR("ERR_INVALID_ARG", "training PTX not loaded: warm up CUDA_CROSS_ENTROPY_FWD_BWD before capture");
        return false;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_TRAIN_FUSED_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        TR_ERR("ERR_CUDA", "cuModuleLoadDataEx(train fused) failed: %d", r);
        return false;
    }
    for (int i = 0; i < TR_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&tf->fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            TR_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed: %d", names[i], r);
            return false;
        }
    }
    tf->mod = mod;
    return true;
}

/* An enqueue error after a write invalidates the capture or poisons the eager session. */
static bool rt_train_launch(RtState *st, CUfunction fn, unsigned grid, void **params, bool prior_write,
                            const char *phase, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, grid, 1u, 1u, RT_TRAIN_THREADS, 1u, 1u, 0u,
                                      st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        TR_ERR("ERR_CUDA", "CUDA_CROSS_ENTROPY_FWD_BWD %s launch failed: %d", phase, r);
        return rt_xf_launch_after_write(st, false, prior_write);
    }
    st->cuda_launches++;
    return true;
}

/* Validate aliases and extents before any enqueue; only exact logits/dlogits aliases are safe. */
static bool rt_train_xent_views(const XfArg *a, int n, int64_t nv, int64_t scratch,
                                char *errcode, char *errbuf, size_t errsz) {
    const char *verb = "CUDA_CROSS_ENTROPY_FWD_BWD";
    const XfArg *plain_out[] = {&a[2], &a[4]};
    const XfArg *plain_in[] = {&a[0], &a[1], &a[3]};
    const int64_t out_n[] = {1, scratch}, in_n[] = {nv, n, nv};
    return rt_xf_need(&a[0], true, XF_FLOAT, nv, "logits", errcode, errbuf, errsz) &&
           rt_xf_need(&a[1], true, XF_IDX, n, "targets", errcode, errbuf, errsz) &&
           rt_xf_need(&a[2], true, XF_F32, 1, "loss", errcode, errbuf, errsz) &&
           rt_xf_need(&a[3], false, XF_FLOAT, nv, "dlogits", errcode, errbuf, errsz) &&
           rt_xf_need(&a[4], true, XF_F32, scratch, "scratch", errcode, errbuf, errsz) &&
           rt_xf_check_disjoint(verb, plain_out, out_n, 2, plain_in, in_n, 3, errcode, errbuf, errsz) &&
           rt_xf_check_exact_alias(verb, &a[3], nv, &a[0], nv, true, errcode, errbuf, errsz) &&
           rt_xf_check_exact_alias(verb, &a[3], nv, &a[1], n, false, errcode, errbuf, errsz);
}

/* Launch with caller-owned scratch so the full operation is capturable and stream ordered. */
static bool rt_train_xent(RtState *st, RtTrainFused *tf, char **toks, int ntoks,
                          char *errcode, char *errbuf, size_t errsz) {
    if (ntoks != 12 && ntoks != 13) {
        TR_ERR("ERR_PARSE", "CUDA_CROSS_ENTROPY_FWD_BWD expects 9 args plus optional row stride");
        return false;
    }
    XfArg a[5];
    for (int i = 0; i < 5; ++i)
        if (!rt_xf_arg(st, toks[3 + i], &a[i], errcode, errbuf, errsz)) return false;
    int n, v;
    int64_t ignore;
    double gs;
    if (!rt_xf_int(toks[8], 1, XF_MAX_DIM, &n) || !rt_xf_int(toks[9], 1, XF_MAX_DIM, &v) ||
        !rt_parse_i64(toks[10], &ignore) || !rt_xf_f64(toks[11], &gs) || !isfinite(gs) || fabs(gs) > FLT_MAX) {
        TR_ERR("ERR_PARSE", "CUDA_CROSS_ENTROPY_FWD_BWD: bad N/V/ignore_index/grad_scale");
        return false;
    }
    unsigned tiles = ((unsigned)v + RT_TRAIN_TILE - 1u) / RT_TRAIN_TILE;
    int ld = v;
    if (ntoks == 13 && !rt_xf_int(toks[12], v, (int)(tiles * RT_TRAIN_TILE), &ld)) {
        TR_ERR("ERR_INVALID_ARG", "CUDA_CROSS_ENTROPY_FWD_BWD: stride must be within V and the last tile end");
        return false;
    }
    int64_t blocks = (int64_t)n * tiles;
    if (blocks > INT32_MAX) {
        TR_ERR("ERR_INVALID_ARG", "CUDA_CROSS_ENTROPY_FWD_BWD: tile grid is too large");
        return false;
    }
    int64_t scratch = 2 * blocks + 3 * (int64_t)n + 1;
    if (!rt_train_xent_views(a, n, (int64_t)n * ld, scratch, errcode, errbuf, errsz) ||
        !rt_train_ensure(st, tf, errcode, errbuf, errsz)) return false;
    CUdeviceptr logits = a[0].ptr, targets = a[1].ptr, loss = a[2].ptr, grad = rt_xf_p(&a[3]);
    CUdeviceptr stats = a[4].ptr, rows = stats + (CUdeviceptr)blocks * 8u, inv = rows + (CUdeviceptr)n * 12u;
    int dt = rt_xf_bit(&a[0], 0) | rt_xf_bit(&a[1], 1) | rt_xf_bit(&a[3], 2);
    if ((dt & 1) && !(ld & 1) && !(logits & 3u)) {
        dt |= 8;
        if ((dt & 4) && !(grad & 3u)) dt |= 16;
    }
    float scale = (float)gs;
    void *tile_p[] = {&logits, &targets, &stats, &v, &ld, &tiles, &dt, &ignore};
    void *row_p[] = {&logits, &targets, &stats, &rows, &v, &ld, &tiles, &dt, &ignore};
    void *mean_p[] = {&targets, &rows, &loss, &inv, &n, &dt, &ignore};
    void *grad_p[] = {&logits, &targets, &rows, &inv, &grad, &v, &ld, &tiles, &dt, &ignore, &scale};
    return rt_train_launch(st, tf->fn[TR_TILES], (unsigned)blocks, tile_p, false, "tiles", errcode, errbuf, errsz) &&
           rt_train_launch(st, tf->fn[TR_ROWS], (unsigned)n, row_p, true, "rows", errcode, errbuf, errsz) &&
           rt_train_launch(st, tf->fn[TR_BATCH_MEAN], 1u, mean_p, true, "mean", errcode, errbuf, errsz) &&
           (!grad || rt_train_launch(st, tf->fn[TR_WRITE_GRAD], (unsigned)blocks, grad_p, true,
                                     "dlogits", errcode, errbuf, errsz));
}

#undef TR_ERR

#endif /* ALIEN_ML_RT_CUDA_TRAIN_FUSED_H */
