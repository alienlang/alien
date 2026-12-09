"""Zero-spill SM_80/SM_89/SM_90 PTX kernels for BF16 & FP8 (e4m3/e5m2) fused jagged
attention (FlashAttention-2 + HSTU SiLU, fwd + deterministic zero-atomic bwd),
fused jagged_dense_bmm / jagged_jagged_bmm, and vectorized FP8 quant/dequant.

Dual-ABI design:
  - abi="plan" (default): matches libalien_ml_rt.so KERNEL_LAUNCH parameter ABI
    (each tensor slice maps to (.param .u64 ptr, .param .s64 len), scalars direct).
  - abi="raw": direct CUDA Driver API (.param .u64 ptr only) embedded into
    ext/ml/rt_cuda_jagged_bmm_attn.h for zero-Python native execution.

Hardware targets:
  - arch="sm_80": PTX 7.8 / sm_80 (Ampere A100+, Ada, Hopper) using hardware
    mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 Tensor Cores, plus exact
    bit-accurate OFP8 (e4m3fn / e5m2) software codecs so FP8 pipelines run live
    and verify on A100 silicon.
  - arch="sm_89": PTX 8.4 / sm_89 (Ada sm_89 & Hopper sm_90) using native FP8
    Tensor Cores mma.sync.aligned.m16n8k32.row.col.f32.{e4m3,e5m2}.{e4m3,e5m2}.f32
    and native cvt.rn.satfinite.{e4m3x2,e5m2x2}.f32 / cvt.rn.f16x2.{e4m3x2,e5m2x2}.
"""

from __future__ import annotations

from typing import List, Sequence, Tuple

PTX_HEADER_SM80 = """.version 7.8
.target sm_80
.address_size 64
"""

PTX_HEADER_SM89 = """.version 8.4
.target sm_89
.address_size 64
"""

VALID_ARCHS = ("sm_80", "sm_89")
VALID_DTYPES = ("bf16", "e4m3", "e5m2")
VALID_OUT_DTYPES = ("bf16", "f32", "e4m3", "e5m2")
VALID_HEAD_DIMS = (32, 64, 128)
VALID_EPILOGUES = ("none", "relu", "silu", "gelu")


def _hdr(arch: str) -> str:
    if arch not in VALID_ARCHS:
        raise ValueError(f"unsupported arch={arch!r}, expected one of {VALID_ARCHS}")
    return PTX_HEADER_SM89 if arch == "sm_89" else PTX_HEADER_SM80


def _ptr_params(names: Sequence[str], abi: str) -> List[str]:
    if abi == "plan":
        return [f".param .u64 p_{n}, .param .s64 n_{n}" for n in names]
    if abi == "raw":
        return [f".param .u64 p_{n}" for n in names]
    raise ValueError(f"unsupported abi={abi!r}")


# =============================================================================
# Exact OFP8 (e4m3fn & e5m2) Bit-Accurate PTX Codecs (sm_80 SW & sm_89 HW)
# =============================================================================

def _emit_e4m3_u8_to_f32(dst_f: str, u8_r: str, t0: str, t1: str, t2: str, p_sub: str, p_nan: str) -> str:
    """Bit-exact OFP8 e4m3fn (0..255 in u8_r) -> IEEE f32 on sm_80 (all 256 values exact)."""
    return (
        f"  and.b32 {t0}, {u8_r}, 0x80;\n"
        f"  shl.b32 {t0}, {t0}, 24;\n"
        f"  and.b32 {t1}, {u8_r}, 0x7F;\n"
        f"  add.u32 {t2}, {t1}, 0x3C0;\n"
        f"  shl.b32 {t2}, {t2}, 20;\n"
        f"  or.b32 {t2}, {t2}, {t0};\n"
        f"  mov.b32 {dst_f}, {t2};\n"
        f"  setp.lt.u32 {p_sub}, {t1}, 8;\n"
        f"  @{p_sub} cvt.rn.f32.u32 {dst_f}, {t1};\n"
        f"  @{p_sub} mul.f32 {dst_f}, {dst_f}, 0f3B000000;\n"
        f"  @{p_sub} mov.b32 {t2}, {dst_f};\n"
        f"  @{p_sub} or.b32 {t2}, {t2}, {t0};\n"
        f"  @{p_sub} mov.b32 {dst_f}, {t2};\n"
        f"  setp.eq.u32 {p_nan}, {t1}, 0x7F;\n"
        f"  @{p_nan} or.b32 {t2}, {t0}, 0x7FC00000;\n"
        f"  @{p_nan} mov.b32 {dst_f}, {t2};\n"
    )


def _emit_e5m2_u8_to_f32(dst_f: str, u8_r: str, t0: str, h0: str) -> str:
    """Bit-exact OFP8 e5m2 (0..255 in u8_r) -> IEEE f32 on sm_80 (top 8 bits of FP16)."""
    return (
        f"  shl.b32 {t0}, {u8_r}, 8;\n"
        f"  cvt.u16.u32 {h0}, {t0};\n"
        f"  cvt.f32.f16 {dst_f}, {h0};\n"
    )


def _emit_fp8_u8_to_f32(fp8_dt: str, dst_f: str, u8_r: str, arch: str,
                        t0: str, t1: str, t2: str, h0: str, h1: str, p_sub: str, p_nan: str,
                        bt0: str = "%bt0") -> str:
    if arch == "sm_89":
        op = "e4m3x2" if fp8_dt == "e4m3" else "e5m2x2"
        return (
            f"  cvt.u16.u32 {h0}, {u8_r};\n"
            f"  cvt.rn.f16x2.{op} {bt0}, {h0};\n"
            f"  mov.b32 {{{h0}, {h1}}}, {bt0};\n"
            f"  cvt.f32.f16 {dst_f}, {h0};\n"
        )
    if fp8_dt == "e4m3":
        return _emit_e4m3_u8_to_f32(dst_f, u8_r, t0, t1, t2, p_sub, p_nan)
    return _emit_e5m2_u8_to_f32(dst_f, u8_r, t0, h0)


def _emit_f32_to_e4m3_u8_sm80(dst_u: str, src_f: str, t0: str, t1: str, t2: str,
                              t3: str, ftmp: str, p_sub: str, p_nan: str) -> str:
    """Bit-exact RNE + satfinite (clamp +-448.0, NaN -> 0x7F) f32 -> OFP8 e4m3fn u8 on sm_80."""
    return (
        f"  mov.b32 {t0}, {src_f};\n"
        f"  and.b32 {t1}, {t0}, 0x80000000;\n"
        f"  and.b32 {t2}, {t0}, 0x7FFFFFFF;\n"
        f"  setp.gt.u32 {p_nan}, {t2}, 0x7F800000;\n"
        f"  min.u32 {t2}, {t2}, 0x43E00000;\n"
        f"  setp.lt.u32 {p_sub}, {t2}, 0x3C800000;\n"
        f"  sub.u32 {t3}, {t2}, 0x3C000000;\n"
        f"  shr.u32 {t0}, {t3}, 20;\n"
        f"  and.b32 {t0}, {t0}, 1;\n"
        f"  add.u32 {t3}, {t3}, 0x7FFFF;\n"
        f"  add.u32 {t3}, {t3}, {t0};\n"
        f"  shr.u32 {dst_u}, {t3}, 20;\n"
        f"  min.u32 {dst_u}, {dst_u}, 0x7E;\n"
        f"  @{p_sub} mov.b32 {ftmp}, {t2};\n"
        f"  @{p_sub} mul.f32 {ftmp}, {ftmp}, 0f44000000;\n"
        f"  @{p_sub} cvt.rni.u32.f32 {dst_u}, {ftmp};\n"
        f"  @{p_nan} mov.u32 {dst_u}, 0x7F;\n"
        f"  shr.u32 {t1}, {t1}, 24;\n"
        f"  or.b32 {dst_u}, {dst_u}, {t1};\n"
    )


def _emit_f32_to_e5m2_u8_sm80(dst_u: str, src_f: str, t0: str, t1: str, t2: str,
                              t3: str, ftmp: str, p_sub: str, p_nan: str) -> str:
    """Bit-exact RNE + satfinite (clamp +-57344.0, NaN -> 0x7F) f32 -> OFP8 e5m2 u8 on sm_80."""
    return (
        f"  mov.b32 {t0}, {src_f};\n"
        f"  and.b32 {t1}, {t0}, 0x80000000;\n"
        f"  and.b32 {t2}, {t0}, 0x7FFFFFFF;\n"
        f"  setp.gt.u32 {p_nan}, {t2}, 0x7F800000;\n"
        f"  min.u32 {t2}, {t2}, 0x47600000;\n"
        f"  setp.lt.u32 {p_sub}, {t2}, 0x38800000;\n"
        f"  sub.u32 {t3}, {t2}, 0x38000000;\n"
        f"  shr.u32 {t0}, {t3}, 21;\n"
        f"  and.b32 {t0}, {t0}, 1;\n"
        f"  add.u32 {t3}, {t3}, 0xFFFFF;\n"
        f"  add.u32 {t3}, {t3}, {t0};\n"
        f"  shr.u32 {dst_u}, {t3}, 21;\n"
        f"  min.u32 {dst_u}, {dst_u}, 0x7B;\n"
        f"  @{p_sub} mov.b32 {ftmp}, {t2};\n"
        f"  @{p_sub} mul.f32 {ftmp}, {ftmp}, 0f47800000;\n"
        f"  @{p_sub} cvt.rni.u32.f32 {dst_u}, {ftmp};\n"
        f"  @{p_nan} mov.u32 {dst_u}, 0x7F;\n"
        f"  shr.u32 {t1}, {t1}, 24;\n"
        f"  or.b32 {dst_u}, {dst_u}, {t1};\n"
    )


def _emit_f32_to_fp8_u8(fp8_dt: str, dst_u: str, src_f: str, arch: str,
                        t0: str, t1: str, t2: str, t3: str, ftmp: str,
                        h0: str, p_sub: str, p_nan: str) -> str:
    if arch == "sm_89":
        op = "e4m3x2" if fp8_dt == "e4m3" else "e5m2x2"
        return (
            f"  cvt.rn.satfinite.{op}.f32 {h0}, 0f00000000, {src_f};\n"
            f"  cvt.u32.u16 {dst_u}, {h0};\n"
            f"  and.b32 {dst_u}, {dst_u}, 0xFF;\n"
        )
    if fp8_dt == "e4m3":
        return _emit_f32_to_e4m3_u8_sm80(dst_u, src_f, t0, t1, t2, t3, ftmp, p_sub, p_nan)
    return _emit_f32_to_e5m2_u8_sm80(dst_u, src_f, t0, t1, t2, t3, ftmp, p_sub, p_nan)


def _emit_f32x2_to_fp8x2_b16(fp8_dt: str, dst_h: str, f_lo: str, f_hi: str, arch: str,
                             u0: str, u1: str, t0: str, t1: str, t2: str, t3: str,
                             ftmp: str, p_sub: str, p_nan: str) -> str:
    """Packs (f_lo -> byte0, f_hi -> byte1) into a .b16 register."""
    if arch == "sm_89":
        op = "e4m3x2" if fp8_dt == "e4m3" else "e5m2x2"
        return f"  cvt.rn.satfinite.{op}.f32 {dst_h}, {f_hi}, {f_lo};\n"
    fn = _emit_f32_to_e4m3_u8_sm80 if fp8_dt == "e4m3" else _emit_f32_to_e5m2_u8_sm80
    return (
        fn(u0, f_lo, t0, t1, t2, t3, ftmp, p_sub, p_nan)
        + fn(u1, f_hi, t0, t1, t2, t3, ftmp, p_sub, p_nan)
        + f"  shl.b32 {u1}, {u1}, 8;\n"
        + f"  or.b32 {u0}, {u0}, {u1};\n"
        + f"  cvt.u16.u32 {dst_h}, {u0};\n"
    )


def _ld_nonneg_i64(dst_u64: str, param: str, tmp_s64: str = "%rds_t") -> str:
    """Loads a signed .s64 kernel param and clamps negative values safely to 0."""
    return f"  ld.param.s64 {tmp_s64}, [{param}]; max.s64 {tmp_s64}, {tmp_s64}, 0; mov.b64 {dst_u64}, {tmp_s64};\n"


def _emit_epilogue_act(epilogue: str, f_reg: str, ft0: str, ft1: str) -> str:
    """In-place FP32 activation epilogue: none / relu / silu / gelu (fast tanh)."""
    if epilogue == "none":
        return ""
    if epilogue == "relu":
        return f"  max.f32 {f_reg}, {f_reg}, 0f00000000;\n"
    if epilogue == "silu":
        # x / (1 + exp(-x)) using fast base-2 ex2.approx.f32
        return (
            f"  mul.f32 {ft0}, {f_reg}, 0fBFB8AA3B;\n"  # -log2(e)
            f"  ex2.approx.f32 {ft0}, {ft0};\n"
            f"  add.f32 {ft0}, {ft0}, 0f3F800000;\n"
            f"  rcp.approx.f32 {ft0}, {ft0};\n"
            f"  mul.f32 {f_reg}, {f_reg}, {ft0};\n"
        )
    if epilogue == "gelu":
        # 0.5 * x * (1 + tanh(sqrt(2/pi) * (x + 0.044715 * x^3)))
        # = x / (1 + exp(-2 * sqrt(2/pi) * (x + 0.044715 * x^3)))
        return (
            f"  mul.f32 {ft0}, {f_reg}, {f_reg};\n"
            f"  mul.f32 {ft0}, {ft0}, {f_reg};\n"
            f"  fma.rn.f32 {ft0}, {ft0}, 0f3D372713, {f_reg};\n"  # 0.044715
            f"  mul.f32 {ft0}, {ft0}, 0fC0135761;\n"  # -2 * sqrt(2/pi) * log2(e) = -2.3022082
            f"  ex2.approx.f32 {ft0}, {ft0};\n"
            f"  add.f32 {ft0}, {ft0}, 0f3F800000;\n"
            f"  rcp.approx.f32 {ft0}, {ft0};\n"
            f"  mul.f32 {f_reg}, {f_reg}, {ft0};\n"
        )
    raise ValueError(f"unsupported epilogue={epilogue!r}")


# =============================================================================
# 1. Vectorized 128-bit FP8 <-> BF16 Quantize / Dequantize (sm_80 & sm_89/sm_90)
# =============================================================================

def emit_fp8_quant_bf16_ptx(fp8_dt: str = "e4m3", arch: str = "sm_80", abi: str = "plan") -> Tuple[str, str]:
    """128-bit v4.b32 vectorized BF16 -> FP8 (e4m3/e5m2) with per-tensor inv_scale.

    Params: x (bf16 [N]), y (u8/fp8 [N]), n (i64), inv_scale (f32).
    Grid: (min(16384, ceil(N / 2048)), 1), Block: (256, 1, 1).
    Runtime 16B/8B alignment guard + scalar grid-stride fallback.
    """
    if fp8_dt not in ("e4m3", "e5m2"):
        raise ValueError(f"fp8_dt must be e4m3 or e5m2, got {fp8_dt!r}")
    hdr = _hdr(arch)
    name = f"alien_fp8_quant_{fp8_dt}_bf16_{arch}"
    params = _ptr_params(["x", "y"], abi) + [".param .s64 p_n", ".param .f32 p_inv_scale"]
    params_str = ",\n  ".join(params)

    # Vector loop: 8 BF16 (16B v4.b32) -> 8 FP8 (8B v2.b32)
    vec_conv = []
    for k in range(4):
        src_b = f"%b{k}"
        vec_conv.append(
            f"  shl.b32 %r_lo, {src_b}, 16;\n"
            f"  and.b32 %r_hi, {src_b}, 0xFFFF0000;\n"
            f"  mov.b32 %f0, %r_lo; mov.b32 %f1, %r_hi;\n"
            f"  mul.f32 %f0, %f0, %f_sc; mul.f32 %f1, %f1, %f_sc;\n"
        )
        vec_conv.append(_emit_f32x2_to_fp8x2_b16(
            fp8_dt, f"%h{k}", "%f0", "%f1", arch,
            "%u0", "%u1", "%t0", "%t1", "%t2", "%t3", "%ft", "%p_sub", "%p_nan",
        ))
    vec_pack = (
        "  mov.b32 %o0, {%h0, %h1};\n"
        "  mov.b32 %o1, {%h2, %h3};\n"
    )
    scal_conv = _emit_f32_to_fp8_u8(
        fp8_dt, "%u0", "%f0", arch,
        "%t0", "%t1", "%t2", "%t3", "%ft", "%h0", "%p_sub", "%p_nan",
    )

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .reg .pred %p0, %p_sub, %p_nan;
  .reg .b16 %h<4>;
  .reg .b32 %b<4>, %o<2>;
  .reg .u32 %r_tid, %r_ctaid, %r_ncta, %r_lo, %r_hi, %u0, %u1, %t0, %t1, %t2, %t3;
  .reg .s64 %rds_t;
  .reg .u64 %rdx, %rdy, %rdn, %rd_nvec, %rd_i, %rd_tid, %rd_step, %rd_ax, %rd_ay, %rd_t;
  .reg .f32 %f_sc, %f0, %f1, %ft;

  ld.param.u64 %rdx, [p_x];
  ld.param.u64 %rdy, [p_y];
  ld.param.s64 %rds_t, [p_n]; max.s64 %rds_t, %rds_t, 0; mov.b64 %rdn, %rds_t;
  ld.param.f32 %f_sc, [p_inv_scale];

  mov.u32 %r_tid, %tid.x;
  mov.u32 %r_ctaid, %ctaid.x;
  mov.u32 %r_ncta, %nctaid.x;
  cvt.u64.u32 %rd_tid, %r_tid;
  mad.wide.u32 %rd_i, %r_ctaid, 256, %rd_tid;
  mul.wide.u32 %rd_step, %r_ncta, 256;

  // Guard 16B alignment on x (bf16) and 8B alignment on y (fp8)
  and.b64 %rd_t, %rdx, 15;
  and.b64 %rd_ax, %rdy, 7;
  or.b64 %rd_t, %rd_t, %rd_ax;
  setp.ne.u64 %p0, %rd_t, 0;
  @%p0 bra L_SCAL_FULL;

  shr.u64 %rd_nvec, %rdn, 3;
L_VEC:
  setp.ge.u64 %p0, %rd_i, %rd_nvec;
  @%p0 bra L_TAIL_INIT;
  shl.b64 %rd_ax, %rd_i, 4;
  add.u64 %rd_ax, %rdx, %rd_ax;
  ld.global.v4.b32 {{%b0, %b1, %b2, %b3}}, [%rd_ax];
{"".join(vec_conv)}{vec_pack}  shl.b64 %rd_ay, %rd_i, 3;
  add.u64 %rd_ay, %rdy, %rd_ay;
  st.global.v2.b32 [%rd_ay], {{%o0, %o1}};
  add.u64 %rd_i, %rd_i, %rd_step;
  bra L_VEC;

L_TAIL_INIT:
  shl.b64 %rd_t, %rd_nvec, 3;
  mad.wide.u32 %rd_i, %r_ctaid, 256, %rd_tid;
  add.u64 %rd_i, %rd_i, %rd_t;
  bra L_SCAL;

L_SCAL_FULL:
  mad.wide.u32 %rd_i, %r_ctaid, 256, %rd_tid;
L_SCAL:
  setp.ge.u64 %p0, %rd_i, %rdn;
  @%p0 bra L_DONE;
  shl.b64 %rd_ax, %rd_i, 1;
  add.u64 %rd_ax, %rdx, %rd_ax;
  ld.global.u16 %r_lo, [%rd_ax];
  shl.b32 %r_lo, %r_lo, 16;
  mov.b32 %f0, %r_lo;
  mul.f32 %f0, %f0, %f_sc;
{scal_conv}  add.u64 %rd_ay, %rdy, %rd_i;
  st.global.u8 [%rd_ay], %u0;
  add.u64 %rd_i, %rd_i, %rd_step;
  bra L_SCAL;

L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_fp8_dequant_bf16_ptx(fp8_dt: str = "e4m3", arch: str = "sm_80", abi: str = "plan") -> Tuple[str, str]:
    """128-bit v4.b32 vectorized FP8 (e4m3/e5m2) -> BF16 with per-tensor scale.

    Params: x (u8/fp8 [N]), y (bf16 [N]), n (i64), scale (f32).
    """
    if fp8_dt not in ("e4m3", "e5m2"):
        raise ValueError(f"fp8_dt must be e4m3 or e5m2, got {fp8_dt!r}")
    hdr = _hdr(arch)
    name = f"alien_fp8_dequant_{fp8_dt}_bf16_{arch}"
    params = _ptr_params(["x", "y"], abi) + [".param .s64 p_n", ".param .f32 p_scale"]
    params_str = ",\n  ".join(params)

    # Unpack 8 FP8 bytes from {%in0, %in1} -> 4 packed bf16x2 {%o0..%o3}
    vec_body = []
    for k in range(4):
        src_w = "%in0" if k < 2 else "%in1"
        sh_lo = (k % 2) * 16
        if arch == "sm_89":
            op = "e4m3x2" if fp8_dt == "e4m3" else "e5m2x2"
            vec_body.append(
                f"  shr.u32 %t0, {src_w}, {sh_lo};\n"
                f"  cvt.u16.u32 %h0, %t0;\n"
                f"  cvt.rn.f16x2.{op} %bt0, %h0;\n"
                f"  mov.b32 {{%h0, %h1}}, %bt0;\n"
                f"  cvt.f32.f16 %f0, %h0; cvt.f32.f16 %f1, %h1;\n"
                f"  mul.f32 %f0, %f0, %f_sc; mul.f32 %f1, %f1, %f_sc;\n"
                f"  cvt.rn.bf16x2.f32 %o{k}, %f1, %f0;\n"
            )
        else:
            vec_body.append(
                f"  shr.u32 %u0, {src_w}, {sh_lo}; and.b32 %u0, %u0, 0xFF;\n"
                + _emit_fp8_u8_to_f32(fp8_dt, "%f0", "%u0", arch, "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan")
                + f"  shr.u32 %u1, {src_w}, {sh_lo + 8}; and.b32 %u1, %u1, 0xFF;\n"
                + _emit_fp8_u8_to_f32(fp8_dt, "%f1", "%u1", arch, "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan")
                + f"  mul.f32 %f0, %f0, %f_sc; mul.f32 %f1, %f1, %f_sc;\n"
                + f"  cvt.rn.bf16x2.f32 %o{k}, %f1, %f0;\n"
            )

    scal_dec = _emit_fp8_u8_to_f32(fp8_dt, "%f0", "%u0", arch, "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan")

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .reg .pred %p0, %p_sub, %p_nan;
  .reg .b16 %h<2>;
  .reg .b32 %in<2>, %o<4>, %bt0;
  .reg .u32 %r_tid, %r_ctaid, %r_ncta, %u0, %u1, %t0, %t1, %t2;
  .reg .s64 %rds_t;
  .reg .u64 %rdx, %rdy, %rdn, %rd_nvec, %rd_i, %rd_tid, %rd_step, %rd_ax, %rd_ay, %rd_t;
  .reg .f32 %f_sc, %f0, %f1;

  ld.param.u64 %rdx, [p_x];
  ld.param.u64 %rdy, [p_y];
  ld.param.s64 %rds_t, [p_n]; max.s64 %rds_t, %rds_t, 0; mov.b64 %rdn, %rds_t;
  ld.param.f32 %f_sc, [p_scale];

  mov.u32 %r_tid, %tid.x;
  mov.u32 %r_ctaid, %ctaid.x;
  mov.u32 %r_ncta, %nctaid.x;
  cvt.u64.u32 %rd_tid, %r_tid;
  mad.wide.u32 %rd_i, %r_ctaid, 256, %rd_tid;
  mul.wide.u32 %rd_step, %r_ncta, 256;

  // Guard 8B alignment on x (fp8) and 16B alignment on y (bf16)
  and.b64 %rd_t, %rdx, 7;
  and.b64 %rd_ay, %rdy, 15;
  or.b64 %rd_t, %rd_t, %rd_ay;
  setp.ne.u64 %p0, %rd_t, 0;
  @%p0 bra L_SCAL_FULL;

  shr.u64 %rd_nvec, %rdn, 3;
L_VEC:
  setp.ge.u64 %p0, %rd_i, %rd_nvec;
  @%p0 bra L_TAIL_INIT;
  shl.b64 %rd_ax, %rd_i, 3;
  add.u64 %rd_ax, %rdx, %rd_ax;
  ld.global.v2.b32 {{%in0, %in1}}, [%rd_ax];
{"".join(vec_body)}  shl.b64 %rd_ay, %rd_i, 4;
  add.u64 %rd_ay, %rdy, %rd_ay;
  st.global.v4.b32 [%rd_ay], {{%o0, %o1, %o2, %o3}};
  add.u64 %rd_i, %rd_i, %rd_step;
  bra L_VEC;

L_TAIL_INIT:
  shl.b64 %rd_t, %rd_nvec, 3;
  mad.wide.u32 %rd_i, %r_ctaid, 256, %rd_tid;
  add.u64 %rd_i, %rd_i, %rd_t;
  bra L_SCAL;

L_SCAL_FULL:
  mad.wide.u32 %rd_i, %r_ctaid, 256, %rd_tid;
L_SCAL:
  setp.ge.u64 %p0, %rd_i, %rdn;
  @%p0 bra L_DONE;
  add.u64 %rd_ax, %rdx, %rd_i;
  ld.global.u8 %u0, [%rd_ax];
{scal_dec}  mul.f32 %f0, %f0, %f_sc;
  cvt.rn.bf16.f32 %h0, %f0;
  shl.b64 %rd_ay, %rd_i, 1;
  add.u64 %rd_ay, %rdy, %rd_ay;
  st.global.b16 [%rd_ay], %h0;
  add.u64 %rd_i, %rd_i, %rd_step;
  bra L_SCAL;

L_DONE:
  ret;
}}
"""
    return name, ptx


# =============================================================================
# 2. Fused jagged_dense_bmm & jagged_jagged_bmm (Tensor Core BF16 & FP8)
# =============================================================================

def jagged_dense_bmm_grid(B: int, max_L: int, N: int) -> Tuple[int, int]:
    """2D static CUDA-Graph-safe grid (gx, gy) for jagged_dense_bmm (bx=128)."""
    n_tiles = max(1, (int(N) + 63) // 64)
    m_tiles = max(1, (int(max_L) + 63) // 64)
    return max(1, int(B) * n_tiles), m_tiles


def jagged_jagged_bmm_grid(B: int, K: int, N: int) -> Tuple[int, int]:
    """2D static CUDA-Graph-safe grid (gx, gy) for jagged_jagged_bmm (bx=128)."""
    n_tiles = max(1, (int(N) + 63) // 64)
    k_tiles = max(1, (int(K) + 63) // 64)
    return max(1, int(B) * n_tiles), k_tiles


def _emit_bmm_store_epilogue(out_dt: str, arch: str, has_bias: bool, epilogue: str,
                             ptr_o: str, ptr_bias: str, row_stride_reg: str,
                             is_jagged: bool) -> str:
    """Emits vectorized 32x32 (2 m16 x 4 n8) epilogue store for 4-warp BM=64, BN=64 CTA."""
    lines: List[str] = []
    if out_dt == "bf16":
        lines.append(f"  and.b64 %rd_t0, {ptr_o}, 3; and.b64 %rd_t1, {row_stride_reg}, 1; or.b64 %rd_t0, %rd_t0, %rd_t1; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    elif out_dt == "f32":
        lines.append(f"  and.b64 %rd_t0, {ptr_o}, 7; and.b64 %rd_t1, {row_stride_reg}, 1; or.b64 %rd_t0, %rd_t0, %rd_t1; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    else:
        lines.append(f"  and.b64 %rd_t0, {ptr_o}, 1; and.b64 %rd_t1, {row_stride_reg}, 1; or.b64 %rd_t0, %rd_t0, %rd_t1; setp.eq.u64 %p_oaln, %rd_t0, 0;")

    for mi in range(2):
        for ni in range(4):
            lines.append(f"  add.u32 %r_lr0, %r_wmr, {mi * 16};")
            lines.append("  add.u32 %r_lr1, %r_lr0, 8;")
            lines.append(f"  add.u32 %r_lc0, %r_wnc, {ni * 8};")
            lines.append("  add.u32 %r_lc1, %r_lc0, 1;")
            lines.append("  cvt.u64.u32 %rd_t0, %r_lr0; add.u64 %rd_gr0, %rd_m0, %rd_t0;")
            lines.append("  cvt.u64.u32 %rd_t1, %r_lr1; add.u64 %rd_gr1, %rd_m0, %rd_t1;")
            lines.append("  cvt.u64.u32 %rd_t0, %r_lc0; add.u64 %rd_gc0, %rd_n0, %rd_t0;")
            lines.append("  cvt.u64.u32 %rd_t1, %r_lc1; add.u64 %rd_gc1, %rd_n0, %rd_t1;")
            lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_mlim;")
            lines.append("  setp.lt.u64 %p_r1, %rd_gr1, %rd_mlim;")
            lines.append("  setp.lt.u64 %p_c0, %rd_gc0, %rd_N;")
            lines.append("  setp.lt.u64 %p_c1, %rd_gc1, %rd_N;")
            lines.append("  and.pred %p_pair, %p_c1, %p_oaln;")

            if has_bias:
                lines.append("  mov.f32 %f_b0, 0f00000000; mov.f32 %f_b1, 0f00000000;")
                lines.append(f"  @%p_c0 shl.b64 %rd_t0, %rd_gc0, 2; @%p_c0 add.u64 %rd_t0, {ptr_bias}, %rd_t0; @%p_c0 ld.global.f32 %f_b0, [%rd_t0];")
                lines.append(f"  @%p_c1 shl.b64 %rd_t1, %rd_gc1, 2; @%p_c1 add.u64 %rd_t1, {ptr_bias}, %rd_t1; @%p_c1 ld.global.f32 %f_b1, [%rd_t1];")

            for qi, b_reg in [(0, "%f_b0"), (1, "%f_b1"), (2, "%f_b0"), (3, "%f_b1")]:
                acc = f"%c_{mi}_{ni}_{qi}"
                lines.append(f"  mul.f32 {acc}, {acc}, %f_absc;")
                if has_bias:
                    lines.append(f"  add.f32 {acc}, {acc}, {b_reg};")
                act_s = _emit_epilogue_act(epilogue, acc, "%ft0", "%ft1")
                if act_s:
                    lines.append(act_s.rstrip())
                if out_dt in ("e4m3", "e5m2"):
                    lines.append(f"  mul.f32 {acc}, {acc}, %f_osc;")

            for ri, (r_pred, r_reg, q0, q1) in enumerate([("%p_r0", "%rd_gr0", 0, 1), ("%p_r1", "%rd_gr1", 2, 3)]):
                a0, a1 = f"%c_{mi}_{ni}_{q0}", f"%c_{mi}_{ni}_{q1}"
                lines.append(f"  and.pred %p_ok, {r_pred}, %p_c0;")
                lines.append(f"  @!%p_ok bra L_ST_{mi}_{ni}_{ri};")
                if is_jagged:
                    lines.append(f"  add.u64 %rd_row, %rd_seq_s, {r_reg};")
                    lines.append(f"  mad.lo.u64 %rd_idx, %rd_row, {row_stride_reg}, %rd_gc0;")
                else:
                    lines.append(f"  mad.lo.u64 %rd_idx, {r_reg}, {row_stride_reg}, %rd_gc0;")
                    lines.append("  add.u64 %rd_idx, %rd_obatch, %rd_idx;")
                if out_dt == "bf16":
                    lines.append(f"  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, {ptr_o}, %rd_idx;")
                    lines.append(f"  cvt.rn.bf16x2.f32 %b0, {a1}, {a0};")
                    lines.append("  @%p_pair st.global.b32 [%rd_idx], %b0;")
                    lines.append("  @!%p_pair mov.b32 {%h0, %h1}, %b0; @!%p_pair st.global.b16 [%rd_idx], %h0;")
                    lines.append("  and.pred %p0, %p_c1, !%p_oaln; @%p0 st.global.b16 [%rd_idx+2], %h1;")
                elif out_dt == "f32":
                    lines.append(f"  shl.b64 %rd_idx, %rd_idx, 2; add.u64 %rd_idx, {ptr_o}, %rd_idx;")
                    lines.append(f"  @%p_pair st.global.v2.f32 [%rd_idx], {{{a0}, {a1}}};")
                    lines.append(f"  @!%p_pair st.global.f32 [%rd_idx], {a0};")
                    lines.append(f"  and.pred %p0, %p_c1, !%p_oaln; @%p0 st.global.f32 [%rd_idx+4], {a1};")
                else:
                    lines.append(_emit_f32x2_to_fp8x2_b16(
                        out_dt, "%h0", a0, a1, arch,
                        "%u0", "%u1", "%t0", "%t1", "%t2", "%t3", "%ft0", "%p_sub", "%p_nan",
                    ).rstrip())
                    lines.append(f"  add.u64 %rd_idx, {ptr_o}, %rd_idx;")
                    lines.append("  @%p_pair st.global.b16 [%rd_idx], %h0;")
                    lines.append("  @!%p_pair cvt.u32.u16 %u0, %h0; @!%p_pair st.global.u8 [%rd_idx], %u0;")
                    lines.append("  and.pred %p0, %p_c1, !%p_oaln; @%p0 shr.u32 %u0, %u0, 8; @%p0 st.global.u8 [%rd_idx+1], %u0;")
                lines.append(f"L_ST_{mi}_{ni}_{ri}:")
    return "\n".join(lines) + "\n"


def emit_jagged_dense_bmm_ptx(
    dt: str = "bf16",
    out_dt: str = "bf16",
    arch: str = "sm_80",
    trans_y: bool = False,
    has_bias: bool = False,
    epilogue: str = "none",
    abi: str = "plan",
) -> Tuple[str, str]:
    """Fused jagged_dense_bmm: O_jag[offsets[b]+i, :] = act(ab_scale * X_jag[offsets[b]+i, :] @ Y_dense[b] + bias).

    Supports:
      - dt='bf16' (arch='sm_80'): Ampere/Hopper mma.sync.aligned.m16n8k16 BF16 Tensor Cores, BM=64, BN=64, BK=32.
      - dt in ('e4m3','e5m2') (arch='sm_89'): Native Ada/Hopper mma.sync.aligned.m16n8k32 FP8 Tensor Cores, BM=64, BN=64, BK=64.
      - dt in ('e4m3','e5m2') (arch='sm_80'): Exact OFP8 decode -> Ampere m16n8k16 BF16 Tensor Cores (live on A100!).

    Params:
      x (dt [total_L, K]), y (dt [B, K, N] or [B, N, K] if trans_y),
      offsets (i32 [B+1]), [bias (f32 [N]) if has_bias], out (out_dt [total_L, N]),
      B (i64), total_L (i64), K (i64), N (i64), ab_scale (f32), out_inv_scale (f32).

    Grid: jagged_dense_bmm_grid(B, max_L, N), Block: (128, 1, 1).
    Zero padding, zero HBM temp buffers, clamped offsets (never OOB), 100% CUDA-Graph-safe.
    """
    if dt not in VALID_DTYPES:
        raise ValueError(f"dt={dt!r} not in {VALID_DTYPES}")
    if out_dt not in VALID_OUT_DTYPES:
        raise ValueError(f"out_dt={out_dt!r} not in {VALID_OUT_DTYPES}")
    if epilogue not in VALID_EPILOGUES:
        raise ValueError(f"epilogue={epilogue!r} not in {VALID_EPILOGUES}")
    if dt == "bf16" and arch == "sm_89":
        arch = "sm_80"
    hdr = _hdr(arch)
    native_fp8 = (arch == "sm_89" and dt in ("e4m3", "e5m2"))
    ty_s = "ty1" if trans_y else "ty0"
    bi_s = "b1" if has_bias else "b0"
    name = f"alien_jag_dense_bmm_{dt}_{out_dt}_{ty_s}_{bi_s}_{epilogue}_{arch}"

    ptr_list = ["x", "y", "off"] + (["bias"] if has_bias else []) + ["out"]
    params = _ptr_params(ptr_list, abi) + [
        ".param .s64 p_B", ".param .s64 p_total_L", ".param .s64 p_K", ".param .s64 p_N",
        ".param .f32 p_ab_scale", ".param .f32 p_out_inv_scale",
    ]
    params_str = ",\n  ".join(params)

    # Tile sizes & shared memory geometry (always 16B-aligned stride = 80B = 20 words, bank-conflict-free!):
    # sm_80 (BF16 or FP8->BF16): BM=64, BN=64, BK=32, smem_stride = 40 bf16 = 80 bytes -> 64*80 = 5120 B each
    # sm_89 (native FP8):        BM=64, BN=64, BK=64, smem_stride = 80 bytes           -> 64*80 = 5120 B each
    BK = 64 if native_fp8 else 32
    SM_STRIDE_B = 80
    SM_BYTES = 64 * SM_STRIDE_B
    MMA_K = 32 if native_fp8 else 16
    K_STEPS = BK // MMA_K  # 2

    load_a_lines: List[str] = []
    load_b_lines: List[str] = []
    if native_fp8:
        for it, r_off in enumerate((0, 32)):
            load_a_lines.append(f"  add.u32 %r_lr0, %r_lrow, {r_off};")
            load_a_lines.append("  cvt.u64.u32 %rd_t0, %r_lr0; add.u64 %rd_gr0, %rd_m0, %rd_t0;")
            load_a_lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_mlim;")
            load_a_lines.append("  add.u64 %rd_row, %rd_seq_s, %rd_gr0;")
            load_a_lines.append(f"  mad.lo.u32 %r_sm, %r_lr0, {SM_STRIDE_B}, %r_lcol;")
            load_a_lines.append("  add.u32 %r_sm, %r_sm, %r_sma_base;")
            load_a_lines.append("  cvt.u64.u32 %rd_t1, %r_lcol; add.u64 %rd_gc0, %rd_k0, %rd_t1;")
            load_a_lines.append("  add.u64 %rd_t0, %rd_gc0, 16; setp.le.and.u64 %p_ok, %rd_t0, %rd_K, %p_r0;")
            load_a_lines.append("  mad.lo.u64 %rd_idx, %rd_row, %rd_K, %rd_gc0; add.u64 %rd_idx, %rdx, %rd_idx;")
            load_a_lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
            load_a_lines.append(f"  @!%p_ok bra L_LA_SLOW_{it};")
            load_a_lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
            load_a_lines.append("  st.shared.v4.b32 [%r_sm], {%v0, %v1, %v2, %v3};")
            load_a_lines.append(f"  bra L_LA_END_{it};")
            load_a_lines.append(f"L_LA_SLOW_{it}:")
            load_a_lines.append("  mov.u32 %r_j, 0;")
            load_a_lines.append(f"L_LA_SL_{it}:")
            load_a_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
            load_a_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_K, %p_r0;")
            load_a_lines.append("  mov.u32 %u0, 0;")
            load_a_lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
            load_a_lines.append("  add.u32 %r_t0, %r_sm, %r_j; st.shared.u8 [%r_t0], %u0;")
            load_a_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 16; @%p0 bra L_LA_SL_{it};")
            load_a_lines.append(f"L_LA_END_{it}:")

            if trans_y:
                load_b_lines.append(f"  add.u32 %r_lr0, %r_lrow, {r_off};")
                load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_lr0; add.u64 %rd_gr0, %rd_n0, %rd_t0;")
                load_b_lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_N;")
                load_b_lines.append(f"  mad.lo.u32 %r_sm, %r_lr0, {SM_STRIDE_B}, %r_lcol;")
                load_b_lines.append("  add.u32 %r_sm, %r_sm, %r_smb_base;")
                load_b_lines.append("  cvt.u64.u32 %rd_t1, %r_lcol; add.u64 %rd_gc0, %rd_k0, %rd_t1;")
                load_b_lines.append("  add.u64 %rd_t0, %rd_gc0, 16; setp.le.and.u64 %p_ok, %rd_t0, %rd_K, %p_r0;")
                load_b_lines.append("  mad.lo.u64 %rd_idx, %rd_gr0, %rd_K, %rd_gc0; add.u64 %rd_idx, %rd_ybatch, %rd_idx;")
                load_b_lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
                load_b_lines.append(f"  @!%p_ok bra L_LB_SLOW_{it};")
                load_b_lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                load_b_lines.append("  st.shared.v4.b32 [%r_sm], {%v0, %v1, %v2, %v3};")
                load_b_lines.append(f"  bra L_LB_END_{it};")
                load_b_lines.append(f"L_LB_SLOW_{it}:")
                load_b_lines.append("  mov.u32 %r_j, 0;")
                load_b_lines.append(f"L_LB_SL_{it}:")
                load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                load_b_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_K, %p_r0;")
                load_b_lines.append("  mov.u32 %u0, 0;")
                load_b_lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
                load_b_lines.append("  add.u32 %r_t0, %r_sm, %r_j; st.shared.u8 [%r_t0], %u0;")
                load_b_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 16; @%p0 bra L_LB_SL_{it};")
                load_b_lines.append(f"L_LB_END_{it}:")
            else:
                load_b_lines.append(f"  add.u32 %r_lr0, %r_lrow, {r_off};")
                load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_lr0; add.u64 %rd_gr0, %rd_k0, %rd_t0;")
                load_b_lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_K;")
                load_b_lines.append("  cvt.u64.u32 %rd_t1, %r_lcol; add.u64 %rd_gc0, %rd_n0, %rd_t1;")
                load_b_lines.append("  mad.lo.u64 %rd_idx, %rd_gr0, %rd_N, %rd_gc0; add.u64 %rd_idx, %rd_ybatch, %rd_idx;")
                load_b_lines.append(f"  mad.lo.u32 %r_sm, %r_lcol, {SM_STRIDE_B}, %r_lr0; add.u32 %r_sm, %r_sm, %r_smb_base;")
                load_b_lines.append("  add.u64 %rd_t0, %rd_gc0, 16; setp.le.and.u64 %p_ok, %rd_t0, %rd_N, %p_r0;")
                load_b_lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
                load_b_lines.append(f"  @!%p_ok bra L_LB_TRS_{it};")
                load_b_lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                for vk in range(4):
                    load_b_lines.append(
                        f"  mov.b32 %u0, %v{vk}; st.shared.u8 [%r_sm+{(4 * vk) * SM_STRIDE_B}], %u0;"
                        f" shr.u32 %u0, %u0, 8; st.shared.u8 [%r_sm+{(4 * vk + 1) * SM_STRIDE_B}], %u0;"
                        f" shr.u32 %u0, %u0, 8; st.shared.u8 [%r_sm+{(4 * vk + 2) * SM_STRIDE_B}], %u0;"
                        f" shr.u32 %u0, %u0, 8; st.shared.u8 [%r_sm+{(4 * vk + 3) * SM_STRIDE_B}], %u0;"
                    )
                load_b_lines.append(f"  bra L_LB_TRE_{it};")
                load_b_lines.append(f"L_LB_TRS_{it}:")
                load_b_lines.append("  mov.u32 %r_j, 0;")
                load_b_lines.append(f"L_LB_TR_{it}:")
                load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                load_b_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_N, %p_r0;")
                load_b_lines.append("  mov.u32 %u0, 0;")
                load_b_lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
                load_b_lines.append(f"  mad.lo.u32 %r_t0, %r_j, {SM_STRIDE_B}, %r_sm; st.shared.u8 [%r_t0], %u0;")
                load_b_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 16; @%p0 bra L_LB_TR_{it};")
                load_b_lines.append(f"L_LB_TRE_{it}:")
    else:
        # sm_80 BF16 or sm_80 FP8->BF16: BM=64, BN=64, BK=32, smem_stride = 40 bf16 = 80 bytes
        # 128 threads = 32 rows (tid >> 2) x 4 col-groups of 8 elems ((tid & 3) * 8)
        for it, r_off in enumerate((0, 32)):
            load_a_lines.append(f"  add.u32 %r_lr0, %r_lrow, {r_off};")
            load_a_lines.append("  cvt.u64.u32 %rd_t0, %r_lr0; add.u64 %rd_gr0, %rd_m0, %rd_t0;")
            load_a_lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_mlim;")
            load_a_lines.append("  add.u64 %rd_row, %rd_seq_s, %rd_gr0;")
            load_a_lines.append("  shl.b32 %r_t0, %r_lcol, 1; mad.lo.u32 %r_sm, %r_lr0, 80, %r_t0;")
            load_a_lines.append("  add.u32 %r_sm, %r_sm, %r_sma_base;")
            load_a_lines.append("  cvt.u64.u32 %rd_t1, %r_lcol; add.u64 %rd_gc0, %rd_k0, %rd_t1;")
            if dt == "bf16":
                load_a_lines.append("  add.u64 %rd_t0, %rd_gc0, 8; setp.le.and.u64 %p_ok, %rd_t0, %rd_K, %p_r0;")
                load_a_lines.append("  mad.lo.u64 %rd_idx, %rd_row, %rd_K, %rd_gc0; shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rdx, %rd_idx;")
                load_a_lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
                load_a_lines.append(f"  @!%p_ok bra L_LA_SLOW_{it};")
                load_a_lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                load_a_lines.append("  st.shared.v4.b32 [%r_sm], {%v0, %v1, %v2, %v3};")
                load_a_lines.append(f"  bra L_LA_END_{it};")
                load_a_lines.append(f"L_LA_SLOW_{it}:")
                load_a_lines.append("  mov.u32 %r_j, 0;")
                load_a_lines.append(f"L_LA_SL_{it}:")
                load_a_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                load_a_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_K, %p_r0;")
                load_a_lines.append("  mov.b16 %h0, 0;")
                load_a_lines.append("  @%p_ok shl.b64 %rd_t0, %rd_t0, 1; @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.b16 %h0, [%rd_t0];")
                load_a_lines.append("  shl.b32 %r_t0, %r_j, 1; add.u32 %r_t0, %r_sm, %r_t0; st.shared.b16 [%r_t0], %h0;")
                load_a_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_LA_SL_{it};")
                load_a_lines.append(f"L_LA_END_{it}:")
            else:
                # sm_80 FP8 (e4m3/e5m2) -> decode exact OFP8 -> BF16 into smem_a!
                load_a_lines.append("  mad.lo.u64 %rd_idx, %rd_row, %rd_K, %rd_gc0; add.u64 %rd_idx, %rdx, %rd_idx;")
                load_a_lines.append("  mov.u32 %r_j, 0;")
                load_a_lines.append(f"L_LA_FP8_{it}:")
                load_a_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                load_a_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_K, %p_r0;")
                load_a_lines.append("  mov.u32 %u0, 0;")
                load_a_lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
                load_a_lines.append(_emit_fp8_u8_to_f32(dt, "%ft0", "%u0", "sm_80", "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan").rstrip())
                load_a_lines.append("  cvt.rn.bf16.f32 %h0, %ft0;")
                load_a_lines.append("  shl.b32 %r_t0, %r_j, 1; add.u32 %r_t0, %r_sm, %r_t0; st.shared.b16 [%r_t0], %h0;")
                load_a_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_LA_FP8_{it};")

            # Load B_t[n_local, k_local] for sm_80
            if trans_y:
                load_b_lines.append(f"  add.u32 %r_lr0, %r_lrow, {r_off};")
                load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_lr0; add.u64 %rd_gr0, %rd_n0, %rd_t0;")
                load_b_lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_N;")
                load_b_lines.append("  shl.b32 %r_t0, %r_lcol, 1; mad.lo.u32 %r_sm, %r_lr0, 80, %r_t0;")
                load_b_lines.append("  add.u32 %r_sm, %r_sm, %r_smb_base;")
                load_b_lines.append("  cvt.u64.u32 %rd_t1, %r_lcol; add.u64 %rd_gc0, %rd_k0, %rd_t1;")
                if dt == "bf16":
                    load_b_lines.append("  add.u64 %rd_t0, %rd_gc0, 8; setp.le.and.u64 %p_ok, %rd_t0, %rd_K, %p_r0;")
                    load_b_lines.append("  mad.lo.u64 %rd_idx, %rd_gr0, %rd_K, %rd_gc0; shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rd_ybatch, %rd_idx;")
                    load_b_lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
                    load_b_lines.append(f"  @!%p_ok bra L_LB_SLOW_{it};")
                    load_b_lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                    load_b_lines.append("  st.shared.v4.b32 [%r_sm], {%v0, %v1, %v2, %v3};")
                    load_b_lines.append(f"  bra L_LB_END_{it};")
                    load_b_lines.append(f"L_LB_SLOW_{it}:")
                    load_b_lines.append("  mov.u32 %r_j, 0;")
                    load_b_lines.append(f"L_LB_SL_{it}:")
                    load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                    load_b_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_K, %p_r0;")
                    load_b_lines.append("  mov.b16 %h0, 0;")
                    load_b_lines.append("  @%p_ok shl.b64 %rd_t0, %rd_t0, 1; @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.b16 %h0, [%rd_t0];")
                    load_b_lines.append("  shl.b32 %r_t0, %r_j, 1; add.u32 %r_t0, %r_sm, %r_t0; st.shared.b16 [%r_t0], %h0;")
                    load_b_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_LB_SL_{it};")
                    load_b_lines.append(f"L_LB_END_{it}:")
                else:
                    load_b_lines.append("  mad.lo.u64 %rd_idx, %rd_gr0, %rd_K, %rd_gc0; add.u64 %rd_idx, %rd_ybatch, %rd_idx;")
                    load_b_lines.append("  mov.u32 %r_j, 0;")
                    load_b_lines.append(f"L_LB_FP8_{it}:")
                    load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                    load_b_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_K, %p_r0;")
                    load_b_lines.append("  mov.u32 %u0, 0;")
                    load_b_lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
                    load_b_lines.append(_emit_fp8_u8_to_f32(dt, "%ft0", "%u0", "sm_80", "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan").rstrip())
                    load_b_lines.append("  cvt.rn.bf16.f32 %h0, %ft0;")
                    load_b_lines.append("  shl.b32 %r_t0, %r_j, 1; add.u32 %r_t0, %r_sm, %r_t0; st.shared.b16 [%r_t0], %h0;")
                    load_b_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_LB_FP8_{it};")
            else:
                # Non-transposed Y [B, K, N]: 128-bit v4.b32 fast path along N + unrolled transposed smem stores!
                load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_lrow; add.u64 %rd_gr0, %rd_k0, %rd_t0;")
                load_b_lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_K;")
                load_b_lines.append(f"  add.u32 %r_lr0, %r_lcol, {r_off};")
                load_b_lines.append("  cvt.u64.u32 %rd_t1, %r_lr0; add.u64 %rd_gc0, %rd_n0, %rd_t1;")
                if dt == "bf16":
                    load_b_lines.append("  mad.lo.u64 %rd_idx, %rd_gr0, %rd_N, %rd_gc0; shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rd_ybatch, %rd_idx;")
                    load_b_lines.append("  shl.b32 %r_t1, %r_lrow, 1; mad.lo.u32 %r_sm, %r_lr0, 80, %r_t1; add.u32 %r_sm, %r_sm, %r_smb_base;")
                    load_b_lines.append("  add.u64 %rd_t0, %rd_gc0, 8; setp.le.and.u64 %p_ok, %rd_t0, %rd_N, %p_r0;")
                    load_b_lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
                    load_b_lines.append(f"  @!%p_ok bra L_LB_TRS_{it};")
                    load_b_lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                    for vk in range(4):
                        load_b_lines.append(f"  mov.b32 {{%h0, %h1}}, %v{vk}; st.shared.b16 [%r_sm+{(2 * vk) * 80}], %h0; st.shared.b16 [%r_sm+{(2 * vk + 1) * 80}], %h1;")
                    load_b_lines.append(f"  bra L_LB_TRE_{it};")
                    load_b_lines.append(f"L_LB_TRS_{it}:")
                    load_b_lines.append("  mov.u32 %r_j, 0;")
                    load_b_lines.append(f"L_LB_TR_{it}:")
                    load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                    load_b_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_N, %p_r0;")
                    load_b_lines.append("  mov.b16 %h0, 0;")
                    load_b_lines.append("  @%p_ok shl.b64 %rd_t0, %rd_t0, 1; @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.b16 %h0, [%rd_t0];")
                    load_b_lines.append("  mad.lo.u32 %r_t0, %r_j, 80, %r_sm; st.shared.b16 [%r_t0], %h0;")
                    load_b_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_LB_TR_{it};")
                    load_b_lines.append(f"L_LB_TRE_{it}:")
                else:
                    load_b_lines.append("  mad.lo.u64 %rd_idx, %rd_gr0, %rd_N, %rd_gc0; add.u64 %rd_idx, %rd_ybatch, %rd_idx;")
                    load_b_lines.append("  mov.u32 %r_j, 0;")
                    load_b_lines.append(f"L_LB_TRFP8_{it}:")
                    load_b_lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                    load_b_lines.append("  setp.lt.and.u64 %p_ok, %rd_t1, %rd_N, %p_r0;")
                    load_b_lines.append("  mov.u32 %u0, 0;")
                    load_b_lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
                    load_b_lines.append(_emit_fp8_u8_to_f32(dt, "%ft0", "%u0", "sm_80", "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan").rstrip())
                    load_b_lines.append("  cvt.rn.bf16.f32 %h0, %ft0;")
                    load_b_lines.append("  add.u32 %r_t0, %r_lr0, %r_j; shl.b32 %r_t1, %r_lrow, 1; mad.lo.u32 %r_sm, %r_t0, 80, %r_t1;")
                    load_b_lines.append("  add.u32 %r_sm, %r_sm, %r_smb_base; st.shared.b16 [%r_sm], %h0;")
                    load_b_lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_LB_TRFP8_{it};")

    # Tensor Core MMA body: 2 k-steps (32 each on sm_89, 16 each on sm_80), 2 m-tiles x 4 n-tiles
    mma_lines: List[str] = []
    mma_op = (
        f"mma.sync.aligned.m16n8k32.row.col.f32.{dt}.{dt}.f32"
        if native_fp8 else
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    )
    k_step_bytes = 32 if native_fp8 else 32  # 32 FP8 bytes == 16 BF16 elements == 32 bytes!
    k_half_bytes = 16  # 16 FP8 bytes == 8 BF16 elements == 16 bytes!
    for ks in range(K_STEPS):
        k_byte_off = ks * k_step_bytes
        # Preload A fragments for mi=0,1
        for mi in range(2):
            row0_off = mi * 16 * SM_STRIDE_B + k_byte_off
            row8_off = (mi * 16 + 8) * SM_STRIDE_B + k_byte_off
            mma_lines.append(f"  ld.shared.b32 %a{mi}_0, [%r_sra+{row0_off}];")
            mma_lines.append(f"  ld.shared.b32 %a{mi}_1, [%r_sra+{row8_off}];")
            mma_lines.append(f"  ld.shared.b32 %a{mi}_2, [%r_sra+{row0_off + k_half_bytes}];")
            mma_lines.append(f"  ld.shared.b32 %a{mi}_3, [%r_sra+{row8_off + k_half_bytes}];")
        for ni in range(4):
            bn_off = ni * 8 * SM_STRIDE_B + k_byte_off
            mma_lines.append(f"  ld.shared.b32 %b0, [%r_srb+{bn_off}];")
            mma_lines.append(f"  ld.shared.b32 %b1, [%r_srb+{bn_off + k_half_bytes}];")
            for mi in range(2):
                mma_lines.append(
                    f"  {mma_op} {{%c_{mi}_{ni}_0,%c_{mi}_{ni}_1,%c_{mi}_{ni}_2,%c_{mi}_{ni}_3}}, "
                    f"{{%a{mi}_0,%a{mi}_1,%a{mi}_2,%a{mi}_3}}, {{%b0,%b1}}, "
                    f"{{%c_{mi}_{ni}_0,%c_{mi}_{ni}_1,%c_{mi}_{ni}_2,%c_{mi}_{ni}_3}};"
                )

    acc_decls = ", ".join(f"%c_{mi}_{ni}_{qi}" for mi in range(2) for ni in range(4) for qi in range(4))
    acc_zeros = "\n".join(f"  mov.f32 %c_{mi}_{ni}_{qi}, 0f00000000;" for mi in range(2) for ni in range(4) for qi in range(4))
    eb_y = 1 if dt in ("e4m3", "e5m2") else 2
    bias_decl = "  .reg .u64 %rdb;\n" if has_bias else ""
    bias_ld = "  ld.param.u64 %rdb, [p_bias];\n" if has_bias else ""
    ep_str = _emit_bmm_store_epilogue(out_dt, arch, has_bias, epilogue, "%rdo", "%rdb", "%rd_N", is_jagged=True)

    lcol_shift = 4 if native_fp8 else 3  # 16 bytes vs 8 bf16 elems

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 16 .b8 smem_a[{SM_BYTES}];
  .shared .align 16 .b8 smem_b[{SM_BYTES}];
  .reg .pred %p0, %p_r0, %p_r1, %p_c0, %p_c1, %p_ok, %p_oaln, %p_pair, %p_sub, %p_nan;
  .reg .b16 %h<2>;
  .reg .b32 %v<4>, %a0_<4>, %a1_<4>, %b<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_grp, %r_csub, %r_wm, %r_wn, %r_wmr, %r_wnc;
  .reg .u32 %r_lrow, %r_lcol, %r_lr0, %r_lr1, %r_lc0, %r_lc1, %r_sm, %r_sma_base, %r_smb_base;
  .reg .u32 %r_sra, %r_srb, %r_j, %r_t0, %r_t1, %u0, %u1, %t0, %t1, %t2, %t3;
  .reg .s32 %rs_s, %rs_e;
  .reg .s64 %rds_t;
  .reg .u64 %rdx, %rdy, %rdoff, %rdo, %rd_B, %rd_totL, %rd_K, %rd_N;
{bias_decl}  .reg .u64 %rd_ntiles, %rd_b, %rd_nt, %rd_mt, %rd_m0, %rd_n0, %rd_k0;
  .reg .u64 %rd_seq_s, %rd_seq_e, %rd_mlim, %rd_ybatch, %rd_gr0, %rd_gr1, %rd_gc0, %rd_gc1, %rd_row, %rd_idx, %rd_t0, %rd_t1;
  .reg .f32 %f_absc, %f_osc, %f_b0, %f_b1, %ft0, %ft1;
  .reg .f32 {acc_decls};

  ld.param.u64 %rdx, [p_x];
  ld.param.u64 %rdy, [p_y];
  ld.param.u64 %rdoff, [p_off];
{bias_ld}  ld.param.u64 %rdo, [p_out];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totL", "p_total_L")}{_ld_nonneg_i64("%rd_K", "p_K")}{_ld_nonneg_i64("%rd_N", "p_N")}  ld.param.f32 %f_absc, [p_ab_scale];
  ld.param.f32 %f_osc, [p_out_inv_scale];

  // Decode 2D grid: gx = B * n_tiles, gy = m_tiles
  add.u64 %rd_t0, %rd_N, 63;
  shr.u64 %rd_ntiles, %rd_t0, 6;
  max.u64 %rd_ntiles, %rd_ntiles, 1;
  mov.u32 %r_t0, %ctaid.x;
  cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_ntiles;
  rem.u64 %rd_nt, %rd_t0, %rd_ntiles;
  setp.ge.u64 %p0, %rd_b, %rd_B;
  @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.y;
  cvt.u64.u32 %rd_mt, %r_t0;
  shl.b64 %rd_m0, %rd_mt, 6;
  shl.b64 %rd_n0, %rd_nt, 6;
  setp.ge.u64 %p0, %rd_n0, %rd_N;
  @%p0 bra L_DONE;

  // Read & clamp jagged offsets [offsets[b], offsets[b+1]) safely to [0, total_L]
  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_t0, %rdoff, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t0];
  ld.global.s32 %rs_e, [%rd_t0+4];
  max.s32 %rs_s, %rs_s, 0;
  cvt.u64.u32 %rd_seq_s, %rs_s;
  min.u64 %rd_seq_s, %rd_seq_s, %rd_totL;
  max.s32 %rs_e, %rs_e, 0;
  cvt.u64.u32 %rd_seq_e, %rs_e;
  min.u64 %rd_seq_e, %rd_seq_e, %rd_totL;
  max.u64 %rd_seq_e, %rd_seq_e, %rd_seq_s;
  sub.u64 %rd_mlim, %rd_seq_e, %rd_seq_s;
  setp.ge.u64 %p0, %rd_m0, %rd_mlim;
  @%p0 bra L_DONE;

  // Batch base pointer in dense Y: y + b * K * N * eb_y
  mul.lo.u64 %rd_t0, %rd_K, %rd_N;
  mul.lo.u64 %rd_t0, %rd_b, %rd_t0;
  {"shl.b64 %rd_t0, %rd_t0, 1;" if eb_y == 2 else ""}
  add.u64 %rd_ybatch, %rdy, %rd_t0;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.u32 %r_warp, %r_tid, 5;
  shr.u32 %r_grp, %r_lane, 2;
  and.b32 %r_csub, %r_lane, 3;
  shr.u32 %r_wm, %r_warp, 1;
  and.b32 %r_wn, %r_warp, 1;
  shl.b32 %r_wmr, %r_wm, 5; add.u32 %r_wmr, %r_wmr, %r_grp;
  shl.b32 %r_wnc, %r_wn, 5; shl.b32 %r_t0, %r_csub, 1; add.u32 %r_wnc, %r_wnc, %r_t0;

  shr.u32 %r_lrow, %r_tid, 2;
  and.b32 %r_lcol, %r_tid, 3;
  shl.b32 %r_lcol, %r_lcol, {lcol_shift};

  mov.u32 %r_sma_base, smem_a;
  mov.u32 %r_smb_base, smem_b;
  // Per-lane MMA read base pointers into smem_a and smem_b
  shl.b32 %r_t0, %r_csub, 2;
  mad.lo.u32 %r_sra, %r_wmr, {SM_STRIDE_B}, %r_t0;
  add.u32 %r_sra, %r_sra, %r_sma_base;
  shl.b32 %r_t1, %r_wn, 5; add.u32 %r_t1, %r_t1, %r_grp;
  mad.lo.u32 %r_srb, %r_t1, {SM_STRIDE_B}, %r_t0;
  add.u32 %r_srb, %r_srb, %r_smb_base;

{acc_zeros}
  mov.u64 %rd_k0, 0;
L_KLOOP:
  setp.ge.u64 %p0, %rd_k0, %rd_K;
  @%p0 bra L_EPILOGUE;
{chr(10).join(load_a_lines)}
{chr(10).join(load_b_lines)}
  bar.sync 0;
{chr(10).join(mma_lines)}
  bar.sync 0;
  add.u64 %rd_k0, %rd_k0, {BK};
  bra L_KLOOP;

L_EPILOGUE:
{ep_str}L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_jagged_jagged_bmm_ptx(
    dt_a: str = "bf16",
    dt_b: str = "bf16",
    out_dt: str = "bf16",
    arch: str = "sm_80",
    abi: str = "plan",
) -> Tuple[str, str]:
    """Fused jagged_jagged_bmm: O_dense[b, k, n] = ab_scale * sum_{i in seq_b} X_jag[i, k] * Y_jag[i, n].

    Computes exact dY = X_jag^T @ dO_jag backward for jagged_dense_bmm (as well as
    general jagged-jagged BMM). Supports mixed FP8 e4m3 x e5m2 on sm_89/sm_90
    and exact OFP8->BF16 Tensor Cores on sm_80!

    Params:
      x (dt_a [total_L, K]), y (dt_b [total_L, N]), offsets (i32 [B+1]),
      out (out_dt [B, K, N]), B (i64), total_L (i64), K (i64), N (i64),
      ab_scale (f32), out_inv_scale (f32).

    Grid: jagged_jagged_bmm_grid(B, K, N), Block: (128, 1, 1).
    Zero atomics, 100% deterministic, empty sequences write exact 0.0.
    """
    if dt_a not in VALID_DTYPES or dt_b not in VALID_DTYPES:
        raise ValueError(f"dt_a={dt_a!r}, dt_b={dt_b!r}")
    if out_dt not in VALID_OUT_DTYPES:
        raise ValueError(f"out_dt={out_dt!r}")
    if (dt_a == "bf16" or dt_b == "bf16") and arch == "sm_89":
        arch = "sm_80"
    hdr = _hdr(arch)
    native_fp8 = (arch == "sm_89" and dt_a in ("e4m3", "e5m2") and dt_b in ("e4m3", "e5m2"))
    name = f"alien_jag_jagged_bmm_{dt_a}_{dt_b}_{out_dt}_{arch}"

    params = _ptr_params(["x", "y", "off", "out"], abi) + [
        ".param .s64 p_B", ".param .s64 p_total_L", ".param .s64 p_K", ".param .s64 p_N",
        ".param .f32 p_ab_scale", ".param .f32 p_out_inv_scale",
    ]
    params_str = ",\n  ".join(params)

    BK = 64 if native_fp8 else 32
    SM_STRIDE_B = 80
    SM_BYTES = 64 * SM_STRIDE_B
    K_STEPS = 2

    def _emit_trans_load(tag: str, src_ptr: str, col0_reg: str, col_dim: str, sm_base: str, elem_dt: str) -> str:
        # Load [BK rows along L, 64 cols along K or N] coalesced along col_dim,
        # and store transposed into smem[col_local, l_local]!
        lines: List[str] = []
        if native_fp8:
            for it, l_off in enumerate((0, 32)):
                lines.append(f"  add.u32 %r_lr0, %r_lrow, {l_off};")
                lines.append("  cvt.u64.u32 %rd_t0, %r_lr0; add.u64 %rd_gr0, %rd_l0, %rd_t0;")
                lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_seq_e;")
                lines.append(f"  cvt.u64.u32 %rd_t1, %r_lcol; add.u64 %rd_gc0, {col0_reg}, %rd_t1;")
                lines.append(f"  mad.lo.u64 %rd_idx, %rd_gr0, {col_dim}, %rd_gc0; add.u64 %rd_idx, {src_ptr}, %rd_idx;")
                lines.append(f"  mad.lo.u32 %r_sm, %r_lcol, {SM_STRIDE_B}, %r_lr0; add.u32 %r_sm, %r_sm, {sm_base};")
                lines.append(f"  add.u64 %rd_t0, %rd_gc0, 16; setp.le.and.u64 %p_ok, %rd_t0, {col_dim}, %p_r0;")
                lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
                lines.append(f"  @!%p_ok bra L_{tag}_S_{it};")
                lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                for vk in range(4):
                    lines.append(
                        f"  mov.b32 %u0, %v{vk}; st.shared.u8 [%r_sm+{(4 * vk) * SM_STRIDE_B}], %u0;"
                        f" shr.u32 %u0, %u0, 8; st.shared.u8 [%r_sm+{(4 * vk + 1) * SM_STRIDE_B}], %u0;"
                        f" shr.u32 %u0, %u0, 8; st.shared.u8 [%r_sm+{(4 * vk + 2) * SM_STRIDE_B}], %u0;"
                        f" shr.u32 %u0, %u0, 8; st.shared.u8 [%r_sm+{(4 * vk + 3) * SM_STRIDE_B}], %u0;"
                    )
                lines.append(f"  bra L_{tag}_E_{it};")
                lines.append(f"L_{tag}_S_{it}:")
                lines.append("  mov.u32 %r_j, 0;")
                lines.append(f"L_{tag}_{it}:")
                lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                lines.append(f"  setp.lt.and.u64 %p_ok, %rd_t1, {col_dim}, %p_r0;")
                lines.append("  mov.u32 %u0, 0;")
                lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
                lines.append(f"  mad.lo.u32 %r_t0, %r_j, {SM_STRIDE_B}, %r_sm; st.shared.u8 [%r_t0], %u0;")
                lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 16; @%p0 bra L_{tag}_{it};")
                lines.append(f"L_{tag}_E_{it}:")
        else:
            # sm_80: BK=32 L-rows = r_lrow (0..31), 2 iters along col_dim (0..31, 32..63) in chunks of 8
            lines.append("  cvt.u64.u32 %rd_t0, %r_lrow; add.u64 %rd_gr0, %rd_l0, %rd_t0;")
            lines.append("  setp.lt.u64 %p_r0, %rd_gr0, %rd_seq_e;")
            for it, c_off in enumerate((0, 32)):
                lines.append(f"  add.u32 %r_lr0, %r_lcol, {c_off};")
                lines.append(f"  cvt.u64.u32 %rd_t1, %r_lr0; add.u64 %rd_gc0, {col0_reg}, %rd_t1;")
                if elem_dt == "bf16":
                    lines.append(f"  mad.lo.u64 %rd_idx, %rd_gr0, {col_dim}, %rd_gc0; shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, {src_ptr}, %rd_idx;")
                    lines.append(f"  shl.b32 %r_t1, %r_lrow, 1; mad.lo.u32 %r_sm, %r_lr0, 80, %r_t1; add.u32 %r_sm, %r_sm, {sm_base};")
                    lines.append(f"  add.u64 %rd_t0, %rd_gc0, 8; setp.le.and.u64 %p_ok, %rd_t0, {col_dim}, %p_r0;")
                    lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_ok;")
                    lines.append(f"  @!%p_ok bra L_{tag}_S_{it};")
                    lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                    for vk in range(4):
                        lines.append(f"  mov.b32 {{%h0, %h1}}, %v{vk}; st.shared.b16 [%r_sm+{(2 * vk) * 80}], %h0; st.shared.b16 [%r_sm+{(2 * vk + 1) * 80}], %h1;")
                    lines.append(f"  bra L_{tag}_E_{it};")
                    lines.append(f"L_{tag}_S_{it}:")
                    lines.append("  mov.u32 %r_j, 0;")
                    lines.append(f"L_{tag}_{it}:")
                    lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                    lines.append(f"  setp.lt.and.u64 %p_ok, %rd_t1, {col_dim}, %p_r0;")
                    lines.append("  mov.b16 %h0, 0;")
                    lines.append("  @%p_ok shl.b64 %rd_t0, %rd_t0, 1; @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.b16 %h0, [%rd_t0];")
                    lines.append("  mad.lo.u32 %r_t0, %r_j, 80, %r_sm; st.shared.b16 [%r_t0], %h0;")
                    lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_{tag}_{it};")
                    lines.append(f"L_{tag}_E_{it}:")
                else:
                    lines.append(f"  mad.lo.u64 %rd_idx, %rd_gr0, {col_dim}, %rd_gc0; add.u64 %rd_idx, {src_ptr}, %rd_idx;")
                    lines.append("  mov.u32 %r_j, 0;")
                    lines.append(f"L_{tag}_{it}:")
                    lines.append("  cvt.u64.u32 %rd_t0, %r_j; add.u64 %rd_t1, %rd_gc0, %rd_t0;")
                    lines.append(f"  setp.lt.and.u64 %p_ok, %rd_t1, {col_dim}, %p_r0;")
                    lines.append("  mov.u32 %u0, 0;")
                    lines.append("  @%p_ok add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_ok ld.global.u8 %u0, [%rd_t0];")
                    lines.append(_emit_fp8_u8_to_f32(elem_dt, "%ft0", "%u0", "sm_80", "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan").rstrip())
                    lines.append("  cvt.rn.bf16.f32 %h0, %ft0;")
                    lines.append("  add.u32 %r_t0, %r_lr0, %r_j; shl.b32 %r_t1, %r_lrow, 1; mad.lo.u32 %r_sm, %r_t0, 80, %r_t1;")
                    lines.append(f"  add.u32 %r_sm, %r_sm, {sm_base}; st.shared.b16 [%r_sm], %h0;")
                    lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, 8; @%p0 bra L_{tag}_{it};")
        return "\n".join(lines) + "\n"

    load_a = _emit_trans_load("LA", "%rdx", "%rd_m0", "%rd_K", "%r_sma_base", dt_a)
    load_b = _emit_trans_load("LB", "%rdy", "%rd_n0", "%rd_N", "%r_smb_base", dt_b)

    mma_op = (
        f"mma.sync.aligned.m16n8k32.row.col.f32.{dt_a}.{dt_b}.f32"
        if native_fp8 else
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    )
    mma_lines: List[str] = []
    for ks in range(K_STEPS):
        k_byte_off = ks * 32
        for mi in range(2):
            row0_off = mi * 16 * SM_STRIDE_B + k_byte_off
            row8_off = (mi * 16 + 8) * SM_STRIDE_B + k_byte_off
            mma_lines.append(f"  ld.shared.b32 %a{mi}_0, [%r_sra+{row0_off}];")
            mma_lines.append(f"  ld.shared.b32 %a{mi}_1, [%r_sra+{row8_off}];")
            mma_lines.append(f"  ld.shared.b32 %a{mi}_2, [%r_sra+{row0_off + 16}];")
            mma_lines.append(f"  ld.shared.b32 %a{mi}_3, [%r_sra+{row8_off + 16}];")
        for ni in range(4):
            bn_off = ni * 8 * SM_STRIDE_B + k_byte_off
            mma_lines.append(f"  ld.shared.b32 %b0, [%r_srb+{bn_off}];")
            mma_lines.append(f"  ld.shared.b32 %b1, [%r_srb+{bn_off + 16}];")
            for mi in range(2):
                mma_lines.append(
                    f"  {mma_op} {{%c_{mi}_{ni}_0,%c_{mi}_{ni}_1,%c_{mi}_{ni}_2,%c_{mi}_{ni}_3}}, "
                    f"{{%a{mi}_0,%a{mi}_1,%a{mi}_2,%a{mi}_3}}, {{%b0,%b1}}, "
                    f"{{%c_{mi}_{ni}_0,%c_{mi}_{ni}_1,%c_{mi}_{ni}_2,%c_{mi}_{ni}_3}};"
                )

    acc_decls = ", ".join(f"%c_{mi}_{ni}_{qi}" for mi in range(2) for ni in range(4) for qi in range(4))
    acc_zeros = "\n".join(f"  mov.f32 %c_{mi}_{ni}_{qi}, 0f00000000;" for mi in range(2) for ni in range(4) for qi in range(4))
    ep_str = _emit_bmm_store_epilogue(out_dt, arch, False, "none", "%rdo", "", "%rd_N", is_jagged=False)
    lcol_shift = 4 if native_fp8 else 3

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 16 .b8 smem_a[{SM_BYTES}];
  .shared .align 16 .b8 smem_b[{SM_BYTES}];
  .reg .pred %p0, %p_r0, %p_r1, %p_c0, %p_c1, %p_ok, %p_oaln, %p_pair, %p_sub, %p_nan;
  .reg .b16 %h<2>;
  .reg .b32 %v<4>, %a0_<4>, %a1_<4>, %b<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_grp, %r_csub, %r_wm, %r_wn, %r_wmr, %r_wnc;
  .reg .u32 %r_lrow, %r_lcol, %r_lr0, %r_lr1, %r_lc0, %r_lc1, %r_sm, %r_sma_base, %r_smb_base;
  .reg .u32 %r_sra, %r_srb, %r_j, %r_t0, %r_t1, %u0, %u1, %t0, %t1, %t2, %t3;
  .reg .s32 %rs_s, %rs_e;
  .reg .s64 %rds_t;
  .reg .u64 %rdx, %rdy, %rdoff, %rdo, %rd_B, %rd_totL, %rd_K, %rd_N;
  .reg .u64 %rd_ntiles, %rd_b, %rd_nt, %rd_kt, %rd_m0, %rd_n0, %rd_mlim, %rd_l0;
  .reg .u64 %rd_seq_s, %rd_seq_e, %rd_obatch, %rd_gr0, %rd_gr1, %rd_gc0, %rd_gc1, %rd_idx, %rd_t0, %rd_t1;
  .reg .f32 %f_absc, %f_osc, %ft0, %ft1;
  .reg .f32 {acc_decls};

  ld.param.u64 %rdx, [p_x];
  ld.param.u64 %rdy, [p_y];
  ld.param.u64 %rdoff, [p_off];
  ld.param.u64 %rdo, [p_out];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totL", "p_total_L")}{_ld_nonneg_i64("%rd_K", "p_K")}{_ld_nonneg_i64("%rd_N", "p_N")}  ld.param.f32 %f_absc, [p_ab_scale];
  ld.param.f32 %f_osc, [p_out_inv_scale];

  // Decode 2D grid: gx = B * n_tiles, gy = k_tiles
  add.u64 %rd_t0, %rd_N, 63;
  shr.u64 %rd_ntiles, %rd_t0, 6;
  max.u64 %rd_ntiles, %rd_ntiles, 1;
  mov.u32 %r_t0, %ctaid.x;
  cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_ntiles;
  rem.u64 %rd_nt, %rd_t0, %rd_ntiles;
  setp.ge.u64 %p0, %rd_b, %rd_B;
  @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.y;
  cvt.u64.u32 %rd_kt, %r_t0;
  shl.b64 %rd_m0, %rd_kt, 6;
  shl.b64 %rd_n0, %rd_nt, 6;
  mov.u64 %rd_mlim, %rd_K;
  setp.ge.u64 %p0, %rd_m0, %rd_K;
  @%p0 bra L_DONE;
  setp.ge.u64 %p0, %rd_n0, %rd_N;
  @%p0 bra L_DONE;

  // Clamped sequence bounds [seq_s, seq_e)
  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_t0, %rdoff, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t0];
  ld.global.s32 %rs_e, [%rd_t0+4];
  max.s32 %rs_s, %rs_s, 0;
  cvt.u64.u32 %rd_seq_s, %rs_s;
  min.u64 %rd_seq_s, %rd_seq_s, %rd_totL;
  max.s32 %rs_e, %rs_e, 0;
  cvt.u64.u32 %rd_seq_e, %rs_e;
  min.u64 %rd_seq_e, %rd_seq_e, %rd_totL;
  max.u64 %rd_seq_e, %rd_seq_e, %rd_seq_s;

  // Output batch element offset: b * K * N
  mul.lo.u64 %rd_t0, %rd_K, %rd_N;
  mul.lo.u64 %rd_obatch, %rd_b, %rd_t0;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.u32 %r_warp, %r_tid, 5;
  shr.u32 %r_grp, %r_lane, 2;
  and.b32 %r_csub, %r_lane, 3;
  shr.u32 %r_wm, %r_warp, 1;
  and.b32 %r_wn, %r_warp, 1;
  shl.b32 %r_wmr, %r_wm, 5; add.u32 %r_wmr, %r_wmr, %r_grp;
  shl.b32 %r_wnc, %r_wn, 5; shl.b32 %r_t0, %r_csub, 1; add.u32 %r_wnc, %r_wnc, %r_t0;

  shr.u32 %r_lrow, %r_tid, 2;
  and.b32 %r_lcol, %r_tid, 3;
  shl.b32 %r_lcol, %r_lcol, {lcol_shift};

  mov.u32 %r_sma_base, smem_a;
  mov.u32 %r_smb_base, smem_b;
  shl.b32 %r_t0, %r_csub, 2;
  mad.lo.u32 %r_sra, %r_wmr, {SM_STRIDE_B}, %r_t0;
  add.u32 %r_sra, %r_sra, %r_sma_base;
  shl.b32 %r_t1, %r_wn, 5; add.u32 %r_t1, %r_t1, %r_grp;
  mad.lo.u32 %r_srb, %r_t1, {SM_STRIDE_B}, %r_t0;
  add.u32 %r_srb, %r_srb, %r_smb_base;

{acc_zeros}
  mov.u64 %rd_l0, %rd_seq_s;
L_LLOOP:
  setp.ge.u64 %p0, %rd_l0, %rd_seq_e;
  @%p0 bra L_EPILOGUE;
{load_a}{load_b}  bar.sync 0;
{chr(10).join(mma_lines)}
  bar.sync 0;
  add.u64 %rd_l0, %rd_l0, {BK};
  bra L_LLOOP;

L_EPILOGUE:
{ep_str}L_DONE:
  ret;
}}
"""
    return name, ptx


# =============================================================================
# 3. Fused Jagged Multi-Head Attention Forward (FlashAttention-2 + HSTU SiLU)
# =============================================================================

def jagged_attn_fwd_grid(B: int, H: int, max_q: int) -> Tuple[int, int]:
    """2D static CUDA-Graph-safe grid (gx, gy) for jagged_attn_fwd (bx=128)."""
    q_tiles = max(1, (int(max_q) + 63) // 64)
    return max(1, int(B) * int(H)), q_tiles


def _emit_load_tile_3d(
    tag: str, src_ptr: str, seq_base: str, seq_lim: str, row0_reg: str,
    head_reg: str, stride_tok: str, head_dim: int, n_rows: int,
    sm_base: str, sm_stride_b: int, dt: str, native_fp8: bool,
    transpose_v: bool = False, swizzle_fp8_k: bool = False,
) -> str:
    """Cooperatively loads [n_rows, head_dim] from token-major [total, H, D] into shared memory.

    128 threads load n_rows x head_dim elements:
      - If transpose_v=False: stores smem[r, d] at sm_base + r * sm_stride_b + d * eb_sm.
      - If transpose_v=True:  stores smem[d, r_perm] at sm_base + d * sm_stride_b + r_perm * eb_sm,
        where r_perm = (r & ~15) | ((r & 6) << 1) | ((r & 8) >> 2) | (r & 1) if swizzle_fp8_k else r.
    """
    lines: List[str] = []
    chunk_d = 16 if (native_fp8 and head_dim >= 64) else 8
    d_groups = head_dim // chunk_d
    rows_per_iter = 128 // d_groups
    n_iters = n_rows // rows_per_iter
    d_shift = 4 if chunk_d == 16 else 3
    r_shift = {4: 2, 8: 3, 16: 4}[d_groups]
    d_mask = d_groups - 1
    eb_src = 1 if dt in ("e4m3", "e5m2") else 2
    eb_sm = 1 if native_fp8 else 2

    lines.append(f"  shr.u32 %r_lr0, %r_tid, {r_shift};")
    lines.append(f"  and.b32 %r_lc0, %r_tid, {d_mask}; shl.b32 %r_lc0, %r_lc0, {d_shift};")
    for it in range(n_iters):
        r_off = it * rows_per_iter
        lines.append(f"  add.u32 %r_r, %r_lr0, {r_off};")
        lines.append(f"  cvt.u64.u32 %rd_t0, %r_r; add.u64 %rd_gr, {row0_reg}, %rd_t0;")
        lines.append(f"  setp.lt.u64 %p_r, %rd_gr, {seq_lim};")
        lines.append(f"  add.u64 %rd_tok, {seq_base}, %rd_gr;")
        lines.append(f"  mul.lo.u64 %rd_idx, %rd_tok, {stride_tok};")
        lines.append(f"  mad.lo.u64 %rd_idx, {head_reg}, {head_dim}, %rd_idx;")
        lines.append("  cvt.u64.u32 %rd_t0, %r_lc0; add.u64 %rd_idx, %rd_idx, %rd_t0;")
        if eb_src == 2:
            lines.append(f"  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, {src_ptr}, %rd_idx;")
        else:
            lines.append(f"  add.u64 %rd_idx, {src_ptr}, %rd_idx;")

        if not transpose_v and (dt == "bf16" or native_fp8):
            vec_bytes = chunk_d * eb_src
            lines.append(f"  shl.b32 %r_t0, %r_lc0, {1 if eb_sm == 2 else 0};")
            lines.append(f"  mad.lo.u32 %r_sm, %r_r, {sm_stride_b}, %r_t0; add.u32 %r_sm, %r_sm, {sm_base};")
            if vec_bytes == 16:
                lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_r;")
                lines.append(f"  @!%p_ok bra L_{tag}_S_{it};")
                lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
                lines.append("  st.shared.v4.b32 [%r_sm], {%v0, %v1, %v2, %v3};")
                lines.append(f"  bra L_{tag}_E_{it};")
                lines.append(f"L_{tag}_S_{it}:")
                lines.append("  mov.u32 %r_j, 0;")
                lines.append(f"L_{tag}_L_{it}:")
                if eb_src == 2:
                    lines.append("  cvt.u64.u32 %rd_t0, %r_j; mov.b16 %h0, 0;")
                    lines.append("  @%p_r shl.b64 %rd_t0, %rd_t0, 1; @%p_r add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_r ld.global.b16 %h0, [%rd_t0];")
                    lines.append("  shl.b32 %r_t0, %r_j, 1; add.u32 %r_t0, %r_sm, %r_t0; st.shared.b16 [%r_t0], %h0;")
                else:
                    lines.append("  cvt.u64.u32 %rd_t0, %r_j; mov.u32 %u0, 0;")
                    lines.append("  @%p_r add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_r ld.global.u8 %u0, [%rd_t0];")
                    lines.append("  add.u32 %r_t0, %r_sm, %r_j; st.shared.u8 [%r_t0], %u0;")
                lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, {chunk_d}; @%p0 bra L_{tag}_L_{it};")
                lines.append(f"L_{tag}_E_{it}:")
            else:
                lines.append("  and.b64 %rd_t0, %rd_idx, 7; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_r;")
                lines.append(f"  @!%p_ok bra L_{tag}_S_{it};")
                lines.append("  ld.global.v2.b32 {%v0, %v1}, [%rd_idx];")
                lines.append("  st.shared.v2.b32 [%r_sm], {%v0, %v1};")
                lines.append(f"  bra L_{tag}_E_{it};")
                lines.append(f"L_{tag}_S_{it}:")
                lines.append("  mov.u32 %r_j, 0;")
                lines.append(f"L_{tag}_L_{it}:")
                lines.append("  cvt.u64.u32 %rd_t0, %r_j; mov.u32 %u0, 0;")
                lines.append("  @%p_r add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_r ld.global.u8 %u0, [%rd_t0];")
                lines.append("  add.u32 %r_t0, %r_sm, %r_j; st.shared.u8 [%r_t0], %u0;")
                lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, {chunk_d}; @%p0 bra L_{tag}_L_{it};")
                lines.append(f"L_{tag}_E_{it}:")
        elif transpose_v and dt == "bf16":
            lines.append(f"  shl.b32 %r_t1, %r_r, 1; mad.lo.u32 %r_sm, %r_lc0, {sm_stride_b}, %r_t1; add.u32 %r_sm, %r_sm, {sm_base};")
            lines.append("  and.b64 %rd_t0, %rd_idx, 15; setp.eq.and.u64 %p_ok, %rd_t0, 0, %p_r;")
            lines.append(f"  @!%p_ok bra L_{tag}_TS_{it};")
            lines.append("  ld.global.v4.b32 {%v0, %v1, %v2, %v3}, [%rd_idx];")
            for vk in range(4):
                lines.append(f"  mov.b32 {{%h0, %h1}}, %v{vk}; st.shared.b16 [%r_sm+{(2 * vk) * sm_stride_b}], %h0; st.shared.b16 [%r_sm+{(2 * vk + 1) * sm_stride_b}], %h1;")
            lines.append(f"  bra L_{tag}_TE_{it};")
            lines.append(f"L_{tag}_TS_{it}:")
            lines.append("  mov.u32 %r_j, 0;")
            lines.append(f"L_{tag}_TL_{it}:")
            lines.append("  cvt.u64.u32 %rd_t0, %r_j; mov.b16 %h0, 0;")
            lines.append("  @%p_r shl.b64 %rd_t0, %rd_t0, 1; @%p_r add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_r ld.global.b16 %h0, [%rd_t0];")
            lines.append(f"  mad.lo.u32 %r_t0, %r_j, {sm_stride_b}, %r_sm; st.shared.b16 [%r_t0], %h0;")
            lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, {chunk_d}; @%p0 bra L_{tag}_TL_{it};")
            lines.append(f"L_{tag}_TE_{it}:")
        else:
            if transpose_v and swizzle_fp8_k:
                lines.append("  and.b32 %r_t0, %r_r, 0xFFFFFFF0;")
                lines.append("  and.b32 %r_t1, %r_r, 6; shl.b32 %r_t1, %r_t1, 1; or.b32 %r_t0, %r_t0, %r_t1;")
                lines.append("  and.b32 %r_t1, %r_r, 8; shr.u32 %r_t1, %r_t1, 2; or.b32 %r_t0, %r_t0, %r_t1;")
                lines.append("  and.b32 %r_t1, %r_r, 1; or.b32 %r_rp, %r_t0, %r_t1;")
            else:
                lines.append("  mov.u32 %r_rp, %r_r;")
            lines.append("  mov.u32 %r_j, 0;")
            lines.append(f"L_{tag}_G_{it}:")
            lines.append("  cvt.u64.u32 %rd_t0, %r_j;")
            if dt == "bf16":
                lines.append("  mov.b16 %h0, 0;")
                lines.append("  @%p_r shl.b64 %rd_t0, %rd_t0, 1; @%p_r add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_r ld.global.b16 %h0, [%rd_t0];")
            else:
                lines.append("  mov.u32 %u0, 0;")
                lines.append("  @%p_r add.u64 %rd_t0, %rd_idx, %rd_t0; @%p_r ld.global.u8 %u0, [%rd_t0];")
                if not native_fp8:
                    lines.append(_emit_fp8_u8_to_f32(dt, "%ft0", "%u0", "sm_80", "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan").rstrip())
                    lines.append("  cvt.rn.bf16.f32 %h0, %ft0;")
            if transpose_v:
                lines.append(f"  add.u32 %r_t0, %r_lc0, %r_j; shl.b32 %r_t1, %r_rp, {1 if eb_sm == 2 else 0};")
                lines.append(f"  mad.lo.u32 %r_sm, %r_t0, {sm_stride_b}, %r_t1; add.u32 %r_sm, %r_sm, {sm_base};")
            else:
                lines.append(f"  add.u32 %r_t0, %r_lc0, %r_j; shl.b32 %r_t0, %r_t0, {1 if eb_sm == 2 else 0};")
                lines.append(f"  mad.lo.u32 %r_sm, %r_r, {sm_stride_b}, %r_t0; add.u32 %r_sm, %r_sm, {sm_base};")
            if eb_sm == 2:
                lines.append("  st.shared.b16 [%r_sm], %h0;")
            else:
                lines.append("  st.shared.u8 [%r_sm], %u0;")
            lines.append(f"  add.u32 %r_j, %r_j, 1; setp.lt.u32 %p0, %r_j, {chunk_d}; @%p0 bra L_{tag}_G_{it};")
    return "\n".join(lines) + "\n"


def _round_bf16(reg: str) -> str:
    return f"  cvt.rn.bf16.f32 %h0, {reg}; cvt.f32.bf16 {reg}, %h0;"


def emit_jagged_attn_fwd_ptx(
    dt: str = "bf16",
    head_dim: int = 64,
    arch: str = "sm_80",
    out_dt: str | None = None,
    abi: str = "plan",
    *,
    hstu_rounding: int = 0,
) -> Tuple[str, str]:
    """Fused zero-padding jagged multi-head attention forward (FlashAttention-2 + HSTU SiLU).

    Supports:
      - BF16 (sm_80/sm_90): mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32
      - FP8 e4m3/e5m2 (sm_89/sm_90): native mma.sync.aligned.m16n8k32.row.col.f32.{dt}.{dt}.f32
        for BOTH Q@K^T AND P@V (bijection-swizzled V_smem, P*256 softmax scaling, 0 shuffles!).
      - FP8 e4m3/e5m2 (sm_80): exact OFP8 decode -> Ampere m16n8k16 BF16 Tensor Cores (live on A100!).
      - head_dim in {32, 64, 128}, GQA (H % H_kv == 0), cross-attention (cu_q != cu_k),
        and 4 runtime modes via p_mode:
          0 = Softmax Full, 1 = Softmax Bottom-Right Causal,
          2 = HSTU SiLU Full (inv_n * sum(SiLU(eff_scale * q.k) * v)),
          3 = HSTU SiLU Bottom-Right Causal.

    Params:
      q (dt [total_q, H, D]), k (dt [total_k, H_kv, D]), v (dt [total_k, H_kv, D]),
      cu_q (i32 [B+1]), cu_k (i32 [B+1]),
      out (out_dt [total_q, H, D]), lse (f32 [H, total_q]),
      B (i64), total_q (i64), total_k (i64), H (i64), H_kv (i64),
      eff_scale (f32 = scale * q_scale * k_scale),
      out_scale (f32 = v_scale * o_inv_scale; multiplied by inv_n in HSTU mode),
      mode (i32: 0..3).

    Grid: jagged_attn_fwd_grid(B, H, max_q), Block: (128, 1, 1).
    """
    if dt not in VALID_DTYPES:
        raise ValueError(f"dt={dt!r}")
    if head_dim not in VALID_HEAD_DIMS:
        raise ValueError(f"head_dim={head_dim!r}")
    if out_dt is None:
        out_dt = dt
    if out_dt not in VALID_OUT_DTYPES:
        raise ValueError(f"out_dt={out_dt!r}")
    if dt == "bf16" and arch == "sm_89":
        arch = "sm_80"
    hdr = _hdr(arch)
    native_fp8 = (arch == "sm_89" and dt in ("e4m3", "e5m2"))
    name = f"alien_jag_attn_fwd_{dt}_{out_dt}_d{head_dim}_{arch}"
    # The dense BF16 expression materializes the score and each pointwise
    # result. 1 normalizes probabilities, 2 normalizes the matmul output.
    if hstu_rounding:
        name += f"_hstu_round{hstu_rounding}"


    params = _ptr_params(["q", "k", "v", "cu_q", "cu_k", "out", "lse"], abi) + [
        ".param .s64 p_B", ".param .s64 p_total_q", ".param .s64 p_total_k",
        ".param .s64 p_H", ".param .s64 p_H_kv",
        ".param .f32 p_eff_scale", ".param .f32 p_out_scale", ".param .s32 p_mode",
    ]
    params_str = ",\n  ".join(params)

    eb_sm = 1 if native_fp8 else 2
    sm_q_stride_b = (head_dim + (16 if native_fp8 else 8)) * eb_sm
    sm_k_stride_b = sm_q_stride_b
    sm_v_stride_b = (32 + (16 if native_fp8 else 8)) * eb_sm
    sm_q_bytes = 64 * sm_q_stride_b
    sm_k_bytes = 32 * sm_k_stride_b
    sm_v_bytes = head_dim * sm_v_stride_b

    n_o_tiles = head_dim // 8
    mma_k = 32 if native_fp8 else 16
    qk_steps = head_dim // mma_k
    mma_op = (
        f"mma.sync.aligned.m16n8k32.row.col.f32.{dt}.{dt}.f32"
        if native_fp8 else
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    )

    load_q = _emit_load_tile_3d(
        "LQ", "%rdq", "%rd_qs", "%rd_qlen", "%rd_q0", "%rd_h", "%rd_qstr",
        head_dim, 64, "%r_smq_base", sm_q_stride_b, dt, native_fp8, transpose_v=False,
    )
    load_k = _emit_load_tile_3d(
        "LK", "%rdk", "%rd_ks", "%rd_klen", "%rd_k0", "%rd_hkv", "%rd_kstr",
        head_dim, 32, "%r_smk_base", sm_k_stride_b, dt, native_fp8, transpose_v=False,
    )
    load_v = _emit_load_tile_3d(
        "LV", "%rdv", "%rd_ks", "%rd_klen", "%rd_k0", "%rd_hkv", "%rd_kstr",
        head_dim, 32, "%r_smv_base", sm_v_stride_b, dt, native_fp8,
        transpose_v=True, swizzle_fp8_k=native_fp8,
    )

    qk_lines: List[str] = []
    for nt in range(4):
        for q in range(4):
            qk_lines.append(f"  mov.f32 %s_{nt}_{q}, 0f00000000;")
    for ks in range(qk_steps):
        kb = ks * 32
        qk_lines.append(f"  ld.shared.b32 %a0, [%r_srq+{kb}];")
        qk_lines.append(f"  ld.shared.b32 %a1, [%r_srq+{8 * sm_q_stride_b + kb}];")
        qk_lines.append(f"  ld.shared.b32 %a2, [%r_srq+{kb + 16}];")
        qk_lines.append(f"  ld.shared.b32 %a3, [%r_srq+{8 * sm_q_stride_b + kb + 16}];")
        for nt in range(4):
            ko = nt * 8 * sm_k_stride_b + kb
            qk_lines.append(f"  ld.shared.b32 %b0, [%r_srk+{ko}];")
            qk_lines.append(f"  ld.shared.b32 %b1, [%r_srk+{ko + 16}];")
            qk_lines.append(
                f"  {mma_op} {{%s_{nt}_0,%s_{nt}_1,%s_{nt}_2,%s_{nt}_3}}, "
                f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, "
                f"{{%s_{nt}_0,%s_{nt}_1,%s_{nt}_2,%s_{nt}_3}};"
            )

    mask_lines: List[str] = [
        "  add.u64 %rd_ql0, %rd_qr0, %rd_klen;",
        "  add.u64 %rd_ql1, %rd_qr1, %rd_klen;",
    ]
    for nt in range(4):
        for ci in (0, 1):
            c_off = nt * 8 + ci
            mask_lines.append(f"  add.u64 %rd_kc, %rd_kcol, {c_off};")
            mask_lines.append("  setp.lt.u64 %p_kb, %rd_kc, %rd_klen;")
            mask_lines.append("  add.u64 %rd_kcp, %rd_kc, %rd_qlen;")
            for s_reg, ql_reg in [(f"%s_{nt}_{ci}", "%rd_ql0"), (f"%s_{nt}_{2 + ci}", "%rd_ql1")]:
                if hstu_rounding:
                    mask_lines.append(_round_bf16(s_reg))
                mask_lines.append(f"  mul.f32 {s_reg}, {s_reg}, %f_scale;")
                if hstu_rounding:
                    mask_lines.append(_round_bf16(s_reg))
                mask_lines.append(f"  setp.le.u64 %p_cm, %rd_kcp, {ql_reg};")
                mask_lines.append("  @!%p_causal setp.eq.u32 %p_cm, 0, 0;")
                mask_lines.append("  and.pred %p_vis, %p_kb, %p_cm;")
                mask_lines.append(f"  @!%p_vis selp.f32 {s_reg}, 0f00000000, 0fFF800000, %p_hstu;")

    sm_lines: List[str] = ["  @%p_hstu bra L_HSTU_ACT;"]
    sm_lines.append("  mov.f32 %f_tm0, 0fFF800000; mov.f32 %f_tm1, 0fFF800000;")
    for nt in range(4):
        sm_lines.append(f"  max.f32 %f_tm0, %f_tm0, %s_{nt}_0; max.f32 %f_tm0, %f_tm0, %s_{nt}_1;")
        sm_lines.append(f"  max.f32 %f_tm1, %f_tm1, %s_{nt}_2; max.f32 %f_tm1, %f_tm1, %s_{nt}_3;")
    for dlt in (1, 2):
        sm_lines.append(f"  shfl.sync.bfly.b32 %ft0, %f_tm0, {dlt}, 0x1F, 0xFFFFFFFF; max.f32 %f_tm0, %f_tm0, %ft0;")
        sm_lines.append(f"  shfl.sync.bfly.b32 %ft1, %f_tm1, {dlt}, 0x1F, 0xFFFFFFFF; max.f32 %f_tm1, %f_tm1, %ft1;")
    sm_lines.append("  max.f32 %f_nm0, %f_m0, %f_tm0;")
    sm_lines.append("  max.f32 %f_nm1, %f_m1, %f_tm1;")
    sm_lines.append("  setp.gt.f32 %p_m0v, %f_nm0, 0fFF800000;")
    sm_lines.append("  setp.gt.f32 %p_m1v, %f_nm1, 0fFF800000;")
    sm_lines.append("  mov.f32 %f_a0, 0f3F800000; mov.f32 %f_a1, 0f3F800000;")
    sm_lines.append("  @%p_m0v sub.f32 %ft0, %f_m0, %f_nm0; @%p_m0v mul.f32 %ft0, %ft0, 0f3FB8AA3B; @%p_m0v ex2.approx.f32 %f_a0, %ft0;")
    sm_lines.append("  @%p_m1v sub.f32 %ft1, %f_m1, %f_nm1; @%p_m1v mul.f32 %ft1, %ft1, 0f3FB8AA3B; @%p_m1v ex2.approx.f32 %f_a1, %ft1;")
    sm_lines.append("  mul.f32 %f_l0, %f_l0, %f_a0; mul.f32 %f_l1, %f_l1, %f_a1;")
    for oi in range(n_o_tiles):
        sm_lines.append(f"  mul.f32 %o_{oi}_0, %o_{oi}_0, %f_a0; mul.f32 %o_{oi}_1, %o_{oi}_1, %f_a0;")
        sm_lines.append(f"  mul.f32 %o_{oi}_2, %o_{oi}_2, %f_a1; mul.f32 %o_{oi}_3, %o_{oi}_3, %f_a1;")
    sm_lines.append("  mov.f32 %f_m0, %f_nm0; mov.f32 %f_m1, %f_nm1;")
    sm_lines.append("  mov.f32 %f_ps0, 0f00000000; mov.f32 %f_ps1, 0f00000000;")
    for nt in range(4):
        for q, m_r, p_v, ps_r in [(0, "%f_m0", "%p_m0v", "%f_ps0"), (1, "%f_m0", "%p_m0v", "%f_ps0"),
                                  (2, "%f_m1", "%p_m1v", "%f_ps1"), (3, "%f_m1", "%p_m1v", "%f_ps1")]:
            sr = f"%s_{nt}_{q}"
            sm_lines.append(
                f"  @!{p_v} mov.f32 {sr}, 0f00000000;\n"
                f"  @{p_v} sub.f32 {sr}, {sr}, {m_r};\n"
                f"  @{p_v} mul.f32 {sr}, {sr}, 0f3FB8AA3B;\n"
                f"  @{p_v} ex2.approx.f32 {sr}, {sr};\n"
                f"  add.f32 {ps_r}, {ps_r}, {sr};"
            )
    for dlt in (1, 2):
        sm_lines.append(f"  shfl.sync.bfly.b32 %ft0, %f_ps0, {dlt}, 0x1F, 0xFFFFFFFF; add.f32 %f_ps0, %f_ps0, %ft0;")
        sm_lines.append(f"  shfl.sync.bfly.b32 %ft1, %f_ps1, {dlt}, 0x1F, 0xFFFFFFFF; add.f32 %f_ps1, %f_ps1, %ft1;")
    sm_lines.append("  add.f32 %f_l0, %f_l0, %f_ps0; add.f32 %f_l1, %f_l1, %f_ps1;")
    sm_lines.append("  bra L_PV_START;")

    sm_lines.append("L_HSTU_ACT:")
    for nt in range(4):
        for q in range(4):
            sr = f"%s_{nt}_{q}"
            sm_lines.append(
                f"  mul.f32 %ft0, {sr}, 0fBFB8AA3B;\n"
                f"  ex2.approx.f32 %ft0, %ft0;\n"
                f"  add.f32 %ft0, %ft0, 0f3F800000;\n"
                f"  rcp.approx.f32 %ft0, %ft0;\n"
                f"  mul.f32 {sr}, {sr}, %ft0;"
            )
            if hstu_rounding == 1:
                sm_lines.append(_round_bf16(sr))
                sm_lines.append(f"  mul.f32 {sr}, {sr}, %f_osc;")
    sm_lines.append("L_PV_START:")

    pv_lines: List[str] = []
    if native_fp8:
        op_cvt = "e4m3x2" if dt == "e4m3" else "e5m2x2"
        pv_lines.append("  selp.f32 %f_psc, 0f3F800000, 0f43800000, %p_hstu;")
        for nt in range(4):
            for q in range(4):
                pv_lines.append(f"  mul.f32 %s_{nt}_{q}, %s_{nt}_{q}, %f_psc;")
        for ai, (ta, tb, q0, q1) in enumerate([(0, 1, 0, 1), (0, 1, 2, 3), (2, 3, 0, 1), (2, 3, 2, 3)]):
            pv_lines.append(f"  cvt.rn.satfinite.{op_cvt}.f32 %h0, %s_{ta}_{q1}, %s_{ta}_{q0};")
            pv_lines.append(f"  cvt.rn.satfinite.{op_cvt}.f32 %h1, %s_{tb}_{q1}, %s_{tb}_{q0};")
            pv_lines.append(f"  mov.b32 %a{ai}, {{%h0, %h1}};")
        for oi in range(n_o_tiles):
            vo = oi * 8 * sm_v_stride_b
            pv_lines.append(f"  ld.shared.b32 %b0, [%r_srv+{vo}];")
            pv_lines.append(f"  ld.shared.b32 %b1, [%r_srv+{vo + 16}];")
            pv_lines.append(
                f"  {mma_op} {{%o_{oi}_0,%o_{oi}_1,%o_{oi}_2,%o_{oi}_3}}, "
                f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, "
                f"{{%o_{oi}_0,%o_{oi}_1,%o_{oi}_2,%o_{oi}_3}};"
            )
    else:
        for ks, (ta, tb) in enumerate([(0, 1), (2, 3)]):
            pv_lines.append(f"  cvt.rn.bf16x2.f32 %a0, %s_{ta}_1, %s_{ta}_0;")
            pv_lines.append(f"  cvt.rn.bf16x2.f32 %a1, %s_{ta}_3, %s_{ta}_2;")
            pv_lines.append(f"  cvt.rn.bf16x2.f32 %a2, %s_{tb}_1, %s_{tb}_0;")
            pv_lines.append(f"  cvt.rn.bf16x2.f32 %a3, %s_{tb}_3, %s_{tb}_2;")
            kb = ks * 32
            for oi in range(n_o_tiles):
                vo = oi * 8 * sm_v_stride_b + kb
                pv_lines.append(f"  ld.shared.b32 %b0, [%r_srv+{vo}];")
                pv_lines.append(f"  ld.shared.b32 %b1, [%r_srv+{vo + 16}];")
                pv_lines.append(
                    f"  {mma_op} {{%o_{oi}_0,%o_{oi}_1,%o_{oi}_2,%o_{oi}_3}}, "
                    f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, "
                    f"{{%o_{oi}_0,%o_{oi}_1,%o_{oi}_2,%o_{oi}_3}};"
                )

    ep_lines: List[str] = []
    if native_fp8:
        ep_lines.append("  selp.f32 %f_pinv, 0f3F800000, 0f3B800000, %p_hstu;")
        ep_lines.append("  mul.f32 %f_osc_eff, %f_osc, %f_pinv;")
    else:
        ep_lines.append("  mov.f32 %f_osc_eff, %f_osc;")
    ep_lines.append("  setp.gt.f32 %p_l0v, %f_l0, 0f00000000;")
    ep_lines.append("  setp.gt.f32 %p_l1v, %f_l1, 0f00000000;")
    ep_lines.append("  mov.f32 %f_inv0, 0f00000000; mov.f32 %f_inv1, 0f00000000;")
    ep_lines.append("  @%p_l0v rcp.rn.f32 %f_inv0, %f_l0;")
    ep_lines.append("  @%p_l1v rcp.rn.f32 %f_inv1, %f_l1;")
    hstu_out_scale = "0f3F800000" if hstu_rounding == 1 else "%f_osc_eff"
    ep_lines.append(f"  selp.f32 %f_inv0, {hstu_out_scale}, %f_inv0, %p_hstu;")
    ep_lines.append(f"  selp.f32 %f_inv1, {hstu_out_scale}, %f_inv1, %p_hstu;")
    ep_lines.append("  @!%p_hstu mul.f32 %f_inv0, %f_inv0, %f_osc_eff;")
    ep_lines.append("  @!%p_hstu mul.f32 %f_inv1, %f_inv1, %f_osc_eff;")
    ep_lines.append("  setp.eq.u32 %p_c0, %r_csub, 0;")
    ep_lines.append("  setp.ne.and.u64 %p_c0, %rdlse, 0, %p_c0;")
    ep_lines.append("  @!%p_c0 bra L_SKIP_LSE;")
    for ri, (qr, lv, m_r, l_r) in enumerate([("%rd_qr0", "%p_l0v", "%f_m0", "%f_l0"), ("%rd_qr1", "%p_l1v", "%f_m1", "%f_l1")]):
        ep_lines.append(f"  setp.lt.u64 %p_r, {qr}, %rd_qlen;")
        ep_lines.append(f"  @!%p_r bra L_LSE_{ri};")
        ep_lines.append("  mov.f32 %ft0, 0f7F800000;")
        ep_lines.append(f"  @{lv} lg2.approx.f32 %ft1, {l_r}; @{lv} mul.f32 %ft1, %ft1, 0f3F317218; @{lv} add.f32 %ft0, {m_r}, %ft1;")
        ep_lines.append("  @%p_hstu mov.f32 %ft0, 0f00000000;")
        ep_lines.append(f"  add.u64 %rd_tok, %rd_qs, {qr};")
        ep_lines.append("  mad.lo.u64 %rd_idx, %rd_h, %rd_totQ, %rd_tok;")
        ep_lines.append("  shl.b64 %rd_idx, %rd_idx, 2; add.u64 %rd_idx, %rdlse, %rd_idx;")
        ep_lines.append("  st.global.f32 [%rd_idx], %ft0;")
        ep_lines.append(f"L_LSE_{ri}:")
    ep_lines.append("L_SKIP_LSE:")

    ep_lines.append("  setp.lt.u64 %p_r0, %rd_qr0, %rd_qlen;")
    ep_lines.append("  setp.lt.u64 %p_r1, %rd_qr1, %rd_qlen;")
    if out_dt == "bf16":
        ep_lines.append("  and.b64 %rd_t0, %rdo, 3; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    elif out_dt == "f32":
        ep_lines.append("  and.b64 %rd_t0, %rdo, 7; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    else:
        ep_lines.append("  and.b64 %rd_t0, %rdo, 1; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    ep_lines.append(f"  add.u64 %rd_t0, %rd_qs, %rd_qr0; mul.lo.u64 %rd_ob0, %rd_t0, %rd_qstr; mad.lo.u64 %rd_ob0, %rd_h, {head_dim}, %rd_ob0;")
    ep_lines.append(f"  add.u64 %rd_t1, %rd_qs, %rd_qr1; mul.lo.u64 %rd_ob1, %rd_t1, %rd_qstr; mad.lo.u64 %rd_ob1, %rd_h, {head_dim}, %rd_ob1;")
    for oi in range(n_o_tiles):
        d_off = oi * 8
        for ri, (pr, ob, inv_r, q0, q1) in enumerate([
            ("%p_r0", "%rd_ob0", "%f_inv0", 0, 1),
            ("%p_r1", "%rd_ob1", "%f_inv1", 2, 3),
        ]):
            ep_lines.append(f"  @!{pr} bra L_SO_{oi}_{ri};")
            if hstu_rounding == 2:
                ep_lines.extend(_round_bf16(f"%o_{oi}_{q}") for q in (q0, q1))
            ep_lines.append(f"  mul.f32 %o_{oi}_{q0}, %o_{oi}_{q0}, {inv_r};")
            ep_lines.append(f"  mul.f32 %o_{oi}_{q1}, %o_{oi}_{q1}, {inv_r};")
            ep_lines.append(f"  add.u32 %r_t0, %r_csub2, {d_off}; cvt.u64.u32 %rd_t0, %r_t0; add.u64 %rd_idx, {ob}, %rd_t0;")
            if out_dt == "bf16":
                ep_lines.append("  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rdo, %rd_idx;")
                ep_lines.append(f"  cvt.rn.bf16x2.f32 %v0, %o_{oi}_{q1}, %o_{oi}_{q0};")
                ep_lines.append("  @%p_oaln st.global.b32 [%rd_idx], %v0;")
                ep_lines.append("  @!%p_oaln mov.b32 {%h0, %h1}, %v0; @!%p_oaln st.global.b16 [%rd_idx], %h0; @!%p_oaln st.global.b16 [%rd_idx+2], %h1;")
            elif out_dt == "f32":
                ep_lines.append("  shl.b64 %rd_idx, %rd_idx, 2; add.u64 %rd_idx, %rdo, %rd_idx;")
                ep_lines.append(f"  @%p_oaln st.global.v2.f32 [%rd_idx], {{%o_{oi}_{q0}, %o_{oi}_{q1}}};")
                ep_lines.append(f"  @!%p_oaln st.global.f32 [%rd_idx], %o_{oi}_{q0}; @!%p_oaln st.global.f32 [%rd_idx+4], %o_{oi}_{q1};")
            else:
                ep_lines.append(_emit_f32x2_to_fp8x2_b16(
                    out_dt, "%h0", f"%o_{oi}_{q0}", f"%o_{oi}_{q1}", arch,
                    "%u0", "%u1", "%t0", "%t1", "%t2", "%t3", "%ft0", "%p_sub", "%p_nan",
                ).rstrip())
                ep_lines.append("  add.u64 %rd_idx, %rdo, %rd_idx;")
                ep_lines.append("  @%p_oaln st.global.b16 [%rd_idx], %h0;")
                ep_lines.append("  @!%p_oaln cvt.u32.u16 %u0, %h0; @!%p_oaln st.global.u8 [%rd_idx], %u0; @!%p_oaln shr.u32 %u0, %u0, 8; @!%p_oaln st.global.u8 [%rd_idx+1], %u0;")
            ep_lines.append(f"L_SO_{oi}_{ri}:")

    s_decls = ", ".join(f"%s_{nt}_{q}" for nt in range(4) for q in range(4))
    o_decls = ", ".join(f"%o_{oi}_{q}" for oi in range(n_o_tiles) for q in range(4))
    o_zeros = "\n".join(f"  mov.f32 %o_{oi}_{q}, 0f00000000;" for oi in range(n_o_tiles) for q in range(4))

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 16 .b8 smem_q[{sm_q_bytes}];
  .shared .align 16 .b8 smem_k[{sm_k_bytes}];
  .shared .align 16 .b8 smem_v[{sm_v_bytes}];
  .reg .pred %p0, %p_r, %p_r0, %p_r1, %p_ok, %p_kb, %p_cm, %p_vis, %p_causal, %p_hstu;
  .reg .pred %p_m0v, %p_m1v, %p_l0v, %p_l1v, %p_c0, %p_oaln, %p_sub, %p_nan;
  .reg .b16 %h<2>;
  .reg .b32 %v<4>, %a<4>, %b<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_grp, %r_csub, %r_csub2, %r_wrow;
  .reg .u32 %r_lr0, %r_lc0, %r_r, %r_rp, %r_j, %r_sm, %r_smq_base, %r_smk_base, %r_smv_base;
  .reg .u32 %r_srq, %r_srk, %r_srv, %r_t0, %r_t1, %u0, %u1, %t0, %t1, %t2, %t3;
  .reg .s32 %rs_s, %rs_e, %rs_mode;
  .reg .s64 %rds_t;
  .reg .u64 %rdq, %rdk, %rdv, %rdcuq, %rdcuk, %rdo, %rdlse;
  .reg .u64 %rd_B, %rd_totQ, %rd_totK, %rd_H, %rd_Hkv, %rd_G, %rd_b, %rd_h, %rd_hkv;
  .reg .u64 %rd_qs, %rd_qe, %rd_qlen, %rd_ks, %rd_ke, %rd_klen, %rd_q0, %rd_k0, %rd_kstop;
  .reg .u64 %rd_qstr, %rd_kstr, %rd_qr0, %rd_qr1, %rd_ql0, %rd_ql1, %rd_kcol, %rd_kc, %rd_kcp;
  .reg .u64 %rd_gr, %rd_tok, %rd_idx, %rd_ob0, %rd_ob1, %rd_t0, %rd_t1;
  .reg .f32 %f_scale, %f_osc, %f_osc_eff, %f_psc, %f_pinv;
  .reg .f32 %f_m0, %f_m1, %f_l0, %f_l1, %f_tm0, %f_tm1, %f_nm0, %f_nm1, %f_a0, %f_a1, %f_ps0, %f_ps1, %f_inv0, %f_inv1, %ft0, %ft1;
  .reg .f32 {s_decls};
  .reg .f32 {o_decls};

  ld.param.u64 %rdq, [p_q];
  ld.param.u64 %rdk, [p_k];
  ld.param.u64 %rdv, [p_v];
  ld.param.u64 %rdcuq, [p_cu_q];
  ld.param.u64 %rdcuk, [p_cu_k];
  ld.param.u64 %rdo, [p_out];
  ld.param.u64 %rdlse, [p_lse];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totQ", "p_total_q")}{_ld_nonneg_i64("%rd_totK", "p_total_k")}{_ld_nonneg_i64("%rd_H", "p_H")}{_ld_nonneg_i64("%rd_Hkv", "p_H_kv")}  ld.param.f32 %f_scale, [p_eff_scale];
  ld.param.f32 %f_osc, [p_out_scale];
  ld.param.s32 %rs_mode, [p_mode];

  setp.eq.u64 %p0, %rd_H, 0;
  @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_Hkv, 0;
  @%p0 bra L_DONE;
  rem.u64 %rd_t0, %rd_H, %rd_Hkv;
  setp.ne.u64 %p0, %rd_t0, 0;
  @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.x;
  cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_H;
  rem.u64 %rd_h, %rd_t0, %rd_H;
  setp.ge.u64 %p0, %rd_b, %rd_B;
  @%p0 bra L_DONE;
  div.u64 %rd_G, %rd_H, %rd_Hkv;
  max.u64 %rd_G, %rd_G, 1;
  div.u64 %rd_hkv, %rd_h, %rd_G;
  sub.u64 %rd_t0, %rd_Hkv, 1;
  min.u64 %rd_hkv, %rd_hkv, %rd_t0;

  mov.u32 %r_t0, %ctaid.y;
  cvt.u64.u32 %rd_q0, %r_t0;
  shl.b64 %rd_q0, %rd_q0, 6;

  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_t1, %rdcuq, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t1]; ld.global.s32 %rs_e, [%rd_t1+4];
  max.s32 %rs_s, %rs_s, 0; cvt.u64.u32 %rd_qs, %rs_s; min.u64 %rd_qs, %rd_qs, %rd_totQ;
  max.s32 %rs_e, %rs_e, 0; cvt.u64.u32 %rd_qe, %rs_e; min.u64 %rd_qe, %rd_qe, %rd_totQ;
  max.u64 %rd_qe, %rd_qe, %rd_qs; sub.u64 %rd_qlen, %rd_qe, %rd_qs;
  setp.ge.u64 %p0, %rd_q0, %rd_qlen;
  @%p0 bra L_DONE;

  add.u64 %rd_t1, %rdcuk, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t1]; ld.global.s32 %rs_e, [%rd_t1+4];
  max.s32 %rs_s, %rs_s, 0; cvt.u64.u32 %rd_ks, %rs_s; min.u64 %rd_ks, %rd_ks, %rd_totK;
  max.s32 %rs_e, %rs_e, 0; cvt.u64.u32 %rd_ke, %rs_e; min.u64 %rd_ke, %rd_ke, %rd_totK;
  max.u64 %rd_ke, %rd_ke, %rd_ks; sub.u64 %rd_klen, %rd_ke, %rd_ks;

  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_causal, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_hstu, %r_t0, 0;

  mul.lo.u64 %rd_qstr, %rd_H, {head_dim};
  mul.lo.u64 %rd_kstr, %rd_Hkv, {head_dim};

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.u32 %r_warp, %r_tid, 5;
  shr.u32 %r_grp, %r_lane, 2;
  and.b32 %r_csub, %r_lane, 3;
  shl.b32 %r_csub2, %r_csub, 1;
  shl.b32 %r_wrow, %r_warp, 4; add.u32 %r_wrow, %r_wrow, %r_grp;
  cvt.u64.u32 %rd_t0, %r_wrow; add.u64 %rd_qr0, %rd_q0, %rd_t0;
  add.u64 %rd_qr1, %rd_qr0, 8;

  mov.u32 %r_smq_base, smem_q;
  mov.u32 %r_smk_base, smem_k;
  mov.u32 %r_smv_base, smem_v;
  shl.b32 %r_t0, %r_csub, 2;
  mad.lo.u32 %r_srq, %r_wrow, {sm_q_stride_b}, %r_t0; add.u32 %r_srq, %r_srq, %r_smq_base;
  mad.lo.u32 %r_srk, %r_grp, {sm_k_stride_b}, %r_t0; add.u32 %r_srk, %r_srk, %r_smk_base;
  mad.lo.u32 %r_srv, %r_grp, {sm_v_stride_b}, %r_t0; add.u32 %r_srv, %r_srv, %r_smv_base;

{load_q}  bar.sync 0;

  mov.u64 %rd_kstop, %rd_klen;
  @!%p_causal bra L_INIT_ACC;
  add.u64 %rd_t0, %rd_q0, 64;
  add.u64 %rd_t0, %rd_t0, %rd_klen;
  setp.le.u64 %p0, %rd_t0, %rd_qlen;
  @%p0 mov.u64 %rd_kstop, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen;
  @!%p0 min.u64 %rd_kstop, %rd_klen, %rd_t0;

L_INIT_ACC:
  mov.f32 %f_m0, 0fFF800000;
  mov.f32 %f_m1, 0fFF800000;
  mov.f32 %f_l0, 0f00000000;
  mov.f32 %f_l1, 0f00000000;
{o_zeros}
  mov.u64 %rd_k0, 0;
L_KVLOOP:
  setp.ge.u64 %p0, %rd_k0, %rd_kstop;
  @%p0 bra L_EPILOGUE;
{load_k}{load_v}  bar.sync 0;
{chr(10).join(qk_lines)}
  cvt.u64.u32 %rd_t0, %r_csub2; add.u64 %rd_kcol, %rd_k0, %rd_t0;
{chr(10).join(mask_lines)}
{chr(10).join(sm_lines)}
{chr(10).join(pv_lines)}
  bar.sync 0;
  add.u64 %rd_k0, %rd_k0, 32;
  bra L_KVLOOP;

L_EPILOGUE:
{chr(10).join(ep_lines)}
L_DONE:
  ret;
}}
"""
    return name, ptx


# =============================================================================
# 4. Fused Jagged Attention Backward (Deterministic Zero-Atomic delta + dQ + dKV)
# =============================================================================

def jagged_attn_bwd_delta_grid(total_q: int, H: int) -> Tuple[int, int]:
    """Grid (gx, 1) for bwd_delta (bx=256 = 8 warps = 8 (q,h) rows per CTA)."""
    rows = max(1, int(total_q) * int(H))
    return max(1, min(65535, (rows + 7) // 8)), 1


def jagged_attn_bwd_dq_grid(B: int, H: int, max_q: int) -> Tuple[int, int]:
    """2D static CUDA-Graph-safe grid (gx, gy) for jagged_attn_bwd_dq (bx=128)."""
    q_tiles = max(1, (int(max_q) + 63) // 64)
    return max(1, int(B) * int(H)), q_tiles


def jagged_attn_bwd_dkv_grid(B: int, H_kv: int, max_k: int, head_dim: int = 64) -> Tuple[int, int]:
    """2D static CUDA-Graph-safe grid (gx, gy) for jagged_attn_bwd_dkv (bx=128).

    Uses BC=64 KV rows/CTA for D in {32, 64} and BC=32 (2x2 warp D-split, 0-spill) for D=128.
    """
    bc = 32 if int(head_dim) == 128 else 64
    kv_tiles = max(1, (int(max_k) + bc - 1) // bc)
    return max(1, int(B) * int(H_kv)), kv_tiles


def emit_jagged_attn_bwd_delta_ptx(
    dt_o: str = "bf16",
    dt_do: str = "bf16",
    head_dim: int = 64,
    arch: str = "sm_80",
    abi: str = "plan",
) -> Tuple[str, str]:
    """Computes delta[h, q] = o_do_scale * sum_{d=0}^{D-1} dO[q, h, d] * O[q, h, d] (f32 [H, total_q]).

    8 warps/CTA (bx=256), grid-stride over (total_q * H), 0 barriers, warp butterfly reduction.
    """
    if dt_o not in VALID_OUT_DTYPES or dt_do not in VALID_OUT_DTYPES:
        raise ValueError(f"dt_o={dt_o!r}, dt_do={dt_do!r}")
    if head_dim not in VALID_HEAD_DIMS:
        raise ValueError(f"head_dim={head_dim!r}")
    if dt_o in ("bf16", "f32") and dt_do in ("bf16", "f32") and arch == "sm_89":
        arch = "sm_80"
    hdr = _hdr(arch)
    name = f"alien_jag_attn_bwd_delta_{dt_o}_{dt_do}_d{head_dim}_{arch}"
    params = _ptr_params(["o", "do", "delta"], abi) + [
        ".param .s64 p_total_q", ".param .s64 p_H", ".param .f32 p_o_do_scale",
    ]
    params_str = ",\n  ".join(params)

    def _ld_elem(dt: str, ptr_r: str, dst_f: str) -> str:
        if dt == "f32":
            return f"  shl.b64 %rd_t0, %rd_el, 2; add.u64 %rd_t0, {ptr_r}, %rd_t0; ld.global.f32 {dst_f}, [%rd_t0];\n"
        if dt == "bf16":
            return (
                f"  shl.b64 %rd_t0, %rd_el, 1; add.u64 %rd_t0, {ptr_r}, %rd_t0;\n"
                f"  ld.global.u16 %u0, [%rd_t0]; shl.b32 %u0, %u0, 16; mov.b32 {dst_f}, %u0;\n"
            )
        return (
            f"  add.u64 %rd_t0, {ptr_r}, %rd_el; ld.global.u8 %u0, [%rd_t0];\n"
            + _emit_fp8_u8_to_f32(dt, dst_f, "%u0", arch, "%t0", "%t1", "%t2", "%h0", "%h1", "%p_sub", "%p_nan")
        )

    iters = head_dim // 32
    acc_lines: List[str] = []
    for it in range(iters):
        d_off = it * 32
        acc_lines.append(f"  add.u32 %r_d, %r_lane, {d_off}; cvt.u64.u32 %rd_t1, %r_d; add.u64 %rd_el, %rd_base, %rd_t1;")
        acc_lines.append(_ld_elem(dt_o, "%rdo", "%f_o").rstrip())
        acc_lines.append(_ld_elem(dt_do, "%rddo", "%f_do").rstrip())
        acc_lines.append("  fma.rn.f32 %f_sum, %f_o, %f_do, %f_sum;")

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .reg .pred %p0, %p_sub, %p_nan;
  .reg .b16 %h<2>;
  .reg .b32 %bt0;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_ctaid, %r_ncta, %r_d, %u0, %t0, %t1, %t2;
  .reg .s64 %rds_t;
  .reg .u64 %rdo, %rddo, %rddel, %rd_totQ, %rd_H, %rd_rows, %rd_row, %rd_step;
  .reg .u64 %rd_q, %rd_h, %rd_base, %rd_el, %rd_t0, %rd_t1;
  .reg .f32 %f_sc, %f_o, %f_do, %f_sum, %ft0;

  ld.param.u64 %rdo, [p_o];
  ld.param.u64 %rddo, [p_do];
  ld.param.u64 %rddel, [p_delta];
{_ld_nonneg_i64("%rd_totQ", "p_total_q")}{_ld_nonneg_i64("%rd_H", "p_H")}  ld.param.f32 %f_sc, [p_o_do_scale];

  setp.eq.u64 %p0, %rd_H, 0;
  @%p0 bra L_DONE;
  mul.lo.u64 %rd_rows, %rd_totQ, %rd_H;
  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.u32 %r_warp, %r_tid, 5;
  mov.u32 %r_ctaid, %ctaid.x;
  mov.u32 %r_ncta, %nctaid.x;
  cvt.u64.u32 %rd_t0, %r_warp;
  mad.wide.u32 %rd_row, %r_ctaid, 8, %rd_t0;
  mul.wide.u32 %rd_step, %r_ncta, 8;

L_LOOP:
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;
  mul.lo.u64 %rd_base, %rd_row, {head_dim};
  mov.f32 %f_sum, 0f00000000;
{chr(10).join(acc_lines)}
  shfl.sync.bfly.b32 %ft0, %f_sum, 16, 0x1F, 0xFFFFFFFF; add.f32 %f_sum, %f_sum, %ft0;
  shfl.sync.bfly.b32 %ft0, %f_sum, 8,  0x1F, 0xFFFFFFFF; add.f32 %f_sum, %f_sum, %ft0;
  shfl.sync.bfly.b32 %ft0, %f_sum, 4,  0x1F, 0xFFFFFFFF; add.f32 %f_sum, %f_sum, %ft0;
  shfl.sync.bfly.b32 %ft0, %f_sum, 2,  0x1F, 0xFFFFFFFF; add.f32 %f_sum, %f_sum, %ft0;
  shfl.sync.bfly.b32 %ft0, %f_sum, 1,  0x1F, 0xFFFFFFFF; add.f32 %f_sum, %f_sum, %ft0;
  setp.ne.u32 %p0, %r_lane, 0;
  @%p0 bra L_NEXT;
  mul.f32 %f_sum, %f_sum, %f_sc;
  div.u64 %rd_q, %rd_row, %rd_H;
  rem.u64 %rd_h, %rd_row, %rd_H;
  mad.lo.u64 %rd_t0, %rd_h, %rd_totQ, %rd_q;
  shl.b64 %rd_t0, %rd_t0, 2; add.u64 %rd_t0, %rddel, %rd_t0;
  st.global.f32 [%rd_t0], %f_sum;
L_NEXT:
  add.u64 %rd_row, %rd_row, %rd_step;
  bra L_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_jagged_attn_bwd_dq_ptx(
    dt_fwd: str = "bf16",
    dt_grad: str = "bf16",
    head_dim: int = 64,
    arch: str = "sm_80",
    out_dt: str = "bf16",
    abi: str = "plan",
    *,
    hstu_rounding: int = 0,
) -> Tuple[str, str]:
    """Deterministic zero-atomic query-owner jagged attention backward dQ kernel (FA2 + HSTU SiLU).

    Supports:
      - BF16 (sm_80/sm_90): m16n8k16 BF16 Tensor Cores.
      - FP8 e4m3 fwd x e5m2/e4m3 grad (sm_89/sm_90): native m16n8k32 FP8 Tensor Cores with
        dS * 16384.0 e5m2 scaling (zero underflow) + bijection-swizzled K_t!
      - FP8 e4m3/e5m2 (sm_80): exact OFP8 decode -> Ampere m16n8k16 BF16 Tensor Cores (live on A100!).

    Params:
      q (dt_fwd [total_q, H, D]), k (dt_fwd [total_k, H_kv, D]), v (dt_fwd [total_k, H_kv, D]),
      do (dt_grad [total_q, H, D]), lse (f32 [H, total_q]), delta (f32 [H, total_q]),
      cu_q (i32 [B+1]), cu_k (i32 [B+1]), dq (out_dt [total_q, H, D]),
      B (i64), total_q (i64), total_k (i64), H (i64), H_kv (i64),
      qk_scale (f32 = scale * q_scale * k_scale),
      dp_scale (f32 = do_scale * v_scale; * inv_n in HSTU mode),
      dq_scale (f32 = scale * k_scale * dq_inv_scale),
      mode (i32: 0..3).

    Grid: jagged_attn_bwd_dq_grid(B, H, max_q), Block: (128, 1, 1).
    """
    if dt_fwd not in VALID_DTYPES or dt_grad not in VALID_DTYPES or out_dt not in VALID_OUT_DTYPES:
        raise ValueError(f"dt_fwd={dt_fwd!r}, dt_grad={dt_grad!r}, out_dt={out_dt!r}")
    if head_dim not in VALID_HEAD_DIMS:
        raise ValueError(f"head_dim={head_dim!r}")
    if (dt_fwd == "bf16" or dt_grad == "bf16") and arch == "sm_89":
        arch = "sm_80"
    hdr = _hdr(arch)
    native_fp8 = (arch == "sm_89" and dt_fwd in ("e4m3", "e5m2") and dt_grad in ("e4m3", "e5m2"))
    name = f"alien_jag_attn_bwd_dq_{dt_fwd}_{dt_grad}_{out_dt}_d{head_dim}_{arch}"
    # The dense BF16 expression materializes the score and each pointwise
    # result. 1 normalizes probabilities, 2 normalizes the matmul output.
    if hstu_rounding:
        name += f"_hstu_round{hstu_rounding}"


    params = _ptr_params(["q", "k", "v", "do", "lse", "delta", "cu_q", "cu_k", "dq"], abi) + [
        ".param .s64 p_B", ".param .s64 p_total_q", ".param .s64 p_total_k",
        ".param .s64 p_H", ".param .s64 p_H_kv",
        ".param .f32 p_qk_scale", ".param .f32 p_dp_scale", ".param .f32 p_dq_scale",
        ".param .s32 p_mode",
    ]
    params_str = ",\n  ".join(params)

    eb_sm = 1 if native_fp8 else 2
    sm_q_stride_b = (head_dim + (16 if native_fp8 else 8)) * eb_sm
    sm_kt_stride_b = (32 + (16 if native_fp8 else 8)) * eb_sm
    sm_q_bytes = 64 * sm_q_stride_b
    sm_tmp_bytes = max(32 * sm_q_stride_b, head_dim * sm_kt_stride_b)

    n_d_tiles = head_dim // 8
    mma_k = 32 if native_fp8 else 16
    d_steps = head_dim // mma_k
    mma_qk = f"mma.sync.aligned.m16n8k32.row.col.f32.{dt_fwd}.{dt_fwd}.f32" if native_fp8 else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    mma_dp = f"mma.sync.aligned.m16n8k32.row.col.f32.{dt_grad}.{dt_fwd}.f32" if native_fp8 else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    mma_ds = f"mma.sync.aligned.m16n8k32.row.col.f32.e5m2.{dt_fwd}.f32" if native_fp8 else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"

    load_q = _emit_load_tile_3d("LQ", "%rdq", "%rd_qs", "%rd_qlen", "%rd_q0", "%rd_h", "%rd_qstr", head_dim, 64, "%r_smq_base", sm_q_stride_b, dt_fwd, native_fp8)
    load_do = _emit_load_tile_3d("LDO", "%rddo", "%rd_qs", "%rd_qlen", "%rd_q0", "%rd_h", "%rd_qstr", head_dim, 64, "%r_smdo_base", sm_q_stride_b, dt_grad, native_fp8)
    load_v = _emit_load_tile_3d("LV", "%rdv", "%rd_ks", "%rd_klen", "%rd_k0", "%rd_hkv", "%rd_kstr", head_dim, 32, "%r_smt_base", sm_q_stride_b, dt_fwd, native_fp8)
    load_k = _emit_load_tile_3d("LK", "%rdk", "%rd_ks", "%rd_klen", "%rd_k0", "%rd_hkv", "%rd_kstr", head_dim, 32, "%r_smt_base", sm_q_stride_b, dt_fwd, native_fp8)
    load_kt = _emit_load_tile_3d("LKT", "%rdk", "%rd_ks", "%rd_klen", "%rd_k0", "%rd_hkv", "%rd_kstr", head_dim, 32, "%r_smt_base", sm_kt_stride_b, dt_fwd, native_fp8, transpose_v=True, swizzle_fp8_k=native_fp8)

    def _emit_dot32(dst_pfx: str, a_sr: str, mma_inst: str) -> str:
        ls = [f"  mov.f32 {dst_pfx}_{nt}_{q}, 0f00000000;" for nt in range(4) for q in range(4)]
        for ks in range(d_steps):
            kb = ks * 32
            ls.append(f"  ld.shared.b32 %a0, [{a_sr}+{kb}];")
            ls.append(f"  ld.shared.b32 %a1, [{a_sr}+{8 * sm_q_stride_b + kb}];")
            ls.append(f"  ld.shared.b32 %a2, [{a_sr}+{kb + 16}];")
            ls.append(f"  ld.shared.b32 %a3, [{a_sr}+{8 * sm_q_stride_b + kb + 16}];")
            for nt in range(4):
                ko = nt * 8 * sm_q_stride_b + kb
                ls.append(f"  ld.shared.b32 %b0, [%r_srt+{ko}];")
                ls.append(f"  ld.shared.b32 %b1, [%r_srt+{ko + 16}];")
                ls.append(
                    f"  {mma_inst} {{{dst_pfx}_{nt}_0,{dst_pfx}_{nt}_1,{dst_pfx}_{nt}_2,{dst_pfx}_{nt}_3}}, "
                    f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, "
                    f"{{{dst_pfx}_{nt}_0,{dst_pfx}_{nt}_1,{dst_pfx}_{nt}_2,{dst_pfx}_{nt}_3}};"
                )
        return "\n".join(ls) + "\n"

    dp_gemm = _emit_dot32("%dp", "%r_srdo", mma_dp)
    s_gemm = _emit_dot32("%s", "%r_srq", mma_qk)

    # Compute dS in %s_{nt}_{q} for both Softmax & HSTU modes (with masking!)
    ds_lines: List[str] = [
        "  add.u64 %rd_ql0, %rd_qr0, %rd_klen;",
        "  add.u64 %rd_ql1, %rd_qr1, %rd_klen;",
    ]
    for nt in range(4):
        for ci in (0, 1):
            c_off = nt * 8 + ci
            ds_lines.append(f"  add.u64 %rd_kc, %rd_kcol, {c_off};")
            ds_lines.append("  setp.lt.u64 %p_kb, %rd_kc, %rd_klen;")
            ds_lines.append("  add.u64 %rd_kcp, %rd_kc, %rd_qlen;")
            for q, ql_r, lse_r, del_r in [(ci, "%rd_ql0", "%f_lse0", "%f_del0"), (2 + ci, "%rd_ql1", "%f_lse1", "%f_del1")]:
                sr = f"%s_{nt}_{q}"
                dpr = f"%dp_{nt}_{q}"
                if hstu_rounding:
                    ds_lines.append(_round_bf16(sr))
                    ds_lines.append(_round_bf16(dpr))
                ds_lines.append(f"  mul.f32 {sr}, {sr}, %f_qksc;")
                ds_lines.append(f"  mul.f32 {dpr}, {dpr}, %f_dpsc;")
                if hstu_rounding:
                    ds_lines.append(_round_bf16(sr))
                    ds_lines.append(_round_bf16(dpr))
                ds_lines.append(f"  setp.le.u64 %p_cm, %rd_kcp, {ql_r};")
                ds_lines.append("  @!%p_causal setp.eq.u32 %p_cm, 0, 0;")
                ds_lines.append("  and.pred %p_vis, %p_kb, %p_cm;")
                # Softmax: P = exp2((S - lse) * log2e); dS = P * (dP - delta)
                # HSTU: sig = 1/(1+exp(-S)); dS = dP * sig * (1 + S*(1-sig))
                ds_lines.append(f"  @%p_hstu bra L_DSH_{nt}_{q};")
                ds_lines.append(f"  sub.f32 %ft0, {sr}, {lse_r}; mul.f32 %ft0, %ft0, 0f3FB8AA3B; ex2.approx.f32 %ft0, %ft0;")
                ds_lines.append(f"  sub.f32 %ft1, {dpr}, {del_r}; mul.f32 {sr}, %ft0, %ft1;")
                ds_lines.append(f"  bra L_DSM_{nt}_{q};")
                ds_lines.append(f"L_DSH_{nt}_{q}:")
                ds_lines.append(f"  mul.f32 %ft0, {sr}, 0fBFB8AA3B; ex2.approx.f32 %ft0, %ft0; add.f32 %ft0, %ft0, 0f3F800000; rcp.approx.f32 %ft0, %ft0;")
                ds_lines.append(f"  sub.f32 %ft1, 0f3F800000, %ft0; fma.rn.f32 %ft1, {sr}, %ft1, 0f3F800000; mul.f32 %ft0, %ft0, %ft1; mul.f32 {sr}, {dpr}, %ft0;")
                if hstu_rounding:
                    ds_lines.append(_round_bf16(sr))
                    ds_lines.append(f"  mul.f32 {sr}, {sr}, %f_qksc;")
                ds_lines.append(f"L_DSM_{nt}_{q}:")
                ds_lines.append(f"  @!%p_vis mov.f32 {sr}, 0f00000000;")

    # Pack dS into regs before loading K_t into smem_tmp, then dQ += dS @ K_t!
    dq_gemm: List[str] = []
    if native_fp8:
        # Adaptive e5m2 dS scaling: 2^10=1024 (Softmax, range |dS|<=56) / 2^6=64 (HSTU, range |dS|<=896)!
        dq_gemm.append("  selp.f32 %ft0, 0f42800000, 0f44800000, %p_hstu;")
        for nt in range(4):
            for q in range(4):
                dq_gemm.append(f"  mul.f32 %s_{nt}_{q}, %s_{nt}_{q}, %ft0;")
        for ai, (ta, tb, q0, q1) in enumerate([(0, 1, 0, 1), (0, 1, 2, 3), (2, 3, 0, 1), (2, 3, 2, 3)]):
            dq_gemm.append(f"  cvt.rn.satfinite.e5m2x2.f32 %h0, %s_{ta}_{q1}, %s_{ta}_{q0};")
            dq_gemm.append(f"  cvt.rn.satfinite.e5m2x2.f32 %h1, %s_{tb}_{q1}, %s_{tb}_{q0};")
            dq_gemm.append(f"  mov.b32 %a{ai}, {{%h0, %h1}};")
        for di in range(n_d_tiles):
            ko = di * 8 * sm_kt_stride_b
            dq_gemm.append(f"  ld.shared.b32 %b0, [%r_srkt+{ko}];")
            dq_gemm.append(f"  ld.shared.b32 %b1, [%r_srkt+{ko + 16}];")
            dq_gemm.append(
                f"  {mma_ds} {{%dq_{di}_0,%dq_{di}_1,%dq_{di}_2,%dq_{di}_3}}, "
                f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, "
                f"{{%dq_{di}_0,%dq_{di}_1,%dq_{di}_2,%dq_{di}_3}};"
            )
    else:
        for ks, (ta, tb) in enumerate([(0, 1), (2, 3)]):
            dq_gemm.append(f"  cvt.rn.bf16x2.f32 %a0, %s_{ta}_1, %s_{ta}_0;")
            dq_gemm.append(f"  cvt.rn.bf16x2.f32 %a1, %s_{ta}_3, %s_{ta}_2;")
            dq_gemm.append(f"  cvt.rn.bf16x2.f32 %a2, %s_{tb}_1, %s_{tb}_0;")
            dq_gemm.append(f"  cvt.rn.bf16x2.f32 %a3, %s_{tb}_3, %s_{tb}_2;")
            kb = ks * 32
            for di in range(n_d_tiles):
                ko = di * 8 * sm_kt_stride_b + kb
                dq_gemm.append(f"  ld.shared.b32 %b0, [%r_srkt+{ko}];")
                dq_gemm.append(f"  ld.shared.b32 %b1, [%r_srkt+{ko + 16}];")
                dq_gemm.append(
                    f"  {mma_ds} {{%dq_{di}_0,%dq_{di}_1,%dq_{di}_2,%dq_{di}_3}}, "
                    f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, "
                    f"{{%dq_{di}_0,%dq_{di}_1,%dq_{di}_2,%dq_{di}_3}};"
                )

    # Store dQ[tok, h, d]
    ep_lines: List[str] = []
    if native_fp8:
        ep_lines.append("  selp.f32 %ft0, 0f3C800000, 0f3A800000, %p_hstu;")  # 2^-6 HSTU / 2^-10 Softmax
        ep_lines.append("  mul.f32 %f_dqsc, %f_dqsc, %ft0;")
    ep_lines.append("  setp.lt.u64 %p_r0, %rd_qr0, %rd_qlen;")
    ep_lines.append("  setp.lt.u64 %p_r1, %rd_qr1, %rd_qlen;")
    if out_dt == "bf16":
        ep_lines.append("  and.b64 %rd_t0, %rddq, 3; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    elif out_dt == "f32":
        ep_lines.append("  and.b64 %rd_t0, %rddq, 7; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    else:
        ep_lines.append("  and.b64 %rd_t0, %rddq, 1; setp.eq.u64 %p_oaln, %rd_t0, 0;")
    ep_lines.append(f"  add.u64 %rd_t0, %rd_qs, %rd_qr0; mul.lo.u64 %rd_ob0, %rd_t0, %rd_qstr; mad.lo.u64 %rd_ob0, %rd_h, {head_dim}, %rd_ob0;")
    ep_lines.append(f"  add.u64 %rd_t1, %rd_qs, %rd_qr1; mul.lo.u64 %rd_ob1, %rd_t1, %rd_qstr; mad.lo.u64 %rd_ob1, %rd_h, {head_dim}, %rd_ob1;")
    for di in range(n_d_tiles):
        d_off = di * 8
        for ri, (pr, ob, q0, q1) in enumerate([("%p_r0", "%rd_ob0", 0, 1), ("%p_r1", "%rd_ob1", 2, 3)]):
            ep_lines.append(f"  @!{pr} bra L_SDQ_{di}_{ri};")
            ep_lines.append(f"  mul.f32 %dq_{di}_{q0}, %dq_{di}_{q0}, %f_dqsc;")
            ep_lines.append(f"  mul.f32 %dq_{di}_{q1}, %dq_{di}_{q1}, %f_dqsc;")
            ep_lines.append(f"  add.u32 %r_t0, %r_csub2, {d_off}; cvt.u64.u32 %rd_t0, %r_t0; add.u64 %rd_idx, {ob}, %rd_t0;")
            if out_dt == "bf16":
                ep_lines.append("  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, %rddq, %rd_idx;")
                ep_lines.append(f"  cvt.rn.bf16x2.f32 %v0, %dq_{di}_{q1}, %dq_{di}_{q0};")
                ep_lines.append("  @%p_oaln st.global.b32 [%rd_idx], %v0;")
                ep_lines.append("  @!%p_oaln mov.b32 {%h0, %h1}, %v0; @!%p_oaln st.global.b16 [%rd_idx], %h0; @!%p_oaln st.global.b16 [%rd_idx+2], %h1;")
            elif out_dt == "f32":
                ep_lines.append("  shl.b64 %rd_idx, %rd_idx, 2; add.u64 %rd_idx, %rddq, %rd_idx;")
                ep_lines.append(f"  @%p_oaln st.global.v2.f32 [%rd_idx], {{%dq_{di}_{q0}, %dq_{di}_{q1}}};")
                ep_lines.append(f"  @!%p_oaln st.global.f32 [%rd_idx], %dq_{di}_{q0}; @!%p_oaln st.global.f32 [%rd_idx+4], %dq_{di}_{q1};")
            else:
                ep_lines.append(_emit_f32x2_to_fp8x2_b16(
                    out_dt, "%h0", f"%dq_{di}_{q0}", f"%dq_{di}_{q1}", arch,
                    "%u0", "%u1", "%t0", "%t1", "%t2", "%t3", "%ft0", "%p_sub", "%p_nan",
                ).rstrip())
                ep_lines.append("  add.u64 %rd_idx, %rddq, %rd_idx;")
                ep_lines.append("  @%p_oaln st.global.b16 [%rd_idx], %h0;")
                ep_lines.append("  @!%p_oaln cvt.u32.u16 %u0, %h0; @!%p_oaln st.global.u8 [%rd_idx], %u0; @!%p_oaln shr.u32 %u0, %u0, 8; @!%p_oaln st.global.u8 [%rd_idx+1], %u0;")
            ep_lines.append(f"L_SDQ_{di}_{ri}:")

    s_decls = ", ".join(f"%s_{nt}_{q}" for nt in range(4) for q in range(4))
    dp_decls = ", ".join(f"%dp_{nt}_{q}" for nt in range(4) for q in range(4))
    dq_decls = ", ".join(f"%dq_{di}_{q}" for di in range(n_d_tiles) for q in range(4))
    dq_zeros = "\n".join(f"  mov.f32 %dq_{di}_{q}, 0f00000000;" for di in range(n_d_tiles) for q in range(4))

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 16 .b8 smem_q[{sm_q_bytes}];
  .shared .align 16 .b8 smem_do[{sm_q_bytes}];
  .shared .align 16 .b8 smem_tmp[{sm_tmp_bytes}];
  .reg .pred %p0, %p_r, %p_r0, %p_r1, %p_ok, %p_kb, %p_cm, %p_vis, %p_causal, %p_hstu, %p_oaln, %p_sub, %p_nan;
  .reg .b16 %h<2>;
  .reg .b32 %v<4>, %a<4>, %b<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_grp, %r_csub, %r_csub2, %r_wrow;
  .reg .u32 %r_lr0, %r_lc0, %r_r, %r_rp, %r_j, %r_sm, %r_smq_base, %r_smdo_base, %r_smt_base;
  .reg .u32 %r_srq, %r_srdo, %r_srt, %r_srkt, %r_t0, %r_t1, %u0, %u1, %t0, %t1, %t2, %t3;
  .reg .s32 %rs_s, %rs_e, %rs_mode;
  .reg .s64 %rds_t;
  .reg .u64 %rdq, %rdk, %rdv, %rddo, %rdlse, %rddel, %rdcuq, %rdcuk, %rddq;
  .reg .u64 %rd_B, %rd_totQ, %rd_totK, %rd_H, %rd_Hkv, %rd_G, %rd_b, %rd_h, %rd_hkv;
  .reg .u64 %rd_qs, %rd_qe, %rd_qlen, %rd_ks, %rd_ke, %rd_klen, %rd_q0, %rd_k0, %rd_kstop;
  .reg .u64 %rd_qstr, %rd_kstr, %rd_qr0, %rd_qr1, %rd_ql0, %rd_ql1, %rd_kcol, %rd_kc, %rd_kcp;
  .reg .u64 %rd_gr, %rd_tok, %rd_idx, %rd_ob0, %rd_ob1, %rd_t0, %rd_t1;
  .reg .f32 %f_qksc, %f_dpsc, %f_dqsc, %f_lse0, %f_lse1, %f_del0, %f_del1, %ft0, %ft1;
  .reg .f32 {s_decls};
  .reg .f32 {dp_decls};
  .reg .f32 {dq_decls};

  ld.param.u64 %rdq, [p_q];
  ld.param.u64 %rdk, [p_k];
  ld.param.u64 %rdv, [p_v];
  ld.param.u64 %rddo, [p_do];
  ld.param.u64 %rdlse, [p_lse];
  ld.param.u64 %rddel, [p_delta];
  ld.param.u64 %rdcuq, [p_cu_q];
  ld.param.u64 %rdcuk, [p_cu_k];
  ld.param.u64 %rddq, [p_dq];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totQ", "p_total_q")}{_ld_nonneg_i64("%rd_totK", "p_total_k")}{_ld_nonneg_i64("%rd_H", "p_H")}{_ld_nonneg_i64("%rd_Hkv", "p_H_kv")}  ld.param.f32 %f_qksc, [p_qk_scale];
  ld.param.f32 %f_dpsc, [p_dp_scale];
  ld.param.f32 %f_dqsc, [p_dq_scale];
  ld.param.s32 %rs_mode, [p_mode];

  setp.eq.u64 %p0, %rd_H, 0;
  @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_Hkv, 0;
  @%p0 bra L_DONE;
  rem.u64 %rd_t0, %rd_H, %rd_Hkv;
  setp.ne.u64 %p0, %rd_t0, 0;
  @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_H; rem.u64 %rd_h, %rd_t0, %rd_H;
  setp.ge.u64 %p0, %rd_b, %rd_B;
  @%p0 bra L_DONE;
  div.u64 %rd_G, %rd_H, %rd_Hkv; max.u64 %rd_G, %rd_G, 1;
  div.u64 %rd_hkv, %rd_h, %rd_G;
  sub.u64 %rd_t0, %rd_Hkv, 1; min.u64 %rd_hkv, %rd_hkv, %rd_t0;

  mov.u32 %r_t0, %ctaid.y; cvt.u64.u32 %rd_q0, %r_t0; shl.b64 %rd_q0, %rd_q0, 6;
  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_t1, %rdcuq, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t1]; ld.global.s32 %rs_e, [%rd_t1+4];
  max.s32 %rs_s, %rs_s, 0; cvt.u64.u32 %rd_qs, %rs_s; min.u64 %rd_qs, %rd_qs, %rd_totQ;
  max.s32 %rs_e, %rs_e, 0; cvt.u64.u32 %rd_qe, %rs_e; min.u64 %rd_qe, %rd_qe, %rd_totQ;
  max.u64 %rd_qe, %rd_qe, %rd_qs; sub.u64 %rd_qlen, %rd_qe, %rd_qs;
  setp.ge.u64 %p0, %rd_q0, %rd_qlen;
  @%p0 bra L_DONE;

  add.u64 %rd_t1, %rdcuk, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t1]; ld.global.s32 %rs_e, [%rd_t1+4];
  max.s32 %rs_s, %rs_s, 0; cvt.u64.u32 %rd_ks, %rs_s; min.u64 %rd_ks, %rd_ks, %rd_totK;
  max.s32 %rs_e, %rs_e, 0; cvt.u64.u32 %rd_ke, %rs_e; min.u64 %rd_ke, %rd_ke, %rd_totK;
  max.u64 %rd_ke, %rd_ke, %rd_ks; sub.u64 %rd_klen, %rd_ke, %rd_ks;

  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_causal, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_hstu, %r_t0, 0;
  mul.lo.u64 %rd_qstr, %rd_H, {head_dim};
  mul.lo.u64 %rd_kstr, %rd_Hkv, {head_dim};

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31; shr.u32 %r_warp, %r_tid, 5;
  shr.u32 %r_grp, %r_lane, 2; and.b32 %r_csub, %r_lane, 3; shl.b32 %r_csub2, %r_csub, 1;
  shl.b32 %r_wrow, %r_warp, 4; add.u32 %r_wrow, %r_wrow, %r_grp;
  cvt.u64.u32 %rd_t0, %r_wrow; add.u64 %rd_qr0, %rd_q0, %rd_t0; add.u64 %rd_qr1, %rd_qr0, 8;

  // Load per-row lse and delta once into registers (skipped safely when HSTU mode or NULL ptr)
  mov.f32 %f_lse0, 0f7F800000; mov.f32 %f_lse1, 0f7F800000;
  mov.f32 %f_del0, 0f00000000; mov.f32 %f_del1, 0f00000000;
  @%p_hstu bra L_SKIP_LSE_LD;
  setp.lt.u64 %p_r0, %rd_qr0, %rd_qlen;
  @%p_r0 add.u64 %rd_tok, %rd_qs, %rd_qr0;
  @%p_r0 mad.lo.u64 %rd_idx, %rd_h, %rd_totQ, %rd_tok;
  @%p_r0 shl.b64 %rd_idx, %rd_idx, 2;
  setp.ne.and.u64 %p_ok, %rdlse, 0, %p_r0;
  @%p_ok add.u64 %rd_t0, %rdlse, %rd_idx; @%p_ok ld.global.f32 %f_lse0, [%rd_t0];
  setp.ne.and.u64 %p_ok, %rddel, 0, %p_r0;
  @%p_ok add.u64 %rd_t0, %rddel, %rd_idx; @%p_ok ld.global.f32 %f_del0, [%rd_t0];
  setp.lt.u64 %p_r1, %rd_qr1, %rd_qlen;
  @%p_r1 add.u64 %rd_tok, %rd_qs, %rd_qr1;
  @%p_r1 mad.lo.u64 %rd_idx, %rd_h, %rd_totQ, %rd_tok;
  @%p_r1 shl.b64 %rd_idx, %rd_idx, 2;
  setp.ne.and.u64 %p_ok, %rdlse, 0, %p_r1;
  @%p_ok add.u64 %rd_t0, %rdlse, %rd_idx; @%p_ok ld.global.f32 %f_lse1, [%rd_t0];
  setp.ne.and.u64 %p_ok, %rddel, 0, %p_r1;
  @%p_ok add.u64 %rd_t0, %rddel, %rd_idx; @%p_ok ld.global.f32 %f_del1, [%rd_t0];
L_SKIP_LSE_LD:

  mov.u32 %r_smq_base, smem_q;
  mov.u32 %r_smdo_base, smem_do;
  mov.u32 %r_smt_base, smem_tmp;
  shl.b32 %r_t0, %r_csub, 2;
  mad.lo.u32 %r_srq, %r_wrow, {sm_q_stride_b}, %r_t0; add.u32 %r_srq, %r_srq, %r_smq_base;
  mad.lo.u32 %r_srdo, %r_wrow, {sm_q_stride_b}, %r_t0; add.u32 %r_srdo, %r_srdo, %r_smdo_base;
  mad.lo.u32 %r_srt, %r_grp, {sm_q_stride_b}, %r_t0; add.u32 %r_srt, %r_srt, %r_smt_base;
  mad.lo.u32 %r_srkt, %r_grp, {sm_kt_stride_b}, %r_t0; add.u32 %r_srkt, %r_srkt, %r_smt_base;

{load_q}{load_do}  bar.sync 0;

  mov.u64 %rd_kstop, %rd_klen;
  @!%p_causal bra L_INIT;
  add.u64 %rd_t0, %rd_q0, 64; add.u64 %rd_t0, %rd_t0, %rd_klen;
  setp.le.u64 %p0, %rd_t0, %rd_qlen;
  @%p0 mov.u64 %rd_kstop, 0;
  @!%p0 sub.u64 %rd_t0, %rd_t0, %rd_qlen;
  @!%p0 min.u64 %rd_kstop, %rd_klen, %rd_t0;

L_INIT:
{dq_zeros}
  mov.u64 %rd_k0, 0;
L_KVLOOP:
  setp.ge.u64 %p0, %rd_k0, %rd_kstop;
  @%p0 bra L_EPILOGUE;
{load_v}  bar.sync 0;
{dp_gemm}  bar.sync 0;
{load_k}  bar.sync 0;
{s_gemm}  bar.sync 0;
  cvt.u64.u32 %rd_t0, %r_csub2; add.u64 %rd_kcol, %rd_k0, %rd_t0;
{chr(10).join(ds_lines)}
{load_kt}  bar.sync 0;
{chr(10).join(dq_gemm)}
  bar.sync 0;
  add.u64 %rd_k0, %rd_k0, 32;
  bra L_KVLOOP;

L_EPILOGUE:
{chr(10).join(ep_lines)}
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_jagged_attn_bwd_dkv_ptx(
    dt_fwd: str = "bf16",
    dt_grad: str = "bf16",
    head_dim: int = 64,
    arch: str = "sm_80",
    out_dt: str = "bf16",
    abi: str = "plan",
    *,
    hstu_rounding: int = 0,
) -> Tuple[str, str]:
    """Deterministic zero-atomic key-owner jagged attention backward dK/dV kernel (FA2 + HSTU SiLU + GQA).

    1 CTA owns 64 KV rows [k0..k0+63] for (b, h_kv) and loops over all GQA query heads
    h in [h_kv*G, (h_kv+1)*G) and all visible query tiles q0 (32 rows/step).
    Zero global atomics, 100% deterministic, zero-spill on sm_80/sm_89/sm_90.

    Params:
      q (dt_fwd [total_q, H, D]), k (dt_fwd [total_k, H_kv, D]), v (dt_fwd [total_k, H_kv, D]),
      do (dt_grad [total_q, H, D]), lse (f32 [H, total_q]), delta (f32 [H, total_q]),
      cu_q (i32 [B+1]), cu_k (i32 [B+1]),
      dk (out_dt [total_k, H_kv, D]), dv (out_dt [total_k, H_kv, D]),
      B (i64), total_q (i64), total_k (i64), H (i64), H_kv (i64),
      qk_scale (f32 = scale * q_scale * k_scale),
      dp_scale (f32 = do_scale * v_scale; * inv_n in HSTU mode),
      dk_scale (f32 = scale * q_scale * dk_inv_scale),
      dv_scale (f32 = do_scale * dv_inv_scale; * inv_n in HSTU mode),
      mode (i32: 0..3).

    Grid: jagged_attn_bwd_dkv_grid(B, H_kv, max_k), Block: (128, 1, 1).
    """
    if dt_fwd not in VALID_DTYPES or dt_grad not in VALID_DTYPES or out_dt not in VALID_OUT_DTYPES:
        raise ValueError(f"dt_fwd={dt_fwd!r}, dt_grad={dt_grad!r}, out_dt={out_dt!r}")
    if head_dim not in VALID_HEAD_DIMS:
        raise ValueError(f"head_dim={head_dim!r}")
    if (dt_fwd == "bf16" or dt_grad == "bf16") and arch == "sm_89":
        arch = "sm_80"
    hdr = _hdr(arch)
    native_fp8 = (arch == "sm_89" and dt_fwd in ("e4m3", "e5m2") and dt_grad in ("e4m3", "e5m2"))
    name = f"alien_jag_attn_bwd_dkv_{dt_fwd}_{dt_grad}_{out_dt}_d{head_dim}_{arch}"
    # The dense BF16 expression materializes the score and each pointwise
    # result. 1 normalizes probabilities, 2 normalizes the matmul output.
    if hstu_rounding:
        name += f"_hstu_round{hstu_rounding}"


    params = _ptr_params(["q", "k", "v", "do", "lse", "delta", "cu_q", "cu_k", "dk", "dv"], abi) + [
        ".param .s64 p_B", ".param .s64 p_total_q", ".param .s64 p_total_k",
        ".param .s64 p_H", ".param .s64 p_H_kv",
        ".param .f32 p_qk_scale", ".param .f32 p_dp_scale",
        ".param .f32 p_dk_scale", ".param .f32 p_dv_scale",
        ".param .s32 p_mode",
    ]
    params_str = ",\n  ".join(params)

    split_d = (head_dim == 128)
    bc_rows = 32 if split_d else 64
    bc_shift = 5 if split_d else 6
    eb_sm = 1 if native_fp8 else 2
    sm_kv_stride_b = (head_dim + (16 if native_fp8 else 8)) * eb_sm
    sm_qt_stride_b = (32 + (16 if native_fp8 else 8)) * eb_sm
    sm_kv_bytes = bc_rows * sm_kv_stride_b
    sm_tmp_bytes = max(32 * sm_kv_stride_b, head_dim * sm_qt_stride_b)

    n_d_tiles = 8 if split_d else (head_dim // 8)
    mma_k = 32 if native_fp8 else 16
    d_steps = head_dim // mma_k
    mma_kq = f"mma.sync.aligned.m16n8k32.row.col.f32.{dt_fwd}.{dt_fwd}.f32" if native_fp8 else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    mma_vdo = f"mma.sync.aligned.m16n8k32.row.col.f32.{dt_fwd}.{dt_grad}.f32" if native_fp8 else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    mma_dv = f"mma.sync.aligned.m16n8k32.row.col.f32.{dt_fwd}.{dt_grad}.f32" if native_fp8 else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"
    mma_dk = f"mma.sync.aligned.m16n8k32.row.col.f32.e5m2.{dt_fwd}.f32" if native_fp8 else "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32"

    load_k = _emit_load_tile_3d("LK", "%rdk", "%rd_ks", "%rd_klen", "%rd_k0", "%rd_hkv", "%rd_kstr", head_dim, bc_rows, "%r_smk_base", sm_kv_stride_b, dt_fwd, native_fp8)
    load_v = _emit_load_tile_3d("LV", "%rdv", "%rd_ks", "%rd_klen", "%rd_k0", "%rd_hkv", "%rd_kstr", head_dim, bc_rows, "%r_smv_base", sm_kv_stride_b, dt_fwd, native_fp8)
    load_do = _emit_load_tile_3d("LDO", "%rddo", "%rd_qs", "%rd_qlen", "%rd_q0", "%rd_h", "%rd_qstr", head_dim, 32, "%r_smt_base", sm_kv_stride_b, dt_grad, native_fp8)
    load_q = _emit_load_tile_3d("LQ", "%rdq", "%rd_qs", "%rd_qlen", "%rd_q0", "%rd_h", "%rd_qstr", head_dim, 32, "%r_smt_base", sm_kv_stride_b, dt_fwd, native_fp8)
    load_dot = _emit_load_tile_3d("LDOT", "%rddo", "%rd_qs", "%rd_qlen", "%rd_q0", "%rd_h", "%rd_qstr", head_dim, 32, "%r_smt_base", sm_qt_stride_b, dt_grad, native_fp8, transpose_v=True, swizzle_fp8_k=native_fp8)
    load_qt = _emit_load_tile_3d("LQT", "%rdq", "%rd_qs", "%rd_qlen", "%rd_q0", "%rd_h", "%rd_qstr", head_dim, 32, "%r_smt_base", sm_qt_stride_b, dt_fwd, native_fp8, transpose_v=True, swizzle_fp8_k=native_fp8)

    def _emit_dot32(dst_pfx: str, a_sr: str, mma_inst: str) -> str:
        ls = [f"  mov.f32 {dst_pfx}_{nt}_{q}, 0f00000000;" for nt in range(4) for q in range(4)]
        for ks in range(d_steps):
            kb = ks * 32
            ls.append(f"  ld.shared.b32 %a0, [{a_sr}+{kb}];")
            ls.append(f"  ld.shared.b32 %a1, [{a_sr}+{8 * sm_kv_stride_b + kb}];")
            ls.append(f"  ld.shared.b32 %a2, [{a_sr}+{kb + 16}];")
            ls.append(f"  ld.shared.b32 %a3, [{a_sr}+{8 * sm_kv_stride_b + kb + 16}];")
            for nt in range(4):
                qo = nt * 8 * sm_kv_stride_b + kb
                ls.append(f"  ld.shared.b32 %b0, [%r_srt+{qo}];")
                ls.append(f"  ld.shared.b32 %b1, [%r_srt+{qo + 16}];")
                ls.append(
                    f"  {mma_inst} {{{dst_pfx}_{nt}_0,{dst_pfx}_{nt}_1,{dst_pfx}_{nt}_2,{dst_pfx}_{nt}_3}}, "
                    f"{{%a0,%a1,%a2,%a3}}, {{%b0,%b1}}, "
                    f"{{{dst_pfx}_{nt}_0,{dst_pfx}_{nt}_1,{dst_pfx}_{nt}_2,{dst_pfx}_{nt}_3}};"
                )
        return "\n".join(ls) + "\n"

    dpt_gemm = _emit_dot32("%dp", "%r_srv", mma_vdo)
    st_gemm = _emit_dot32("%s", "%r_srk", mma_kq)

    # Compute P^T -> %pt_{nt}_{q} (stored in %dp after reading lse/delta from smem_ld!) and dS^T -> %s_{nt}_{q}!
    # Row = key j (%rd_kr0, %rd_kr1); Col = query i (%rd_q0 + nt*8 + csub*2 + ci)
    # Bottom-right causal: j <= i + klen - qlen  <=>  j + qlen <= i + klen
    pds_lines: List[str] = [
        "  add.u64 %rd_kj0, %rd_kr0, %rd_qlen;",
        "  add.u64 %rd_kj1, %rd_kr1, %rd_qlen;",
    ]
    for nt in range(4):
        for ci in (0, 1):
            c_off = nt * 8 + ci
            pds_lines.append(f"  add.u32 %r_t0, %r_csub2, {c_off};")
            pds_lines.append("  cvt.u64.u32 %rd_t0, %r_t0; add.u64 %rd_qc, %rd_q0, %rd_t0;")
            pds_lines.append("  setp.lt.u64 %p_qb, %rd_qc, %rd_qlen;")
            pds_lines.append("  add.u64 %rd_qcp, %rd_qc, %rd_klen;")
            pds_lines.append("  shl.b32 %r_t1, %r_t0, 2; add.u32 %r_t1, %r_t1, %r_smld_base;")
            pds_lines.append("  ld.shared.f32 %f_lseq, [%r_t1]; ld.shared.f32 %f_delq, [%r_t1+128];")
            for q, kj_r in [(ci, "%rd_kj0"), (2 + ci, "%rd_kj1")]:
                sr = f"%s_{nt}_{q}"
                dpr = f"%dp_{nt}_{q}"
                if hstu_rounding:
                    pds_lines.append(_round_bf16(sr))
                    pds_lines.append(_round_bf16(dpr))
                pds_lines.append(f"  mul.f32 {sr}, {sr}, %f_qksc;")
                pds_lines.append(f"  mul.f32 {dpr}, {dpr}, %f_dpsc;")
                if hstu_rounding:
                    pds_lines.append(_round_bf16(sr))
                    pds_lines.append(_round_bf16(dpr))
                pds_lines.append(f"  setp.le.u64 %p_cm, {kj_r}, %rd_qcp;")
                pds_lines.append("  @!%p_causal setp.eq.u32 %p_cm, 0, 0;")
                pds_lines.append("  and.pred %p_vis, %p_qb, %p_cm;")
                pds_lines.append(f"  @%p_hstu bra L_KH_{nt}_{q};")
                # Softmax: P^T -> %ft0, dS^T = P^T * (dP^T - delta_q) -> sr, P^T -> dpr!
                pds_lines.append(f"  sub.f32 %ft0, {sr}, %f_lseq; mul.f32 %ft0, %ft0, 0f3FB8AA3B; ex2.approx.f32 %ft0, %ft0;")
                pds_lines.append(f"  @!%p_vis mov.f32 %ft0, 0f00000000;")
                pds_lines.append(f"  sub.f32 %ft1, {dpr}, %f_delq; mul.f32 {sr}, %ft0, %ft1;")
                pds_lines.append(f"  mov.f32 {dpr}, %ft0;")
                pds_lines.append(f"  bra L_KM_{nt}_{q};")
                pds_lines.append(f"L_KH_{nt}_{q}:")
                # HSTU: sig = 1/(1+exp(-S)); P^T = S * sig -> dpr; dS^T = dP^T * sig * (1 + S*(1-sig)) -> sr
                pds_lines.append(f"  mul.f32 %ft0, {sr}, 0fBFB8AA3B; ex2.approx.f32 %ft0, %ft0; add.f32 %ft0, %ft0, 0f3F800000; rcp.approx.f32 %ft0, %ft0;")
                pds_lines.append(f"  mul.f32 %ft2, {sr}, %ft0;")  # P^T = SiLU(S)
                pds_lines.append(f"  sub.f32 %ft1, 0f3F800000, %ft0; fma.rn.f32 %ft1, {sr}, %ft1, 0f3F800000; mul.f32 %ft0, %ft0, %ft1; mul.f32 {sr}, {dpr}, %ft0;")
                if hstu_rounding:
                    pds_lines.append(_round_bf16(sr))
                    pds_lines.append(f"  mul.f32 {sr}, {sr}, %f_qksc;")
                if hstu_rounding == 1:
                    pds_lines.append(_round_bf16("%ft2"))
                    pds_lines.append("  mul.f32 %ft2, %ft2, %f_dpsc;")
                pds_lines.append(f"  mov.f32 {dpr}, %ft2;")
                pds_lines.append(f"  @!%p_vis mov.f32 {dpr}, 0f00000000; @!%p_vis mov.f32 {sr}, 0f00000000;")
                pds_lines.append(f"L_KM_{nt}_{q}:")

    # Pack P^T (from %dp) and dS^T (from %s) into compact packed regs, freeing %dp & %s before dV and dK GEMMs!
    pack_lines: List[str] = []
    dv_gemm: List[str] = []
    dk_gemm: List[str] = []
    if native_fp8:
        op_p = "e4m3x2" if dt_fwd == "e4m3" else "e5m2x2"
        pack_lines.append("  selp.f32 %f_psc, 0f3F800000, 0f43800000, %p_hstu;")  # 1.0 HSTU / 256.0 softmax
        pack_lines.append("  selp.f32 %ft0, 0f42800000, 0f44800000, %p_hstu;")  # 2^6 HSTU / 2^10 softmax for e5m2 dS
        for nt in range(4):
            for q in range(4):
                pack_lines.append(f"  mul.f32 %dp_{nt}_{q}, %dp_{nt}_{q}, %f_psc;")
                pack_lines.append(f"  mul.f32 %s_{nt}_{q}, %s_{nt}_{q}, %ft0;")
        for ai, (ta, tb, q0, q1) in enumerate([(0, 1, 0, 1), (0, 1, 2, 3), (2, 3, 0, 1), (2, 3, 2, 3)]):
            pack_lines.append(f"  cvt.rn.satfinite.{op_p}.f32 %h0, %dp_{ta}_{q1}, %dp_{ta}_{q0};")
            pack_lines.append(f"  cvt.rn.satfinite.{op_p}.f32 %h1, %dp_{tb}_{q1}, %dp_{tb}_{q0};")
            pack_lines.append(f"  mov.b32 %pa{ai}, {{%h0, %h1}};")
            pack_lines.append(f"  cvt.rn.satfinite.e5m2x2.f32 %h0, %s_{ta}_{q1}, %s_{ta}_{q0};")
            pack_lines.append(f"  cvt.rn.satfinite.e5m2x2.f32 %h1, %s_{tb}_{q1}, %s_{tb}_{q0};")
            pack_lines.append(f"  mov.b32 %da{ai}, {{%h0, %h1}};")
        for di in range(n_d_tiles):
            qo = di * 8 * sm_qt_stride_b
            dv_gemm.append(f"  ld.shared.b32 %b0, [%r_srqt+{qo}]; ld.shared.b32 %b1, [%r_srqt+{qo + 16}];")
            dv_gemm.append(
                f"  {mma_dv} {{%dv_{di}_0,%dv_{di}_1,%dv_{di}_2,%dv_{di}_3}}, "
                f"{{%pa0,%pa1,%pa2,%pa3}}, {{%b0,%b1}}, "
                f"{{%dv_{di}_0,%dv_{di}_1,%dv_{di}_2,%dv_{di}_3}};"
            )
            dk_gemm.append(f"  ld.shared.b32 %b0, [%r_srqt+{qo}]; ld.shared.b32 %b1, [%r_srqt+{qo + 16}];")
            dk_gemm.append(
                f"  {mma_dk} {{%dk_{di}_0,%dk_{di}_1,%dk_{di}_2,%dk_{di}_3}}, "
                f"{{%da0,%da1,%da2,%da3}}, {{%b0,%b1}}, "
                f"{{%dk_{di}_0,%dk_{di}_1,%dk_{di}_2,%dk_{di}_3}};"
            )
    else:
        # Pack into 8 .b32 regs for P^T (%pa0..7) and 8 .b32 regs for dS^T (%da0..7)
        for ks, (ta, tb) in enumerate([(0, 1), (2, 3)]):
            base = ks * 4
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %pa{base+0}, %dp_{ta}_1, %dp_{ta}_0;")
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %pa{base+1}, %dp_{ta}_3, %dp_{ta}_2;")
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %pa{base+2}, %dp_{tb}_1, %dp_{tb}_0;")
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %pa{base+3}, %dp_{tb}_3, %dp_{tb}_2;")
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %da{base+0}, %s_{ta}_1, %s_{ta}_0;")
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %da{base+1}, %s_{ta}_3, %s_{ta}_2;")
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %da{base+2}, %s_{tb}_1, %s_{tb}_0;")
            pack_lines.append(f"  cvt.rn.bf16x2.f32 %da{base+3}, %s_{tb}_3, %s_{tb}_2;")
        for ks in range(2):
            base = ks * 4
            kb = ks * 32
            for di in range(n_d_tiles):
                qo = di * 8 * sm_qt_stride_b + kb
                dv_gemm.append(f"  ld.shared.b32 %b0, [%r_srqt+{qo}]; ld.shared.b32 %b1, [%r_srqt+{qo + 16}];")
                dv_gemm.append(
                    f"  {mma_dv} {{%dv_{di}_0,%dv_{di}_1,%dv_{di}_2,%dv_{di}_3}}, "
                    f"{{%pa{base+0},%pa{base+1},%pa{base+2},%pa{base+3}}}, {{%b0,%b1}}, "
                    f"{{%dv_{di}_0,%dv_{di}_1,%dv_{di}_2,%dv_{di}_3}};"
                )
                dk_gemm.append(f"  ld.shared.b32 %b0, [%r_srqt+{qo}]; ld.shared.b32 %b1, [%r_srqt+{qo + 16}];")
                dk_gemm.append(
                    f"  {mma_dk} {{%dk_{di}_0,%dk_{di}_1,%dk_{di}_2,%dk_{di}_3}}, "
                    f"{{%da{base+0},%da{base+1},%da{base+2},%da{base+3}}}, {{%b0,%b1}}, "
                    f"{{%dk_{di}_0,%dk_{di}_1,%dk_{di}_2,%dk_{di}_3}};"
                )

    # Store dK and dV
    ep_lines: List[str] = [
        "  ld.param.u64 %rddk, [p_dk];",
        "  ld.param.u64 %rddv, [p_dv];",
        "  ld.param.f32 %f_dksc, [p_dk_scale];",
        "  mov.f32 %f_dvsc, 0f3F800000;" if hstu_rounding else "  ld.param.f32 %f_dvsc, [p_dv_scale];",
    ]
    if native_fp8:
        ep_lines.append("  selp.f32 %f_pinv, 0f3F800000, 0f3B800000, %p_hstu;")  # 1.0 or 1/256
        ep_lines.append("  mul.f32 %f_dvsc, %f_dvsc, %f_pinv;")
        ep_lines.append("  selp.f32 %ft0, 0f3C800000, 0f3A800000, %p_hstu;")  # 2^-6 HSTU / 2^-10 softmax
        ep_lines.append("  mul.f32 %f_dksc, %f_dksc, %ft0;")
    ep_lines.append("  setp.lt.u64 %p_r0, %rd_kr0, %rd_klen;")
    ep_lines.append("  setp.lt.u64 %p_r1, %rd_kr1, %rd_klen;")
    ep_lines.append("  ld.param.u64 %rd_Hkv, [p_H_kv];")
    ep_lines.append("  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_t0, %r_t0; rem.u64 %rd_hkv, %rd_t0, %rd_Hkv;")
    ep_lines.append(f"  mul.lo.u64 %rd_kstr, %rd_Hkv, {head_dim};")
    ep_lines.append(f"  add.u64 %rd_t0, %rd_ks, %rd_kr0; mul.lo.u64 %rd_ob0, %rd_t0, %rd_kstr; mad.lo.u64 %rd_ob0, %rd_hkv, {head_dim}, %rd_ob0;")
    ep_lines.append(f"  add.u64 %rd_t1, %rd_ks, %rd_kr1; mul.lo.u64 %rd_ob1, %rd_t1, %rd_kstr; mad.lo.u64 %rd_ob1, %rd_hkv, {head_dim}, %rd_ob1;")
    for arr_pfx, dst_ptr, sc_r, tag in [("%dk", "%rddk", "%f_dksc", "DK"), ("%dv", "%rddv", "%f_dvsc", "DV")]:
        if out_dt == "bf16":
            ep_lines.append(f"  and.b64 %rd_t0, {dst_ptr}, 3; setp.eq.u64 %p_oaln, %rd_t0, 0;")
        elif out_dt == "f32":
            ep_lines.append(f"  and.b64 %rd_t0, {dst_ptr}, 7; setp.eq.u64 %p_oaln, %rd_t0, 0;")
        else:
            ep_lines.append(f"  and.b64 %rd_t0, {dst_ptr}, 1; setp.eq.u64 %p_oaln, %rd_t0, 0;")
        for di in range(n_d_tiles):
            d_off = di * 8
            for ri, (pr, ob, q0, q1) in enumerate([("%p_r0", "%rd_ob0", 0, 1), ("%p_r1", "%rd_ob1", 2, 3)]):
                ep_lines.append(f"  @!{pr} bra L_S{tag}_{di}_{ri};")
                ep_lines.append(f"  mul.f32 {arr_pfx}_{di}_{q0}, {arr_pfx}_{di}_{q0}, {sc_r};")
                ep_lines.append(f"  mul.f32 {arr_pfx}_{di}_{q1}, {arr_pfx}_{di}_{q1}, {sc_r};")
                ep_lines.append(f"  add.u32 %r_t0, %r_wd_col, {d_off}; cvt.u64.u32 %rd_t0, %r_t0; add.u64 %rd_idx, {ob}, %rd_t0;")
                if out_dt == "bf16":
                    ep_lines.append(f"  shl.b64 %rd_idx, %rd_idx, 1; add.u64 %rd_idx, {dst_ptr}, %rd_idx;")
                    ep_lines.append(f"  cvt.rn.bf16x2.f32 %v0, {arr_pfx}_{di}_{q1}, {arr_pfx}_{di}_{q0};")
                    ep_lines.append("  @%p_oaln st.global.b32 [%rd_idx], %v0;")
                    ep_lines.append("  @!%p_oaln mov.b32 {%h0, %h1}, %v0; @!%p_oaln st.global.b16 [%rd_idx], %h0; @!%p_oaln st.global.b16 [%rd_idx+2], %h1;")
                elif out_dt == "f32":
                    ep_lines.append(f"  shl.b64 %rd_idx, %rd_idx, 2; add.u64 %rd_idx, {dst_ptr}, %rd_idx;")
                    ep_lines.append(f"  @%p_oaln st.global.v2.f32 [%rd_idx], {{{arr_pfx}_{di}_{q0}, {arr_pfx}_{di}_{q1}}};")
                    ep_lines.append(f"  @!%p_oaln st.global.f32 [%rd_idx], {arr_pfx}_{di}_{q0}; @!%p_oaln st.global.f32 [%rd_idx+4], {arr_pfx}_{di}_{q1};")
                else:
                    ep_lines.append(_emit_f32x2_to_fp8x2_b16(
                        out_dt, "%h0", f"{arr_pfx}_{di}_{q0}", f"{arr_pfx}_{di}_{q1}", arch,
                        "%u0", "%u1", "%t0", "%t1", "%t2", "%t3", "%ft0", "%p_sub", "%p_nan",
                    ).rstrip())
                    ep_lines.append(f"  add.u64 %rd_idx, {dst_ptr}, %rd_idx;")
                    ep_lines.append("  @%p_oaln st.global.b16 [%rd_idx], %h0;")
                    ep_lines.append("  @!%p_oaln cvt.u32.u16 %u0, %h0; @!%p_oaln st.global.u8 [%rd_idx], %u0; @!%p_oaln shr.u32 %u0, %u0, 8; @!%p_oaln st.global.u8 [%rd_idx+1], %u0;")
                ep_lines.append(f"L_S{tag}_{di}_{ri}:")

    s_decls = ", ".join(f"%s_{nt}_{q}" for nt in range(4) for q in range(4))
    dp_decls = ", ".join(f"%dp_{nt}_{q}" for nt in range(4) for q in range(4))
    dk_decls = ", ".join(f"%dk_{di}_{q}" for di in range(n_d_tiles) for q in range(4))
    dv_decls = ", ".join(f"%dv_{di}_{q}" for di in range(n_d_tiles) for q in range(4))
    dkv_zeros = "\n".join(
        f"  mov.f32 %dk_{di}_{q}, 0f00000000; mov.f32 %dv_{di}_{q}, 0f00000000;"
        for di in range(n_d_tiles) for q in range(4)
    )
    n_pack = 4 if native_fp8 else 8

    ptx = f"""{hdr}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 16 .b8 smem_k[{sm_kv_bytes}];
  .shared .align 16 .b8 smem_v[{sm_kv_bytes}];
  .shared .align 16 .b8 smem_tmp[{sm_tmp_bytes}];
  .shared .align 4 .b8 smem_ld[256];
  .reg .pred %p0, %p_r, %p_r0, %p_r1, %p_ok, %p_qb, %p_cm, %p_vis, %p_causal, %p_hstu, %p_oaln, %p_sub, %p_nan;
  .reg .b16 %h<2>;
  .reg .b32 %v<4>, %a<4>, %b<2>, %pa<{n_pack}>, %da<{n_pack}>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_grp, %r_csub, %r_csub2, %r_wrow, %r_wd, %r_wd_col;
  .reg .u32 %r_lr0, %r_lc0, %r_r, %r_rp, %r_j, %r_sm, %r_smk_base, %r_smv_base, %r_smt_base, %r_smld_base;
  .reg .u32 %r_srk, %r_srv, %r_srt, %r_srqt, %r_t0, %r_t1, %u0, %u1, %t0, %t1, %t2, %t3;
  .reg .s32 %rs_s, %rs_e, %rs_mode;
  .reg .s64 %rds_t;
  .reg .u64 %rdq, %rdk, %rdv, %rddo, %rdlse, %rddel, %rdcuq, %rdcuk, %rddk, %rddv;
  .reg .u64 %rd_B, %rd_totQ, %rd_totK, %rd_H, %rd_Hkv, %rd_G, %rd_b, %rd_h, %rd_h_end, %rd_hkv;
  .reg .u64 %rd_qs, %rd_qe, %rd_qlen, %rd_ks, %rd_ke, %rd_klen, %rd_k0, %rd_q0, %rd_qstart;
  .reg .u64 %rd_qstr, %rd_kstr, %rd_kr0, %rd_kr1, %rd_kj0, %rd_kj1, %rd_qc, %rd_qcp;
  .reg .u64 %rd_gr, %rd_tok, %rd_idx, %rd_ob0, %rd_ob1, %rd_t0, %rd_t1;
  .reg .f32 %f_qksc, %f_dpsc, %f_dksc, %f_dvsc, %f_psc, %f_pinv, %f_lseq, %f_delq, %ft0, %ft1, %ft2;
  .reg .f32 {s_decls};
  .reg .f32 {dp_decls};
  .reg .f32 {dk_decls};
  .reg .f32 {dv_decls};

  ld.param.u64 %rdk, [p_k];
  ld.param.u64 %rdv, [p_v];
  ld.param.u64 %rdcuq, [p_cu_q];
  ld.param.u64 %rdcuk, [p_cu_k];
{_ld_nonneg_i64("%rd_B", "p_B")}{_ld_nonneg_i64("%rd_totQ", "p_total_q")}{_ld_nonneg_i64("%rd_totK", "p_total_k")}{_ld_nonneg_i64("%rd_H", "p_H")}{_ld_nonneg_i64("%rd_Hkv", "p_H_kv")}  ld.param.s32 %rs_mode, [p_mode];

  setp.eq.u64 %p0, %rd_H, 0;
  @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_Hkv, 0;
  @%p0 bra L_DONE;
  rem.u64 %rd_t0, %rd_H, %rd_Hkv;
  setp.ne.u64 %p0, %rd_t0, 0;
  @%p0 bra L_DONE;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_t0, %r_t0;
  div.u64 %rd_b, %rd_t0, %rd_Hkv; rem.u64 %rd_hkv, %rd_t0, %rd_Hkv;
  setp.ge.u64 %p0, %rd_b, %rd_B;
  @%p0 bra L_DONE;
  div.u64 %rd_G, %rd_H, %rd_Hkv; max.u64 %rd_G, %rd_G, 1;
  mul.lo.u64 %rd_h, %rd_hkv, %rd_G;
  add.u64 %rd_h_end, %rd_h, %rd_G;
  min.u64 %rd_h_end, %rd_h_end, %rd_H;

  mov.u32 %r_t0, %ctaid.y; cvt.u64.u32 %rd_k0, %r_t0; shl.b64 %rd_k0, %rd_k0, {bc_shift};
  shl.b64 %rd_t0, %rd_b, 2;
  add.u64 %rd_t1, %rdcuk, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t1]; ld.global.s32 %rs_e, [%rd_t1+4];
  max.s32 %rs_s, %rs_s, 0; cvt.u64.u32 %rd_ks, %rs_s; min.u64 %rd_ks, %rd_ks, %rd_totK;
  max.s32 %rs_e, %rs_e, 0; cvt.u64.u32 %rd_ke, %rs_e; min.u64 %rd_ke, %rd_ke, %rd_totK;
  max.u64 %rd_ke, %rd_ke, %rd_ks; sub.u64 %rd_klen, %rd_ke, %rd_ks;
  setp.ge.u64 %p0, %rd_k0, %rd_klen;
  @%p0 bra L_DONE;

  add.u64 %rd_t1, %rdcuq, %rd_t0;
  ld.global.s32 %rs_s, [%rd_t1]; ld.global.s32 %rs_e, [%rd_t1+4];
  max.s32 %rs_s, %rs_s, 0; cvt.u64.u32 %rd_qs, %rs_s; min.u64 %rd_qs, %rd_qs, %rd_totQ;
  max.s32 %rs_e, %rs_e, 0; cvt.u64.u32 %rd_qe, %rs_e; min.u64 %rd_qe, %rd_qe, %rd_totQ;
  max.u64 %rd_qe, %rd_qe, %rd_qs; sub.u64 %rd_qlen, %rd_qe, %rd_qs;

  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_causal, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_hstu, %r_t0, 0;
  mul.lo.u64 %rd_qstr, %rd_H, {head_dim};
  mul.lo.u64 %rd_kstr, %rd_Hkv, {head_dim};

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31; shr.u32 %r_warp, %r_tid, 5;
  shr.u32 %r_grp, %r_lane, 2; and.b32 %r_csub, %r_lane, 3; shl.b32 %r_csub2, %r_csub, 1;
  {"shr.u32 %r_t0, %r_warp, 1; shl.b32 %r_wrow, %r_t0, 4; add.u32 %r_wrow, %r_wrow, %r_grp; and.b32 %r_wd, %r_warp, 1; shl.b32 %r_t1, %r_wd, 6; add.u32 %r_wd_col, %r_csub2, %r_t1;" if split_d else "shl.b32 %r_wrow, %r_warp, 4; add.u32 %r_wrow, %r_wrow, %r_grp; mov.u32 %r_wd, 0; mov.u32 %r_wd_col, %r_csub2;"}
  cvt.u64.u32 %rd_t0, %r_wrow; add.u64 %rd_kr0, %rd_k0, %rd_t0; add.u64 %rd_kr1, %rd_kr0, 8;

  mov.u32 %r_smk_base, smem_k;
  mov.u32 %r_smv_base, smem_v;
  mov.u32 %r_smt_base, smem_tmp;
  mov.u32 %r_smld_base, smem_ld;
  shl.b32 %r_t0, %r_csub, 2;
  mad.lo.u32 %r_srk, %r_wrow, {sm_kv_stride_b}, %r_t0; add.u32 %r_srk, %r_srk, %r_smk_base;
  mad.lo.u32 %r_srv, %r_wrow, {sm_kv_stride_b}, %r_t0; add.u32 %r_srv, %r_srv, %r_smv_base;
  mad.lo.u32 %r_srt, %r_grp, {sm_kv_stride_b}, %r_t0; add.u32 %r_srt, %r_srt, %r_smt_base;
  {"shl.b32 %r_t1, %r_wd, 6; add.u32 %r_t1, %r_t1, %r_grp;" if split_d else "mov.u32 %r_t1, %r_grp;"}
  mad.lo.u32 %r_srqt, %r_t1, {sm_qt_stride_b}, %r_t0; add.u32 %r_srqt, %r_srqt, %r_smt_base;

{load_k}{load_v}  bar.sync 0;

  // Causal early-skip start: min visible q = max(0, k0 + qlen - klen), rounded down to multiple of 32
  mov.u64 %rd_qstart, 0;
  @!%p_causal bra L_INIT;
  add.u64 %rd_t0, %rd_k0, %rd_qlen;
  setp.gt.u64 %p0, %rd_t0, %rd_klen;
  @%p0 sub.u64 %rd_t0, %rd_t0, %rd_klen;
  @%p0 and.b64 %rd_qstart, %rd_t0, 0xFFFFFFFFFFFFFFE0;

L_INIT:
{dkv_zeros}
L_HLOOP:
  setp.ge.u64 %p0, %rd_h, %rd_h_end;
  @%p0 bra L_EPILOGUE;
  mov.u64 %rd_q0, %rd_qstart;
L_QLOOP:
  setp.ge.u64 %p0, %rd_q0, %rd_qlen;
  @%p0 bra L_HNEXT;

  // Cooperatively load lse[h, q0..q0+31] and delta[h, q0..q0+31] into smem_ld (safe when HSTU or NULL!)
  setp.lt.u32 %p0, %r_tid, 32;
  @!%p0 bra L_LD_DONE;
  mov.f32 %ft0, 0f7F800000; mov.f32 %ft1, 0f00000000;
  @%p_hstu bra L_LD_ST;
  ld.param.u64 %rdlse, [p_lse];
  ld.param.u64 %rddel, [p_delta];
  cvt.u64.u32 %rd_t0, %r_tid; add.u64 %rd_qc, %rd_q0, %rd_t0;
  setp.lt.u64 %p_r, %rd_qc, %rd_qlen;
  @%p_r add.u64 %rd_tok, %rd_qs, %rd_qc;
  @%p_r mad.lo.u64 %rd_idx, %rd_h, %rd_totQ, %rd_tok;
  @%p_r shl.b64 %rd_idx, %rd_idx, 2;
  setp.ne.and.u64 %p_ok, %rdlse, 0, %p_r;
  @%p_ok add.u64 %rd_t0, %rdlse, %rd_idx; @%p_ok ld.global.f32 %ft0, [%rd_t0];
  setp.ne.and.u64 %p_ok, %rddel, 0, %p_r;
  @%p_ok add.u64 %rd_t0, %rddel, %rd_idx; @%p_ok ld.global.f32 %ft1, [%rd_t0];
L_LD_ST:
  shl.b32 %r_t0, %r_tid, 2; add.u32 %r_t0, %r_t0, %r_smld_base;
  st.shared.f32 [%r_t0], %ft0;
  st.shared.f32 [%r_t0+128], %ft1;
L_LD_DONE:
  ld.param.u64 %rddo, [p_do];
{load_do}  bar.sync 0;
{dpt_gemm}  bar.sync 0;
  ld.param.u64 %rdq, [p_q];
{load_q}  bar.sync 0;
{st_gemm}  bar.sync 0;
  ld.param.f32 %f_qksc, [p_qk_scale];
  ld.param.f32 %f_dpsc, [p_dp_scale];
{chr(10).join(pds_lines)}
{chr(10).join(pack_lines)}
  ld.param.u64 %rddo, [p_do];
{load_dot}  bar.sync 0;
{chr(10).join(dv_gemm)}  bar.sync 0;
  ld.param.u64 %rdq, [p_q];
{load_qt}  bar.sync 0;
{chr(10).join(dk_gemm)}  bar.sync 0;
  add.u64 %rd_q0, %rd_q0, 32;
  bra L_QLOOP;

L_HNEXT:
  add.u64 %rd_h, %rd_h, 1;
  bra L_HLOOP;

L_EPILOGUE:
{chr(10).join(ep_lines)}
L_DONE:
  ret;
}}
"""
    return name, ptx


# =============================================================================
# 5. Self-Contained C11 Header Generator (ext/ml/rt_cuda_jagged_bmm_attn.h)
# =============================================================================

def _strip_ptx_header(ptx: str) -> str:
    out = []
    for ln in ptx.splitlines():
        s = ln.strip()
        if s.startswith((".version ", ".target ", ".address_size ")):
            continue
        out.append(ln)
    return "\n".join(out).strip() + "\n"


def _format_c_ptx_array(sym: str, hdr: str, kernels: Sequence[Tuple[str, str]]) -> str:
    body = hdr.strip() + "\n" + "\n".join(_strip_ptx_header(p) for _, p in kernels)
    lines = [f"static const char {sym}[] ="]
    for ln in body.splitlines():
        s = ln.strip()
        if not s or s.startswith("//"):
            continue
        esc = s.replace("\\", "\\\\").replace('"', '\\"')
        lines.append(f'    "{esc}\\n"')
    lines[-1] += ";"
    return "\n".join(lines)


def generate_rt_cuda_jagged_bmm_attn_h() -> str:
    """Generates the self-contained zero-Python C11 header ext/ml/rt_cuda_jagged_bmm_attn.h."""
    sm80_ks: List[Tuple[str, str]] = [
        emit_fp8_quant_bf16_ptx("e4m3", "sm_80", abi="raw"),
        emit_fp8_quant_bf16_ptx("e5m2", "sm_80", abi="raw"),
        emit_fp8_dequant_bf16_ptx("e4m3", "sm_80", abi="raw"),
        emit_fp8_dequant_bf16_ptx("e5m2", "sm_80", abi="raw"),
        emit_jagged_dense_bmm_ptx("bf16", "bf16", "sm_80", False, False, "none", abi="raw"),
        emit_jagged_dense_bmm_ptx("bf16", "bf16", "sm_80", True, False, "none", abi="raw"),
        emit_jagged_dense_bmm_ptx("bf16", "bf16", "sm_80", False, False, "silu", abi="raw"),
        emit_jagged_dense_bmm_ptx("e4m3", "bf16", "sm_80", False, False, "none", abi="raw"),
        emit_jagged_dense_bmm_ptx("e4m3", "bf16", "sm_80", True, False, "none", abi="raw"),
        emit_jagged_dense_bmm_ptx("e5m2", "bf16", "sm_80", False, False, "none", abi="raw"),
        emit_jagged_jagged_bmm_ptx("bf16", "bf16", "bf16", "sm_80", abi="raw"),
        emit_jagged_jagged_bmm_ptx("bf16", "bf16", "f32", "sm_80", abi="raw"),
        emit_jagged_jagged_bmm_ptx("e4m3", "e4m3", "bf16", "sm_80", abi="raw"),
        emit_jagged_jagged_bmm_ptx("e4m3", "e5m2", "f32", "sm_80", abi="raw"),
    ]
    for d in (32, 64, 128):
        sm80_ks.extend([
            emit_jagged_attn_fwd_ptx("bf16", d, "sm_80", "bf16", abi="raw"),
            emit_jagged_attn_fwd_ptx("e4m3", d, "sm_80", "bf16", abi="raw"),
            emit_jagged_attn_bwd_delta_ptx("bf16", "bf16", d, "sm_80", abi="raw"),
            emit_jagged_attn_bwd_delta_ptx("bf16", "e5m2", d, "sm_80", abi="raw"),
            emit_jagged_attn_bwd_dq_ptx("bf16", "bf16", d, "sm_80", "bf16", abi="raw"),
            emit_jagged_attn_bwd_dq_ptx("e4m3", "e5m2", d, "sm_80", "bf16", abi="raw"),
            emit_jagged_attn_bwd_dkv_ptx("bf16", "bf16", d, "sm_80", "bf16", abi="raw"),
            emit_jagged_attn_bwd_dkv_ptx("e4m3", "e5m2", d, "sm_80", "bf16", abi="raw"),
        ])

    sm89_ks: List[Tuple[str, str]] = [
        emit_fp8_quant_bf16_ptx("e4m3", "sm_89", abi="raw"),
        emit_fp8_quant_bf16_ptx("e5m2", "sm_89", abi="raw"),
        emit_fp8_dequant_bf16_ptx("e4m3", "sm_89", abi="raw"),
        emit_fp8_dequant_bf16_ptx("e5m2", "sm_89", abi="raw"),
        emit_jagged_dense_bmm_ptx("e4m3", "bf16", "sm_89", False, False, "none", abi="raw"),
        emit_jagged_dense_bmm_ptx("e4m3", "bf16", "sm_89", True, False, "none", abi="raw"),
        emit_jagged_dense_bmm_ptx("e4m3", "e4m3", "sm_89", False, False, "none", abi="raw"),
        emit_jagged_dense_bmm_ptx("e5m2", "bf16", "sm_89", False, False, "none", abi="raw"),
        emit_jagged_jagged_bmm_ptx("e4m3", "e4m3", "bf16", "sm_89", abi="raw"),
        emit_jagged_jagged_bmm_ptx("e4m3", "e5m2", "f32", "sm_89", abi="raw"),
    ]
    for d in (32, 64, 128):
        sm89_ks.extend([
            emit_jagged_attn_fwd_ptx("e4m3", d, "sm_89", "bf16", abi="raw"),
            emit_jagged_attn_fwd_ptx("e4m3", d, "sm_89", "e4m3", abi="raw"),
            emit_jagged_attn_bwd_delta_ptx("bf16", "e5m2", d, "sm_89", abi="raw"),
            emit_jagged_attn_bwd_dq_ptx("e4m3", "e5m2", d, "sm_89", "bf16", abi="raw"),
            emit_jagged_attn_bwd_dkv_ptx("e4m3", "e5m2", d, "sm_89", "bf16", abi="raw"),
        ])

    arr_sm80 = _format_c_ptx_array("RT_CUDA_JAG_BMM_ATTN_SM80_PTX", PTX_HEADER_SM80, sm80_ks)
    arr_sm89 = _format_c_ptx_array("RT_CUDA_JAG_BMM_ATTN_SM89_PTX", PTX_HEADER_SM89, sm89_ks)

    return f"""#ifndef ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H
#define ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H

/* -------------------------------------------------------------------------
 * Zero-Python Native CUDA Driver PTX Runtime:
 *   - Fused BF16 (sm_80/sm_90) & FP8 e4m3/e5m2 (sm_89/sm_90 native MMA +
 *     sm_80 bit-exact OFP8->BF16 Tensor Core fallback) Jagged Multi-Head
 *     Attention Forward & Deterministic Zero-Atomic Backward (FlashAttention-2
 *     Softmax Full/Causal + HSTU SiLU Full/Causal + GQA + Cross-Attn, D=32/64/128).
 *   - Fused jagged_dense_bmm (X_jag @ Y_dense -> O_jag, optional trans_y & silu)
 *     and jagged_jagged_bmm (X_jag^T @ Y_jag -> O_dense, exact dY backward).
 *   - Vectorized 128-bit FP8 (e4m3fn / e5m2) <-> BF16 quantize / dequantize.
 *
 * Generated directly from tools/py/alien_torch_backend/ptx_jagged_attn.py.
 * All kernels verified 0-spill / 0-stack on sm_80, sm_89, and sm_90.
 * Static 2D grids (gx, gy, 1) are 100% CUDA-Graph-capturable (zero host sync).
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_RT_COMMON_H
#include "rt_common.h"
#endif

#define RT_JAG_CUDA_EINVAL ((CUresult)1)

typedef enum {{
    RT_JAG_DT_BF16 = 0,
    RT_JAG_DT_E4M3 = 1,
    RT_JAG_DT_E5M2 = 2,
    RT_JAG_DT_F32  = 3
}} RtJagDtype;

typedef enum {{
    RT_JAG_ATTN_SOFTMAX_FULL   = 0,
    RT_JAG_ATTN_SOFTMAX_CAUSAL = 1,
    RT_JAG_ATTN_HSTU_FULL      = 2,
    RT_JAG_ATTN_HSTU_CAUSAL    = 3
}} RtJagAttnMode;

typedef struct {{
    CUmodule mod_sm80;
    CUmodule mod_sm89;
    int cc_major;
    int cc_minor;
    bool has_sm89;
    bool initialized;
    /* Quant / Dequant [0=e4m3, 1=e5m2] */
    CUfunction fn_quant[2];
    CUfunction fn_dequant[2];
    /* jagged_dense_bmm */
    CUfunction fn_jdbmm_bf16_ty0;
    CUfunction fn_jdbmm_bf16_ty1;
    CUfunction fn_jdbmm_bf16_silu;
    CUfunction fn_jdbmm_e4m3_bf16_ty0;
    CUfunction fn_jdbmm_e4m3_bf16_ty1;
    CUfunction fn_jdbmm_e4m3_e4m3_ty0;
    CUfunction fn_jdbmm_e5m2_bf16_ty0;
    /* jagged_jagged_bmm */
    CUfunction fn_jjbmm_bf16_bf16;
    CUfunction fn_jjbmm_bf16_f32;
    CUfunction fn_jjbmm_e4m3_e4m3_bf16;
    CUfunction fn_jjbmm_e4m3_e5m2_f32;
    /* Jagged Attention [di: 0=D32, 1=D64, 2=D128] */
    CUfunction fn_attn_fwd_bf16[3];
    CUfunction fn_attn_fwd_e4m3_bf16[3];
    CUfunction fn_attn_fwd_e4m3_e4m3[3];
    CUfunction fn_attn_bwd_delta_bf16[3];
    CUfunction fn_attn_bwd_delta_e5m2[3];
    CUfunction fn_attn_bwd_dq_bf16[3];
    CUfunction fn_attn_bwd_dq_fp8[3];
    CUfunction fn_attn_bwd_dkv_bf16[3];
    CUfunction fn_attn_bwd_dkv_fp8[3];
}} RtJagBmmAttnState;

{arr_sm80}

{arr_sm89}

static inline int rt_cuda_jag_dim_idx(int head_dim) {{
    if (head_dim == 32) return 0;
    if (head_dim == 64) return 1;
    if (head_dim == 128) return 2;
    return -1;
}}

static inline void rt_cuda_jag_bmm_attn_free(RtState *st, RtJagBmmAttnState *js) {{
    if (!js) return;
    if (st && st->cu.loaded && st->cu.cuModuleUnload) {{
        if (js->mod_sm89) (void)st->cu.cuModuleUnload(js->mod_sm89);
        if (js->mod_sm80) (void)st->cu.cuModuleUnload(js->mod_sm80);
    }}
    memset(js, 0, sizeof(*js));
}}

static inline bool rt_cuda_jag_bmm_attn_init(RtState *st, RtJagBmmAttnState *js, char *errbuf, size_t errsz) {{
    if (!st || !js || !st->is_cuda || !st->cu.loaded) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: CUDA runtime not initialized");
        return false;
    }}
    if (js->initialized) return true;
    if (st->cu.is_capturing) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: call init before CGRAPH_BEGIN");
        return false;
    }}
    memset(js, 0, sizeof(*js));
    int maj = 8, min_cc = 0;
    if (st->cu.cuDeviceGetAttribute) {{
        (void)st->cu.cuDeviceGetAttribute(&maj, 75 /* COMPUTE_CAPABILITY_MAJOR */, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&min_cc, 76 /* COMPUTE_CAPABILITY_MINOR */, st->cu.dev);
    }}
    js->cc_major = maj;
    js->cc_minor = min_cc;
    js->has_sm89 = (maj > 8) || (maj == 8 && min_cc >= 9);

    CUresult r = st->cu.cuModuleLoadDataEx(&js->mod_sm80, RT_CUDA_JAG_BMM_ATTN_SM80_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: sm_80 module load failed (%d)", (int)r);
        rt_cuda_jag_bmm_attn_free(st, js);
        return false;
    }}
    if (js->has_sm89) {{
        r = st->cu.cuModuleLoadDataEx(&js->mod_sm89, RT_CUDA_JAG_BMM_ATTN_SM89_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {{
            js->mod_sm89 = NULL;
            js->has_sm89 = false;
        }}
    }}

    CUmodule m80 = js->mod_sm80;
    CUmodule mfp = js->has_sm89 ? js->mod_sm89 : js->mod_sm80;
    const char *fp_s = js->has_sm89 ? "sm_89" : "sm_80";
    bool ok = true;
    char kname[128];

    snprintf(kname, sizeof(kname), "alien_fp8_quant_e4m3_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_quant[0], mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_fp8_quant_e5m2_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_quant[1], mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_fp8_dequant_e4m3_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_dequant[0], mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_fp8_dequant_e5m2_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_dequant[1], mfp, kname) == CUDA_SUCCESS);

    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_bf16_ty0, m80, "alien_jag_dense_bmm_bf16_bf16_ty0_b0_none_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_bf16_ty1, m80, "alien_jag_dense_bmm_bf16_bf16_ty1_b0_none_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_bf16_silu, m80, "alien_jag_dense_bmm_bf16_bf16_ty0_b0_silu_sm_80") == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_dense_bmm_e4m3_bf16_ty0_b0_none_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e4m3_bf16_ty0, mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_dense_bmm_e4m3_bf16_ty1_b0_none_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e4m3_bf16_ty1, mfp, kname) == CUDA_SUCCESS);
    if (js->has_sm89) {{
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e4m3_e4m3_ty0, mfp, "alien_jag_dense_bmm_e4m3_e4m3_ty0_b0_none_sm_89") == CUDA_SUCCESS);
    }}
    snprintf(kname, sizeof(kname), "alien_jag_dense_bmm_e5m2_bf16_ty0_b0_none_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e5m2_bf16_ty0, mfp, kname) == CUDA_SUCCESS);

    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_bf16_bf16, m80, "alien_jag_jagged_bmm_bf16_bf16_bf16_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_bf16_f32, m80, "alien_jag_jagged_bmm_bf16_bf16_f32_sm_80") == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_jagged_bmm_e4m3_e4m3_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_e4m3_e4m3_bf16, mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_jagged_bmm_e4m3_e5m2_f32_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_e4m3_e5m2_f32, mfp, kname) == CUDA_SUCCESS);

    static const int dims[3] = {{32, 64, 128}};
    for (int di = 0; di < 3; ++di) {{
        int d = dims[di];
        snprintf(kname, sizeof(kname), "alien_jag_attn_fwd_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_fwd_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_fwd_e4m3_bf16_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_fwd_e4m3_bf16[di], mfp, kname) == CUDA_SUCCESS);
        if (js->has_sm89) {{
            snprintf(kname, sizeof(kname), "alien_jag_attn_fwd_e4m3_e4m3_d%d_sm_89", d);
            ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_fwd_e4m3_e4m3[di], mfp, kname) == CUDA_SUCCESS);
        }}
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_delta_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_delta_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_delta_bf16_e5m2_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_delta_e5m2[di], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dq_bf16_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dq_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dq_e4m3_e5m2_bf16_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dq_fp8[di], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dkv_bf16_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dkv_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dkv_e4m3_e5m2_bf16_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dkv_fp8[di], mfp, kname) == CUDA_SUCCESS);
    }}
    if (!ok) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: cuModuleGetFunction failed");
        rt_cuda_jag_bmm_attn_free(st, js);
        return false;
    }}
    js->initialized = true;
    return true;
}}

static inline CUresult rt_cuda_jag_fp8_quant_bf16(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype fp8_dt,
    CUdeviceptr x_bf16, CUdeviceptr y_fp8, int64_t n, float inv_scale
) {{
    if (!st || !js || !js->initialized || (fp8_dt != RT_JAG_DT_E4M3 && fp8_dt != RT_JAG_DT_E5M2))
        return RT_JAG_CUDA_EINVAL;
    if (n <= 0) return CUDA_SUCCESS;
    CUfunction fn = js->fn_quant[fp8_dt == RT_JAG_DT_E5M2 ? 1 : 0];
    unsigned int gx = (unsigned int)((n + 2047) / 2048);
    if (gx < 1u) gx = 1u;
    if (gx > 16384u) gx = 16384u;
    void *args[] = {{ &x_bf16, &y_fp8, &n, &inv_scale }};
    return st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

static inline CUresult rt_cuda_jag_fp8_dequant_bf16(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype fp8_dt,
    CUdeviceptr x_fp8, CUdeviceptr y_bf16, int64_t n, float scale
) {{
    if (!st || !js || !js->initialized || (fp8_dt != RT_JAG_DT_E4M3 && fp8_dt != RT_JAG_DT_E5M2))
        return RT_JAG_CUDA_EINVAL;
    if (n <= 0) return CUDA_SUCCESS;
    CUfunction fn = js->fn_dequant[fp8_dt == RT_JAG_DT_E5M2 ? 1 : 0];
    unsigned int gx = (unsigned int)((n + 2047) / 2048);
    if (gx < 1u) gx = 1u;
    if (gx > 16384u) gx = 16384u;
    void *args[] = {{ &x_fp8, &y_bf16, &n, &scale }};
    return st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

static inline CUresult rt_cuda_jag_dense_bmm(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype in_dt, RtJagDtype out_dt,
    bool trans_y, bool silu_epilogue,
    CUdeviceptr x_jag, CUdeviceptr y_dense, CUdeviceptr offsets_i32, CUdeviceptr out_jag,
    int64_t B, int64_t total_L, int64_t max_L, int64_t K, int64_t N,
    float ab_scale, float out_inv_scale
) {{
    if (!st || !js || !js->initialized || K < 0) return RT_JAG_CUDA_EINVAL;
    /* K == 0 still launches: an empty reduction must write zero rows, not leave out_jag stale. */
    if (B <= 0 || total_L <= 0 || max_L <= 0 || N <= 0) return CUDA_SUCCESS;
    CUfunction fn = NULL;
    if (in_dt == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16) {{
        if (silu_epilogue && !trans_y) fn = js->fn_jdbmm_bf16_silu;
        else if (!silu_epilogue) fn = trans_y ? js->fn_jdbmm_bf16_ty1 : js->fn_jdbmm_bf16_ty0;
    }} else if (in_dt == RT_JAG_DT_E4M3 && !silu_epilogue) {{
        if (out_dt == RT_JAG_DT_BF16) fn = trans_y ? js->fn_jdbmm_e4m3_bf16_ty1 : js->fn_jdbmm_e4m3_bf16_ty0;
        else if (out_dt == RT_JAG_DT_E4M3 && !trans_y) fn = js->fn_jdbmm_e4m3_e4m3_ty0;
    }} else if (in_dt == RT_JAG_DT_E5M2 && out_dt == RT_JAG_DT_BF16 && !trans_y && !silu_epilogue) {{
        fn = js->fn_jdbmm_e5m2_bf16_ty0;
    }}
    if (!fn) return RT_JAG_CUDA_EINVAL;
    int64_t nt = (N + 63) / 64;
    int64_t mt = (max_L + 63) / 64;
    if (nt > 0x7FFFFFFFLL / B || mt > 65535LL) return RT_JAG_CUDA_EINVAL;
    void *args[] = {{ &x_jag, &y_dense, &offsets_i32, &out_jag, &B, &total_L, &K, &N, &ab_scale, &out_inv_scale }};
    return st->cu.cuLaunchKernel(fn, (unsigned int)(B * nt), (unsigned int)mt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

static inline CUresult rt_cuda_jag_jagged_bmm(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype dt_a, RtJagDtype dt_b, RtJagDtype out_dt,
    CUdeviceptr x_jag, CUdeviceptr y_jag, CUdeviceptr offsets_i32, CUdeviceptr out_dense,
    int64_t B, int64_t total_L, int64_t K, int64_t N, float ab_scale, float out_inv_scale
) {{
    if (!st || !js || !js->initialized) return RT_JAG_CUDA_EINVAL;
    if (B <= 0 || K <= 0 || N <= 0) return CUDA_SUCCESS;
    CUfunction fn = NULL;
    if (dt_a == RT_JAG_DT_BF16 && dt_b == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16) fn = js->fn_jjbmm_bf16_bf16;
    else if (dt_a == RT_JAG_DT_BF16 && dt_b == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_F32) fn = js->fn_jjbmm_bf16_f32;
    else if (dt_a == RT_JAG_DT_E4M3 && dt_b == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_BF16) fn = js->fn_jjbmm_e4m3_e4m3_bf16;
    else if (dt_a == RT_JAG_DT_E4M3 && dt_b == RT_JAG_DT_E5M2 && out_dt == RT_JAG_DT_F32) fn = js->fn_jjbmm_e4m3_e5m2_f32;
    if (!fn) return RT_JAG_CUDA_EINVAL;
    int64_t nt = (N + 63) / 64;
    int64_t kt = (K + 63) / 64;
    if (nt > 0x7FFFFFFFLL / B || kt > 65535LL) return RT_JAG_CUDA_EINVAL;
    void *args[] = {{ &x_jag, &y_jag, &offsets_i32, &out_dense, &B, &total_L, &K, &N, &ab_scale, &out_inv_scale }};
    return st->cu.cuLaunchKernel(fn, (unsigned int)(B * nt), (unsigned int)kt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

/* Note: rows outside all [cu_q[b], cu_q[b+1]) / [cu_k[b], cu_k[b+1]) ranges are untouched;
 * callers with gapped offsets should zero-initialize output/grad buffers before launch. */
static inline CUresult rt_cuda_jag_attn_fwd(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype in_dt, RtJagDtype out_dt, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr out, CUdeviceptr lse_f32_or_zero,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, RtJagAttnMode mode
) {{
    int di = rt_cuda_jag_dim_idx(head_dim);
    if (!st || !js || !js->initialized || di < 0 || H <= 0 || H_kv <= 0 || (H % H_kv) != 0 || (unsigned)mode > 3u)
        return RT_JAG_CUDA_EINVAL;
    if (B <= 0 || total_q <= 0 || max_q <= 0) return CUDA_SUCCESS;
    CUfunction fn = NULL;
    if (in_dt == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16) fn = js->fn_attn_fwd_bf16[di];
    else if (in_dt == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_BF16) fn = js->fn_attn_fwd_e4m3_bf16[di];
    else if (in_dt == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_E4M3) fn = js->fn_attn_fwd_e4m3_e4m3[di];
    if (!fn) return RT_JAG_CUDA_EINVAL;
    int64_t qt = (max_q + 63) / 64;
    if (H > 0x7FFFFFFFLL / B || qt > 65535LL) return RT_JAG_CUDA_EINVAL;
    int32_t m_i32 = (int32_t)mode;
    void *args[] = {{
        &q, &k, &v, &cu_q, &cu_k, &out, &lse_f32_or_zero,
        &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
    }};
    return st->cu.cuLaunchKernel(fn, (unsigned int)(B * H), (unsigned int)qt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

static inline CUresult rt_cuda_jag_attn_bwd(
    RtState *st, const RtJagBmmAttnState *js, bool fp8_e4m3_e5m2, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out_bf16, CUdeviceptr dout,
    CUdeviceptr lse_f32, CUdeviceptr delta_f32, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr dq_bf16, CUdeviceptr dk_bf16, CUdeviceptr dv_bf16,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t max_k, int64_t H, int64_t H_kv,
    float qk_scale, float dp_scale, float dq_scale, float dk_scale, float dv_scale, float o_do_scale,
    RtJagAttnMode mode
) {{
    int di = rt_cuda_jag_dim_idx(head_dim);
    if (!st || !js || !js->initialized || di < 0 || H <= 0 || H_kv <= 0 || (H % H_kv) != 0 || (unsigned)mode > 3u)
        return RT_JAG_CUDA_EINVAL;
    if (B <= 0) return CUDA_SUCCESS;
    int32_t m_i32 = (int32_t)mode;
    CUresult r = CUDA_SUCCESS;
    if ((m_i32 & 2) == 0 && total_q > 0) {{
        CUfunction fdel = fp8_e4m3_e5m2 ? js->fn_attn_bwd_delta_e5m2[di] : js->fn_attn_bwd_delta_bf16[di];
        if (total_q > (INT64_MAX - 7) / H) return RT_JAG_CUDA_EINVAL;
        int64_t rows = total_q * H;
        int64_t g64 = (rows + 7) / 8;
        unsigned int gx_d = (g64 > 65535LL) ? 65535u : (g64 < 1LL ? 1u : (unsigned int)g64);
        void *a_del[] = {{ &out_bf16, &dout, &delta_f32, &total_q, &H, &o_do_scale }};
        r = st->cu.cuLaunchKernel(fdel, gx_d, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, a_del, NULL);
        if (r != CUDA_SUCCESS) return r;
    }}
    if (total_q > 0 && max_q > 0) {{
        CUfunction fdq = fp8_e4m3_e5m2 ? js->fn_attn_bwd_dq_fp8[di] : js->fn_attn_bwd_dq_bf16[di];
        int64_t qt = (max_q + 63) / 64;
        if (H > 0x7FFFFFFFLL / B || qt > 65535LL) return RT_JAG_CUDA_EINVAL;
        void *a_dq[] = {{
            &q, &k, &v, &dout, &lse_f32, &delta_f32, &cu_q, &cu_k, &dq_bf16,
            &B, &total_q, &total_k, &H, &H_kv, &qk_scale, &dp_scale, &dq_scale, &m_i32
        }};
        r = st->cu.cuLaunchKernel(fdq, (unsigned int)(B * H), (unsigned int)qt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, a_dq, NULL);
        if (r != CUDA_SUCCESS) return r;
    }}
    if (total_k > 0 && max_k > 0) {{
        CUfunction fdkv = fp8_e4m3_e5m2 ? js->fn_attn_bwd_dkv_fp8[di] : js->fn_attn_bwd_dkv_bf16[di];
        int64_t bc = (head_dim == 128) ? 32 : 64;
        int64_t kvt = (max_k + bc - 1) / bc;
        if (H_kv > 0x7FFFFFFFLL / B || kvt > 65535LL) return RT_JAG_CUDA_EINVAL;
        void *a_dkv[] = {{
            &q, &k, &v, &dout, &lse_f32, &delta_f32, &cu_q, &cu_k, &dk_bf16, &dv_bf16,
            &B, &total_q, &total_k, &H, &H_kv, &qk_scale, &dp_scale, &dk_scale, &dv_scale, &m_i32
        }};
        r = st->cu.cuLaunchKernel(fdkv, (unsigned int)(B * H_kv), (unsigned int)kvt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, a_dkv, NULL);
        if (r != CUDA_SUCCESS) return r;
    }}
    return CUDA_SUCCESS;
}}

#endif /* ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H */
"""
