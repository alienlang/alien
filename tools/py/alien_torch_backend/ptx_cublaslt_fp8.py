"""Generator for ext/ml/rt_cublaslt_fp8.h (cuBLASLt FP8 engine + auxiliary PTX).

Upgrades ext/ml/rt_cublaslt_fp8.h with:
  1. Persistent per-stream & per-CUDA-Graph 32 MiB cuBLASLt workspace management
     (eliminates the Hopper sm_90 WGMMA workspace_size == 0 cliff on both the
     legacy rt_qgemm_fp8.h route and the new general FP8 matmul engine).
  2. Full FP8 matmul API (rt_fp8_lt_gemm_ex):
       - Input dtypes: E4M3 x E4M3 (fwd), E4M3 x E5M2 & E5M2 x E4M3 (bwd dX/dW).
       - Layouts: NT (zero-copy TN cuBLASLt), plus NN / TN / TT via coalesced
         32x32 bank-conflict-free 1-byte FP8 transpose PTX into persistent scratch.
       - Output dtypes: BF16, FP16, F32, E4M3, E5M2 (plus optional beta * C residual).
       - Epilogues: NONE, BIAS, RELU, RELU_BIAS, GELU, GELU_BIAS, SILU, SILU_BIAS
         (native cuBLASLt BIAS/RELU/GELU when supported + single-pass fused PTX
         post-epilogue for SILU, F32 bias, rowwise scaling, and amax).
       - Scaling & amax: tensorwise (native A/B/D_SCALE_POINTER + AMAX_D_POINTER),
         rowwise (native OUTER_VEC_32F on cuBLASLt >= 12.9 or single-pass fused
         PTX post-epilogue), plus optional per-row row_amax_d[M] and scalar amax_d[1].
       - Universal Ampere sm_80 fallback (exact FP8->F32 upcast + real cuBLASLt F32
         with the same 32 MiB persistent workspace + fused post-epilogue) so every
         codepath, workspace lease, transpose, epilogue, and CUDA Graph capture
         runs and verifies live on A100 as well as Ada/Hopper/Blackwell.

Dual auxiliary PTX modules (0 spills / 0 stack on sm_80, sm_89, sm_90):
  - RT_FP8_AUX_SM80_PTX: Ampere sm_80+ with bit-exact software OFP8 codecs.
  - RT_FP8_AUX_SM89_PTX: Ada sm_89 / Hopper sm_90 / Blackwell sm_100 native HW FP8 cvt.
"""

from __future__ import annotations

import os
from typing import List


def _emit_sw_fp8_funcs() -> str:
    """Bit-exact software OFP8 (E4M3FN & E5M2) encode/decode .func helpers for sm_80."""
    return """
.func (.reg .u32 dst) _sw_f32_to_e4m3(.reg .f32 src) {
  .reg .u32 t0, t1, t2, t3, t4;
  .reg .pred p0, p1;
  mov.b32 t0, src;
  and.b32 t1, t0, 0x80000000;
  shr.u32 t1, t1, 24;
  and.b32 t2, t0, 0x7fffffff;
  shr.u32 t3, t2, 23;
  and.b32 t4, t2, 0x007fffff;
  sub.u32 dst, t3, 120;
  shl.b32 dst, dst, 3;
  shr.u32 t0, t4, 20;
  or.b32 dst, dst, t0;
  and.b32 t0, t4, 0x000fffff;
  and.b32 t3, dst, 1;
  add.u32 t0, t0, t3;
  setp.gt.u32 p0, t0, 0x00080000;
  @p0 add.u32 dst, dst, 1;
  setp.lt.u32 p0, t2, 0x3c800000;
  @!p0 bra L_E4_SAT;
  shr.u32 t3, t2, 23;
  setp.lt.u32 p0, t3, 117;
  @p0 mov.u32 dst, 0;
  @p0 bra L_E4_SAT;
  or.b32 t4, t4, 0x00800000;
  sub.u32 t3, 141, t3;
  shr.u32 dst, t4, t3;
  sub.u32 t0, 32, t3;
  shl.b32 t4, t4, t0;
  and.b32 t3, dst, 1;
  setp.gt.u32 p0, t4, 0x80000000;
  @p0 add.u32 dst, dst, 1;
  setp.eq.u32 p0, t4, 0x80000000;
  setp.ne.u32 p1, t3, 0;
  and.pred p0, p0, p1;
  @p0 add.u32 dst, dst, 1;
L_E4_SAT:
  min.u32 dst, dst, 0x7e;
  or.b32 dst, dst, t1;
  setp.gt.u32 p0, t2, 0x7f800000;
  @p0 mov.u32 dst, 0x7f;
  ret;
}

.func (.reg .u32 dst) _sw_f32_to_e5m2(.reg .f32 src) {
  .reg .u32 t0, t1, t2, t3, t4;
  .reg .pred p0, p1;
  mov.b32 t0, src;
  and.b32 t1, t0, 0x80000000;
  shr.u32 t1, t1, 24;
  and.b32 t2, t0, 0x7fffffff;
  shr.u32 t3, t2, 23;
  and.b32 t4, t2, 0x007fffff;
  sub.u32 dst, t3, 112;
  shl.b32 dst, dst, 2;
  shr.u32 t0, t4, 21;
  or.b32 dst, dst, t0;
  and.b32 t0, t4, 0x001fffff;
  and.b32 t3, dst, 1;
  add.u32 t0, t0, t3;
  setp.gt.u32 p0, t0, 0x00100000;
  @p0 add.u32 dst, dst, 1;
  setp.lt.u32 p0, t2, 0x38800000;
  @!p0 bra L_E5_SAT;
  shr.u32 t3, t2, 23;
  setp.lt.u32 p0, t3, 110;
  @p0 mov.u32 dst, 0;
  @p0 bra L_E5_SAT;
  or.b32 t4, t4, 0x00800000;
  sub.u32 t3, 134, t3;
  shr.u32 dst, t4, t3;
  sub.u32 t0, 32, t3;
  shl.b32 t4, t4, t0;
  and.b32 t3, dst, 1;
  setp.gt.u32 p0, t4, 0x80000000;
  @p0 add.u32 dst, dst, 1;
  setp.eq.u32 p0, t4, 0x80000000;
  setp.ne.u32 p1, t3, 0;
  and.pred p0, p0, p1;
  @p0 add.u32 dst, dst, 1;
L_E5_SAT:
  min.u32 dst, dst, 0x7b;
  or.b32 dst, dst, t1;
  setp.gt.u32 p0, t2, 0x7f800000;
  @p0 mov.u32 dst, 0x7f;
  ret;
}

.func (.reg .f32 dst) _sw_e4m3_to_f32(.reg .u32 b) {
  .reg .u32 s, mag, e, m, bits;
  .reg .pred p0, p1;
  and.b32 s, b, 0x80;
  shl.b32 s, s, 24;
  and.b32 mag, b, 0x7f;
  setp.eq.u32 p0, mag, 0;
  @p0 mov.b32 dst, s;
  @p0 ret;
  setp.eq.u32 p0, mag, 0x7f;
  @p0 mov.b32 dst, 0x7fc00000;
  @p0 ret;
  shr.u32 e, mag, 3;
  and.b32 m, mag, 7;
  setp.eq.u32 p1, e, 0;
  @p1 bra L_E4D_SUB;
  add.u32 e, e, 120;
  shl.b32 e, e, 23;
  shl.b32 m, m, 20;
  or.b32 bits, s, e;
  or.b32 bits, bits, m;
  mov.b32 dst, bits;
  ret;
L_E4D_SUB:
  cvt.rn.f32.u32 dst, m;
  mul.f32 dst, dst, 0f3B000000;
  mov.b32 bits, dst;
  or.b32 bits, bits, s;
  mov.b32 dst, bits;
  ret;
}

.func (.reg .f32 dst) _sw_e5m2_to_f32(.reg .u32 b) {
  .reg .u32 sh;
  .reg .b16 h;
  shl.b32 sh, b, 8;
  cvt.u16.u32 h, sh;
  cvt.f32.f16 dst, h;
  ret;
}
"""


def _emit_hw_fp8_funcs() -> str:
    """Native sm_89+ hardware FP8 single-element helpers (inlined by ptxas, 0 stack)."""
    return """
.func (.reg .u32 dst) _sw_f32_to_e4m3(.reg .f32 src) {
  .reg .b16 h;
  .reg .u32 u;
  cvt.rn.satfinite.e4m3x2.f32 h, src, src;
  cvt.u32.u16 u, h;
  and.b32 dst, u, 0xff;
  ret;
}

.func (.reg .u32 dst) _sw_f32_to_e5m2(.reg .f32 src) {
  .reg .b16 h;
  .reg .u32 u;
  cvt.rn.satfinite.e5m2x2.f32 h, src, src;
  cvt.u32.u16 u, h;
  and.b32 dst, u, 0xff;
  ret;
}

.func (.reg .f32 dst) _sw_e4m3_to_f32(.reg .u32 b) {
  .reg .b16 h_in, h0, h1;
  .reg .b32 f16p;
  cvt.u16.u32 h_in, b;
  cvt.rn.f16x2.e4m3x2 f16p, h_in;
  mov.b32 {h0, h1}, f16p;
  cvt.f32.f16 dst, h0;
  ret;
}

.func (.reg .f32 dst) _sw_e5m2_to_f32(.reg .u32 b) {
  .reg .b16 h_in, h0, h1;
  .reg .b32 f16p;
  cvt.u16.u32 h_in, b;
  cvt.rn.f16x2.e5m2x2 f16p, h_in;
  mov.b32 {h0, h1}, f16p;
  cvt.f32.f16 dst, h0;
  ret;
}
"""


def _emit_load_typed_func() -> str:
    """Device helper loading element [idx] of dtype dt in {0=E4M3, 1=E5M2, 2=BF16, 3=FP16, 4=F32} -> f32."""
    return """
.func (.reg .f32 out_f) _fp8_load_elem(.reg .u64 base, .reg .u64 idx, .reg .u32 dt) {
  .reg .u64 addr, off;
  .reg .u32 b, u;
  .reg .b16 h;
  .reg .pred p;
  setp.eq.u32 p, dt, 4;
  @p bra L_LD_F32;
  setp.eq.u32 p, dt, 2;
  @p bra L_LD_BF16;
  setp.eq.u32 p, dt, 3;
  @p bra L_LD_FP16;
  add.u64 addr, base, idx;
  ld.global.u8 b, [addr];
  setp.eq.u32 p, dt, 0;
  @p bra L_LD_E4;
  call (out_f), _sw_e5m2_to_f32, (b);
  ret;
L_LD_E4:
  call (out_f), _sw_e4m3_to_f32, (b);
  ret;
L_LD_BF16:
  shl.b64 off, idx, 1;
  add.u64 addr, base, off;
  ld.global.u16 h, [addr];
  cvt.u32.u16 u, h;
  shl.b32 u, u, 16;
  mov.b32 out_f, u;
  ret;
L_LD_FP16:
  shl.b64 off, idx, 1;
  add.u64 addr, base, off;
  ld.global.b16 h, [addr];
  cvt.f32.f16 out_f, h;
  ret;
L_LD_F32:
  shl.b64 off, idx, 2;
  add.u64 addr, base, off;
  ld.global.f32 out_f, [addr];
  ret;
}
"""


def _emit_store_typed_func() -> str:
    """Device helper storing val (with pre-quant scale sc_d for FP8) to base[idx] of dtype dt."""
    return """
.func _fp8_store_elem(.reg .u64 base, .reg .u64 idx, .reg .u32 dt, .reg .f32 val, .reg .f32 sc_d) {
  .reg .u64 addr, off;
  .reg .u32 b;
  .reg .b16 h;
  .reg .f32 q;
  .reg .pred p;
  setp.eq.u32 p, dt, 4;
  @p bra L_ST_F32;
  setp.eq.u32 p, dt, 2;
  @p bra L_ST_BF16;
  setp.eq.u32 p, dt, 3;
  @p bra L_ST_FP16;
  mul.f32 q, val, sc_d;
  add.u64 addr, base, idx;
  setp.eq.u32 p, dt, 0;
  @p bra L_ST_E4;
  call (b), _sw_f32_to_e5m2, (q);
  st.global.u8 [addr], b;
  ret;
L_ST_E4:
  call (b), _sw_f32_to_e4m3, (q);
  st.global.u8 [addr], b;
  ret;
L_ST_BF16:
  shl.b64 off, idx, 1;
  add.u64 addr, base, off;
  cvt.rn.bf16.f32 h, val;
  st.global.b16 [addr], h;
  ret;
L_ST_FP16:
  shl.b64 off, idx, 1;
  add.u64 addr, base, off;
  cvt.rn.f16.f32 h, val;
  st.global.b16 [addr], h;
  ret;
L_ST_F32:
  shl.b64 off, idx, 2;
  add.u64 addr, base, off;
  st.global.f32 [addr], val;
  ret;
}
"""


def emit_fp8_aux_ptx(arch: str) -> str:
    """Emits the compact zero-spill auxiliary PTX module for rt_cublaslt_fp8.h."""
    if arch not in ("sm_80", "sm_89"):
        raise ValueError(f"Unsupported arch={arch!r}")
    hdr = ".version 8.4\n.target sm_89\n.address_size 64\n" if arch == "sm_89" else ".version 7.8\n.target sm_80\n.address_size 64\n"
    fp8_funcs = _emit_hw_fp8_funcs() if arch == "sm_89" else _emit_sw_fp8_funcs()

    # Kernel 1: alien_fp8_transpose_u8 (32x32 padded shared memory, block 32x8)
    k_transpose = """
.visible .entry alien_fp8_transpose_u8(
    .param .u64 p_src,
    .param .u64 p_dst,
    .param .s64 p_rows,
    .param .s64 p_cols
) {
  .shared .align 16 .b8 tile[1056];
  .reg .u64 src, dst, rows, cols, r, c, off, addr;
  .reg .s64 s_t;
  .reg .u32 tx, ty, bx, by, gdx, gdy, by_lim, bx_lim, j, r32, c32, sm_off, sm_base, val;
  .reg .pred p_r, p_c, p_ok;

  ld.param.u64 src, [p_src];
  ld.param.u64 dst, [p_dst];
  ld.param.s64 s_t, [p_rows];
  max.s64 s_t, s_t, 0;
  mov.b64 rows, s_t;
  ld.param.s64 s_t, [p_cols];
  max.s64 s_t, s_t, 0;
  mov.b64 cols, s_t;

  mov.u32 tx, %tid.x;
  mov.u32 ty, %tid.y;
  mov.u32 gdx, %nctaid.x;
  mov.u32 gdy, %nctaid.y;
  mov.u32 sm_base, tile;

  add.u64 off, rows, 31;
  shr.u64 off, off, 5;
  cvt.u32.u64 by_lim, off;
  add.u64 off, cols, 31;
  shr.u64 off, off, 5;
  cvt.u32.u64 bx_lim, off;

  mov.u32 by, %ctaid.y;
L_TR_BY:
  setp.lt.u32 p_ok, by, by_lim;
  @!p_ok bra L_TR_DONE;
  mov.u32 bx, %ctaid.x;
L_TR_BX:
  setp.lt.u32 p_ok, bx, bx_lim;
  @!p_ok bra L_TR_BY_NEXT;

  mov.u32 j, 0;
L_TR_RD:
  mad.lo.u32 r32, by, 32, ty;
  add.u32 r32, r32, j;
  mad.lo.u32 c32, bx, 32, tx;
  cvt.u64.u32 r, r32;
  cvt.u64.u32 c, c32;
  setp.lt.u64 p_r, r, rows;
  setp.lt.u64 p_c, c, cols;
  and.pred p_ok, p_r, p_c;
  @!p_ok bra L_TR_RD_NEXT;
  mad.lo.u64 off, r, cols, c;
  add.u64 addr, src, off;
  ld.global.u8 val, [addr];
  add.u32 sm_off, ty, j;
  mad.lo.u32 sm_off, sm_off, 33, tx;
  add.u32 sm_off, sm_base, sm_off;
  st.shared.u8 [sm_off], val;
L_TR_RD_NEXT:
  add.u32 j, j, 8;
  setp.lt.u32 p_ok, j, 32;
  @p_ok bra L_TR_RD;

  bar.sync 0;

  mov.u32 j, 0;
L_TR_WR:
  mad.lo.u32 r32, bx, 32, ty;
  add.u32 r32, r32, j;
  mad.lo.u32 c32, by, 32, tx;
  cvt.u64.u32 r, r32;
  cvt.u64.u32 c, c32;
  setp.lt.u64 p_r, r, cols;
  setp.lt.u64 p_c, c, rows;
  and.pred p_ok, p_r, p_c;
  @!p_ok bra L_TR_WR_NEXT;
  add.u32 sm_off, ty, j;
  mad.lo.u32 sm_off, tx, 33, sm_off;
  add.u32 sm_off, sm_base, sm_off;
  ld.shared.u8 val, [sm_off];
  mad.lo.u64 off, r, rows, c;
  add.u64 addr, dst, off;
  st.global.u8 [addr], val;
L_TR_WR_NEXT:
  add.u32 j, j, 8;
  setp.lt.u32 p_ok, j, 32;
  @p_ok bra L_TR_WR;

  bar.sync 0;
  add.u32 bx, bx, gdx;
  bra L_TR_BX;
L_TR_BY_NEXT:
  add.u32 by, by, gdy;
  bra L_TR_BY;
L_TR_DONE:
  ret;
}
"""

    # Kernel 2: alien_fp8_dequant_to_f32 (grid-stride, block 256)
    k_dequant = """
.visible .entry alien_fp8_dequant_to_f32(
    .param .u64 p_src,
    .param .u64 p_dst,
    .param .s64 p_n,
    .param .u32 p_is_e5m2
) {
  .reg .u64 src, dst, n, idx, stride, addr, off;
  .reg .s64 s_t;
  .reg .u32 tx, bx, gdx, is_e5, b;
  .reg .f32 fv;
  .reg .pred p, p_e5;

  ld.param.u64 src, [p_src];
  ld.param.u64 dst, [p_dst];
  ld.param.s64 s_t, [p_n];
  max.s64 s_t, s_t, 0;
  mov.b64 n, s_t;
  ld.param.u32 is_e5, [p_is_e5m2];
  setp.ne.u32 p_e5, is_e5, 0;

  mov.u32 tx, %tid.x;
  mov.u32 bx, %ctaid.x;
  mov.u32 gdx, %nctaid.x;
  cvt.u64.u32 idx, tx;
  mad.wide.u32 idx, bx, 256, idx;
  mul.wide.u32 stride, gdx, 256;

L_DQ_LOOP:
  setp.lt.u64 p, idx, n;
  @!p bra L_DQ_DONE;
  add.u64 addr, src, idx;
  ld.global.u8 b, [addr];
  @p_e5 call (fv), _sw_e5m2_to_f32, (b);
  @!p_e5 call (fv), _sw_e4m3_to_f32, (b);
  shl.b64 off, idx, 2;
  add.u64 addr, dst, off;
  st.global.f32 [addr], fv;
  add.u64 idx, idx, stride;
  bra L_DQ_LOOP;
L_DQ_DONE:
  ret;
}
"""

    # Kernel 3: alien_fp8_post_epilogue (1 CTA per row, 256 threads)
    # flags bitfield:
    #   bits 0..2:   in_dtype   (0=E4M3, 1=E5M2, 2=BF16, 3=FP16, 4=F32)
    #   bits 3..5:   d_dtype    (0=E4M3, 1=E5M2, 2=BF16, 3=FP16, 4=F32)
    #   bits 6..8:   bias_dtype (2=BF16, 3=FP16, 4=F32)
    #   bits 9..11:  epilogue   (0=NONE,1=BIAS,2=RELU,3=RELU_BIAS,4=GELU,5=GELU_BIAS,6=SILU,7=SILU_BIAS)
    #   bits 12..13: scale_mode (0=NONE, 1=TENSOR, 2=ROWWISE)
    #   bit 14:      apply_bias
    #   bit 15:      apply_alpha_beta
    #   bit 16:      has_scale_a
    #   bit 17:      has_scale_b
    #   bit 18:      has_scale_c
    #   bit 19:      has_scale_d
    #   bit 20:      has_amax_d
    #   bit 21:      has_row_amax_d
    #   bit 22:      has_c
    #   bit 23:      write_d
    k_post = """
.visible .entry alien_fp8_post_epilogue(
    .param .u64 p_in,
    .param .u64 p_c,
    .param .u64 p_d,
    .param .u64 p_bias,
    .param .u64 p_sc_a,
    .param .u64 p_sc_b,
    .param .u64 p_sc_c,
    .param .u64 p_sc_d,
    .param .u64 p_amax,
    .param .u64 p_ramax,
    .param .s64 p_m,
    .param .s64 p_n,
    .param .u32 p_flags,
    .param .f32 p_alpha,
    .param .f32 p_beta
) {
  .shared .align 16 .f32 sm_max[8];
  .reg .u64 in_p, c_p, d_p, b_p, sca_p, scb_p, scc_p, scd_p, amax_p, ramax_p;
  .reg .u64 m_dim, n_dim, row, col, row_base, idx, off, addr;
  .reg .s64 s_t;
  .reg .u32 tid, warp, lane, flags, in_dt, d_dt, b_dt, epi, act_kind, sc_mode;
  .reg .u32 tmp_u, sm_addr, amax_u;
  .reg .f32 alpha, beta, row_mul, sc_t, sc_c, sc_d, val, c_val, b_val;
  .reg .f32 loc_amax, f_abs, f_other, u, u2, u3, e_arg, e_val, denom, numer;
  .reg .pred pr_loop, pr_ab, pr_row_scb, pr_has_c, pr_bias, pr_wd, pr_amax, pr_ramax;
  .reg .pred pr_any_amax, pr_t, pr_nan, pr_c_fp8, pr_neg;

  ld.param.u64 in_p,    [p_in];
  ld.param.u64 c_p,     [p_c];
  ld.param.u64 d_p,     [p_d];
  ld.param.u64 b_p,     [p_bias];
  ld.param.u64 sca_p,   [p_sc_a];
  ld.param.u64 scb_p,   [p_sc_b];
  ld.param.u64 scc_p,   [p_sc_c];
  ld.param.u64 scd_p,   [p_sc_d];
  ld.param.u64 amax_p,  [p_amax];
  ld.param.u64 ramax_p, [p_ramax];
  ld.param.s64 s_t,     [p_m];
  max.s64 s_t, s_t, 0;
  mov.b64 m_dim, s_t;
  ld.param.s64 s_t,     [p_n];
  max.s64 s_t, s_t, 0;
  mov.b64 n_dim, s_t;
  ld.param.u32 flags,   [p_flags];
  ld.param.f32 alpha,   [p_alpha];
  ld.param.f32 beta,    [p_beta];

  mov.u32 tid, %tid.x;
  mov.u32 tmp_u, %ctaid.x;
  cvt.u64.u32 row, tmp_u;
  setp.ge.u64 pr_t, row, m_dim;
  @pr_t ret;

  and.b32 in_dt,    flags, 7;
  shr.u32 tmp_u,    flags, 3;
  and.b32 d_dt,     tmp_u, 7;
  shr.u32 tmp_u,    flags, 6;
  and.b32 b_dt,     tmp_u, 7;
  shr.u32 tmp_u,    flags, 9;
  and.b32 epi,      tmp_u, 7;
  shr.u32 act_kind, epi, 1;
  shr.u32 tmp_u,    flags, 12;
  and.b32 sc_mode,  tmp_u, 3;

  and.b32 tmp_u, flags, 0x00004000;
  setp.ne.u32 pr_bias, tmp_u, 0;
  and.b32 tmp_u, flags, 0x00008000;
  setp.ne.u32 pr_ab, tmp_u, 0;
  and.b32 tmp_u, flags, 0x00400000;
  setp.ne.u32 pr_has_c, tmp_u, 0;
  and.b32 tmp_u, flags, 0x00800000;
  setp.ne.u32 pr_wd, tmp_u, 0;
  and.b32 tmp_u, flags, 0x00100000;
  setp.ne.u32 pr_amax, tmp_u, 0;
  and.b32 tmp_u, flags, 0x00200000;
  setp.ne.u32 pr_ramax, tmp_u, 0;
  or.pred pr_any_amax, pr_amax, pr_ramax;

  /* Pre-load row-invariant scale multipliers */
  mov.f32 row_mul, alpha;
  mov.pred pr_row_scb, 0;
  @!pr_ab bra L_POST_SC_DONE;

  and.b32 tmp_u, flags, 0x00010000;
  setp.ne.u32 pr_t, tmp_u, 0;
  @!pr_t bra L_POST_SCB_CHK;
  setp.eq.u32 pr_t, sc_mode, 2;
  @pr_t shl.b64 off, row, 2;
  @!pr_t mov.u64 off, 0;
  add.u64 addr, sca_p, off;
  ld.global.f32 sc_t, [addr];
  mul.f32 row_mul, row_mul, sc_t;

L_POST_SCB_CHK:
  and.b32 tmp_u, flags, 0x00020000;
  setp.ne.u32 pr_t, tmp_u, 0;
  @!pr_t bra L_POST_SC_DONE;
  setp.eq.u32 pr_row_scb, sc_mode, 2;
  @pr_row_scb bra L_POST_SC_DONE;
  ld.global.f32 sc_t, [scb_p];
  mul.f32 row_mul, row_mul, sc_t;

L_POST_SC_DONE:
  mov.f32 sc_c, 1.0;
  and.b32 tmp_u, flags, 0x00040000;
  setp.ne.u32 pr_t, tmp_u, 0;
  setp.lt.u32 pr_c_fp8, d_dt, 2;
  and.pred pr_t, pr_t, pr_c_fp8;
  and.pred pr_t, pr_t, pr_has_c;
  @pr_t ld.global.f32 sc_c, [scc_p];

  mov.f32 sc_d, 1.0;
  and.b32 tmp_u, flags, 0x00080000;
  setp.ne.u32 pr_t, tmp_u, 0;
  and.pred pr_t, pr_t, pr_c_fp8;
  @pr_t ld.global.f32 sc_d, [scd_p];

  mul.lo.u64 row_base, row, n_dim;
  mov.f32 loc_amax, 0.0;
  cvt.u64.u32 col, tid;

L_POST_LOOP:
  setp.lt.u64 pr_loop, col, n_dim;
  @!pr_loop bra L_POST_REDUCE;

  add.u64 idx, row_base, col;
  call (val), _fp8_load_elem, (in_p, idx, in_dt);

  @!pr_ab bra L_POST_NO_AB;
  mul.f32 val, val, row_mul;
  @!pr_row_scb bra L_POST_NO_RSCB;
  shl.b64 off, col, 2;
  add.u64 addr, scb_p, off;
  ld.global.f32 sc_t, [addr];
  mul.f32 val, val, sc_t;
L_POST_NO_RSCB:
  @!pr_has_c bra L_POST_NO_AB;
  call (c_val), _fp8_load_elem, (c_p, idx, d_dt);
  mul.f32 c_val, c_val, sc_c;
  fma.rn.f32 val, beta, c_val, val;
L_POST_NO_AB:

  @!pr_bias bra L_POST_NO_BIAS;
  call (b_val), _fp8_load_elem, (b_p, col, b_dt);
  add.f32 val, val, b_val;
L_POST_NO_BIAS:

  /* Runtime activation: 0=NONE, 1=RELU, 2=GELU(tanh), 3=SILU */
  setp.eq.u32 pr_t, act_kind, 0;
  @pr_t bra L_POST_ACT_DONE;
  setp.eq.u32 pr_t, act_kind, 1;
  @pr_t bra L_POST_RELU;
  setp.eq.u32 pr_t, act_kind, 2;
  @pr_t bra L_POST_GELU;

  /* SILU(x) = x / (1 + exp(-x)), IEEE-safe clamp & NaN-preserving */
  setp.nan.f32 pr_nan, val, val;
  @pr_nan bra L_POST_ACT_DONE;
  mul.f32 e_arg, val, 0fBFB8AA3B;
  max.f32 e_arg, e_arg, 0fC2FC0000;
  min.f32 e_arg, e_arg, 0f42FC0000;
  ex2.approx.ftz.f32 e_val, e_arg;
  add.f32 denom, e_val, 1.0;
  rcp.approx.ftz.f32 denom, denom;
  setp.lt.f32 pr_neg, val, 0fC2B00000;
  mul.f32 val, val, denom;
  @pr_neg mov.f32 val, 0.0;
  bra L_POST_ACT_DONE;

L_POST_RELU:
  setp.lt.f32 pr_neg, val, 0.0;
  @pr_neg mov.f32 val, 0.0;
  bra L_POST_ACT_DONE;

L_POST_GELU:
  /* 0.5 * x * (1 + tanh(0.7978845608 * (x + 0.044715 * x^3))) */
  setp.nan.f32 pr_nan, val, val;
  @pr_nan bra L_POST_ACT_DONE;
  /* Clamp x < -12.0f (0xC1400000) to 0.0f so x = -Inf never forms -Inf * 0 = NaN. */
  setp.lt.f32 pr_neg, val, 0fC1400000;
  @pr_neg mov.f32 val, 0.0;
  @pr_neg bra L_POST_ACT_DONE;
  mul.f32 u2, val, val;
  mul.f32 u3, u2, val;
  fma.rn.f32 u, 0f3D372713, u3, val;
  mul.f32 u, u, 0f3F4C422A;
  abs.f32 e_arg, u;
  /* -2 * |u| * log2(e) = -2.8853900817779268 * |u| = 0fC038AA3B */
  mul.f32 e_arg, e_arg, 0fC038AA3B;
  max.f32 e_arg, e_arg, 0fC2FC0000;
  ex2.approx.ftz.f32 e_val, e_arg;
  /* 1 + tanh(u): if u >= 0 -> 2 / (1 + e), else -> 2*e / (1 + e) */
  add.f32 denom, e_val, 1.0;
  rcp.approx.ftz.f32 denom, denom;
  setp.lt.f32 pr_neg, u, 0.0;
  selp.f32 numer, e_val, 1.0, pr_neg;
  mul.f32 val, val, numer;
  mul.f32 val, val, denom;

L_POST_ACT_DONE:
  @!pr_any_amax bra L_POST_NO_LOC_AMAX;
  abs.f32 f_abs, val;
  max.NaN.f32 loc_amax, loc_amax, f_abs;
L_POST_NO_LOC_AMAX:

  @!pr_wd bra L_POST_NEXT;
  call _fp8_store_elem, (d_p, idx, d_dt, val, sc_d);

L_POST_NEXT:
  add.u64 col, col, 256;
  bra L_POST_LOOP;

L_POST_REDUCE:
  @!pr_any_amax ret;

  /* Warp-level max.NaN.f32 butterfly reduction */
  shfl.sync.bfly.b32 f_other, loc_amax, 16, 31, 0xffffffff;
  max.NaN.f32 loc_amax, loc_amax, f_other;
  shfl.sync.bfly.b32 f_other, loc_amax, 8, 31, 0xffffffff;
  max.NaN.f32 loc_amax, loc_amax, f_other;
  shfl.sync.bfly.b32 f_other, loc_amax, 4, 31, 0xffffffff;
  max.NaN.f32 loc_amax, loc_amax, f_other;
  shfl.sync.bfly.b32 f_other, loc_amax, 2, 31, 0xffffffff;
  max.NaN.f32 loc_amax, loc_amax, f_other;
  shfl.sync.bfly.b32 f_other, loc_amax, 1, 31, 0xffffffff;
  max.NaN.f32 loc_amax, loc_amax, f_other;

  and.b32 lane, tid, 31;
  shr.u32 warp, tid, 5;
  setp.eq.u32 pr_t, lane, 0;
  @!pr_t bra L_POST_WAIT_SM;
  mov.u32 sm_addr, sm_max;
  shl.b32 tmp_u, warp, 2;
  add.u32 sm_addr, sm_addr, tmp_u;
  st.shared.f32 [sm_addr], loc_amax;
L_POST_WAIT_SM:
  bar.sync 0;

  setp.ne.u32 pr_t, tid, 0;
  @pr_t ret;

  mov.u32 sm_addr, sm_max;
  ld.shared.f32 loc_amax, [sm_addr];
  ld.shared.f32 f_other, [sm_addr + 4];
  max.NaN.f32 loc_amax, loc_amax, f_other;
  ld.shared.f32 f_other, [sm_addr + 8];
  max.NaN.f32 loc_amax, loc_amax, f_other;
  ld.shared.f32 f_other, [sm_addr + 12];
  max.NaN.f32 loc_amax, loc_amax, f_other;
  ld.shared.f32 f_other, [sm_addr + 16];
  max.NaN.f32 loc_amax, loc_amax, f_other;
  ld.shared.f32 f_other, [sm_addr + 20];
  max.NaN.f32 loc_amax, loc_amax, f_other;
  ld.shared.f32 f_other, [sm_addr + 24];
  max.NaN.f32 loc_amax, loc_amax, f_other;
  ld.shared.f32 f_other, [sm_addr + 28];
  max.NaN.f32 loc_amax, loc_amax, f_other;

  @!pr_ramax bra L_POST_G_AMAX;
  shl.b64 off, row, 2;
  add.u64 addr, ramax_p, off;
  st.global.f32 [addr], loc_amax;

L_POST_G_AMAX:
  @!pr_amax ret;
  setp.nan.f32 pr_nan, loc_amax, loc_amax;
  mov.b32 amax_u, loc_amax;
  and.b32 amax_u, amax_u, 0x7fffffff;
  @pr_nan mov.u32 amax_u, 0x7fc00000;
  red.global.max.u32 [amax_p], amax_u;
  ret;
}
"""
    return hdr + fp8_funcs + _emit_load_typed_func() + _emit_store_typed_func() + k_transpose + k_dequant + k_post


def _c_escape_ptx(ptx: str, sym: str) -> str:
    lines: List[str] = [f"static const char {sym}[] ="]
    for ln in ptx.splitlines():
        esc = ln.replace("\\", "\\\\").replace('"', '\\"')
        lines.append(f'    "{esc}\\n"')
    lines[-1] += ";"
    return "\n".join(lines) + "\n"


def generate_rt_cublaslt_fp8_h() -> str:
    ptx_sm80 = emit_fp8_aux_ptx("sm_80")
    ptx_sm89 = emit_fp8_aux_ptx("sm_89")
    c_sm80 = _c_escape_ptx(ptx_sm80, "RT_FP8_AUX_SM80_PTX")
    c_sm89 = _c_escape_ptx(ptx_sm89, "RT_FP8_AUX_SM89_PTX")

    return f"""/* Auto-generated by tools/py/alien_torch_backend/ptx_cublaslt_fp8.py -- do not hand-edit.
 *
 * Production cuBLASLt FP8 Engine & Hopper/Ada/Blackwell Workspace Manager:
 *   1. Persistent per-stream & per-CUDA-Graph 32 MiB cuBLASLt workspaces
 *      (fixes the Hopper sm_90 WGMMA workspace_size == 0 cliff on both
 *      rt_qgemm_fp8.h and the full FP8 matmul API).
 *   2. Full FP8 matmul API (rt_fp8_lt_gemm_ex):
 *      - E4M3 x E4M3 (fwd), E4M3 x E5M2 & E5M2 x E4M3 (bwd dX/dW)
 *      - Output dtypes: BF16, FP16, F32, E4M3, E5M2 (+ optional beta * C)
 *      - Epilogues: NONE, BIAS, RELU, RELU_BIAS, GELU, GELU_BIAS, SILU, SILU_BIAS
 *      - Scaling & amax: tensorwise (native A/B/D_SCALE_POINTER + AMAX_D_POINTER),
 *        rowwise (native OUTER_VEC_32F on cuBLASLt >= 12.9 or fused single-pass
 *        PTX post-epilogue), plus optional per-row row_amax_d[M] and scalar amax_d[1].
 *      - Universal Ampere sm_80 fallback (exact FP8->F32 upcast + real cuBLASLt F32
 *        with the same 32 MiB workspace + fused post-epilogue).
 */
#ifndef ALIEN_ML_RT_CUBLASLT_FP8_H
#define ALIEN_ML_RT_CUBLASLT_FP8_H

#include <dlfcn.h>
#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* CUDA 12/13 cuBLASLt FP8 ABI constants (verified against CUDA 12.8 & 13.3 headers). */
#define RT_FP8_CUDA_R_8F_E4M3 ((cudaDataType_t)28)
#define RT_FP8_CUDA_R_8F_E5M2 ((cudaDataType_t)29)

enum {{
    RT_FP8_DESC_A_SCALE_POINTER = 17,
    RT_FP8_DESC_B_SCALE_POINTER = 18,
    RT_FP8_DESC_C_SCALE_POINTER = 19,
    RT_FP8_DESC_D_SCALE_POINTER = 20,
    RT_FP8_DESC_AMAX_D_POINTER  = 21,
    RT_FP8_DESC_FAST_ACCUM      = 25,
    RT_FP8_DESC_BIAS_DATA_TYPE  = 26,
    RT_FP8_DESC_A_SCALE_MODE    = 31,
    RT_FP8_DESC_B_SCALE_MODE    = 32
}};

enum {{
    RT_FP8_LT_SCALE_SCALAR_32F    = 0,
    RT_FP8_LT_SCALE_OUTER_VEC_32F = 3
}};

#define RT_FP8_LT_WORKSPACE_BYTES ((size_t)32 * 1024 * 1024)
#define RT_FP8_LT_CACHE_SIZE      64
#define RT_FP8_LT_MAX_STREAMS     32
#define RT_FP8_LT_MAX_EXT_GRAPHS  16
#define RT_FP8_LT_GRAPH_RESERVES  4
#define RT_FP8_LT_HEURISTIC_MAX   8
#define RT_FP8_LT_OUTER_VEC_VER   120900u

/* =========================================================================
 * Part 1: Upgraded Weight-Only QGEMM cuBLASLt Path (rt_qgemm_fp8.h)
 *
 * Uses the 32 MiB CUDA-Graph-safe workspace (lt->pref + rt_lt_matmul) FIRST
 * so Hopper sm_90 WGMMA FP8 kernels are no longer rejected by workspace_size==0,
 * while also caching a workspace-free fallback (no_workspace_algo) for cold
 * captures. Preserves exact call signatures expected by rt_qgemm_fp8.h.
 * ========================================================================= */

static inline int8_t rt_fp8_fast_accum_default(void) {{
    const char *env = getenv("ALIEN_ML_FP8_FAST_ACCUM");
    return (env && env[0] == '1' && env[1] == '\\0') ? (int8_t)1 : (int8_t)0;
}}

static void rt_fp8_lt_prepare(struct RtCublasLt *lt, RtLtEntry *e, RtLtKey key) {{
    RtLtEntry f = {{.key = key}};
    int32_t trans_t = CUBLAS_OP_T, trans_n = CUBLAS_OP_N;
    int8_t fast_acc = rt_fp8_fast_accum_default();
    RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX];
    RtLtHeuristic h0;
    int count = 0, count0 = 0;
    bool ok_op = false;

    /* Row-major O[M,N] = A[M,K] @ W[N,K]^T is column-major
     * O[N,M] = transpose(W[K,N]) @ A[K,M]. Lt FP8 requires TN. */
    if (lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSA, &trans_t, sizeof(trans_t)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSB, &trans_n, sizeof(trans_n)) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.first, RT_FP8_CUDA_R_8F_E4M3, (uint64_t)key.k, (uint64_t)key.n, key.k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.second, RT_FP8_CUDA_R_8F_E4M3, (uint64_t)key.k, (uint64_t)key.m, key.k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.out, CUDA_R_32F, (uint64_t)key.n, (uint64_t)key.m, key.n) == CUBLAS_STATUS_SUCCESS) {{
        (void)lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fast_acc, sizeof(fast_acc));
        ok_op = true;
    }}

    bool found_primary = false;
    if (ok_op && lt->pref &&
        lt->heuristic(lt->handle, f.op, f.first, f.second, f.out, f.out,
                      lt->pref, RT_FP8_LT_HEURISTIC_MAX, hs, &count) == CUBLAS_STATUS_SUCCESS) {{
        for (int i = 0; i < count; ++i) {{
            if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {{
                f.algo = hs[i].algo;
                f.workspace_size = hs[i].workspace_size;
                found_primary = true;
                break;
            }}
        }}
    }}
    if (ok_op && lt->no_workspace_pref &&
        lt->heuristic(lt->handle, f.op, f.first, f.second, f.out, f.out,
                      lt->no_workspace_pref, 1, &h0, &count0) == CUBLAS_STATUS_SUCCESS &&
        count0 == 1 && h0.state == CUBLAS_STATUS_SUCCESS && h0.workspace_size == 0) {{
        f.no_workspace_algo = h0.algo;
        f.has_no_workspace_algo = true;
        if (!found_primary) {{
            f.algo = h0.algo;
            f.workspace_size = 0;
            found_primary = true;
        }}
    }}
    if (!found_primary) {{
        rt_lt_entry_destroy(lt, &f);
        f = (RtLtEntry){{.key = key}};
    }}
    rt_lt_entry_destroy(lt, e);
    *e = f;
}}

static inline bool rt_fp8_driver_is_capturing(const RtState *st) {{
    if (!st) return false;
    if (st->cu.is_capturing) return true;
    typedef CUresult (*FnCap)(CUstream, int *);
    static FnCap cached_fn = NULL;
    static void *cached_dl = NULL;
    void *dl = st->cu.dl_handle ? st->cu.dl_handle : RTLD_DEFAULT;
    if (dl != cached_dl) {{
        cached_fn = (FnCap)dlsym(dl, "cuStreamIsCapturing");
        cached_dl = dl;
    }}
    if (!cached_fn) return false;
    int cap = 0;
    CUresult cr = cached_fn(st->cu.stream, &cap);
    /* Fail closed on any active/invalidated capture (cap != 0) or driver query error (incl. 906). */
    return cr != CUDA_SUCCESS || cap != 0;
}}

/* Dry plan warm-up populates this cache and pre-allocates graph workspaces;
 * a cold manual or external capture falls back cleanly to PTX or no_workspace_algo. */
static const RtLtEntry *rt_fp8_lt_entry(RtState *st, int64_t m, int64_t n, int64_t k) {{
    struct RtCublasLt *lt = st->cublaslt;
    if (!st->cu.fn_fp8_lt_pack || !lt || !lt->handle || !lt->plain_enabled ||
        (!lt->pref && !lt->no_workspace_pref) ||
        m <= 0 || n <= 0 || k <= 0 ||
        m > INT_MAX || n > INT_MAX || k > INT_MAX || ((m | n) & 15) || (k & 31)) return NULL;
    const char *opt = getenv("ALIEN_ML_FP8_LT");
    if (opt && strcmp(opt, "0") == 0) return NULL;
    bool capturing = rt_fp8_driver_is_capturing(st);
    RtLtKey key = {{.m = (int)m, .n = (int)n, .k = (int)k, .tb = 1,
                    .lda = (int)k, .ldb = (int)k, .ldc = (int)n, .dtype = DT_U8, .ep = RT_LT_NONE}};
    RtLtEntry *old = NULL;
    RtLtEntry *hit = rt_lt_find_entry(lt->plain_entries, lt->n_plain_entries, RT_LT_PLAIN_CACHE_SIZE, key, &old);
    if (!hit) {{
        if (capturing) return NULL;
        if (!old->used) ++lt->n_plain_entries;
        rt_fp8_lt_prepare(lt, old, key);
        hit = old;
    }}
    hit->used = ++lt->plain_clock;
    if (hit->op && hit->workspace_size > 0 && !capturing) {{
        rt_lt_warm_graph_workspace(st);
    }}
    return hit->op ? hit : NULL;
}}

/* Uses persistent per-stream 32 MiB workspace eagerly and a private per-graph
 * 32 MiB workspace lease during capture (rt_lt_matmul internally falls back to
 * e->no_workspace_algo if no graph workspace lease is available; external captures
 * outside st->cu.is_capturing use no_workspace_algo to avoid sharing eager storage). */
static bool rt_fp8_lt_run(RtState *st, const RtLtEntry *e, CUdeviceptr a, CUdeviceptr w, CUdeviceptr c,
                          char *ec, char *eb, size_t ez) {{
    bool ext_cap = !st->cu.is_capturing && rt_fp8_driver_is_capturing(st);
    const RtLtStreamBufs *eager = NULL;
    const RtLtAlgo *algo = &e->algo;
    size_t ws_bytes = e->workspace_size;
    if (ext_cap && ws_bytes > 0) {{
        if (!e->has_no_workspace_algo) {{
            if (ec) strcpy(ec, "ERR_CAPTURE");
            if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 QGEMM requires internal graph lease or workspace-free algo during external capture");
            return false;
        }}
        algo = &e->no_workspace_algo;
        ws_bytes = 0;
    }} else if (ws_bytes > 0 && !st->cu.is_capturing) {{
        char ws_err[256] = {{0}};
        eager = rt_lt_stream_bufs(st, ws_err, sizeof(ws_err));
        if (!eager) {{
            if (!e->has_no_workspace_algo) {{
                if (ec) strcpy(ec, "ERR_CUDA");
                if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 workspace failed: %s", ws_err);
                return false;
            }}
            algo = &e->no_workspace_algo;
            ws_bytes = 0;
        }}
    }}
    RtSlot packed = {{.dev_ptr = a}};
    cublasStatus_t status = rt_lt_matmul(st, eager, e, (const void *)(uintptr_t)w, &packed,
                                         (void *)(uintptr_t)c, algo, ws_bytes);
    if (status != CUBLAS_STATUS_SUCCESS) {{
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 QGEMM launch failed: %d", status);
        return false;
    }}
    st->cublas_calls++;
    return true;
}}

/* =========================================================================
 * Part 2: Embedded Zero-Spill Auxiliary PTX (sm_80 SW OFP8 & sm_89+ HW FP8)
 * ========================================================================= */

{c_sm80}
{c_sm89}

/* =========================================================================
 * Part 3: Full Production FP8 cuBLASLt Engine (RtFp8LtEngine)
 *   - E4M3xE4M3 (fwd), E4M3xE5M2 & E5M2xE4M3 (bwd dX/dW)
 *   - Output dtypes: BF16, FP16, F32, E4M3, E5M2 (+ optional beta * C)
 *   - Epilogues: NONE, BIAS, RELU, RELU_BIAS, GELU, GELU_BIAS, SILU, SILU_BIAS
 *   - Tensorwise & Rowwise scaling + scalar amax_d[1] & per-row row_amax_d[M]
 *   - Persistent per-stream & per-CUDA-Graph 32 MiB workspaces (zero capture allocs)
 * ========================================================================= */

typedef enum {{
    RT_FP8_DT_E4M3 = 0,
    RT_FP8_DT_E5M2 = 1,
    RT_FP8_DT_BF16 = 2,
    RT_FP8_DT_FP16 = 3,
    RT_FP8_DT_F32  = 4
}} RtFp8Dtype;

typedef enum {{
    RT_FP8_EPI_NONE      = 0,
    RT_FP8_EPI_BIAS      = 1,
    RT_FP8_EPI_RELU      = 2,
    RT_FP8_EPI_RELU_BIAS = 3,
    RT_FP8_EPI_GELU      = 4,
    RT_FP8_EPI_GELU_BIAS = 5,
    RT_FP8_EPI_SILU      = 6,
    RT_FP8_EPI_SILU_BIAS = 7
}} RtFp8Epilogue;

typedef enum {{
    RT_FP8_SCALE_NONE    = 0,
    RT_FP8_SCALE_TENSOR  = 1,
    RT_FP8_SCALE_ROWWISE = 2
}} RtFp8ScaleMode;

typedef struct {{
    int64_t m, n, k;
    int trans_a;              /* 0: A[M,K] row-major; 1: A[K,M] row-major */
    int trans_b;              /* 1: B[N,K] row-major (standard NT); 0: B[K,N] row-major */
    RtFp8Dtype a_dtype;       /* E4M3 or E5M2 */
    RtFp8Dtype b_dtype;       /* E4M3 or E5M2 (E5M2 x E5M2 invalid) */
    RtFp8Dtype d_dtype;       /* BF16, FP16, F32, E4M3, or E5M2 */
    RtFp8Dtype bias_dtype;    /* BF16, FP16, or F32 (when epilogue has BIAS) */
    RtFp8Epilogue epilogue;
    RtFp8ScaleMode scale_mode;
    int fast_accum;           /* 1 = Hopper fast_accum; 0 = full FP32 accumulation */
    float alpha;
    float beta;
    CUdeviceptr a_ptr;
    CUdeviceptr b_ptr;
    CUdeviceptr c_ptr;        /* optional residual C[M,N] (same dtype as D; may be 0 if beta==0) */
    CUdeviceptr d_ptr;
    CUdeviceptr bias_ptr;     /* optional bias[N] */
    CUdeviceptr scale_a_ptr;  /* float*[1] (TENSOR) or float*[M] (ROWWISE) or 0 */
    CUdeviceptr scale_b_ptr;  /* float*[1] (TENSOR) or float*[N] (ROWWISE) or 0 */
    CUdeviceptr scale_c_ptr;  /* float*[1] for FP8 C or 0 */
    CUdeviceptr scale_d_ptr;  /* float*[1] inverse scale for FP8 D (D_fp8 = D_f32 * (*scale_d_ptr)) */
    CUdeviceptr amax_d_ptr;   /* optional float*[1] global max(|D_pre_quant|) */
    CUdeviceptr row_amax_d_ptr;/* optional float*[M] per-row max(|D_pre_quant[m,:]|) */
}} RtFp8GemmDesc;

typedef struct {{
    int m, n, k;
    int a_cu_dt, b_cu_dt, c_cu_dt, d_cu_dt, bias_cu_dt;
    uint32_t lt_epilogue;
    int lt_scale_mode;
    int fast_accum;
    uint8_t has_a_sc, has_b_sc, has_c_sc, has_d_sc, has_amax_d, has_bias;
}} RtFp8CacheKey;

typedef struct {{
    uint64_t used;
    RtFp8CacheKey key;
    RtLtOp op;
    RtLtLayout la, lb, lc, ld;
    RtLtAlgo algo, no_ws_algo;
    size_t ws_bytes;
    bool valid, has_no_ws;
}} RtFp8CacheEntry;

typedef struct RtFp8ScratchNode {{
    CUdeviceptr ptr;
    size_t bytes;
    struct RtFp8ScratchNode *prev;
}} RtFp8ScratchNode;

typedef struct {{
    CUstream stream;
    CUdeviceptr workspace;
    RtFp8ScratchNode *scratch;
}} RtFp8StreamSlot;

typedef struct {{
    uint64_t capture_id;
    CUdeviceptr workspace;
    RtFp8ScratchNode *scratch;
}} RtFp8ExtGraphWs;

typedef struct {{
    bool initialized;
    bool has_hw_fp8;
    bool has_native_outer_vec;
    bool has_external_capture;
    int cc_major, cc_minor;
    size_t lt_version;
    CUmodule aux_mod;
    CUfunction fn_transpose_u8;
    CUfunction fn_dequant_f32;
    CUfunction fn_post_epilogue;
    CUresult (*fn_stream_is_capturing)(CUstream, int *);
    CUresult (*fn_stream_get_capture_info_v2)(CUstream, int *, uint64_t *, void *, void *, size_t *);
    CUresult (*fn_memset_d32_async)(CUdeviceptr, unsigned int, size_t, CUstream);
    RtLtPreference fp8_pref;
    RtLtPreference fp8_no_ws_pref;
    RtFp8StreamSlot streams[RT_FP8_LT_MAX_STREAMS];
    int n_streams;
    CUdeviceptr graph_ws[RT_MAX_CGRAPHS];
    RtFp8ScratchNode *graph_scratch[RT_MAX_CGRAPHS];
    RtFp8ExtGraphWs ext_graph_ws[RT_FP8_LT_MAX_EXT_GRAPHS];
    int n_ext_graph_ws;
    CUdeviceptr spare_graph_ws[RT_FP8_LT_GRAPH_RESERVES];
    int n_spare_graph_ws;
    RtFp8ScratchNode *spare_graph_scratch[RT_FP8_LT_GRAPH_RESERVES];
    int n_spare_graph_scratch;
    RtFp8ScratchNode *plan_scratch;
    RtFp8ScratchNode *retired_scratch;
    RtFp8CacheEntry cache[RT_FP8_LT_CACHE_SIZE];
    uint64_t cache_clock;
    /* Telemetry */
    uint64_t calls_native_lt;
    uint64_t calls_native_lt_post;
    uint64_t calls_f32_fallback;
    uint64_t calls_transposes;
    uint64_t cache_hits;
    uint64_t cache_misses;
}} RtFp8LtEngine;

static inline cudaDataType_t rt_fp8_to_cuda_dt(RtFp8Dtype dt) {{
    switch (dt) {{
        case RT_FP8_DT_E4M3: return RT_FP8_CUDA_R_8F_E4M3;
        case RT_FP8_DT_E5M2: return RT_FP8_CUDA_R_8F_E5M2;
        case RT_FP8_DT_BF16: return CUDA_R_16BF;
        case RT_FP8_DT_FP16: return CUDA_R_16F;
        case RT_FP8_DT_F32:  return CUDA_R_32F;
        default:             return CUDA_R_32F;
    }}
}}

static inline size_t rt_fp8_elem_bytes(RtFp8Dtype dt) {{
    switch (dt) {{
        case RT_FP8_DT_E4M3:
        case RT_FP8_DT_E5M2: return 1;
        case RT_FP8_DT_BF16:
        case RT_FP8_DT_FP16: return 2;
        case RT_FP8_DT_F32:  return 4;
        default:             return 0;
    }}
}}

static inline bool rt_fp8_is_fp8_dt(RtFp8Dtype dt) {{
    return dt == RT_FP8_DT_E4M3 || dt == RT_FP8_DT_E5M2;
}}

static inline bool rt_fp8_epi_has_bias(RtFp8Epilogue ep) {{
    return ep == RT_FP8_EPI_BIAS || ep == RT_FP8_EPI_RELU_BIAS ||
           ep == RT_FP8_EPI_GELU_BIAS || ep == RT_FP8_EPI_SILU_BIAS;
}}

static inline bool rt_fp8_epi_has_silu(RtFp8Epilogue ep) {{
    return ep == RT_FP8_EPI_SILU || ep == RT_FP8_EPI_SILU_BIAS;
}}

static inline uint32_t rt_fp8_to_lt_epilogue(RtFp8Epilogue ep) {{
    switch (ep) {{
        case RT_FP8_EPI_NONE:      return (uint32_t)RT_LT_NONE;
        case RT_FP8_EPI_BIAS:      return (uint32_t)RT_LT_BIAS;
        case RT_FP8_EPI_RELU:      return (uint32_t)RT_LT_RELU;
        case RT_FP8_EPI_RELU_BIAS: return (uint32_t)RT_LT_RELU_BIAS;
        case RT_FP8_EPI_GELU:      return (uint32_t)RT_LT_GELU;
        case RT_FP8_EPI_GELU_BIAS: return (uint32_t)RT_LT_GELU_BIAS;
        case RT_FP8_EPI_SILU:      return (uint32_t)RT_LT_NONE;
        case RT_FP8_EPI_SILU_BIAS: return (uint32_t)RT_LT_BIAS;
        default:                   return (uint32_t)RT_LT_NONE;
    }}
}}

static inline void rt_fp8_set_err(char *ec, char *eb, size_t ez, const char *code, const char *msg) {{
    if (ec && code) strcpy(ec, code);
    if (eb && ez && msg) snprintf(eb, ez, "%s", msg);
}}

static inline bool rt_fp8_get_capture_state(const RtState *st, const RtFp8LtEngine *eng, CUstream stream,
                                            uint64_t *ext_capture_id_out) {{
    if (ext_capture_id_out) *ext_capture_id_out = 0;
    if (st->cu.is_capturing) return true;
    /* Fail closed on ANY active/invalidated capture (cap != 0) or non-success query (incl. 906).
     * Only export ext_capture_id when cap == 1 (ACTIVE) so invalidated captures never lease slots. */
    if (eng && eng->fn_stream_get_capture_info_v2) {{
        int cap = 0;
        uint64_t cid = 0;
        CUresult cr = eng->fn_stream_get_capture_info_v2(stream, &cap, &cid, NULL, NULL, NULL);
        if (cr != CUDA_SUCCESS) return true;
        if (cap != 0) {{
            if (cap == 1 && ext_capture_id_out) *ext_capture_id_out = cid;
            return true;
        }}
        return false;
    }}
    if (eng && eng->fn_stream_is_capturing) {{
        int cap = 0;
        CUresult cr = eng->fn_stream_is_capturing(stream, &cap);
        if (cr != CUDA_SUCCESS || cap != 0) return true;
    }}
    return false;
}}

static inline bool rt_fp8_is_stream_capturing(const RtState *st, const RtFp8LtEngine *eng, CUstream stream) {{
    return rt_fp8_get_capture_state(st, eng, stream, NULL);
}}

static inline void rt_fp8_cache_entry_destroy(struct RtCublasLt *lt, RtFp8CacheEntry *e) {{
    if (!lt) return;
    if (e->ld) lt->layout_destroy(e->ld);
    if (e->lc) lt->layout_destroy(e->lc);
    if (e->lb) lt->layout_destroy(e->lb);
    if (e->la) lt->layout_destroy(e->la);
    if (e->op) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}}

static inline void rt_fp8_free_scratch_list(RtState *st, RtFp8ScratchNode *head) {{
    while (head) {{
        RtFp8ScratchNode *prev = head->prev;
        if (head->ptr) st->cu.cuMemFree_v2(head->ptr);
        free(head);
        head = prev;
    }}
}}

static inline void rt_fp8_free_host_scratch_list(RtFp8ScratchNode *head) {{
    while (head) {{
        RtFp8ScratchNode *prev = head->prev;
        free(head);
        head = prev;
    }}
}}

/* Frees host-side wrapper nodes without touching CUDA driver state (for abandoned/poisoned sessions). */
static inline void rt_fp8_lt_engine_abandon_host(RtFp8LtEngine *eng) {{
    if (!eng) return;
    for (int i = 0; i < eng->n_streams; ++i) {{
        rt_fp8_free_host_scratch_list(eng->streams[i].scratch);
    }}
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i) {{
        rt_fp8_free_host_scratch_list(eng->graph_scratch[i]);
    }}
    for (int i = 0; i < eng->n_ext_graph_ws; ++i) {{
        rt_fp8_free_host_scratch_list(eng->ext_graph_ws[i].scratch);
    }}
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {{
        rt_fp8_free_host_scratch_list(eng->spare_graph_scratch[i]);
    }}
    rt_fp8_free_host_scratch_list(eng->plan_scratch);
    rt_fp8_free_host_scratch_list(eng->retired_scratch);
    memset(eng, 0, sizeof(*eng));
}}

/* Releases engine-owned cuBLASLt cache/prefs, workspaces, scratch, and auxiliary PTX module.
 * Leaves st->cublaslt lifecycle to rt_cuda_shutdown (which runs after all graphs are destroyed). */
static inline void rt_fp8_lt_engine_free(RtState *st, RtFp8LtEngine *eng) {{
    if (!st || !eng) return;
    struct RtCublasLt *lt = st->cublaslt;
    if (lt && lt->handle) {{
        for (int i = 0; i < RT_FP8_LT_CACHE_SIZE; ++i) {{
            rt_fp8_cache_entry_destroy(lt, &eng->cache[i]);
        }}
        if (eng->fp8_pref) lt->pref_destroy(eng->fp8_pref);
        if (eng->fp8_no_ws_pref) lt->pref_destroy(eng->fp8_no_ws_pref);
    }}
    for (int i = 0; i < eng->n_streams; ++i) {{
        if (eng->streams[i].workspace) st->cu.cuMemFree_v2(eng->streams[i].workspace);
        rt_fp8_free_scratch_list(st, eng->streams[i].scratch);
    }}
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i) {{
        if (eng->graph_ws[i]) st->cu.cuMemFree_v2(eng->graph_ws[i]);
        rt_fp8_free_scratch_list(st, eng->graph_scratch[i]);
    }}
    for (int i = 0; i < eng->n_ext_graph_ws; ++i) {{
        if (eng->ext_graph_ws[i].workspace) st->cu.cuMemFree_v2(eng->ext_graph_ws[i].workspace);
        rt_fp8_free_scratch_list(st, eng->ext_graph_ws[i].scratch);
    }}
    for (int i = 0; i < eng->n_spare_graph_ws; ++i) {{
        if (eng->spare_graph_ws[i]) st->cu.cuMemFree_v2(eng->spare_graph_ws[i]);
    }}
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {{
        rt_fp8_free_scratch_list(st, eng->spare_graph_scratch[i]);
    }}
    rt_fp8_free_scratch_list(st, eng->plan_scratch);
    rt_fp8_free_scratch_list(st, eng->retired_scratch);
    if (eng->aux_mod && st->cu.cuModuleUnload) st->cu.cuModuleUnload(eng->aux_mod);
    memset(eng, 0, sizeof(*eng));
}}

static inline bool rt_fp8_lt_engine_init(RtState *st, RtFp8LtEngine *eng, char *errbuf, size_t errsz) {{
    if (!st || !eng) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: NULL state/engine");
        return false;
    }}
    if (eng->initialized) return true;
    memset(eng, 0, sizeof(*eng));

    /* Never overwrite an existing st->cublaslt (classic cuBLAS uses it for graph workspaces even
     * when libcublasLt is absent and handle == NULL). */
    if (!st->cublaslt) {{
        if (!rt_cublaslt_init(st, errbuf, errsz)) return false;
    }}
    if (!st->cublaslt || !st->cublaslt->handle) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: libcublasLt unavailable");
        return false;
    }}
    struct RtCublasLt *lt = st->cublaslt;

    /* Query libcublasLt version for native OUTER_VEC_32F (>= 12.9) detection. */
    typedef size_t (*FnLtVer)(void);
    FnLtVer fn_ver = (FnLtVer)dlsym(lt->lib, "cublasLtGetVersion");
    eng->lt_version = fn_ver ? fn_ver() : 0;

    /* Query CUDA compute capability (prefer live driver query, fall back to 8.0). */
    int maj = 8, min_cc = 0;
    void *dl_cu = st->cu.dl_handle ? st->cu.dl_handle : RTLD_DEFAULT;
    if (dl_cu) {{
        typedef CUresult (*FnDevAttr)(int *, int, CUdevice);
        typedef CUresult (*FnCtxDev)(CUdevice *);
        FnDevAttr fn_attr = (FnDevAttr)dlsym(dl_cu, "cuDeviceGetAttribute");
        FnCtxDev fn_dev = (FnCtxDev)dlsym(dl_cu, "cuCtxGetDevice");
        CUdevice dev = st->cu.dev;
        if (fn_attr && (!fn_dev || fn_dev(&dev) == CUDA_SUCCESS)) {{
            int a = 0, b = 0;
            if (fn_attr(&a, 75, dev) == CUDA_SUCCESS && fn_attr(&b, 76, dev) == CUDA_SUCCESS) {{
                maj = a;
                min_cc = b;
            }}
        }}
        eng->fn_stream_is_capturing = (CUresult (*)(CUstream, int *))dlsym(dl_cu, "cuStreamIsCapturing");
        eng->fn_stream_get_capture_info_v2 =
            (CUresult (*)(CUstream, int *, uint64_t *, void *, void *, size_t *))
            dlsym(dl_cu, "cuStreamGetCaptureInfo_v2");
        eng->fn_memset_d32_async = (CUresult (*)(CUdeviceptr, unsigned int, size_t, CUstream))
            dlsym(dl_cu, "cuMemsetD32Async");
    }}
    eng->cc_major = maj;
    eng->cc_minor = min_cc;
    const char *force_fb = getenv("ALIEN_ML_FP8_LT_FORCE_FALLBACK");
    bool fb_forced = (force_fb && force_fb[0] == '1' && force_fb[1] == '\\0');
    eng->has_hw_fp8 = !fb_forced && ((maj > 8) || (maj == 8 && min_cc >= 9));
    eng->has_native_outer_vec = eng->has_hw_fp8 && (eng->lt_version >= RT_FP8_LT_OUTER_VEC_VER);

    /* Create dedicated 32 MiB workspace & 0-workspace preferences allowing ALL reduction schemes. */
    const uint64_t ws_max = RT_FP8_LT_WORKSPACE_BYTES, ws_zero = 0;
    const uint32_t red_all = RT_LT_RED_ALL;
    if (lt->pref_create(&eng->fp8_pref) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_set(eng->fp8_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_max, sizeof(ws_max)) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_set(eng->fp8_pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &red_all, sizeof(red_all)) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_create(&eng->fp8_no_ws_pref) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_set(eng->fp8_no_ws_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_zero, sizeof(ws_zero)) != CUBLAS_STATUS_SUCCESS) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: failed creating cuBLASLt preferences");
        rt_fp8_lt_engine_free(st, eng);
        return false;
    }}

    /* Load zero-spill auxiliary PTX module (sm_89+ HW FP8 cvt, fallback to sm_80 SW OFP8). */
    const char *ptx = eng->has_hw_fp8 ? RT_FP8_AUX_SM89_PTX : RT_FP8_AUX_SM80_PTX;
    if (st->cu.cuModuleLoadDataEx(&eng->aux_mod, ptx, 0, NULL, NULL) != CUDA_SUCCESS || !eng->aux_mod) {{
        if (eng->has_hw_fp8) {{
            if (st->cu.cuModuleLoadDataEx(&eng->aux_mod, RT_FP8_AUX_SM80_PTX, 0, NULL, NULL) != CUDA_SUCCESS ||
                !eng->aux_mod) {{
                if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: failed loading auxiliary PTX");
                rt_fp8_lt_engine_free(st, eng);
                return false;
            }}
        }} else {{
            if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: failed loading sm_80 auxiliary PTX");
            rt_fp8_lt_engine_free(st, eng);
            return false;
        }}
    }}
    if (st->cu.cuModuleGetFunction(&eng->fn_transpose_u8, eng->aux_mod, "alien_fp8_transpose_u8") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&eng->fn_dequant_f32, eng->aux_mod, "alien_fp8_dequant_to_f32") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&eng->fn_post_epilogue, eng->aux_mod, "alien_fp8_post_epilogue") != CUDA_SUCCESS) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: missing auxiliary PTX kernel entry");
        rt_fp8_lt_engine_free(st, eng);
        return false;
    }}

    eng->initialized = true;
    return true;
}}

static inline RtFp8ScratchNode *rt_fp8_alloc_scratch_node(RtState *st, size_t needed,
                                                          char *errbuf, size_t errsz) {{
    size_t cap = (size_t)65536;
    while (cap < needed) {{
        if (cap > SIZE_MAX / 2) {{ cap = needed; break; }}
        cap *= 2;
    }}
    RtFp8ScratchNode *node = (RtFp8ScratchNode *)calloc(1, sizeof(*node));
    if (!node) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 scratch host OOM");
        return NULL;
    }}
    CUresult cr = st->cu.cuMemAlloc_v2(&node->ptr, cap);
    if (cr != CUDA_SUCCESS || !node->ptr) {{
        free(node);
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 scratch alloc (%zu B) failed: CUresult=%d", cap, (int)cr);
        return NULL;
    }}
    st->cuda_allocs++;
    node->bytes = cap;
    return node;
}}

static inline RtFp8ExtGraphWs *rt_fp8_find_or_add_ext_graph(RtFp8LtEngine *eng, uint64_t capture_id) {{
    if (capture_id == 0) return NULL;
    eng->has_external_capture = true;
    for (int i = 0; i < eng->n_ext_graph_ws; ++i) {{
        if (eng->ext_graph_ws[i].capture_id == capture_id) return &eng->ext_graph_ws[i];
    }}
    if (eng->n_ext_graph_ws >= RT_FP8_LT_MAX_EXT_GRAPHS) return NULL;
    RtFp8ExtGraphWs *g = &eng->ext_graph_ws[eng->n_ext_graph_ws++];
    memset(g, 0, sizeof(*g));
    g->capture_id = capture_id;
    return g;
}}

static inline RtFp8ScratchNode *rt_fp8_pop_spare_scratch(RtFp8LtEngine *eng, size_t needed) {{
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {{
        if (eng->spare_graph_scratch[i] && eng->spare_graph_scratch[i]->bytes >= needed) {{
            RtFp8ScratchNode *n = eng->spare_graph_scratch[i];
            eng->spare_graph_scratch[i] = eng->spare_graph_scratch[--eng->n_spare_graph_scratch];
            eng->spare_graph_scratch[eng->n_spare_graph_scratch] = NULL;
            return n;
        }}
    }}
    return NULL;
}}

/* STREAM_FREE hook (called after stream synchronization): detaches and releases the stream's
 * eager 32 MiB workspace and scratch so freed streams never exhaust the 32-slot table or leak. */
static inline void rt_fp8_lt_on_stream_free(RtState *st, RtFp8LtEngine *eng, CUstream stream) {{
    if (!st || !eng || !eng->initialized) return;
    if (!rt_lt_graphs_live(st) && !eng->has_external_capture && eng->retired_scratch) {{
        rt_fp8_free_scratch_list(st, eng->retired_scratch);
        eng->retired_scratch = NULL;
    }}
    for (int i = 0; i < eng->n_streams; ++i) {{
        if (eng->streams[i].stream != stream) continue;
        CUdeviceptr ws = eng->streams[i].workspace;
        RtFp8ScratchNode *scr = eng->streams[i].scratch;
        eng->streams[i] = eng->streams[--eng->n_streams];
        memset(&eng->streams[eng->n_streams], 0, sizeof(eng->streams[0]));
        /* Captured graphs never alias eager stream workspace or scratch, so synced stream buffers free safely. */
        if (ws && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(ws);
        rt_fp8_free_scratch_list(st, scr);
        return;
    }}
}}

static inline RtFp8StreamSlot *rt_fp8_get_stream_slot(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                      bool capturing, char *errbuf, size_t errsz) {{
    for (int i = 0; i < eng->n_streams; ++i) {{
        if (eng->streams[i].stream == stream) return &eng->streams[i];
    }}
    if (capturing) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt stream workspace cold during CUDA Graph capture; call warmup_stream first");
        return NULL;
    }}
    if (eng->n_streams >= RT_FP8_LT_MAX_STREAMS) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt stream table full (%d)", RT_FP8_LT_MAX_STREAMS);
        return NULL;
    }}
    CUdeviceptr ws = 0;
    CUresult cr = st->cu.cuMemAlloc_v2(&ws, RT_FP8_LT_WORKSPACE_BYTES);
    if (cr != CUDA_SUCCESS || !ws) {{
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt 32 MiB workspace alloc failed: CUresult=%d", (int)cr);
        return NULL;
    }}
    st->cuda_allocs++;
    RtFp8StreamSlot *slot = &eng->streams[eng->n_streams++];
    slot->stream = stream;
    slot->workspace = ws;
    slot->scratch = NULL;
    return slot;
}}

/* Guarantees private per-graph / per-external-capture scratch isolation: during capture, NEVER
 * returns eager slot->scratch (public graphs may replay asynchronously on any stream). */
static inline CUdeviceptr rt_fp8_ensure_scratch(RtState *st, RtFp8LtEngine *eng, RtFp8StreamSlot *slot,
                                                size_t needed, bool capturing, uint64_t ext_capture_id,
                                                char *errbuf, size_t errsz) {{
    if (needed == 0) return 0;
    if (capturing) {{
        if (st->cu.is_capturing) {{
            if (st->plan_own_capture) {{
                if (eng->plan_scratch && eng->plan_scratch->bytes >= needed) return eng->plan_scratch->ptr;
                if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt plan scratch (%zu B) cold during capture; pre-warm stream", needed);
                return 0;
            }}
            int gid = st->cu.capturing_gid;
            if (gid > 0 && gid < RT_MAX_CGRAPHS && st->cgraphs[gid].in_use) {{
                if (!eng->graph_scratch[gid]) {{
                    eng->graph_scratch[gid] = rt_fp8_pop_spare_scratch(eng, needed);
                }}
                if (eng->graph_scratch[gid] && eng->graph_scratch[gid]->bytes >= needed) {{
                    return eng->graph_scratch[gid]->ptr;
                }}
            }}
            if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt graph scratch (%zu B) cold during CUDA Graph capture; pre-warm stream", needed);
            return 0;
        }}
        if (ext_capture_id != 0) {{
            RtFp8ExtGraphWs *eg = rt_fp8_find_or_add_ext_graph(eng, ext_capture_id);
            if (eg) {{
                if (!eg->scratch) eg->scratch = rt_fp8_pop_spare_scratch(eng, needed);
                if (eg->scratch && eg->scratch->bytes >= needed) return eg->scratch->ptr;
            }}
        }}
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt graph scratch (%zu B) cold during external CUDA Graph capture; pre-warm stream", needed);
        return 0;
    }}
    if (slot->scratch && slot->scratch->bytes >= needed) return slot->scratch->ptr;
    RtFp8ScratchNode *node = rt_fp8_alloc_scratch_node(st, needed, errbuf, errsz);
    if (!node) return 0;
    node->prev = slot->scratch;
    slot->scratch = node;
    /* Eager scratch is never shared with captured graphs; free superseded eager generations cleanly. */
    if (node->prev) {{
        rt_fp8_free_scratch_list(st, node->prev);
        node->prev = NULL;
    }}
    return node->ptr;
}}

static inline void rt_fp8_warm_graph_pool(RtState *st, RtFp8LtEngine *eng, bool capturing) {{
    if (capturing) return;
    /* Reclaim scratch from destroyed internal graphs back into spare_graph_scratch automatically. */
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {{
        if (!eng->graph_scratch[i] || st->cgraphs[i].in_use) continue;
        RtFp8ScratchNode *n = eng->graph_scratch[i];
        eng->graph_scratch[i] = NULL;
        if (eng->n_spare_graph_scratch < RT_FP8_LT_GRAPH_RESERVES) {{
            eng->spare_graph_scratch[eng->n_spare_graph_scratch++] = n;
        }} else {{
            rt_fp8_free_scratch_list(st, n);
        }}
    }}
    while (eng->n_spare_graph_ws < RT_FP8_LT_GRAPH_RESERVES) {{
        CUdeviceptr ptr = 0;
        for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {{
            if (eng->graph_ws[i] && !st->cgraphs[i].in_use) {{
                ptr = eng->graph_ws[i];
                eng->graph_ws[i] = 0;
                break;
            }}
        }}
        if (!ptr) {{
            if (st->cu.cuMemAlloc_v2(&ptr, RT_FP8_LT_WORKSPACE_BYTES) != CUDA_SUCCESS || !ptr) break;
            st->cuda_allocs++;
        }}
        eng->spare_graph_ws[eng->n_spare_graph_ws++] = ptr;
    }}
}}

static inline bool rt_fp8_warm_graph_scratch(RtState *st, RtFp8LtEngine *eng, size_t min_bytes,
                                             bool capturing, char *errbuf, size_t errsz) {{
    if (capturing || min_bytes == 0) return true;
    /* Reclaim scratch from destroyed internal graphs into the spare pool. */
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {{
        if (!eng->graph_scratch[i] || st->cgraphs[i].in_use) continue;
        RtFp8ScratchNode *n = eng->graph_scratch[i];
        eng->graph_scratch[i] = NULL;
        if (eng->n_spare_graph_scratch < RT_FP8_LT_GRAPH_RESERVES) {{
            eng->spare_graph_scratch[eng->n_spare_graph_scratch++] = n;
        }} else {{
            rt_fp8_free_scratch_list(st, n);
        }}
    }}
    /* Ensure every unleased spare holds at least min_bytes. */
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {{
        if (eng->spare_graph_scratch[i] && eng->spare_graph_scratch[i]->bytes >= min_bytes) continue;
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        rt_fp8_free_scratch_list(st, eng->spare_graph_scratch[i]);
        eng->spare_graph_scratch[i] = fresh;
    }}
    while (eng->n_spare_graph_scratch < RT_FP8_LT_GRAPH_RESERVES) {{
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        eng->spare_graph_scratch[eng->n_spare_graph_scratch++] = fresh;
    }}
    if (!eng->plan_scratch || eng->plan_scratch->bytes < min_bytes) {{
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        if (eng->plan_scratch) {{
            if (rt_lt_graphs_live(st)) {{
                eng->plan_scratch->prev = eng->retired_scratch;
                eng->retired_scratch = eng->plan_scratch;
            }} else {{
                rt_fp8_free_scratch_list(st, eng->plan_scratch);
            }}
        }}
        eng->plan_scratch = fresh;
    }}
    return true;
}}

/* Pre-allocates the 32 MiB stream workspace, spare graph workspace pool, and optional eager +
 * per-graph spare scratch pools BEFORE CUDA Graph capture begins. Safe to call repeatedly. */
static inline bool rt_fp8_lt_engine_warmup_stream(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                  size_t min_scratch_bytes, char *errbuf, size_t errsz) {{
    if (!eng || !eng->initialized) {{
        if (!rt_fp8_lt_engine_init(st, eng, errbuf, errsz)) return false;
    }}
    bool cap = rt_fp8_is_stream_capturing(st, eng, stream);
    RtFp8StreamSlot *slot = rt_fp8_get_stream_slot(st, eng, stream, cap, errbuf, errsz);
    if (!slot) return false;
    if (min_scratch_bytes > 0) {{
        if (!rt_fp8_ensure_scratch(st, eng, slot, min_scratch_bytes, cap, 0, errbuf, errsz)) return false;
        if (!rt_fp8_warm_graph_scratch(st, eng, min_scratch_bytes, cap, errbuf, errsz)) return false;
    }}
    rt_fp8_warm_graph_pool(st, eng, cap);
    return true;
}}

static inline CUdeviceptr rt_fp8_pick_workspace(RtState *st, RtFp8LtEngine *eng, RtFp8StreamSlot *slot,
                                                bool capturing, uint64_t ext_capture_id) {{
    if (capturing) {{
        if (st->cu.is_capturing) {{
            if (st->plan_own_capture && st->cublaslt && st->cublaslt->plan_ws)
                return st->cublaslt->plan_ws;
            int gid = st->cu.capturing_gid;
            if (gid > 0 && gid < RT_MAX_CGRAPHS && st->cgraphs[gid].in_use) {{
                if (!eng->graph_ws[gid] && eng->n_spare_graph_ws > 0) {{
                    eng->graph_ws[gid] = eng->spare_graph_ws[--eng->n_spare_graph_ws];
                }}
                return eng->graph_ws[gid]; /* 0 if exhausted -> caller falls back to no_ws_algo! */
            }}
            return 0;
        }}
        if (ext_capture_id != 0) {{
            RtFp8ExtGraphWs *eg = rt_fp8_find_or_add_ext_graph(eng, ext_capture_id);
            if (eg) {{
                if (!eg->workspace && eng->n_spare_graph_ws > 0) {{
                    eg->workspace = eng->spare_graph_ws[--eng->n_spare_graph_ws];
                }}
                return eg->workspace;
            }}
        }}
        /* Exhausted private graph workspace pool: return 0 so caller uses no_ws_algo or fails cleanly
         * instead of ever racing with eager slot->workspace! */
        return 0;
    }}
    return slot ? slot->workspace : 0;
}}

static inline bool rt_fp8_key_eq(const RtFp8CacheKey *a, const RtFp8CacheKey *b) {{
    return a->m == b->m && a->n == b->n && a->k == b->k &&
           a->a_cu_dt == b->a_cu_dt && a->b_cu_dt == b->b_cu_dt &&
           a->c_cu_dt == b->c_cu_dt && a->d_cu_dt == b->d_cu_dt &&
           a->bias_cu_dt == b->bias_cu_dt && a->lt_epilogue == b->lt_epilogue &&
           a->lt_scale_mode == b->lt_scale_mode && a->fast_accum == b->fast_accum &&
           a->has_a_sc == b->has_a_sc && a->has_b_sc == b->has_b_sc &&
           a->has_c_sc == b->has_c_sc && a->has_d_sc == b->has_d_sc &&
           a->has_amax_d == b->has_amax_d && a->has_bias == b->has_bias;
}}

static inline RtFp8CacheEntry *rt_fp8_cache_lookup_or_prepare(RtState *st, RtFp8LtEngine *eng,
                                                              const RtFp8CacheKey *key) {{
    struct RtCublasLt *lt = st->cublaslt;
    RtFp8CacheEntry *lru = &eng->cache[0];
    for (int i = 0; i < RT_FP8_LT_CACHE_SIZE; ++i) {{
        RtFp8CacheEntry *e = &eng->cache[i];
        if (e->used && rt_fp8_key_eq(&e->key, key)) {{
            e->used = ++eng->cache_clock;
            eng->cache_hits++;
            return e;
        }}
        if (e->used < lru->used) lru = e;
    }}
    eng->cache_misses++;
    rt_fp8_cache_entry_destroy(lt, lru);

    RtFp8CacheEntry f = {{.key = *key}};
    int32_t trans_t = CUBLAS_OP_T, trans_n = CUBLAS_OP_N;
    int8_t fast_acc = (int8_t)(key->fast_accum ? 1 : 0);
    const void *dummy16 = (const void *)(uintptr_t)256;
    bool ok = false;

    if (lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSA, &trans_t, sizeof(trans_t)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSB, &trans_n, sizeof(trans_n)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_EPILOGUE, &key->lt_epilogue, sizeof(key->lt_epilogue)) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.la, (cudaDataType_t)key->b_cu_dt, (uint64_t)key->k, (uint64_t)key->n, key->k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.lb, (cudaDataType_t)key->a_cu_dt, (uint64_t)key->k, (uint64_t)key->m, key->k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.lc, (cudaDataType_t)key->c_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.ld, (cudaDataType_t)key->d_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) == CUBLAS_STATUS_SUCCESS) {{
        ok = true;
        if (key->a_cu_dt == (int)RT_FP8_CUDA_R_8F_E4M3 || key->a_cu_dt == (int)RT_FP8_CUDA_R_8F_E5M2) {{
            if (lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fast_acc, sizeof(fast_acc)) != CUBLAS_STATUS_SUCCESS)
                ok = false;
        }}
        if (ok && key->has_bias) {{
            int32_t bdt = key->bias_cu_dt;
            if (lt->op_set(f.op, RT_LT_DESC_BIAS_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS ||
                lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_BIAS_DATA_TYPE, &bdt, sizeof(bdt)) != CUBLAS_STATUS_SUCCESS)
                ok = false;
        }}
        if (ok && key->lt_scale_mode != RT_FP8_LT_SCALE_SCALAR_32F) {{
            int32_t sm = key->lt_scale_mode;
            if (lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_MODE, &sm, sizeof(sm)) != CUBLAS_STATUS_SUCCESS ||
                lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_MODE, &sm, sizeof(sm)) != CUBLAS_STATUS_SUCCESS)
                ok = false;
        }}
        /* Row-major swap: Lt_A = B_row (scale_b), Lt_B = A_row (scale_a). */
        if (ok && key->has_b_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_a_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_c_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_C_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_d_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_amax_d &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
    }}

    bool found = false;
    if (ok) {{
        RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX];
        int cnt = 0;
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.ld,
                          eng->fp8_pref, RT_FP8_LT_HEURISTIC_MAX, hs, &cnt) == CUBLAS_STATUS_SUCCESS) {{
            for (int i = 0; i < cnt; ++i) {{
                if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_FP8_LT_WORKSPACE_BYTES) {{
                    f.algo = hs[i].algo;
                    f.ws_bytes = hs[i].workspace_size;
                    found = true;
                    break;
                }}
            }}
        }}
        RtLtHeuristic h0;
        int cnt0 = 0;
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.ld,
                          eng->fp8_no_ws_pref, 1, &h0, &cnt0) == CUBLAS_STATUS_SUCCESS &&
            cnt0 == 1 && h0.state == CUBLAS_STATUS_SUCCESS && h0.workspace_size == 0) {{
            f.no_ws_algo = h0.algo;
            f.has_no_ws = true;
            if (!found) {{
                f.algo = h0.algo;
                f.ws_bytes = 0;
                found = true;
            }}
        }}
    }}

    if (!found) {{
        rt_fp8_cache_entry_destroy(lt, &f);
        f.key = *key;
        f.valid = false;
    }} else {{
        f.valid = true;
    }}
    f.used = ++eng->cache_clock;
    *lru = f;
    return lru;
}}

static inline bool rt_fp8_launch_transpose(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                           CUdeviceptr src, CUdeviceptr dst, int64_t rows, int64_t cols,
                                           char *ec, char *eb, size_t ez) {{
    int64_t gx64 = (cols + 31) / 32;
    int64_t gy64 = (rows + 31) / 32;
    if (gx64 > 65535) gx64 = 65535;
    if (gy64 > 65535) gy64 = 65535;
    void *params[] = {{&src, &dst, &rows, &cols}};
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_transpose_u8, (unsigned)gx64, (unsigned)gy64, 1,
                                        32, 8, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {{
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_transpose_u8 launch failed: CUresult=%d", (int)cr);
        return false;
    }}
    eng->calls_transposes++;
    return true;
}}

static inline bool rt_fp8_launch_dequant_f32(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                             CUdeviceptr src, CUdeviceptr dst, int64_t n, int is_e5m2,
                                             char *ec, char *eb, size_t ez) {{
    uint32_t e5 = is_e5m2 ? 1u : 0u;
    int64_t blocks = (n + 255) / 256;
    if (blocks > 65535) blocks = 65535;
    if (blocks < 1) blocks = 1;
    void *params[] = {{&src, &dst, &n, &e5}};
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_dequant_f32, (unsigned)blocks, 1, 1, 256, 1, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {{
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_dequant_to_f32 launch failed: CUresult=%d", (int)cr);
        return false;
    }}
    return true;
}}

static inline bool rt_fp8_launch_post_epilogue(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                               CUdeviceptr in_p, RtFp8Dtype in_dt,
                                               const RtFp8GemmDesc *desc,
                                               bool apply_bias, bool apply_ab, bool write_d,
                                               RtFp8Epilogue post_epi, bool do_amax_d, bool do_row_amax_d,
                                               char *ec, char *eb, size_t ez) {{
    if (do_amax_d && desc->amax_d_ptr) {{
        if (eng->fn_memset_d32_async) {{
            CUresult mr = eng->fn_memset_d32_async(desc->amax_d_ptr, 0u, 1, stream);
            if (mr != CUDA_SUCCESS) {{
                rt_cgraph_mark_failed(st);
                if (ec) strcpy(ec, "ERR_CUDA");
                if (eb && ez) snprintf(eb, ez, "cuMemsetD32Async(amax_d) failed: CUresult=%d", (int)mr);
                return false;
            }}
        }} else {{
            rt_cgraph_mark_failed(st);
            if (ec) strcpy(ec, "ERR_CUDA");
            if (eb && ez) snprintf(eb, ez, "cuMemsetD32Async unavailable for amax_d initialization");
            return false;
        }}
    }}

    uint32_t flags = ((uint32_t)in_dt & 7u)
                   | (((uint32_t)desc->d_dtype & 7u) << 3)
                   | (((uint32_t)desc->bias_dtype & 7u) << 6)
                   | (((uint32_t)post_epi & 7u) << 9)
                   | (((uint32_t)desc->scale_mode & 3u) << 12)
                   | (apply_bias ? (1u << 14) : 0u)
                   | (apply_ab ? (1u << 15) : 0u)
                   | ((desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_a_ptr) ? (1u << 16) : 0u)
                   | ((desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_b_ptr) ? (1u << 17) : 0u)
                   | ((rt_fp8_is_fp8_dt(desc->d_dtype) && desc->scale_c_ptr) ? (1u << 18) : 0u)
                   | ((rt_fp8_is_fp8_dt(desc->d_dtype) && desc->scale_d_ptr) ? (1u << 19) : 0u)
                   | ((do_amax_d && desc->amax_d_ptr) ? (1u << 20) : 0u)
                   | ((do_row_amax_d && desc->row_amax_d_ptr) ? (1u << 21) : 0u)
                   | ((desc->c_ptr && desc->beta != 0.0f) ? (1u << 22) : 0u)
                   | (write_d ? (1u << 23) : 0u);

    CUdeviceptr c_p = desc->c_ptr, d_p = desc->d_ptr, b_p = desc->bias_ptr;
    CUdeviceptr sca = desc->scale_a_ptr, scb = desc->scale_b_ptr;
    CUdeviceptr scc = desc->scale_c_ptr, scd = desc->scale_d_ptr;
    CUdeviceptr amax = desc->amax_d_ptr, ramax = desc->row_amax_d_ptr;
    int64_t m = desc->m, n = desc->n;
    float alpha = desc->alpha, beta = desc->beta;
    void *params[] = {{&in_p, &c_p, &d_p, &b_p, &sca, &scb, &scc, &scd, &amax, &ramax,
                       &m, &n, &flags, &alpha, &beta}};
    /* Kernel hardcodes 8-warp reduction (sm_max[0..7]) and stride-256 loop -> blockDim.x MUST be 256. */
    const unsigned post_block_x = 256u;
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_post_epilogue, (unsigned)m, 1, 1, post_block_x, 1, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {{
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_post_epilogue launch failed: CUresult=%d", (int)cr);
        return false;
    }}
    return true;
}}

static inline bool rt_fp8_bind_and_run_lt(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                          RtFp8StreamSlot *slot, bool capturing, uint64_t ext_capture_id,
                                          const RtFp8CacheEntry *hit,
                                          CUdeviceptr lt_a_ptr, CUdeviceptr lt_b_ptr,
                                          CUdeviceptr c_ptr, CUdeviceptr d_ptr,
                                          CUdeviceptr bias_ptr,
                                          CUdeviceptr sc_b_ptr, CUdeviceptr sc_a_ptr,
                                          CUdeviceptr sc_c_ptr, CUdeviceptr sc_d_ptr,
                                          CUdeviceptr amax_d_ptr,
                                          float alpha, float beta,
                                          char *ec, char *eb, size_t ez) {{
    struct RtCublasLt *lt = st->cublaslt;
    if (hit->key.has_bias) {{
        const void *p = (const void *)(uintptr_t)bias_ptr;
        if (lt->op_set(hit->op, RT_LT_DESC_BIAS_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {{
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind BIAS_POINTER failed");
            return false;
        }}
    }}
    if (hit->key.has_b_sc) {{
        const void *p = (const void *)(uintptr_t)sc_b_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {{
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind A_SCALE_POINTER failed");
            return false;
        }}
    }}
    if (hit->key.has_a_sc) {{
        const void *p = (const void *)(uintptr_t)sc_a_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {{
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind B_SCALE_POINTER failed");
            return false;
        }}
    }}
    if (hit->key.has_c_sc) {{
        const void *p = (const void *)(uintptr_t)sc_c_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_C_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {{
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind C_SCALE_POINTER failed");
            return false;
        }}
    }}
    if (hit->key.has_d_sc) {{
        const void *p = (const void *)(uintptr_t)sc_d_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {{
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind D_SCALE_POINTER failed");
            return false;
        }}
    }}
    if (hit->key.has_amax_d) {{
        void *p = (void *)(uintptr_t)amax_d_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {{
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind AMAX_D_POINTER failed");
            return false;
        }}
    }}

    const RtLtAlgo *algo = &hit->algo;
    size_t ws_bytes = hit->ws_bytes;
    CUdeviceptr ws_ptr = 0;
    if (ws_bytes > 0) {{
        ws_ptr = rt_fp8_pick_workspace(st, eng, slot, capturing, ext_capture_id);
        if (!ws_ptr) {{
            if (hit->has_no_ws) {{
                algo = &hit->no_ws_algo;
                ws_bytes = 0;
            }} else {{
                rt_cgraph_mark_failed(st);
                rt_fp8_set_err(ec, eb, ez, capturing ? "ERR_CAPTURE" : "ERR_CUDA",
                               "cuBLASLt FP8 workspace unavailable");
                return false;
            }}
        }}
    }}

    /* cuBLASLt permits C = NULL whenever beta == 0; when D is FP8 and C_type is BF16/FP16,
     * pass NULL rather than aliasing d_ptr with a mismatched layout dtype. */
    const void *c_arg = (beta != 0.0f) ? (const void *)(uintptr_t)c_ptr :
                        (hit->key.c_cu_dt == hit->key.d_cu_dt ? (const void *)(uintptr_t)d_ptr : NULL);
    cublasStatus_t s = lt->matmul(
        lt->handle, hit->op,
        &alpha,
        (const void *)(uintptr_t)lt_a_ptr, hit->la,
        (const void *)(uintptr_t)lt_b_ptr, hit->lb,
        &beta,
        c_arg, hit->lc,
        (void *)(uintptr_t)d_ptr, hit->ld,
        algo, (void *)(uintptr_t)ws_ptr, ws_bytes, stream);
    if (s != CUBLAS_STATUS_SUCCESS) {{
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 matmul failed: status=%d", (int)s);
        return false;
    }}
    st->cublas_calls++;
    return true;
}}

/* Full validation + dispatch for FP8 GEMM:
 *   D[M, N] = act(alpha * scale(op(A) @ op(B)) + beta * C + bias[N]) * d_scale_inv
 * plus optional amax_d[1] and per-row row_amax_d[M]. */
static inline bool rt_fp8_lt_gemm_ex_cap(RtState *st, RtFp8LtEngine *eng, const RtFp8GemmDesc *desc,
                                         bool force_capturing, char *ec, char *eb, size_t ez) {{
    if (!st || !eng || !desc) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "rt_fp8_lt_gemm_ex: NULL argument");
        return false;
    }}
    if (!eng->initialized) {{
        if (force_capturing || rt_fp8_driver_is_capturing(st)) {{
            rt_fp8_set_err(ec, eb, ez, "ERR_CAPTURE", "rt_fp8_lt_gemm_ex: engine uninitialized during capture");
            return false;
        }}
        if (!rt_fp8_lt_engine_init(st, eng, eb, ez)) {{
            if (ec) strcpy(ec, "ERR_CUDA");
            return false;
        }}
    }}
    if (desc->m <= 0 || desc->n <= 0 || desc->k <= 0 ||
        desc->m > INT_MAX || desc->n > INT_MAX || desc->k > INT_MAX) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_SHAPE", "FP8 GEMM dimensions must be in [1, INT_MAX]");
        return false;
    }}
    if (!rt_fp8_is_fp8_dt(desc->a_dtype) || !rt_fp8_is_fp8_dt(desc->b_dtype)) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_DTYPE", "FP8 GEMM inputs must be E4M3 or E5M2");
        return false;
    }}
    if (desc->a_dtype == RT_FP8_DT_E5M2 && desc->b_dtype == RT_FP8_DT_E5M2) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_DTYPE", "E5M2 x E5M2 is unsupported on FP8 tensor cores");
        return false;
    }}
    size_t d_eb = rt_fp8_elem_bytes(desc->d_dtype);
    if (d_eb == 0) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_DTYPE", "invalid FP8 GEMM output dtype");
        return false;
    }}
    if ((unsigned)desc->epilogue > (unsigned)RT_FP8_EPI_SILU_BIAS) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "invalid FP8 GEMM epilogue");
        return false;
    }}
    if ((unsigned)desc->scale_mode > (unsigned)RT_FP8_SCALE_ROWWISE) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "invalid FP8 GEMM scale_mode");
        return false;
    }}
    if (!isfinite(desc->alpha) || !isfinite(desc->beta)) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM alpha and beta must be finite");
        return false;
    }}
    if (!desc->a_ptr || !desc->b_ptr || !desc->d_ptr) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM a_ptr/b_ptr/d_ptr must be non-NULL");
        return false;
    }}
    if (desc->d_ptr == desc->a_ptr || desc->d_ptr == desc->b_ptr ||
        (desc->bias_ptr && desc->d_ptr == desc->bias_ptr) ||
        (desc->scale_a_ptr && desc->d_ptr == desc->scale_a_ptr) ||
        (desc->scale_b_ptr && desc->d_ptr == desc->scale_b_ptr) ||
        (desc->scale_c_ptr && desc->d_ptr == desc->scale_c_ptr) ||
        (desc->scale_d_ptr && desc->d_ptr == desc->scale_d_ptr) ||
        (desc->amax_d_ptr && (desc->amax_d_ptr == desc->d_ptr || desc->amax_d_ptr == desc->a_ptr ||
                              desc->amax_d_ptr == desc->b_ptr || desc->amax_d_ptr == desc->c_ptr ||
                              desc->amax_d_ptr == desc->bias_ptr || desc->amax_d_ptr == desc->scale_a_ptr ||
                              desc->amax_d_ptr == desc->scale_b_ptr || desc->amax_d_ptr == desc->scale_c_ptr ||
                              desc->amax_d_ptr == desc->scale_d_ptr || desc->amax_d_ptr == desc->row_amax_d_ptr)) ||
        (desc->row_amax_d_ptr && (desc->row_amax_d_ptr == desc->d_ptr || desc->row_amax_d_ptr == desc->a_ptr ||
                                  desc->row_amax_d_ptr == desc->b_ptr || desc->row_amax_d_ptr == desc->c_ptr ||
                                  desc->row_amax_d_ptr == desc->bias_ptr || desc->row_amax_d_ptr == desc->scale_a_ptr ||
                                  desc->row_amax_d_ptr == desc->scale_b_ptr || desc->row_amax_d_ptr == desc->scale_c_ptr ||
                                  desc->row_amax_d_ptr == desc->scale_d_ptr))) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM writable output must not alias another operand");
        return false;
    }}
    if ((desc->d_ptr & (d_eb - 1)) != 0) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM d_ptr misaligned for output dtype");
        return false;
    }}
    if (desc->beta != 0.0f && (!desc->c_ptr || (desc->c_ptr & (d_eb - 1)) != 0)) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM beta != 0 requires aligned non-NULL c_ptr");
        return false;
    }}
    bool has_bias = rt_fp8_epi_has_bias(desc->epilogue);
    if (has_bias) {{
        size_t b_eb = rt_fp8_elem_bytes(desc->bias_dtype);
        if (b_eb < 2 || !desc->bias_ptr || (desc->bias_ptr & (b_eb - 1)) != 0) {{
            rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM bias requires aligned BF16/FP16/F32 bias_ptr");
            return false;
        }}
    }}
    if (desc->scale_mode == RT_FP8_SCALE_ROWWISE && (!desc->scale_a_ptr || !desc->scale_b_ptr)) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "ROWWISE scaling requires non-NULL scale_a_ptr[M] and scale_b_ptr[N]");
        return false;
    }}
    if ((desc->scale_a_ptr & 3) || (desc->scale_b_ptr & 3) || (desc->scale_c_ptr & 3) ||
        (desc->scale_d_ptr & 3) || (desc->amax_d_ptr & 3) || (desc->row_amax_d_ptr & 3)) {{
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 scale and amax pointers must be 4-byte aligned");
        return false;
    }}

    int64_t mk = 0, nk = 0, mn = 0;
    if (__builtin_mul_overflow(desc->m, desc->k, &mk) ||
        __builtin_mul_overflow(desc->n, desc->k, &nk) ||
        __builtin_mul_overflow(desc->m, desc->n, &mn)) {{
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 GEMM element count overflow");
        return false;
    }}

    CUstream stream = st->cu.stream;
    uint64_t ext_capture_id = 0;
    bool capturing = rt_fp8_get_capture_state(st, eng, stream, &ext_capture_id) || force_capturing;
    RtFp8StreamSlot *slot = rt_fp8_get_stream_slot(st, eng, stream, capturing, eb, ez);
    if (!slot) {{
        if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
        return false;
    }}
    rt_fp8_warm_graph_pool(st, eng, capturing);

    /* Ensure A_nt[M, K] and B_nt[N, K] row-major (required for TN cuBLASLt). */
    bool need_tr_a = (desc->trans_a != 0);
    bool need_tr_b = (desc->trans_b == 0);
    size_t tr_a_bytes = need_tr_a ? (((size_t)mk + 255u) & ~(size_t)255u) : 0u;
    size_t tr_b_bytes = need_tr_b ? (((size_t)nk + 255u) & ~(size_t)255u) : 0u;

    /* Check alignment/shape eligibility for native hardware FP8 cuBLASLt. */
    bool hw_fp8_ok = eng->has_hw_fp8 &&
                     ((desc->k & 15) == 0) &&
                     (((size_t)desc->n * d_eb) % 16 == 0) &&
                     ((desc->a_ptr & 15) == 0 || need_tr_a) &&
                     ((desc->b_ptr & 15) == 0 || need_tr_b) &&
                     ((desc->d_ptr & 15) == 0) &&
                     (desc->beta == 0.0f || (desc->c_ptr & 15) == 0);

    bool d_is_fp8 = rt_fp8_is_fp8_dt(desc->d_dtype);
    /* cuBLASLt FP8 bias rules: BF16/FP16 D require matching bias type; F32 D supports BF16 bias only;
     * FP8 D supports BF16 or FP16 bias; bias_ptr must be 16-byte aligned. F32 bias, mismatched
     * combinations, or element-only aligned bias_ptr route through Fast Path 3. */
    bool bias_lt_ok = !has_bias ||
                      (((desc->bias_ptr & 15) == 0) &&
                       ((desc->d_dtype == RT_FP8_DT_BF16 || desc->d_dtype == RT_FP8_DT_FP16)
                        ? (desc->bias_dtype == desc->d_dtype)
                        : (desc->d_dtype == RT_FP8_DT_F32
                           ? (desc->bias_dtype == RT_FP8_DT_BF16)
                           : (desc->bias_dtype == RT_FP8_DT_BF16 || desc->bias_dtype == RT_FP8_DT_FP16))));
    bool scale_lt_ok = (desc->scale_mode == RT_FP8_SCALE_NONE) ||
                       (desc->scale_mode == RT_FP8_SCALE_TENSOR) ||
                       (desc->scale_mode == RT_FP8_SCALE_ROWWISE && eng->has_native_outer_vec &&
                        ((desc->scale_a_ptr & 15) == 0) && ((desc->scale_b_ptr & 15) == 0));
    bool silu = rt_fp8_epi_has_silu(desc->epilogue);

    /* Attempt Fast Path 1/2: native cuBLASLt FP8 directly into d_ptr (zero F32 scratch).
     * Route SiLU / amax / row_amax on reduced-precision BF16/FP16 D through Fast Path 3 (FP32
     * accumulator -> single-pass post-epilogue) so SiLU never double-rounds and FP16 overflow never
     * poisons amax with +Inf. F32 D has zero rounding loss, and FP8 D uses native FP32 AMAX_D. */
    bool can_direct_d = hw_fp8_ok && scale_lt_ok && bias_lt_ok &&
                        !(d_is_fp8 && desc->beta != 0.0f) &&
                        !(silu && desc->d_dtype != RT_FP8_DT_F32) &&
                        !(desc->row_amax_d_ptr != 0 && desc->d_dtype != RT_FP8_DT_F32) &&
                        !(!d_is_fp8 && desc->amax_d_ptr != 0 && desc->d_dtype != RT_FP8_DT_F32);

    if (can_direct_d) {{
        bool native_amax = (d_is_fp8 && desc->amax_d_ptr != 0);
        int c_cu_dt = (int)rt_fp8_to_cuda_dt(desc->d_dtype);
        if (d_is_fp8 && desc->beta == 0.0f) {{
            c_cu_dt = (has_bias && desc->bias_dtype == RT_FP8_DT_FP16) ? (int)CUDA_R_16F : (int)CUDA_R_16BF;
        }}
        RtFp8CacheKey ck;
        memset(&ck, 0, sizeof(ck));
        ck.m = (int)desc->m; ck.n = (int)desc->n; ck.k = (int)desc->k;
        ck.a_cu_dt = (int)rt_fp8_to_cuda_dt(desc->a_dtype);
        ck.b_cu_dt = (int)rt_fp8_to_cuda_dt(desc->b_dtype);
        ck.c_cu_dt = c_cu_dt;
        ck.d_cu_dt = (int)rt_fp8_to_cuda_dt(desc->d_dtype);
        ck.bias_cu_dt = has_bias ? (int)rt_fp8_to_cuda_dt(desc->bias_dtype) : -1;
        ck.lt_epilogue = rt_fp8_to_lt_epilogue(desc->epilogue);
        ck.lt_scale_mode = (desc->scale_mode == RT_FP8_SCALE_ROWWISE)
                           ? RT_FP8_LT_SCALE_OUTER_VEC_32F : RT_FP8_LT_SCALE_SCALAR_32F;
        ck.fast_accum = desc->fast_accum ? 1 : 0;
        ck.has_a_sc = (desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_a_ptr != 0) ? 1u : 0u;
        ck.has_b_sc = (desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_b_ptr != 0) ? 1u : 0u;
        ck.has_c_sc = (d_is_fp8 && desc->beta != 0.0f && desc->scale_c_ptr != 0) ? 1u : 0u;
        ck.has_d_sc = (d_is_fp8 && desc->scale_d_ptr != 0) ? 1u : 0u;
        ck.has_amax_d = native_amax ? 1u : 0u;
        ck.has_bias = has_bias ? 1u : 0u;

        RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &ck);
        if (hit && hit->valid) {{
            size_t scr_need = tr_a_bytes + tr_b_bytes;
            CUdeviceptr scr = scr_need
                ? rt_fp8_ensure_scratch(st, eng, slot, scr_need, capturing, ext_capture_id, eb, ez) : 0;
            if (scr_need && !scr) {{
                if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
                return false;
            }}
            CUdeviceptr a_nt = desc->a_ptr;
            CUdeviceptr b_nt = desc->b_ptr;
            if (need_tr_a) {{
                a_nt = scr;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, a_nt, desc->k, desc->m, ec, eb, ez))
                    return false;
            }}
            if (need_tr_b) {{
                b_nt = scr + tr_a_bytes;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, b_nt, desc->k, desc->n, ec, eb, ez))
                    return false;
            }}
            if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_capture_id, hit,
                                        b_nt, a_nt, desc->c_ptr, desc->d_ptr,
                                        desc->bias_ptr, desc->scale_b_ptr, desc->scale_a_ptr,
                                        desc->scale_c_ptr, desc->scale_d_ptr,
                                        native_amax ? desc->amax_d_ptr : 0,
                                        desc->alpha, desc->beta, ec, eb, ez))
                return false;

            bool need_post_amax = (!native_amax && desc->amax_d_ptr != 0) || (desc->row_amax_d_ptr != 0);
            if (!silu && !need_post_amax) {{
                eng->calls_native_lt++;
                return true;
            }}
            /* Fast Path 2: single-pass in-place SILU and/or amax on F32 d_ptr (zero F32 scratch!). */
            RtFp8Epilogue post_epi = silu ? RT_FP8_EPI_SILU : RT_FP8_EPI_NONE;
            if (!rt_fp8_launch_post_epilogue(st, eng, stream, desc->d_ptr, desc->d_dtype, desc,
                                             false, false, silu, post_epi,
                                             !native_amax && desc->amax_d_ptr != 0,
                                             desc->row_amax_d_ptr != 0, ec, eb, ez))
                return false;
            eng->calls_native_lt_post++;
            return true;
        }}
        /* Heuristic miss on direct path: zero GPU work launched; fall through cleanly to Fast Path 3. */
    }}

    /* Fast Path 3 (hw FP8 -> F32 scratch) OR Universal Ampere sm_80 Fallback (FP8->F32 + cuBLASLt F32). */
    size_t acc_bytes = 0, a_f32_bytes = 0, b_f32_bytes = 0;
    if ((size_t)mn > (SIZE_MAX - 256u) / 4u ||
        (size_t)mk > (SIZE_MAX - 256u) / 4u ||
        (size_t)nk > (SIZE_MAX - 256u) / 4u) {{
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch byte size overflow");
        return false;
    }}
    acc_bytes = (((size_t)mn * 4u) + 255u) & ~(size_t)255u;

    bool try_hw_f32 = eng->has_hw_fp8 && ((desc->k & 15) == 0) && ((desc->n & 3) == 0) &&
                      ((desc->a_ptr & 15) == 0 || need_tr_a) &&
                      ((desc->b_ptr & 15) == 0 || need_tr_b);

    if (try_hw_f32) {{
        RtFp8CacheKey ck;
        memset(&ck, 0, sizeof(ck));
        ck.m = (int)desc->m; ck.n = (int)desc->n; ck.k = (int)desc->k;
        ck.a_cu_dt = (int)rt_fp8_to_cuda_dt(desc->a_dtype);
        ck.b_cu_dt = (int)rt_fp8_to_cuda_dt(desc->b_dtype);
        ck.c_cu_dt = (int)CUDA_R_32F; ck.d_cu_dt = (int)CUDA_R_32F;
        ck.bias_cu_dt = -1; ck.lt_epilogue = (uint32_t)RT_LT_NONE;
        ck.lt_scale_mode = RT_FP8_LT_SCALE_SCALAR_32F;
        ck.fast_accum = desc->fast_accum ? 1 : 0;

        RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &ck);
        if (hit && hit->valid) {{
            size_t scr_need = 0;
            if (__builtin_add_overflow(tr_a_bytes, tr_b_bytes, &scr_need) ||
                __builtin_add_overflow(scr_need, acc_bytes, &scr_need)) {{
                rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch byte size overflow");
                return false;
            }}
            CUdeviceptr scr = rt_fp8_ensure_scratch(st, eng, slot, scr_need, capturing, ext_capture_id, eb, ez);
            if (!scr) {{
                if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
                return false;
            }}
            CUdeviceptr a_nt = desc->a_ptr, b_nt = desc->b_ptr;
            if (need_tr_a) {{
                a_nt = scr;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, a_nt, desc->k, desc->m, ec, eb, ez))
                    return false;
            }}
            if (need_tr_b) {{
                b_nt = scr + tr_a_bytes;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, b_nt, desc->k, desc->n, ec, eb, ez))
                    return false;
            }}
            CUdeviceptr acc_ptr = scr + tr_a_bytes + tr_b_bytes;
            if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_capture_id, hit,
                                        b_nt, a_nt, acc_ptr, acc_ptr, 0, 0, 0, 0, 0, 0,
                                        1.0f, 0.0f, ec, eb, ez))
                return false;
            if (!rt_fp8_launch_post_epilogue(st, eng, stream, acc_ptr, RT_FP8_DT_F32, desc,
                                             has_bias, true, true, desc->epilogue,
                                             desc->amax_d_ptr != 0, desc->row_amax_d_ptr != 0,
                                             ec, eb, ez))
                return false;
            eng->calls_native_lt_post++;
            return true;
        }}
    }}

    /* Universal fallback (sm_80 Ampere OR odd unaligned dimensions):
     * resolve F32 cuBLASLt heuristic BEFORE allocating/launching any kernels so a miss leaves zero
     * partial work on the stream or in a captured graph. */
    RtFp8CacheKey ck_f32;
    memset(&ck_f32, 0, sizeof(ck_f32));
    ck_f32.m = (int)desc->m; ck_f32.n = (int)desc->n; ck_f32.k = (int)desc->k;
    ck_f32.a_cu_dt = (int)CUDA_R_32F; ck_f32.b_cu_dt = (int)CUDA_R_32F;
    ck_f32.c_cu_dt = (int)CUDA_R_32F; ck_f32.d_cu_dt = (int)CUDA_R_32F;
    ck_f32.bias_cu_dt = -1; ck_f32.lt_epilogue = (uint32_t)RT_LT_NONE;
    ck_f32.lt_scale_mode = RT_FP8_LT_SCALE_SCALAR_32F; ck_f32.fast_accum = 0;

    RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &ck_f32);
    if (!hit || !hit->valid) {{
        rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt F32 fallback heuristic unavailable");
        return false;
    }}

    a_f32_bytes = (((size_t)mk * 4u) + 255u) & ~(size_t)255u;
    b_f32_bytes = (((size_t)nk * 4u) + 255u) & ~(size_t)255u;
    size_t tot_scr = 0;
    if (__builtin_add_overflow(tr_a_bytes, tr_b_bytes, &tot_scr) ||
        __builtin_add_overflow(tot_scr, a_f32_bytes, &tot_scr) ||
        __builtin_add_overflow(tot_scr, b_f32_bytes, &tot_scr) ||
        __builtin_add_overflow(tot_scr, acc_bytes, &tot_scr)) {{
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 fallback scratch size overflow");
        return false;
    }}
    CUdeviceptr scr = rt_fp8_ensure_scratch(st, eng, slot, tot_scr, capturing, ext_capture_id, eb, ez);
    if (!scr) {{
        if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
        return false;
    }}
    CUdeviceptr a_nt = desc->a_ptr, b_nt = desc->b_ptr;
    if (need_tr_a) {{
        a_nt = scr;
        if (!rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, a_nt, desc->k, desc->m, ec, eb, ez))
            return false;
    }}
    if (need_tr_b) {{
        b_nt = scr + tr_a_bytes;
        if (!rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, b_nt, desc->k, desc->n, ec, eb, ez))
            return false;
    }}
    CUdeviceptr a_f32 = scr + tr_a_bytes + tr_b_bytes;
    CUdeviceptr b_f32 = a_f32 + a_f32_bytes;
    CUdeviceptr acc_f32 = b_f32 + b_f32_bytes;

    if (!rt_fp8_launch_dequant_f32(st, eng, stream, a_nt, a_f32, mk, desc->a_dtype == RT_FP8_DT_E5M2, ec, eb, ez) ||
        !rt_fp8_launch_dequant_f32(st, eng, stream, b_nt, b_f32, nk, desc->b_dtype == RT_FP8_DT_E5M2, ec, eb, ez))
        return false;

    if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_capture_id, hit,
                                b_f32, a_f32, acc_f32, acc_f32, 0, 0, 0, 0, 0, 0,
                                1.0f, 0.0f, ec, eb, ez))
        return false;
    if (!rt_fp8_launch_post_epilogue(st, eng, stream, acc_f32, RT_FP8_DT_F32, desc,
                                     has_bias, true, true, desc->epilogue,
                                     desc->amax_d_ptr != 0, desc->row_amax_d_ptr != 0,
                                     ec, eb, ez))
        return false;
    eng->calls_f32_fallback++;
    return true;
}}

static inline bool rt_fp8_lt_gemm_ex(RtState *st, RtFp8LtEngine *eng, const RtFp8GemmDesc *desc,
                                     char *ec, char *eb, size_t ez) {{
    return rt_fp8_lt_gemm_ex_cap(st, eng, desc, false, ec, eb, ez);
}}

/* Live cuBLASLt FP8 ABI self-test: verifies real libcublasLt accepts every FP8
 * descriptor, attribute ID, layout dtype (E4M3, E5M2, BF16, FP16, F32), epilogue,
 * fast_accum, scale/amax pointer attribute, and 32 MiB workspace preference.
 * Runs cleanly on ANY CUDA GPU (Ampere, Ada, Hopper, Blackwell). */
static inline bool rt_fp8_lt_probe_desc_abi(RtState *st, RtFp8LtEngine *eng, char *errbuf, size_t errsz) {{
    if (!eng || !eng->initialized) {{
        if (!rt_fp8_lt_engine_init(st, eng, errbuf, errsz)) return false;
    }}
    struct RtCublasLt *lt = st->cublaslt;
    const void *dummy = (const void *)(uintptr_t)256;
    const int32_t tr_t = CUBLAS_OP_T, tr_n = CUBLAS_OP_N, bdt = (int32_t)CUDA_R_16BF;
    const int8_t fa = 1;
    const uint32_t epis[4] = {{(uint32_t)RT_LT_NONE, (uint32_t)RT_LT_BIAS,
                               (uint32_t)RT_LT_RELU_BIAS, (uint32_t)RT_LT_GELU_BIAS}};
    const cudaDataType_t a_dts[3] = {{RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2}};
    const cudaDataType_t b_dts[3] = {{RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2, RT_FP8_CUDA_R_8F_E4M3}};
    const cudaDataType_t d_dts[5] = {{CUDA_R_16BF, CUDA_R_16F, CUDA_R_32F,
                                      RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2}};

    for (int p = 0; p < 3; ++p) {{
        for (int di = 0; di < 5; ++di) {{
            RtLtOp op = NULL;
            RtLtLayout la = NULL, lb = NULL, ld = NULL;
            uint32_t ep = epis[di & 3];
            bool ok =
                lt->op_create(&op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_TRANSA, &tr_t, sizeof(tr_t)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_TRANSB, &tr_n, sizeof(tr_n)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_EPILOGUE, &ep, sizeof(ep)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fa, sizeof(fa)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_BIAS_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_BIAS_DATA_TYPE, &bdt, sizeof(bdt)) == CUBLAS_STATUS_SUCCESS &&
                lt->layout_create(&la, b_dts[p], 64, 64, 64) == CUBLAS_STATUS_SUCCESS &&
                lt->layout_create(&lb, a_dts[p], 64, 64, 64) == CUBLAS_STATUS_SUCCESS &&
                lt->layout_create(&ld, d_dts[di], 64, 64, 64) == CUBLAS_STATUS_SUCCESS;
            if (ld) lt->layout_destroy(ld);
            if (lb) lt->layout_destroy(lb);
            if (la) lt->layout_destroy(la);
            if (op) lt->op_destroy(op);
            if (!ok) {{
                if (errbuf && errsz) snprintf(errbuf, errsz, "cuBLASLt FP8 ABI probe failed at pair=%d out=%d", p, di);
                return false;
            }}
        }}
    }}
    return true;
}}

#endif
"""


if __name__ == "__main__":
    out_path = os.path.join(
        os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))),
        "ext",
        "ml",
        "rt_cublaslt_fp8.h",
    )
    hdr = generate_rt_cublaslt_fp8_h()
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(hdr)
    print(f"Generated {out_path} ({len(hdr)} bytes, {hdr.count(chr(10))} lines)")
