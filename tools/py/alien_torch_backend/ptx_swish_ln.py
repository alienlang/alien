"""128-bit vectorized, single-pass register-resident, zero-spill PTX kernels for
Fused SwishLayerNorm / SiLU-LayerNorm / SwishRMSNorm + Dynamic-Amax FP8 Quantization.

Supports:
  - 4 unified runtime modes (mode int32):
      0 = SILU_LN    : y = SiLU(LayerNorm(x + res))            [h = LN(x_in), y = h * sigmoid(h)]
      1 = GATED_LN   : y = (x + res) * sigmoid(LayerNorm(x+r)) [h = LN(x_in), y = x_in * sigmoid(h)]
      2 = SILU_RMS   : y = SiLU(RMSNorm(x + res))              [h = RMS(x_in), y = h * sigmoid(h)]
      3 = GATED_RMS  : y = (x + res) * sigmoid(RMSNorm(x+r))   [h = RMS(x_in), y = x_in * sigmoid(h)]
  - Optional fused residual add (`res != 0`, optional `res_out != 0`)
  - Optional affine weight/bias (`gamma != 0`, `beta != 0`, BF16 or F32)
  - Optional fused FP8 quantization (`e4m3fn` fwd / `e5m2` bwd_dx):
      * Static / delayed scaling (`fp8_inv_scale > 0.0`): single-pass quantize + CTA-reduced global amax
      * Dynamic per-row scaling (`fp8_inv_scale == 0.0` & `row_scale != 0`): register-resident per-row
        amax -> `scale_r = max(min(amax_r, FLT_MAX) / fp8_max, 1e-12)` -> quantize with zero extra HBM pass!
  - Fast single-pass register-resident BF16 kernels for common hidden widths
    `D in {256, 384, 512, 1024, 2048, 4096}` (warp-per-row for D<=1024, CTA-per-row for D=2048/4096)
    plus generic arbitrary-D kernels for BF16 and F32 (any D >= 1, any alignment).
  - Deterministic zero-atomic `bwd_dx` (single-pass register-resident for fast widths + fused optional
    E5M2 grad quant & amax) and deterministic 2-stage `bwd_dwdb` (`s1` + `s2`, bit-reproducible FP32).
  - Dual architecture:
      * `arch="sm_80"`: Ampere sm_80+ with bit-exact software OFP8 codecs.
      * `arch="sm_89"`: Ada sm_89 / Hopper sm_90 / Blackwell sm_100 native HW FP8 `cvt.rn.satfinite.*`.
  - Dual ABI:
      * `abi="plan"`: libalien_ml_rt.so KERNEL_LAUNCH pointer params (`.param .u64 .ptr .global`).
      * `abi="raw"`: Zero-Python C11 CUDA Driver API (`ext/ml/rt_cuda_swish_ln.h`).
"""

from __future__ import annotations

from typing import List, Tuple

PTX_HEADER_SM80 = """.version 7.8
.target sm_80
.address_size 64
"""

PTX_HEADER_SM89 = """.version 8.4
.target sm_89
.address_size 64
"""

FAST_WIDTHS = (256, 384, 512, 1024, 2048, 4096)
VALID_ARCHS = ("sm_80", "sm_89")
VALID_ABIS = ("plan", "raw")


def _hdr(arch: str) -> str:
    if arch not in VALID_ARCHS:
        raise ValueError(f"Unsupported arch={arch!r}; expected {VALID_ARCHS}")
    return PTX_HEADER_SM89 if arch == "sm_89" else PTX_HEADER_SM80


def _ptr_params(names: List[str], abi: str) -> List[str]:
    if abi not in VALID_ABIS:
        raise ValueError(f"Unsupported abi={abi!r}; expected {VALID_ABIS}")
    if abi == "plan":
        return [f".param .u64 .ptr .global .align 1 p_{n}" for n in names]
    return [f".param .u64 p_{n}" for n in names]


def _ld_nonneg_i64(dst_u64: str, param_name: str, tmp_s64: str = "%rds_t") -> str:
    """Loads a signed .s64 shape parameter and clamps negative values to 0."""
    return (
        f"  ld.param.s64 {tmp_s64}, [{param_name}];\n"
        f"  max.s64 {tmp_s64}, {tmp_s64}, 0;\n"
        f"  mov.b64 {dst_u64}, {tmp_s64};\n"
    )


# ---------------------------------------------------------------------------
# Bit-exact OFP8 (e4m3fn & e5m2) F32 -> byte encoders (sm_80 SW .func / sm_89 HW)
# ---------------------------------------------------------------------------


def _emit_sw_fp8_funcs() -> str:
    """Compact PTX .func helpers for bit-exact sm_80 OFP8 encoding (inlined by ptxas, 0 stack, ~5x smaller PTX!)."""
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
"""


def _emit_pack4_fp8(
    dst_b32: str,
    f_regs: Tuple[str, str, str, str],
    dt: str,
    arch: str,
    q_inv_scale: str,
) -> str:
    """Scales 4 F32 registers by q_inv_scale and packs into 4 FP8 bytes in dst_b32."""
    f0, f1, f2, f3 = f_regs
    out: List[str] = [
        f"  mul.f32 %fq0, {f0}, {q_inv_scale};",
        f"  mul.f32 %fq1, {f1}, {q_inv_scale};",
        f"  mul.f32 %fq2, {f2}, {q_inv_scale};",
        f"  mul.f32 %fq3, {f3}, {q_inv_scale};",
    ]
    if arch == "sm_89":
        op = "e4m3x2" if dt == "e4m3" else "e5m2x2"
        out.append(f"  cvt.rn.satfinite.{op}.f32 %h0, %fq1, %fq0;")
        out.append(f"  cvt.rn.satfinite.{op}.f32 %h1, %fq3, %fq2;")
        out.append(f"  mov.b32 {dst_b32}, {{%h0, %h1}};")
        return "\n".join(out) + "\n"
    fn = "_sw_f32_to_e4m3" if dt == "e4m3" else "_sw_f32_to_e5m2"
    out.append(f"  call (%r_b), {fn}, (%fq0); mov.b32 {dst_b32}, %r_b;")
    out.append(f"  call (%r_b), {fn}, (%fq1); shl.b32 %r_b, %r_b, 8;  or.b32 {dst_b32}, {dst_b32}, %r_b;")
    out.append(f"  call (%r_b), {fn}, (%fq2); shl.b32 %r_b, %r_b, 16; or.b32 {dst_b32}, {dst_b32}, %r_b;")
    out.append(f"  call (%r_b), {fn}, (%fq3); shl.b32 %r_b, %r_b, 24; or.b32 {dst_b32}, {dst_b32}, %r_b;")
    return "\n".join(out) + "\n"


def _emit_sigmoid_f32(dst_sig: str, src_h: str) -> str:
    """IEEE-safe F32 sigmoid(h) = 1 / (1 + exp(-h)); NaN-preserving & overflow-free.
    Clamps -h*log2(e) to [-126, 126] so normal range extends down to ~2^-126 (h ~ -87.3);
    uses 1-cycle rcp.approx.ftz.f32 (denom >= 1.0)."""
    return (
        f"  mul.f32 %ft0, {src_h}, 0fBFB8AA3B;\n"       # -h * log2(e)
        f"  min.f32 %ft0, %ft0, 0f42FC0000;\n"          # <= 126.0 (2^126 + 1 stays normal F32)
        f"  max.f32 %ft0, %ft0, 0fC2FC0000;\n"          # >= -126.0
        f"  ex2.approx.ftz.f32 %ft0, %ft0;\n"
        f"  add.f32 %ft0, %ft0, 0f3F800000;\n"
        f"  rcp.approx.ftz.f32 {dst_sig}, %ft0;\n"
        f"  setp.lt.f32 %p_t0, {src_h}, 0fC2B00000;\n"  # h < -88 -> exact 0.0
        f"  @%p_t0 mov.f32 {dst_sig}, 0f00000000;\n"
        f"  setp.neu.f32 %p_t0, {src_h}, {src_h};\n"    # NaN -> NaN
        f"  @%p_t0 mov.f32 {dst_sig}, {src_h};\n"
    )


def _emit_warp_reduce_sum(reg: str) -> str:
    return (
        f"  shfl.sync.bfly.b32 %ft0, {reg}, 16, 31, 0xffffffff; add.f32 {reg}, {reg}, %ft0;\n"
        f"  shfl.sync.bfly.b32 %ft0, {reg}, 8, 31, 0xffffffff;  add.f32 {reg}, {reg}, %ft0;\n"
        f"  shfl.sync.bfly.b32 %ft0, {reg}, 4, 31, 0xffffffff;  add.f32 {reg}, {reg}, %ft0;\n"
        f"  shfl.sync.bfly.b32 %ft0, {reg}, 2, 31, 0xffffffff;  add.f32 {reg}, {reg}, %ft0;\n"
        f"  shfl.sync.bfly.b32 %ft0, {reg}, 1, 31, 0xffffffff;  add.f32 {reg}, {reg}, %ft0;\n"
    )


def _emit_warp_reduce_max_u32(reg: str) -> str:
    return (
        f"  shfl.sync.bfly.b32 %r_t0, {reg}, 16, 31, 0xffffffff; max.u32 {reg}, {reg}, %r_t0;\n"
        f"  shfl.sync.bfly.b32 %r_t0, {reg}, 8, 31, 0xffffffff;  max.u32 {reg}, {reg}, %r_t0;\n"
        f"  shfl.sync.bfly.b32 %r_t0, {reg}, 4, 31, 0xffffffff;  max.u32 {reg}, {reg}, %r_t0;\n"
        f"  shfl.sync.bfly.b32 %r_t0, {reg}, 2, 31, 0xffffffff;  max.u32 {reg}, {reg}, %r_t0;\n"
        f"  shfl.sync.bfly.b32 %r_t0, {reg}, 1, 31, 0xffffffff;  max.u32 {reg}, {reg}, %r_t0;\n"
    )


def _emit_cta_reduce_sum(reg: str, smem_sym: str) -> str:
    """Reduces F32 reg across 256 threads (8 warps) using 32-byte smem_sym and broadcasts to all threads."""
    return (
        _emit_warp_reduce_sum(reg)
        + f"  setp.eq.u32 %p_t0, %r_lane, 0;\n"
        + f"  shl.b32 %r_t0, %r_wid, 2;\n"
        + f"  mov.u32 %r_t1, {smem_sym};\n"
        + f"  add.u32 %r_t0, %r_t1, %r_t0;\n"
        + f"  @%p_t0 st.shared.f32 [%r_t0], {reg};\n"
        + "  bar.sync 0;\n"
        + f"  ld.shared.f32 {reg}, [%r_t1];\n"
        + "".join(
            f"  ld.shared.f32 %ft0, [%r_t1+{w * 4}]; add.f32 {reg}, {reg}, %ft0;\n"
            for w in range(1, 8)
        )
        + "  bar.sync 0;\n"
    )


def _emit_cta_reduce_max_u32(reg: str, smem_sym: str) -> str:
    """Reduces U32 ordered-abs-float reg across 256 threads (8 warps) and broadcasts."""
    return (
        _emit_warp_reduce_max_u32(reg)
        + f"  setp.eq.u32 %p_t0, %r_lane, 0;\n"
        + f"  shl.b32 %r_t0, %r_wid, 2;\n"
        + f"  mov.u32 %r_t1, {smem_sym};\n"
        + f"  add.u32 %r_t0, %r_t1, %r_t0;\n"
        + f"  @%p_t0 st.shared.u32 [%r_t0], {reg};\n"
        + "  bar.sync 0;\n"
        + f"  ld.shared.u32 {reg}, [%r_t1];\n"
        + "".join(
            f"  ld.shared.u32 %r_t0, [%r_t1+{w * 4}]; max.u32 {reg}, {reg}, %r_t0;\n"
            for w in range(1, 8)
        )
        + "  bar.sync 0;\n"
    )


def _emit_abs_u32_update(amax_u32: str, f_reg: str) -> str:
    """Updates ordered FP32 magnitude max in amax_u32 with |f_reg| (NaN maps to >+Inf -> preserved)."""
    return (
        f"  mov.b32 %r_t0, {f_reg};\n"
        f"  and.b32 %r_t0, %r_t0, 0x7fffffff;\n"
        f"  max.u32 {amax_u32}, {amax_u32}, %r_t0;\n"
    )


def _emit_row_scale_from_amax_u32(
    q_inv_scale_f: str,
    row_scale_f: str,
    amax_u32: str,
    fp8_max_hex: str,
) -> str:
    """Computes dynamic per-row scale = max(min(amax, FLT_MAX) / fp8_max, 1e-12) and inv_scale."""
    return (
        f"  min.u32 %r_t0, {amax_u32}, 0x7f7fffff;\n"     # clamp Inf/NaN magnitude to FLT_MAX for finite scale
        f"  mov.b32 %ft0, %r_t0;\n"
        f"  div.rn.f32 {row_scale_f}, %ft0, {fp8_max_hex};\n"
        f"  max.f32 {row_scale_f}, {row_scale_f}, 0f2B8CBCCC;\n"  # 1e-12 floor
        f"  rcp.rn.f32 {q_inv_scale_f}, {row_scale_f};\n"
    )


# ---------------------------------------------------------------------------
# 1. Fast Single-Pass Register-Resident BF16 Forward (D in {256,384,512,1024,2048,4096})
# ---------------------------------------------------------------------------


def emit_swish_ln_fwd_fast_ptx(
    width: int,
    arch: str = "sm_80",
    abi: str = "plan",
) -> Tuple[str, str]:
    """Single-pass register-resident BF16 SwishLN/RMSNorm + fused FP8 E4M3 quant + amax.

    - For width in {256, 384, 512, 1024}: warp-per-row (bx=256 = 8 rows/CTA, zero bar.sync in row loop).
    - For width in {2048, 4096}: CTA-per-row (bx=256 = 8 warps/row, 32B smem warp reduction).
    - All pointers must be 16B-aligned (8B-aligned for width=384 / y_fp8); C11 launcher automatically
      routes unaligned pointers to the generic kernel.
    """
    if width not in FAST_WIDTHS:
        raise ValueError(f"Unsupported fast width={width}; expected {FAST_WIDTHS}")
    hdr = _hdr(arch)
    warp_per_row = width <= 1024
    vec_elems = 4 if width == 384 else 8
    threads_per_row = 32 if warp_per_row else 256
    n_vecs = width // (threads_per_row * vec_elems)
    n_el = n_vecs * vec_elems
    assert threads_per_row * n_el == width

    name = f"alien_swishln_fwd_bf16_d{width}_{arch}"
    params = _ptr_params(
        ["x", "res", "gamma", "beta", "res_out", "y_out", "y_fp8", "mean", "rstd", "row_scale", "global_amax"],
        abi,
    ) + [
        ".param .s64 p_M",
        ".param .f32 p_eps",
        ".param .f32 p_fp8_inv_scale",
        ".param .s32 p_mode",
        ".param .s32 p_wb_f32",  # 1 if gamma/beta are f32, 0 if bf16
    ]

    inv_d_hex = {
        256: "0f3B800000",   # 1/256
        384: "0f3B2AAAAB",   # 1/384
        512: "0f3B000000",   # 1/512
        1024: "0f3A800000",  # 1/1024
        2048: "0f3A000000",  # 1/2048
        4096: "0f39800000",  # 1/4096
    }[width]

    # Build unrolled load / reduce / transform / store blocks
    load_x: List[str] = []
    sum_lines: List[str] = []
    ssq_lines: List[str] = []
    xform_lines: List[str] = []
    st_bf16_lines: List[str] = []
    st_fp8_lines: List[str] = []

    for c in range(n_vecs):
        col_off_elems = c * threads_per_row * vec_elems
        b_off_bf16 = col_off_elems * 2
        b_off_f32 = col_off_elems * 4
        b_off_fp8 = col_off_elems
        base_i = c * vec_elems

        if vec_elems == 8:
            # Load 8 BF16s from x (+ optional res) -> %fx_{base_i..base_i+7}
            load_x.append(f"  ld.global.v4.b32 {{%r0,%r1,%r2,%r3}}, [%rd_xr+{b_off_bf16}];")
            for k in range(4):
                load_x.append(
                    f"  shl.b32 %r_t0, %r{k}, 16; mov.b32 %fx_{base_i + 2*k}, %r_t0;\n"
                    f"  and.b32 %r_t1, %r{k}, 0xffff0000; mov.b32 %fx_{base_i + 2*k + 1}, %r_t1;"
                )
            load_x.append(f"  @!%p_res bra L_NRES_{c};")
            load_x.append(f"  ld.global.v4.b32 {{%r0,%r1,%r2,%r3}}, [%rd_rr+{b_off_bf16}];")
            for k in range(4):
                load_x.append(
                    f"  shl.b32 %r_t0, %r{k}, 16; mov.b32 %ft0, %r_t0; add.f32 %fx_{base_i + 2*k}, %fx_{base_i + 2*k}, %ft0;\n"
                    f"  and.b32 %r_t1, %r{k}, 0xffff0000; mov.b32 %ft1, %r_t1; add.f32 %fx_{base_i + 2*k + 1}, %fx_{base_i + 2*k + 1}, %ft1;"
                )
            load_x.append(f"L_NRES_{c}:")
            load_x.append(f"  @!%p_rout bra L_NRO_{c};")
            for k in range(4):
                load_x.append(f"  cvt.rn.bf16x2.f32 %r{k}, %fx_{base_i + 2*k + 1}, %fx_{base_i + 2*k};")
            load_x.append(f"  st.global.v4.b32 [%rd_ror+{b_off_bf16}], {{%r0,%r1,%r2,%r3}};")
            load_x.append(f"L_NRO_{c}:")
        else:
            # vec_elems == 4 (width == 384): 8B ld.global.v2.b32
            load_x.append(f"  ld.global.v2.b32 {{%r0,%r1}}, [%rd_xr+{b_off_bf16}];")
            for k in range(2):
                load_x.append(
                    f"  shl.b32 %r_t0, %r{k}, 16; mov.b32 %fx_{base_i + 2*k}, %r_t0;\n"
                    f"  and.b32 %r_t1, %r{k}, 0xffff0000; mov.b32 %fx_{base_i + 2*k + 1}, %r_t1;"
                )
            load_x.append(f"  @!%p_res bra L_NRES_{c};")
            load_x.append(f"  ld.global.v2.b32 {{%r0,%r1}}, [%rd_rr+{b_off_bf16}];")
            for k in range(2):
                load_x.append(
                    f"  shl.b32 %r_t0, %r{k}, 16; mov.b32 %ft0, %r_t0; add.f32 %fx_{base_i + 2*k}, %fx_{base_i + 2*k}, %ft0;\n"
                    f"  and.b32 %r_t1, %r{k}, 0xffff0000; mov.b32 %ft1, %r_t1; add.f32 %fx_{base_i + 2*k + 1}, %fx_{base_i + 2*k + 1}, %ft1;"
                )
            load_x.append(f"L_NRES_{c}:")
            load_x.append(f"  @!%p_rout bra L_NRO_{c};")
            for k in range(2):
                load_x.append(f"  cvt.rn.bf16x2.f32 %r{k}, %fx_{base_i + 2*k + 1}, %fx_{base_i + 2*k};")
            load_x.append(f"  st.global.v2.b32 [%rd_ror+{b_off_bf16}], {{%r0,%r1}};")
            load_x.append(f"L_NRO_{c}:")

        for j in range(vec_elems):
            sum_lines.append(f"  add.f32 %f_sum, %f_sum, %fx_{base_i + j};")
            ssq_lines.append(
                f"  sub.f32 %ft0, %fx_{base_i + j}, %f_mu;\n"
                f"  fma.rn.f32 %f_ssq, %ft0, %ft0, %f_ssq;"
            )

        # Load gamma & beta for this chunk (either f32 or bf16 or default 1/0)
        # Process in pairs (k=0..vec_elems//2-1) to minimize temporary register count!
        for sub in range(vec_elems // 4):
            sub_base = base_i + sub * 4
            sub_b_bf16 = b_off_bf16 + sub * 8
            sub_b_f32 = b_off_f32 + sub * 16
            xform_lines.append(
                f"  mov.f32 %fg0, 0f3F800000; mov.f32 %fg1, 0f3F800000;\n"
                f"  mov.f32 %fg2, 0f3F800000; mov.f32 %fg3, 0f3F800000;\n"
                f"  @!%p_gam bra L_NG_{c}_{sub};\n"
                f"  @%p_wbf32 ld.global.v4.f32 {{%fg0,%fg1,%fg2,%fg3}}, [%rd_gc+{sub_b_f32}];\n"
                f"  @!%p_wbf32 ld.global.v2.b32 {{%r0,%r1}}, [%rd_gc+{sub_b_bf16}];\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r0, 16; @!%p_wbf32 mov.b32 %fg0, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r0, 0xffff0000; @!%p_wbf32 mov.b32 %fg1, %r_t1;\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r1, 16; @!%p_wbf32 mov.b32 %fg2, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r1, 0xffff0000; @!%p_wbf32 mov.b32 %fg3, %r_t1;\n"
                f"L_NG_{c}_{sub}:\n"
                f"  mov.f32 %fb0, 0f00000000; mov.f32 %fb1, 0f00000000;\n"
                f"  mov.f32 %fb2, 0f00000000; mov.f32 %fb3, 0f00000000;\n"
                f"  @!%p_bet bra L_NB_{c}_{sub};\n"
                f"  @%p_wbf32 ld.global.v4.f32 {{%fb0,%fb1,%fb2,%fb3}}, [%rd_bc+{sub_b_f32}];\n"
                f"  @!%p_wbf32 ld.global.v2.b32 {{%r0,%r1}}, [%rd_bc+{sub_b_bf16}];\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r0, 16; @!%p_wbf32 mov.b32 %fb0, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r0, 0xffff0000; @!%p_wbf32 mov.b32 %fb1, %r_t1;\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r1, 16; @!%p_wbf32 mov.b32 %fb2, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r1, 0xffff0000; @!%p_wbf32 mov.b32 %fb3, %r_t1;\n"
                f"L_NB_{c}_{sub}:"
            )
            for j in range(4):
                xr = f"%fx_{sub_base + j}"
                xform_lines.append(
                    f"  sub.f32 %ft1, {xr}, %f_mu;\n"
                    f"  mul.f32 %ft1, %ft1, %f_rstd;\n"
                    f"  fma.rn.f32 %fh, %ft1, %fg{j}, %fb{j};\n"
                    + _emit_sigmoid_f32("%fsig", "%fh").rstrip() + "\n"
                    + f"  selp.f32 %ft1, {xr}, %fh, %p_gated;\n"
                    + f"  mul.f32 {xr}, %ft1, %fsig;\n"
                    + _emit_abs_u32_update("%r_ramax", xr).rstrip()
                )

        # Store optional y_bf16
        if vec_elems == 8:
            for k in range(4):
                st_bf16_lines.append(f"  cvt.rn.bf16x2.f32 %r{k}, %fx_{base_i + 2*k + 1}, %fx_{base_i + 2*k};")
            st_bf16_lines.append(f"  st.global.v4.b32 [%rd_yr+{b_off_bf16}], {{%r0,%r1,%r2,%r3}};")
            st_fp8_lines.append(
                _emit_pack4_fp8("%r0", tuple(f"%fx_{base_i + j}" for j in range(4)), "e4m3", arch, "%f_qinv").rstrip()
            )
            st_fp8_lines.append(
                _emit_pack4_fp8("%r1", tuple(f"%fx_{base_i + 4 + j}" for j in range(4)), "e4m3", arch, "%f_qinv").rstrip()
            )
            st_fp8_lines.append(f"  st.global.v2.b32 [%rd_fp8r+{b_off_fp8}], {{%r0,%r1}};")
        else:
            for k in range(2):
                st_bf16_lines.append(f"  cvt.rn.bf16x2.f32 %r{k}, %fx_{base_i + 2*k + 1}, %fx_{base_i + 2*k};")
            st_bf16_lines.append(f"  st.global.v2.b32 [%rd_yr+{b_off_bf16}], {{%r0,%r1}};")
            st_fp8_lines.append(
                _emit_pack4_fp8("%r0", tuple(f"%fx_{base_i + j}" for j in range(4)), "e4m3", arch, "%f_qinv").rstrip()
            )
            st_fp8_lines.append(f"  st.global.b32 [%rd_fp8r+{b_off_fp8}], %r0;")

    fx_decl = ", ".join(f"%fx_{i}" for i in range(n_el))
    reduce_sum = _emit_warp_reduce_sum("%f_sum") if warp_per_row else _emit_cta_reduce_sum("%f_sum", "smem_red")
    reduce_ssq = _emit_warp_reduce_sum("%f_ssq") if warp_per_row else _emit_cta_reduce_sum("%f_ssq", "smem_red")
    reduce_amax = _emit_warp_reduce_max_u32("%r_ramax") if warp_per_row else _emit_cta_reduce_max_u32("%r_ramax", "smem_amax")

    if warp_per_row:
        row_init = (
            "  mov.u32 %r_t0, %ctaid.x; shl.b32 %r_t0, %r_t0, 3; add.u32 %r_t0, %r_t0, %r_wid;\n"
            "  cvt.u64.u32 %rd_row, %r_t0;\n"
            "  mov.u32 %r_t0, %nctaid.x; shl.b32 %r_t0, %r_t0, 3; cvt.u64.u32 %rd_step, %r_t0;\n"
            f"  mul.lo.u32 %r_col0, %r_lane, {vec_elems};\n"
        )
        owner_pred = "  setp.eq.u32 %p_own, %r_lane, 0;\n"
        cta_amax_tail = (
            "L_CTA_AMAX:\n"
            "  @!%p_gamax bra L_DONE;\n"
            "  setp.eq.u32 %p_t0, %r_lane, 0;\n"
            "  shl.b32 %r_t0, %r_wid, 2;\n"
            "  mov.u32 %r_t1, smem_amax;\n"
            "  add.u32 %r_t0, %r_t1, %r_t0;\n"
            "  @%p_t0 st.shared.u32 [%r_t0], %r_wamax;\n"
            "  bar.sync 0;\n"
            "  setp.ne.u32 %p_t0, %r_tid, 0;\n"
            "  @%p_t0 bra L_DONE;\n"
            "  ld.shared.u32 %r_wamax, [%r_t1];\n"
            + "".join(f"  ld.shared.u32 %r_t0, [%r_t1+{w * 4}]; max.u32 %r_wamax, %r_wamax, %r_t0;\n" for w in range(1, 8))
            + "  red.global.max.u32 [%rd_gamax], %r_wamax;\n"
        )
    else:
        row_init = (
            "  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_row, %r_t0;\n"
            "  mov.u32 %r_t0, %nctaid.x; cvt.u64.u32 %rd_step, %r_t0;\n"
            f"  mul.lo.u32 %r_col0, %r_tid, {vec_elems};\n"
        )
        owner_pred = "  setp.eq.u32 %p_own, %r_tid, 0;\n"
        cta_amax_tail = (
            "L_CTA_AMAX:\n"
            "  @!%p_gamax bra L_DONE;\n"
            "  setp.ne.u32 %p_t0, %r_tid, 0;\n"
            "  @%p_t0 bra L_DONE;\n"
            "  red.global.max.u32 [%rd_gamax], %r_wamax;\n"
        )

    sw_defs = _emit_sw_fp8_funcs() if arch == "sm_80" else ""
    ptx = f"""{hdr}{sw_defs}
.visible .entry {name}(
  {",".join(chr(10) + "  " + p for p in params)}
) {{
  .shared .align 16 .b8 smem_red[32];
  .shared .align 16 .b8 smem_amax[32];
  .reg .pred %p0, %p_t0, %p_res, %p_rout, %p_gam, %p_bet, %p_y, %p_fp8, %p_mean, %p_rstd, %p_rsc, %p_gamax;
  .reg .pred %p_rms, %p_gated, %p_wbf32, %p_dyn, %p_own;
  .reg .b16 %h0, %h1, %h2, %h3;
  .reg .b32 %r0, %r1, %r2, %r3;
  .reg .u32 %r_tid, %r_wid, %r_lane, %r_col0, %r_t0, %r_t1, %r_ramax, %r_wamax, %r_b;
  .reg .s32 %rs_mode, %rs_wbf32;
  .reg .s64 %rds_t;
  .reg .u64 %rd_x, %rd_res, %rd_gam, %rd_bet, %rd_rout, %rd_y, %rd_fp8, %rd_mean, %rd_rstd, %rd_rsc, %rd_gamax;
  .reg .u64 %rd_M, %rd_row, %rd_step, %rd_c2, %rd_c4, %rd_c1, %rd_gc, %rd_bc;
  .reg .u64 %rd_xr, %rd_rr, %rd_ror, %rd_yr, %rd_fp8r, %rd_t0;
  .reg .f32 %f_eps, %f_invsc, %f_qinv, %f_rsc, %f_sum, %f_mu, %f_ssq, %f_rstd;
  .reg .f32 %fg0, %fg1, %fg2, %fg3, %fb0, %fb1, %fb2, %fb3, %fh, %fsig, %ft0, %ft1;
  .reg .f32 %fq0, %fq1, %fq2, %fq3;
  .reg .f32 {fx_decl};

  ld.param.u64 %rd_x, [p_x];
  ld.param.u64 %rd_res, [p_res];
  ld.param.u64 %rd_gam, [p_gamma];
  ld.param.u64 %rd_bet, [p_beta];
  ld.param.u64 %rd_rout, [p_res_out];
  ld.param.u64 %rd_y, [p_y_out];
  ld.param.u64 %rd_fp8, [p_y_fp8];
  ld.param.u64 %rd_mean, [p_mean];
  ld.param.u64 %rd_rstd, [p_rstd];
  ld.param.u64 %rd_rsc, [p_row_scale];
  ld.param.u64 %rd_gamax, [p_global_amax];
{_ld_nonneg_i64("%rd_M", "p_M")}  ld.param.f32 %f_eps, [p_eps];
  ld.param.f32 %f_invsc, [p_fp8_inv_scale];
  ld.param.s32 %rs_mode, [p_mode];
  ld.param.s32 %rs_wbf32, [p_wb_f32];

  setp.eq.u64 %p0, %rd_M, 0;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  shr.u32 %r_wid, %r_tid, 5;
  and.b32 %r_lane, %r_tid, 31;
  setp.ne.u64 %p_res, %rd_res, 0;
  setp.ne.u64 %p_rout, %rd_rout, 0;
  setp.ne.u64 %p_gam, %rd_gam, 0;
  setp.ne.u64 %p_bet, %rd_bet, 0;
  setp.ne.u64 %p_y, %rd_y, 0;
  setp.ne.u64 %p_fp8, %rd_fp8, 0;
  setp.ne.u64 %p_mean, %rd_mean, 0;
  setp.ne.u64 %p_rstd, %rd_rstd, 0;
  setp.ne.u64 %p_rsc, %rd_rsc, 0;
  setp.ne.u64 %p_gamax, %rd_gamax, 0;
  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_gated, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_rms, %r_t0, 0;
  setp.ne.u32 %p_wbf32, %rs_wbf32, 0;
  setp.le.f32 %p_dyn, %f_invsc, 0f00000000;
  mov.u32 %r_wamax, 0;
{row_init}{owner_pred}  cvt.u64.u32 %rd_c1, %r_col0;
  shl.b64 %rd_c2, %rd_c1, 1;
  shl.b64 %rd_c4, %rd_c1, 2;
  @%p_wbf32 add.u64 %rd_gc, %rd_gam, %rd_c4;
  @!%p_wbf32 add.u64 %rd_gc, %rd_gam, %rd_c2;
  @%p_wbf32 add.u64 %rd_bc, %rd_bet, %rd_c4;
  @!%p_wbf32 add.u64 %rd_bc, %rd_bet, %rd_c2;

L_ROW:
  setp.ge.u64 %p0, %rd_row, %rd_M;
  @%p0 bra L_CTA_AMAX;
  mul.lo.u64 %rd_t0, %rd_row, {width * 2};
  add.u64 %rd_t0, %rd_t0, %rd_c2;
  add.u64 %rd_xr, %rd_x, %rd_t0;
  add.u64 %rd_rr, %rd_res, %rd_t0;
  add.u64 %rd_ror, %rd_rout, %rd_t0;
  add.u64 %rd_yr, %rd_y, %rd_t0;
  mul.lo.u64 %rd_t0, %rd_row, {width};
  add.u64 %rd_fp8r, %rd_fp8, %rd_t0;
  add.u64 %rd_fp8r, %rd_fp8r, %rd_c1;

{chr(10).join(load_x)}

  mov.f32 %f_mu, 0f00000000;
  @%p_rms bra L_SKIP_MEAN;
  mov.f32 %f_sum, 0f00000000;
{chr(10).join(sum_lines)}
{reduce_sum}  mul.f32 %f_mu, %f_sum, {inv_d_hex};
L_SKIP_MEAN:
  mov.f32 %f_ssq, 0f00000000;
{chr(10).join(ssq_lines)}
{reduce_ssq}  fma.rn.f32 %f_ssq, %f_ssq, {inv_d_hex}, %f_eps;
  rsqrt.approx.f32 %f_rstd, %f_ssq;
  // 1 Newton-Raphson step for full 24-bit IEEE F32 rsqrt precision: y = y * (1.5 - 0.5*x*y*y)
  // Guard finite normal ssq: +Inf keeps rstd == 0.0 instead of 0 * (-Inf) = NaN, and a subnormal
  // ssq (eps below FLT_MIN) keeps the raw estimate instead of overflowing y*y to +Inf.
  setp.lt.f32 %p_t0, %f_ssq, 0f7F800000;
  setp.ge.and.f32 %p_t0, %f_ssq, 0f00800000, %p_t0;
  mul.f32 %ft0, %f_ssq, 0fBF000000;
  mul.f32 %ft1, %f_rstd, %f_rstd;
  fma.rn.f32 %ft0, %ft0, %ft1, 0f3FC00000;
  @%p_t0 mul.f32 %f_rstd, %f_rstd, %ft0;

  @!%p_own bra L_NO_STATS;
  shl.b64 %rd_t0, %rd_row, 2;
  @%p_mean add.u64 %rd_xr, %rd_mean, %rd_t0;
  @%p_mean st.global.f32 [%rd_xr], %f_mu;
  @%p_rstd add.u64 %rd_xr, %rd_rstd, %rd_t0;
  @%p_rstd st.global.f32 [%rd_xr], %f_rstd;
L_NO_STATS:

  mov.u32 %r_ramax, 0;
{chr(10).join(xform_lines)}

  @!%p_y bra L_NO_Y;
{chr(10).join(st_bf16_lines)}
L_NO_Y:

  // Need amax reduction if global_amax, row_scale, or dynamic FP8 quant is requested
  or.pred %p0, %p_gamax, %p_rsc;
  and.pred %p_t0, %p_fp8, %p_dyn;
  or.pred %p0, %p0, %p_t0;
  mov.f32 %f_qinv, %f_invsc;
  @!%p0 bra L_CHECK_FP8;
{reduce_amax}  max.u32 %r_wamax, %r_wamax, %r_ramax;
  @!%p_dyn bra L_CHECK_FP8;
{_emit_row_scale_from_amax_u32("%f_qinv", "%f_rsc", "%r_ramax", "0f43E00000")}  and.pred %p0, %p_rsc, %p_own;
  @!%p0 bra L_CHECK_FP8;
  shl.b64 %rd_t0, %rd_row, 2;
  add.u64 %rd_t0, %rd_rsc, %rd_t0;
  st.global.f32 [%rd_t0], %f_rsc;
L_CHECK_FP8:
  @!%p_fp8 bra L_NEXT_ROW;
{chr(10).join(st_fp8_lines)}

L_NEXT_ROW:
  add.u64 %rd_row, %rd_row, %rd_step;
  bra L_ROW;

{cta_amax_tail}L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# 2. Fast Single-Pass Register-Resident BF16 Backward dX (D in {256,384,512,1024,2048,4096})
# ---------------------------------------------------------------------------


def emit_swish_ln_bwd_dx_fast_ptx(
    width: int,
    arch: str = "sm_80",
    abi: str = "plan",
) -> Tuple[str, str]:
    """Single-pass register-resident BF16 SwishLN/RMSNorm backward dX (+ optional fused E5M2 quant & amax).

    Algebraic optimization: stores only `%ft_k = dx_direct_k + rstd * dh_g_k` and `%fxh_k = xhat_k`
    in registers across the warp/CTA reduction of `(c1, c2)`, computing
      `dx_k = %ft_k - (rstd * c1) - (rstd * c2) * %fxh_k`
    in one FMA per element with ZERO second HBM read of x, dy, gamma, or beta.
    """
    if width not in FAST_WIDTHS:
        raise ValueError(f"Unsupported fast width={width}; expected {FAST_WIDTHS}")
    hdr = _hdr(arch)
    warp_per_row = width <= 1024
    vec_elems = 4 if width == 384 else 8
    threads_per_row = 32 if warp_per_row else 256
    n_vecs = width // (threads_per_row * vec_elems)
    n_el = n_vecs * vec_elems

    name = f"alien_swishln_bwd_dx_bf16_d{width}_{arch}"
    params = _ptr_params(
        ["dy", "x_in", "gamma", "beta", "mean", "rstd", "dx_out", "dx_e5m2", "row_scale", "global_amax"],
        abi,
    ) + [
        ".param .s64 p_M",
        ".param .f32 p_fp8_inv_scale",
        ".param .s32 p_mode",
        ".param .s32 p_wb_f32",
    ]
    inv_d_hex = {
        256: "0f3B800000",
        384: "0f3B2AAAAB",
        512: "0f3B000000",
        1024: "0f3A800000",
        2048: "0f3A000000",
        4096: "0f39800000",
    }[width]

    pass1: List[str] = []
    pass2: List[str] = []
    st_dx: List[str] = []
    st_fp8: List[str] = []

    for c in range(n_vecs):
        col_off_elems = c * threads_per_row * vec_elems
        b_off_bf16 = col_off_elems * 2
        b_off_f32 = col_off_elems * 4
        b_off_fp8 = col_off_elems
        base_i = c * vec_elems

        for sub in range(vec_elems // 4):
            sb = base_i + sub * 4
            s_bf16 = b_off_bf16 + sub * 8
            s_f32 = b_off_f32 + sub * 16
            pass1.append(
                f"  ld.global.v2.b32 {{%r0,%r1}}, [%rd_xr+{s_bf16}];\n"
                f"  shl.b32 %r_t0, %r0, 16; mov.b32 %fv0, %r_t0;\n"
                f"  and.b32 %r_t1, %r0, 0xffff0000; mov.b32 %fv1, %r_t1;\n"
                f"  shl.b32 %r_t0, %r1, 16; mov.b32 %fv2, %r_t0;\n"
                f"  and.b32 %r_t1, %r1, 0xffff0000; mov.b32 %fv3, %r_t1;\n"
                f"  ld.global.v2.b32 {{%r0,%r1}}, [%rd_dyr+{s_bf16}];\n"
                f"  shl.b32 %r_t0, %r0, 16; mov.b32 %fdy0, %r_t0;\n"
                f"  and.b32 %r_t1, %r0, 0xffff0000; mov.b32 %fdy1, %r_t1;\n"
                f"  shl.b32 %r_t0, %r1, 16; mov.b32 %fdy2, %r_t0;\n"
                f"  and.b32 %r_t1, %r1, 0xffff0000; mov.b32 %fdy3, %r_t1;\n"
                f"  mov.f32 %fg0, 0f3F800000; mov.f32 %fg1, 0f3F800000;\n"
                f"  mov.f32 %fg2, 0f3F800000; mov.f32 %fg3, 0f3F800000;\n"
                f"  @!%p_gam bra L_BG_{c}_{sub};\n"
                f"  @%p_wbf32 ld.global.v4.f32 {{%fg0,%fg1,%fg2,%fg3}}, [%rd_gc+{s_f32}];\n"
                f"  @!%p_wbf32 ld.global.v2.b32 {{%r0,%r1}}, [%rd_gc+{s_bf16}];\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r0, 16; @!%p_wbf32 mov.b32 %fg0, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r0, 0xffff0000; @!%p_wbf32 mov.b32 %fg1, %r_t1;\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r1, 16; @!%p_wbf32 mov.b32 %fg2, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r1, 0xffff0000; @!%p_wbf32 mov.b32 %fg3, %r_t1;\n"
                f"L_BG_{c}_{sub}:\n"
                f"  mov.f32 %fb0, 0f00000000; mov.f32 %fb1, 0f00000000;\n"
                f"  mov.f32 %fb2, 0f00000000; mov.f32 %fb3, 0f00000000;\n"
                f"  @!%p_bet bra L_BB_{c}_{sub};\n"
                f"  @%p_wbf32 ld.global.v4.f32 {{%fb0,%fb1,%fb2,%fb3}}, [%rd_bc+{s_f32}];\n"
                f"  @!%p_wbf32 ld.global.v2.b32 {{%r0,%r1}}, [%rd_bc+{s_bf16}];\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r0, 16; @!%p_wbf32 mov.b32 %fb0, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r0, 0xffff0000; @!%p_wbf32 mov.b32 %fb1, %r_t1;\n"
                f"  @!%p_wbf32 shl.b32 %r_t0, %r1, 16; @!%p_wbf32 mov.b32 %fb2, %r_t0;\n"
                f"  @!%p_wbf32 and.b32 %r_t1, %r1, 0xffff0000; @!%p_wbf32 mov.b32 %fb3, %r_t1;\n"
                f"L_BB_{c}_{sub}:"
            )
            for j in range(4):
                idx = sb + j
                pass1.append(
                    f"  sub.f32 %ft1, %fv{j}, %f_mu;\n"
                    f"  mul.f32 %fxh_{idx}, %ft1, %f_rstd;\n"
                    f"  fma.rn.f32 %fh, %fxh_{idx}, %fg{j}, %fb{j};\n"
                    + _emit_sigmoid_f32("%fsig", "%fh").rstrip() + "\n"
                    + f"  sub.f32 %f1ms, 0f3F800000, %fsig;\n"
                    # Mode 0/2: dh = dy * sig * (1 + h*(1-sig)), dx_dir = 0
                    # Mode 1/3: dh = dy * x * sig * (1-sig),     dx_dir = dy * sig
                    + f"  mul.f32 %f_dys, %fdy{j}, %fsig;\n"
                    + f"  fma.rn.f32 %ft0, %fh, %f1ms, 0f3F800000; mul.f32 %f_dh0, %f_dys, %ft0;\n"
                    + f"  mul.f32 %ft1, %f_dys, %fv{j}; mul.f32 %f_dh1, %ft1, %f1ms;\n"
                    + f"  selp.f32 %f_dh, %f_dh1, %f_dh0, %p_gated;\n"
                    + f"  selp.f32 %f_dxdir, %f_dys, 0f00000000, %p_gated;\n"
                    + f"  mul.f32 %f_dhg, %f_dh, %fg{j};\n"
                    + f"  add.f32 %f_s1, %f_s1, %f_dhg;\n"
                    + f"  fma.rn.f32 %f_s2, %f_dhg, %fxh_{idx}, %f_s2;\n"
                    + f"  fma.rn.f32 %ftk_{idx}, %f_dhg, %f_rstd, %f_dxdir;"
                )

        for j in range(vec_elems):
            idx = base_i + j
            pass2.append(
                f"  sub.f32 %ftk_{idx}, %ftk_{idx}, %f_k1;\n"
                f"  fma.rn.f32 %ftk_{idx}, %f_nk2, %fxh_{idx}, %ftk_{idx};\n"
                + _emit_abs_u32_update("%r_ramax", f"%ftk_{idx}").rstrip()
            )

        if vec_elems == 8:
            for k in range(4):
                st_dx.append(f"  cvt.rn.bf16x2.f32 %r{k}, %ftk_{base_i + 2*k + 1}, %ftk_{base_i + 2*k};")
            st_dx.append(f"  st.global.v4.b32 [%rd_dxr+{b_off_bf16}], {{%r0,%r1,%r2,%r3}};")
            st_fp8.append(
                _emit_pack4_fp8("%r0", tuple(f"%ftk_{base_i + j}" for j in range(4)), "e5m2", arch, "%f_qinv").rstrip()
            )
            st_fp8.append(
                _emit_pack4_fp8("%r1", tuple(f"%ftk_{base_i + 4 + j}" for j in range(4)), "e5m2", arch, "%f_qinv").rstrip()
            )
            st_fp8.append(f"  st.global.v2.b32 [%rd_fp8r+{b_off_fp8}], {{%r0,%r1}};")
        else:
            for k in range(2):
                st_dx.append(f"  cvt.rn.bf16x2.f32 %r{k}, %ftk_{base_i + 2*k + 1}, %ftk_{base_i + 2*k};")
            st_dx.append(f"  st.global.v2.b32 [%rd_dxr+{b_off_bf16}], {{%r0,%r1}};")
            st_fp8.append(
                _emit_pack4_fp8("%r0", tuple(f"%ftk_{base_i + j}" for j in range(4)), "e5m2", arch, "%f_qinv").rstrip()
            )
            st_fp8.append(f"  st.global.b32 [%rd_fp8r+{b_off_fp8}], %r0;")

    fxh_decl = ", ".join(f"%fxh_{i}" for i in range(n_el))
    ftk_decl = ", ".join(f"%ftk_{i}" for i in range(n_el))
    red_s1 = _emit_warp_reduce_sum("%f_s1") if warp_per_row else _emit_cta_reduce_sum("%f_s1", "smem_red")
    red_s2 = _emit_warp_reduce_sum("%f_s2") if warp_per_row else _emit_cta_reduce_sum("%f_s2", "smem_red")
    red_amax = _emit_warp_reduce_max_u32("%r_ramax") if warp_per_row else _emit_cta_reduce_max_u32("%r_ramax", "smem_amax")

    if warp_per_row:
        row_init = (
            "  mov.u32 %r_t0, %ctaid.x; shl.b32 %r_t0, %r_t0, 3; add.u32 %r_t0, %r_t0, %r_wid;\n"
            "  cvt.u64.u32 %rd_row, %r_t0;\n"
            "  mov.u32 %r_t0, %nctaid.x; shl.b32 %r_t0, %r_t0, 3; cvt.u64.u32 %rd_step, %r_t0;\n"
            f"  mul.lo.u32 %r_col0, %r_lane, {vec_elems};\n"
        )
        owner_pred = "  setp.eq.u32 %p_own, %r_lane, 0;\n"
        cta_amax_tail = (
            "L_CTA_AMAX:\n"
            "  @!%p_gamax bra L_DONE;\n"
            "  setp.eq.u32 %p_t0, %r_lane, 0;\n"
            "  shl.b32 %r_t0, %r_wid, 2;\n"
            "  mov.u32 %r_t1, smem_amax;\n"
            "  add.u32 %r_t0, %r_t1, %r_t0;\n"
            "  @%p_t0 st.shared.u32 [%r_t0], %r_wamax;\n"
            "  bar.sync 0;\n"
            "  setp.ne.u32 %p_t0, %r_tid, 0;\n"
            "  @%p_t0 bra L_DONE;\n"
            "  ld.shared.u32 %r_wamax, [%r_t1];\n"
            + "".join(f"  ld.shared.u32 %r_t0, [%r_t1+{w * 4}]; max.u32 %r_wamax, %r_wamax, %r_t0;\n" for w in range(1, 8))
            + "  red.global.max.u32 [%rd_gamax], %r_wamax;\n"
        )
    else:
        row_init = (
            "  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_row, %r_t0;\n"
            "  mov.u32 %r_t0, %nctaid.x; cvt.u64.u32 %rd_step, %r_t0;\n"
            f"  mul.lo.u32 %r_col0, %r_tid, {vec_elems};\n"
        )
        owner_pred = "  setp.eq.u32 %p_own, %r_tid, 0;\n"
        cta_amax_tail = (
            "L_CTA_AMAX:\n"
            "  @!%p_gamax bra L_DONE;\n"
            "  setp.ne.u32 %p_t0, %r_tid, 0;\n"
            "  @%p_t0 bra L_DONE;\n"
            "  red.global.max.u32 [%rd_gamax], %r_wamax;\n"
        )

    sw_defs = _emit_sw_fp8_funcs() if arch == "sm_80" else ""
    ptx = f"""{hdr}{sw_defs}
.visible .entry {name}(
  {",".join(chr(10) + "  " + p for p in params)}
) {{
  .shared .align 16 .b8 smem_red[32];
  .shared .align 16 .b8 smem_amax[32];
  .reg .pred %p0, %p_t0, %p_gam, %p_bet, %p_mean, %p_dx, %p_fp8, %p_rsc, %p_gamax;
  .reg .pred %p_rms, %p_gated, %p_wbf32, %p_dyn, %p_own;
  .reg .b16 %h0, %h1, %h2, %h3;
  .reg .b32 %r0, %r1, %r2, %r3;
  .reg .u32 %r_tid, %r_wid, %r_lane, %r_col0, %r_t0, %r_t1, %r_ramax, %r_wamax, %r_b;
  .reg .s32 %rs_mode, %rs_wbf32;
  .reg .s64 %rds_t;
  .reg .u64 %rd_dy, %rd_x, %rd_gam, %rd_bet, %rd_mean, %rd_rstd, %rd_dx, %rd_fp8, %rd_rsc, %rd_gamax;
  .reg .u64 %rd_M, %rd_row, %rd_step, %rd_c1, %rd_c2, %rd_c4, %rd_gc, %rd_bc;
  .reg .u64 %rd_xr, %rd_dyr, %rd_dxr, %rd_fp8r, %rd_t0;
  .reg .f32 %f_invsc, %f_qinv, %f_rsc, %f_mu, %f_rstd, %f_s1, %f_s2, %f_k1, %f_nk2;
  .reg .f32 %fv0, %fv1, %fv2, %fv3, %fdy0, %fdy1, %fdy2, %fdy3;
  .reg .f32 %fg0, %fg1, %fg2, %fg3, %fb0, %fb1, %fb2, %fb3;
  .reg .f32 %fh, %fsig, %f1ms, %f_dys, %f_dh0, %f_dh1, %f_dh, %f_dxdir, %f_dhg, %ft0, %ft1;
  .reg .f32 %fq0, %fq1, %fq2, %fq3;
  .reg .f32 {fxh_decl};
  .reg .f32 {ftk_decl};

  ld.param.u64 %rd_dy, [p_dy];
  ld.param.u64 %rd_x, [p_x_in];
  ld.param.u64 %rd_gam, [p_gamma];
  ld.param.u64 %rd_bet, [p_beta];
  ld.param.u64 %rd_mean, [p_mean];
  ld.param.u64 %rd_rstd, [p_rstd];
  ld.param.u64 %rd_dx, [p_dx_out];
  ld.param.u64 %rd_fp8, [p_dx_e5m2];
  ld.param.u64 %rd_rsc, [p_row_scale];
  ld.param.u64 %rd_gamax, [p_global_amax];
{_ld_nonneg_i64("%rd_M", "p_M")}  ld.param.f32 %f_invsc, [p_fp8_inv_scale];
  ld.param.s32 %rs_mode, [p_mode];
  ld.param.s32 %rs_wbf32, [p_wb_f32];

  setp.eq.u64 %p0, %rd_M, 0;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  shr.u32 %r_wid, %r_tid, 5;
  and.b32 %r_lane, %r_tid, 31;
  setp.ne.u64 %p_gam, %rd_gam, 0;
  setp.ne.u64 %p_bet, %rd_bet, 0;
  setp.ne.u64 %p_mean, %rd_mean, 0;
  setp.ne.u64 %p_dx, %rd_dx, 0;
  setp.ne.u64 %p_fp8, %rd_fp8, 0;
  setp.ne.u64 %p_rsc, %rd_rsc, 0;
  setp.ne.u64 %p_gamax, %rd_gamax, 0;
  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_gated, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_rms, %r_t0, 0;
  setp.ne.u32 %p_wbf32, %rs_wbf32, 0;
  setp.le.f32 %p_dyn, %f_invsc, 0f00000000;
  mov.u32 %r_wamax, 0;
{row_init}{owner_pred}  cvt.u64.u32 %rd_c1, %r_col0;
  shl.b64 %rd_c2, %rd_c1, 1;
  shl.b64 %rd_c4, %rd_c1, 2;
  @%p_wbf32 add.u64 %rd_gc, %rd_gam, %rd_c4;
  @!%p_wbf32 add.u64 %rd_gc, %rd_gam, %rd_c2;
  @%p_wbf32 add.u64 %rd_bc, %rd_bet, %rd_c4;
  @!%p_wbf32 add.u64 %rd_bc, %rd_bet, %rd_c2;

L_ROW:
  setp.ge.u64 %p0, %rd_row, %rd_M;
  @%p0 bra L_CTA_AMAX;
  shl.b64 %rd_t0, %rd_row, 2;
  mov.f32 %f_mu, 0f00000000;
  // Load mean only if !rms && mean != NULL
  not.pred %p_t0, %p_rms;
  and.pred %p0, %p_mean, %p_t0;
  @%p0 add.u64 %rd_xr, %rd_mean, %rd_t0;
  @%p0 ld.global.f32 %f_mu, [%rd_xr];
  add.u64 %rd_xr, %rd_rstd, %rd_t0;
  ld.global.f32 %f_rstd, [%rd_xr];

  mul.lo.u64 %rd_t0, %rd_row, {width * 2};
  add.u64 %rd_t0, %rd_t0, %rd_c2;
  add.u64 %rd_xr, %rd_x, %rd_t0;
  add.u64 %rd_dyr, %rd_dy, %rd_t0;
  add.u64 %rd_dxr, %rd_dx, %rd_t0;
  mul.lo.u64 %rd_t0, %rd_row, {width};
  add.u64 %rd_fp8r, %rd_fp8, %rd_t0;
  add.u64 %rd_fp8r, %rd_fp8r, %rd_c1;

  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
{chr(10).join(pass1)}

  mov.f32 %f_k1, 0f00000000;
  @%p_rms bra L_SKIP_C1;
{red_s1}  mul.f32 %f_k1, %f_s1, {inv_d_hex};
  mul.f32 %f_k1, %f_k1, %f_rstd;
L_SKIP_C1:
{red_s2}  mul.f32 %f_nk2, %f_s2, {inv_d_hex};
  mul.f32 %f_nk2, %f_nk2, %f_rstd;
  neg.f32 %f_nk2, %f_nk2;

  mov.u32 %r_ramax, 0;
{chr(10).join(pass2)}

  @!%p_dx bra L_NO_DX;
{chr(10).join(st_dx)}
L_NO_DX:
  or.pred %p0, %p_gamax, %p_rsc;
  and.pred %p_t0, %p_fp8, %p_dyn;
  or.pred %p0, %p0, %p_t0;
  mov.f32 %f_qinv, %f_invsc;
  @!%p0 bra L_CHECK_FP8;
{red_amax}  max.u32 %r_wamax, %r_wamax, %r_ramax;
  @!%p_dyn bra L_CHECK_FP8;
{_emit_row_scale_from_amax_u32("%f_qinv", "%f_rsc", "%r_ramax", "0f47600000")}  and.pred %p0, %p_rsc, %p_own;
  @!%p0 bra L_CHECK_FP8;
  shl.b64 %rd_t0, %rd_row, 2;
  add.u64 %rd_t0, %rd_rsc, %rd_t0;
  st.global.f32 [%rd_t0], %f_rsc;
L_CHECK_FP8:
  @!%p_fp8 bra L_NEXT_ROW;
{chr(10).join(st_fp8)}

L_NEXT_ROW:
  add.u64 %rd_row, %rd_row, %rd_step;
  bra L_ROW;

{cta_amax_tail}L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# 3. Generic Arbitrary-D Forward & Backward dX (BF16 / F32, any D >= 1, any alignment)
# ---------------------------------------------------------------------------


def _emit_ld_elem(dst_f: str, base_u64: str, idx_u64: str, dt: str) -> str:
    if dt == "f32":
        return f"  shl.b64 %rd_t0, {idx_u64}, 2; add.u64 %rd_t0, {base_u64}, %rd_t0; ld.global.f32 {dst_f}, [%rd_t0];\n"
    return (
        f"  shl.b64 %rd_t0, {idx_u64}, 1; add.u64 %rd_t0, {base_u64}, %rd_t0;\n"
        f"  ld.global.u16 %h0, [%rd_t0]; cvt.u32.u16 %r_t0, %h0; shl.b32 %r_t0, %r_t0, 16; mov.b32 {dst_f}, %r_t0;\n"
    )


def _emit_st_elem(src_f: str, base_u64: str, idx_u64: str, dt: str) -> str:
    if dt == "f32":
        return f"  shl.b64 %rd_t0, {idx_u64}, 2; add.u64 %rd_t0, {base_u64}, %rd_t0; st.global.f32 [%rd_t0], {src_f};\n"
    return (
        f"  shl.b64 %rd_t0, {idx_u64}, 1; add.u64 %rd_t0, {base_u64}, %rd_t0;\n"
        f"  cvt.rn.bf16.f32 %h0, {src_f}; st.global.u16 [%rd_t0], %h0;\n"
    )


def _emit_f32_to_fp8_scalar(dst_u32: str, src_f: str, dt: str, arch: str, tag: str) -> str:
    _ = tag
    if arch == "sm_89":
        op = "e4m3x2" if dt == "e4m3" else "e5m2x2"
        return (
            f"  mov.f32 %ft0, 0f00000000;\n"
            f"  cvt.rn.satfinite.{op}.f32 %h0, %ft0, {src_f};\n"
            f"  cvt.u32.u16 {dst_u32}, %h0; and.b32 {dst_u32}, {dst_u32}, 0xff;\n"
        )
    fn = "_sw_f32_to_e4m3" if dt == "e4m3" else "_sw_f32_to_e5m2"
    return f"  call ({dst_u32}), {fn}, ({src_f});\n"


def emit_swish_ln_fwd_generic_ptx(
    dt: str = "bf16",
    arch: str = "sm_80",
    abi: str = "plan",
) -> Tuple[str, str]:
    """Generic arbitrary-D SwishLN/RMSNorm forward (+ optional res, y_out, y_fp8, row_scale, global_amax).

    Safe for ANY D >= 1 and ANY alignment (including 2B-aligned BF16 views).
    """
    if dt not in ("bf16", "f32"):
        raise ValueError(f"Unsupported dt={dt!r}")
    hdr = _hdr(arch)
    eb = 2 if dt == "bf16" else 4
    name = f"alien_swishln_fwd_{dt}_generic_{arch}"
    params = _ptr_params(
        ["x", "res", "gamma", "beta", "res_out", "y_out", "y_fp8", "mean", "rstd", "row_scale", "global_amax"],
        abi,
    ) + [
        ".param .s64 p_M",
        ".param .s64 p_D",
        ".param .f32 p_eps",
        ".param .f32 p_fp8_inv_scale",
        ".param .s32 p_mode",
        ".param .s32 p_wb_f32",
    ]

    ld_x = _emit_ld_elem("%fx", "%rd_xr", "%rd_c", dt)
    ld_res = _emit_ld_elem("%ft0", "%rd_rr", "%rd_c", dt)
    st_rout = _emit_st_elem("%fx", "%rd_ror", "%rd_c", dt)
    st_y = _emit_st_elem("%fy", "%rd_yr", "%rd_c", dt)
    ld_gb = (
        "  mov.f32 %fg, 0f3F800000;\n"
        "  @!%p_gam bra L_G_NG;\n"
        "  @%p_wbf32 shl.b64 %rd_t0, %rd_c, 2; @%p_wbf32 add.u64 %rd_t0, %rd_gam, %rd_t0; @%p_wbf32 ld.global.f32 %fg, [%rd_t0];\n"
        "  @!%p_wbf32 shl.b64 %rd_t0, %rd_c, 1; @!%p_wbf32 add.u64 %rd_t0, %rd_gam, %rd_t0;\n"
        "  @!%p_wbf32 ld.global.u16 %h0, [%rd_t0]; @!%p_wbf32 cvt.u32.u16 %r_t0, %h0; @!%p_wbf32 shl.b32 %r_t0, %r_t0, 16; @!%p_wbf32 mov.b32 %fg, %r_t0;\n"
        "L_G_NG:\n"
        "  mov.f32 %fb, 0f00000000;\n"
        "  @!%p_bet bra L_G_NB;\n"
        "  @%p_wbf32 shl.b64 %rd_t0, %rd_c, 2; @%p_wbf32 add.u64 %rd_t0, %rd_bet, %rd_t0; @%p_wbf32 ld.global.f32 %fb, [%rd_t0];\n"
        "  @!%p_wbf32 shl.b64 %rd_t0, %rd_c, 1; @!%p_wbf32 add.u64 %rd_t0, %rd_bet, %rd_t0;\n"
        "  @!%p_wbf32 ld.global.u16 %h0, [%rd_t0]; @!%p_wbf32 cvt.u32.u16 %r_t0, %h0; @!%p_wbf32 shl.b32 %r_t0, %r_t0, 16; @!%p_wbf32 mov.b32 %fb, %r_t0;\n"
        "L_G_NB:\n"
    )
    ld_gb2 = ld_gb.replace("L_G_NG", "L_G2_NG").replace("L_G_NB", "L_G2_NB")
    enc_static = _emit_f32_to_fp8_scalar("%r_b", "%fq", "e4m3", arch, f"gf_{dt}_s")
    enc_dyn = _emit_f32_to_fp8_scalar("%r_b", "%fq", "e4m3", arch, f"gf_{dt}_d")

    sw_defs = _emit_sw_fp8_funcs() if arch == "sm_80" else ""
    ptx = f"""{hdr}{sw_defs}
.visible .entry {name}(
  {",".join(chr(10) + "  " + p for p in params)}
) {{
  .shared .align 16 .b8 smem_red[32];
  .shared .align 16 .b8 smem_amax[32];
  .reg .pred %p0, %p_t0, %p_res, %p_rout, %p_gam, %p_bet, %p_y, %p_fp8, %p_mean, %p_rstd, %p_rsc, %p_gamax;
  .reg .pred %p_rms, %p_gated, %p_wbf32, %p_dyn, %p_own, %p_need_p3;
  .reg .b16 %h0;
  .reg .u32 %r_tid, %r_wid, %r_lane, %r_t0, %r_t1, %r_ramax, %r_wamax, %r_b;
  .reg .s32 %rs_mode, %rs_wbf32;
  .reg .s64 %rds_t;
  .reg .u64 %rd_x, %rd_res, %rd_gam, %rd_bet, %rd_rout, %rd_y, %rd_fp8, %rd_mean, %rd_rstd, %rd_rsc, %rd_gamax;
  .reg .u64 %rd_M, %rd_D, %rd_row, %rd_step, %rd_c, %rd_xr, %rd_rr, %rd_ror, %rd_yr, %rd_fp8r, %rd_t0;
  .reg .f32 %f_eps, %f_invsc, %f_qinv, %f_rsc, %f_invD, %f_sum, %f_mu, %f_ssq, %f_rstd;
  .reg .f32 %fx, %fg, %fb, %fh, %fsig, %fy, %fq, %ft0, %ft1;

  ld.param.u64 %rd_x, [p_x];
  ld.param.u64 %rd_res, [p_res];
  ld.param.u64 %rd_gam, [p_gamma];
  ld.param.u64 %rd_bet, [p_beta];
  ld.param.u64 %rd_rout, [p_res_out];
  ld.param.u64 %rd_y, [p_y_out];
  ld.param.u64 %rd_fp8, [p_y_fp8];
  ld.param.u64 %rd_mean, [p_mean];
  ld.param.u64 %rd_rstd, [p_rstd];
  ld.param.u64 %rd_rsc, [p_row_scale];
  ld.param.u64 %rd_gamax, [p_global_amax];
{_ld_nonneg_i64("%rd_M", "p_M")}{_ld_nonneg_i64("%rd_D", "p_D")}  ld.param.f32 %f_eps, [p_eps];
  ld.param.f32 %f_invsc, [p_fp8_inv_scale];
  ld.param.s32 %rs_mode, [p_mode];
  ld.param.s32 %rs_wbf32, [p_wb_f32];

  setp.eq.u64 %p0, %rd_M, 0;
  @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_D, 0;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  shr.u32 %r_wid, %r_tid, 5;
  and.b32 %r_lane, %r_tid, 31;
  setp.eq.u32 %p_own, %r_tid, 0;
  setp.ne.u64 %p_res, %rd_res, 0;
  setp.ne.u64 %p_rout, %rd_rout, 0;
  setp.ne.u64 %p_gam, %rd_gam, 0;
  setp.ne.u64 %p_bet, %rd_bet, 0;
  setp.ne.u64 %p_y, %rd_y, 0;
  setp.ne.u64 %p_fp8, %rd_fp8, 0;
  setp.ne.u64 %p_mean, %rd_mean, 0;
  setp.ne.u64 %p_rstd, %rd_rstd, 0;
  setp.ne.u64 %p_rsc, %rd_rsc, 0;
  setp.ne.u64 %p_gamax, %rd_gamax, 0;
  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_gated, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_rms, %r_t0, 0;
  setp.ne.u32 %p_wbf32, %rs_wbf32, 0;
  setp.le.f32 %p_dyn, %f_invsc, 0f00000000;
  and.pred %p_need_p3, %p_fp8, %p_dyn;

  cvt.rn.f32.u64 %ft0, %rd_D;
  rcp.rn.f32 %f_invD, %ft0;
  mov.u32 %r_wamax, 0;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_row, %r_t0;
  mov.u32 %r_t0, %nctaid.x; cvt.u64.u32 %rd_step, %r_t0;

L_ROW:
  setp.ge.u64 %p0, %rd_row, %rd_M;
  @%p0 bra L_CTA_AMAX;
  mul.lo.u64 %rd_t0, %rd_row, %rd_D;
  mul.lo.u64 %rd_c, %rd_t0, {eb};
  add.u64 %rd_xr, %rd_x, %rd_c;
  add.u64 %rd_rr, %rd_res, %rd_c;
  add.u64 %rd_ror, %rd_rout, %rd_c;
  add.u64 %rd_yr, %rd_y, %rd_c;
  add.u64 %rd_fp8r, %rd_fp8, %rd_t0;

  // Pass 1: mean (and fuse residual write to res_out if requested)
  mov.f32 %f_mu, 0f00000000;
  @%p_rms bra L_P1B_START;
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_P1:
  setp.ge.u64 %p0, %rd_c, %rd_D;
  @%p0 bra L_P1_END;
{ld_x}  @!%p_res bra L_P1_NR;
{ld_res}  add.f32 %fx, %fx, %ft0;
L_P1_NR:
  @!%p_rout bra L_P1_NRO;
{st_rout}L_P1_NRO:
  add.f32 %f_sum, %f_sum, %fx;
  add.u64 %rd_c, %rd_c, 256;
  bra L_P1;
L_P1_END:
{_emit_cta_reduce_sum("%f_sum", "smem_red")}  mul.f32 %f_mu, %f_sum, %f_invD;

L_P1B_START:
  // Pass 1b: variance (and for RMSNorm, also write res_out once)
  mov.f32 %f_ssq, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_P1B:
  setp.ge.u64 %p0, %rd_c, %rd_D;
  @%p0 bra L_P1B_END;
{ld_x}  @!%p_res bra L_P1B_NR;
{ld_res}  add.f32 %fx, %fx, %ft0;
L_P1B_NR:
  and.pred %p0, %p_rms, %p_rout;
  @!%p0 bra L_P1B_NRO;
{st_rout}L_P1B_NRO:
  sub.f32 %ft0, %fx, %f_mu;
  fma.rn.f32 %f_ssq, %ft0, %ft0, %f_ssq;
  add.u64 %rd_c, %rd_c, 256;
  bra L_P1B;
L_P1B_END:
{_emit_cta_reduce_sum("%f_ssq", "smem_red")}  fma.rn.f32 %f_ssq, %f_ssq, %f_invD, %f_eps;
  rsqrt.approx.f32 %f_rstd, %f_ssq;
  setp.lt.f32 %p_t0, %f_ssq, 0f7F800000;
  setp.ge.and.f32 %p_t0, %f_ssq, 0f00800000, %p_t0;
  mul.f32 %ft0, %f_ssq, 0fBF000000;
  mul.f32 %ft1, %f_rstd, %f_rstd;
  fma.rn.f32 %ft0, %ft0, %ft1, 0f3FC00000;
  @%p_t0 mul.f32 %f_rstd, %f_rstd, %ft0;

  @!%p_own bra L_G_NSTAT;
  shl.b64 %rd_t0, %rd_row, 2;
  @%p_mean add.u64 %rd_c, %rd_mean, %rd_t0;
  @%p_mean st.global.f32 [%rd_c], %f_mu;
  @%p_rstd add.u64 %rd_c, %rd_rstd, %rd_t0;
  @%p_rstd st.global.f32 [%rd_c], %f_rstd;
L_G_NSTAT:

  // Pass 2: compute y, store y_out, track row_amax, and if static FP8 quantize directly
  mov.u32 %r_ramax, 0;
  cvt.u64.u32 %rd_c, %r_tid;
L_P2:
  setp.ge.u64 %p0, %rd_c, %rd_D;
  @%p0 bra L_P2_END;
{ld_x}  @!%p_res bra L_P2_NR;
{ld_res}  add.f32 %fx, %fx, %ft0;
L_P2_NR:
{ld_gb}  sub.f32 %ft1, %fx, %f_mu;
  mul.f32 %ft1, %ft1, %f_rstd;
  fma.rn.f32 %fh, %ft1, %fg, %fb;
{_emit_sigmoid_f32("%fsig", "%fh")}  selp.f32 %ft1, %fx, %fh, %p_gated;
  mul.f32 %fy, %ft1, %fsig;
{_emit_abs_u32_update("%r_ramax", "%fy")}  @!%p_y bra L_P2_NY;
{st_y}L_P2_NY:
  not.pred %p_t0, %p_dyn;
  and.pred %p0, %p_fp8, %p_t0;
  @!%p0 bra L_P2_NEXT;
  mul.f32 %fq, %fy, %f_invsc;
{enc_static}  add.u64 %rd_t0, %rd_fp8r, %rd_c;
  st.global.u8 [%rd_t0], %r_b;
L_P2_NEXT:
  add.u64 %rd_c, %rd_c, 256;
  bra L_P2;
L_P2_END:

  or.pred %p0, %p_gamax, %p_rsc;
  or.pred %p0, %p0, %p_need_p3;
  @!%p0 bra L_NEXT_ROW;
{_emit_cta_reduce_max_u32("%r_ramax", "smem_amax")}  max.u32 %r_wamax, %r_wamax, %r_ramax;
  @!%p_dyn bra L_NEXT_ROW;
{_emit_row_scale_from_amax_u32("%f_qinv", "%f_rsc", "%r_ramax", "0f43E00000")}  and.pred %p0, %p_rsc, %p_own;
  @!%p0 bra L_P3_CHK;
  shl.b64 %rd_t0, %rd_row, 2;
  add.u64 %rd_t0, %rd_rsc, %rd_t0;
  st.global.f32 [%rd_t0], %f_rsc;
L_P3_CHK:
  @!%p_need_p3 bra L_NEXT_ROW;
  // Pass 3 (dynamic per-row FP8 quant for generic arbitrary D)
  cvt.u64.u32 %rd_c, %r_tid;
L_P3:
  setp.ge.u64 %p0, %rd_c, %rd_D;
  @%p0 bra L_NEXT_ROW;
{ld_x}  @!%p_res bra L_P3_NR;
{ld_res}  add.f32 %fx, %fx, %ft0;
L_P3_NR:
{ld_gb2}  sub.f32 %ft1, %fx, %f_mu;
  mul.f32 %ft1, %ft1, %f_rstd;
  fma.rn.f32 %fh, %ft1, %fg, %fb;
{_emit_sigmoid_f32("%fsig", "%fh")}  selp.f32 %ft1, %fx, %fh, %p_gated;
  mul.f32 %fy, %ft1, %fsig;
  mul.f32 %fq, %fy, %f_qinv;
{enc_dyn}  add.u64 %rd_t0, %rd_fp8r, %rd_c;
  st.global.u8 [%rd_t0], %r_b;
  add.u64 %rd_c, %rd_c, 256;
  bra L_P3;

L_NEXT_ROW:
  add.u64 %rd_row, %rd_row, %rd_step;
  bra L_ROW;

L_CTA_AMAX:
  @!%p_gamax bra L_DONE;
  @!%p_own bra L_DONE;
  red.global.max.u32 [%rd_gamax], %r_wamax;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_swish_ln_bwd_dx_generic_ptx(
    dt: str = "bf16",
    arch: str = "sm_80",
    abi: str = "plan",
) -> Tuple[str, str]:
    """Generic arbitrary-D SwishLN/RMSNorm backward dX (+ optional E5M2 quant & amax)."""
    if dt not in ("bf16", "f32"):
        raise ValueError(f"Unsupported dt={dt!r}")
    hdr = _hdr(arch)
    eb = 2 if dt == "bf16" else 4
    name = f"alien_swishln_bwd_dx_{dt}_generic_{arch}"
    params = _ptr_params(
        ["dy", "x_in", "gamma", "beta", "mean", "rstd", "dx_out", "dx_e5m2", "row_scale", "global_amax"],
        abi,
    ) + [
        ".param .s64 p_M",
        ".param .s64 p_D",
        ".param .f32 p_fp8_inv_scale",
        ".param .s32 p_mode",
        ".param .s32 p_wb_f32",
    ]
    ld_x = _emit_ld_elem("%fx", "%rd_xr", "%rd_c", dt)
    ld_dy = _emit_ld_elem("%fdy", "%rd_dyr", "%rd_c", dt)
    st_dx = _emit_st_elem("%fdx", "%rd_dxr", "%rd_c", dt)

    def _ld_gb(tag: str) -> str:
        return (
            f"  mov.f32 %fg, 0f3F800000;\n"
            f"  @!%p_gam bra L_{tag}_NG;\n"
            f"  @%p_wbf32 shl.b64 %rd_t0, %rd_c, 2; @%p_wbf32 add.u64 %rd_t0, %rd_gam, %rd_t0; @%p_wbf32 ld.global.f32 %fg, [%rd_t0];\n"
            f"  @!%p_wbf32 shl.b64 %rd_t0, %rd_c, 1; @!%p_wbf32 add.u64 %rd_t0, %rd_gam, %rd_t0;\n"
            f"  @!%p_wbf32 ld.global.u16 %h0, [%rd_t0]; @!%p_wbf32 cvt.u32.u16 %r_t0, %h0; @!%p_wbf32 shl.b32 %r_t0, %r_t0, 16; @!%p_wbf32 mov.b32 %fg, %r_t0;\n"
            f"L_{tag}_NG:\n"
            f"  mov.f32 %fb, 0f00000000;\n"
            f"  @!%p_bet bra L_{tag}_NB;\n"
            f"  @%p_wbf32 shl.b64 %rd_t0, %rd_c, 2; @%p_wbf32 add.u64 %rd_t0, %rd_bet, %rd_t0; @%p_wbf32 ld.global.f32 %fb, [%rd_t0];\n"
            f"  @!%p_wbf32 shl.b64 %rd_t0, %rd_c, 1; @!%p_wbf32 add.u64 %rd_t0, %rd_bet, %rd_t0;\n"
            f"  @!%p_wbf32 ld.global.u16 %h0, [%rd_t0]; @!%p_wbf32 cvt.u32.u16 %r_t0, %h0; @!%p_wbf32 shl.b32 %r_t0, %r_t0, 16; @!%p_wbf32 mov.b32 %fb, %r_t0;\n"
            f"L_{tag}_NB:\n"
        )

    dh_body = (
        "  sub.f32 %ft1, %fx, %f_mu;\n"
        "  mul.f32 %fxh, %ft1, %f_rstd;\n"
        "  fma.rn.f32 %fh, %fxh, %fg, %fb;\n"
        + _emit_sigmoid_f32("%fsig", "%fh")
        + "  sub.f32 %f1ms, 0f3F800000, %fsig;\n"
        + "  mul.f32 %f_dys, %fdy, %fsig;\n"
        + "  fma.rn.f32 %ft0, %fh, %f1ms, 0f3F800000; mul.f32 %f_dh0, %f_dys, %ft0;\n"
        + "  mul.f32 %ft1, %f_dys, %fx; mul.f32 %f_dh1, %ft1, %f1ms;\n"
        + "  selp.f32 %f_dh, %f_dh1, %f_dh0, %p_gated;\n"
        + "  selp.f32 %f_dxdir, %f_dys, 0f00000000, %p_gated;\n"
        + "  mul.f32 %f_dhg, %f_dh, %fg;\n"
    )
    enc_s = _emit_f32_to_fp8_scalar("%r_b", "%fq", "e5m2", arch, f"gb_{dt}_s")
    enc_d = _emit_f32_to_fp8_scalar("%r_b", "%fq", "e5m2", arch, f"gb_{dt}_d")

    sw_defs = _emit_sw_fp8_funcs() if arch == "sm_80" else ""
    ptx = f"""{hdr}{sw_defs}
.visible .entry {name}(
  {",".join(chr(10) + "  " + p for p in params)}
) {{
  .shared .align 16 .b8 smem_red[32];
  .shared .align 16 .b8 smem_amax[32];
  .reg .pred %p0, %p_t0, %p_gam, %p_bet, %p_mean, %p_dx, %p_fp8, %p_rsc, %p_gamax;
  .reg .pred %p_rms, %p_gated, %p_wbf32, %p_dyn, %p_own, %p_need_p3;
  .reg .b16 %h0;
  .reg .u32 %r_tid, %r_wid, %r_lane, %r_t0, %r_t1, %r_ramax, %r_wamax, %r_b;
  .reg .s32 %rs_mode, %rs_wbf32;
  .reg .s64 %rds_t;
  .reg .u64 %rd_dy, %rd_x, %rd_gam, %rd_bet, %rd_mean, %rd_rstd, %rd_dx, %rd_fp8, %rd_rsc, %rd_gamax;
  .reg .u64 %rd_M, %rd_D, %rd_row, %rd_step, %rd_c, %rd_xr, %rd_dyr, %rd_dxr, %rd_fp8r, %rd_t0;
  .reg .f32 %f_invsc, %f_qinv, %f_rsc, %f_invD, %f_mu, %f_rstd, %f_s1, %f_s2, %f_k1, %f_nk2;
  .reg .f32 %fx, %fdy, %fg, %fb, %fxh, %fh, %fsig, %f1ms, %f_dys, %f_dh0, %f_dh1, %f_dh, %f_dxdir, %f_dhg;
  .reg .f32 %fdx, %fq, %ft0, %ft1;

  ld.param.u64 %rd_dy, [p_dy];
  ld.param.u64 %rd_x, [p_x_in];
  ld.param.u64 %rd_gam, [p_gamma];
  ld.param.u64 %rd_bet, [p_beta];
  ld.param.u64 %rd_mean, [p_mean];
  ld.param.u64 %rd_rstd, [p_rstd];
  ld.param.u64 %rd_dx, [p_dx_out];
  ld.param.u64 %rd_fp8, [p_dx_e5m2];
  ld.param.u64 %rd_rsc, [p_row_scale];
  ld.param.u64 %rd_gamax, [p_global_amax];
{_ld_nonneg_i64("%rd_M", "p_M")}{_ld_nonneg_i64("%rd_D", "p_D")}  ld.param.f32 %f_invsc, [p_fp8_inv_scale];
  ld.param.s32 %rs_mode, [p_mode];
  ld.param.s32 %rs_wbf32, [p_wb_f32];

  setp.eq.u64 %p0, %rd_M, 0;
  @%p0 bra L_DONE;
  setp.eq.u64 %p0, %rd_D, 0;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  shr.u32 %r_wid, %r_tid, 5;
  and.b32 %r_lane, %r_tid, 31;
  setp.eq.u32 %p_own, %r_tid, 0;
  setp.ne.u64 %p_gam, %rd_gam, 0;
  setp.ne.u64 %p_bet, %rd_bet, 0;
  setp.ne.u64 %p_mean, %rd_mean, 0;
  setp.ne.u64 %p_dx, %rd_dx, 0;
  setp.ne.u64 %p_fp8, %rd_fp8, 0;
  setp.ne.u64 %p_rsc, %rd_rsc, 0;
  setp.ne.u64 %p_gamax, %rd_gamax, 0;
  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_gated, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_rms, %r_t0, 0;
  setp.ne.u32 %p_wbf32, %rs_wbf32, 0;
  setp.le.f32 %p_dyn, %f_invsc, 0f00000000;
  and.pred %p_need_p3, %p_fp8, %p_dyn;

  cvt.rn.f32.u64 %ft0, %rd_D;
  rcp.rn.f32 %f_invD, %ft0;
  mov.u32 %r_wamax, 0;
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_row, %r_t0;
  mov.u32 %r_t0, %nctaid.x; cvt.u64.u32 %rd_step, %r_t0;

L_ROW:
  setp.ge.u64 %p0, %rd_row, %rd_M;
  @%p0 bra L_CTA_AMAX;
  shl.b64 %rd_t0, %rd_row, 2;
  mov.f32 %f_mu, 0f00000000;
  not.pred %p_t0, %p_rms;
  and.pred %p0, %p_mean, %p_t0;
  @%p0 add.u64 %rd_c, %rd_mean, %rd_t0;
  @%p0 ld.global.f32 %f_mu, [%rd_c];
  add.u64 %rd_c, %rd_rstd, %rd_t0;
  ld.global.f32 %f_rstd, [%rd_c];

  mul.lo.u64 %rd_t0, %rd_row, %rd_D;
  mul.lo.u64 %rd_c, %rd_t0, {eb};
  add.u64 %rd_xr, %rd_x, %rd_c;
  add.u64 %rd_dyr, %rd_dy, %rd_c;
  add.u64 %rd_dxr, %rd_dx, %rd_c;
  add.u64 %rd_fp8r, %rd_fp8, %rd_t0;

  // Pass 1: accumulate s1 = sum(dh_g) and s2 = sum(dh_g * xhat)
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_P1:
  setp.ge.u64 %p0, %rd_c, %rd_D;
  @%p0 bra L_P1_END;
{ld_x}{ld_dy}{_ld_gb("B1")}{dh_body}  add.f32 %f_s1, %f_s1, %f_dhg;
  fma.rn.f32 %f_s2, %f_dhg, %fxh, %f_s2;
  add.u64 %rd_c, %rd_c, 256;
  bra L_P1;
L_P1_END:
  mov.f32 %f_k1, 0f00000000;
  @%p_rms bra L_SC1;
{_emit_cta_reduce_sum("%f_s1", "smem_red")}  mul.f32 %f_k1, %f_s1, %f_invD;
  mul.f32 %f_k1, %f_k1, %f_rstd;
L_SC1:
{_emit_cta_reduce_sum("%f_s2", "smem_red")}  mul.f32 %f_nk2, %f_s2, %f_invD;
  mul.f32 %f_nk2, %f_nk2, %f_rstd;
  neg.f32 %f_nk2, %f_nk2;

  // Pass 2: compute dx, write dx_out, track row_amax, static E5M2 quant
  mov.u32 %r_ramax, 0;
  cvt.u64.u32 %rd_c, %r_tid;
L_P2:
  setp.ge.u64 %p0, %rd_c, %rd_D;
  @%p0 bra L_P2_END;
{ld_x}{ld_dy}{_ld_gb("B2")}{dh_body}  fma.rn.f32 %fdx, %f_dhg, %f_rstd, %f_dxdir;
  sub.f32 %fdx, %fdx, %f_k1;
  fma.rn.f32 %fdx, %f_nk2, %fxh, %fdx;
{_emit_abs_u32_update("%r_ramax", "%fdx")}  @!%p_dx bra L_P2_NDX;
{st_dx}L_P2_NDX:
  not.pred %p_t0, %p_dyn;
  and.pred %p0, %p_fp8, %p_t0;
  @!%p0 bra L_P2_NEXT;
  mul.f32 %fq, %fdx, %f_invsc;
{enc_s}  add.u64 %rd_t0, %rd_fp8r, %rd_c;
  st.global.u8 [%rd_t0], %r_b;
L_P2_NEXT:
  add.u64 %rd_c, %rd_c, 256;
  bra L_P2;
L_P2_END:

  or.pred %p0, %p_gamax, %p_rsc;
  or.pred %p0, %p0, %p_need_p3;
  @!%p0 bra L_NEXT_ROW;
{_emit_cta_reduce_max_u32("%r_ramax", "smem_amax")}  max.u32 %r_wamax, %r_wamax, %r_ramax;
  @!%p_dyn bra L_NEXT_ROW;
{_emit_row_scale_from_amax_u32("%f_qinv", "%f_rsc", "%r_ramax", "0f47600000")}  and.pred %p0, %p_rsc, %p_own;
  @!%p0 bra L_P3_CHK;
  shl.b64 %rd_t0, %rd_row, 2;
  add.u64 %rd_t0, %rd_rsc, %rd_t0;
  st.global.f32 [%rd_t0], %f_rsc;
L_P3_CHK:
  @!%p_need_p3 bra L_NEXT_ROW;
  cvt.u64.u32 %rd_c, %r_tid;
L_P3:
  setp.ge.u64 %p0, %rd_c, %rd_D;
  @%p0 bra L_NEXT_ROW;
{ld_x}{ld_dy}{_ld_gb("B3")}{dh_body}  fma.rn.f32 %fdx, %f_dhg, %f_rstd, %f_dxdir;
  sub.f32 %fdx, %fdx, %f_k1;
  fma.rn.f32 %fdx, %f_nk2, %fxh, %fdx;
  mul.f32 %fq, %fdx, %f_qinv;
{enc_d}  add.u64 %rd_t0, %rd_fp8r, %rd_c;
  st.global.u8 [%rd_t0], %r_b;
  add.u64 %rd_c, %rd_c, 256;
  bra L_P3;

L_NEXT_ROW:
  add.u64 %rd_row, %rd_row, %rd_step;
  bra L_ROW;

L_CTA_AMAX:
  @!%p_gamax bra L_DONE;
  @!%p_own bra L_DONE;
  red.global.max.u32 [%rd_gamax], %r_wamax;
L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# 4. Deterministic Zero-Atomic 2-Stage Backward dGamma / dBeta (FP32 accum)
# ---------------------------------------------------------------------------


def emit_swish_ln_bwd_dwdb_s1_ptx(dt: str = "bf16", abi: str = "plan") -> Tuple[str, str]:
    """Stage 1 deterministic partial reduction of dgamma & dbeta over row chunks.

    Launch: gx = ceil(D / 32), gy = num_row_tiles (e.g. min(ceil(M / 32), 64)), bx = 128.
    32 contiguous columns x 4 warps along rows -> 100% coalesced reads, zero global atomics.
    Writes FP32 partials `part_dg[gy, D]` and `part_db[gy, D]`.
    """
    if dt not in ("bf16", "f32"):
        raise ValueError(f"Unsupported dt={dt!r}")
    name = f"alien_swishln_bwd_dwdb_s1_{dt}_sm_80"
    params = _ptr_params(["dy", "x_in", "gamma", "beta", "mean", "rstd", "part_dg", "part_db"], abi) + [
        ".param .s64 p_M",
        ".param .s64 p_D",
        ".param .s32 p_mode",
        ".param .s32 p_wb_f32",
    ]
    ld_x = _emit_ld_elem("%fx", "%rd_x", "%rd_idx", dt)
    ld_dy = _emit_ld_elem("%fdy", "%rd_dy", "%rd_idx", dt)

    ptx = f"""{PTX_HEADER_SM80}
.visible .entry {name}(
  {",".join(chr(10) + "  " + p for p in params)}
) {{
  .shared .align 16 .b8 smem_dg[512];  // 4 warps x 32 cols x 4B
  .shared .align 16 .b8 smem_db[512];
  .reg .pred %p0, %p_t0, %p_gam, %p_bet, %p_mean, %p_pdg, %p_pdb, %p_rms, %p_gated, %p_wbf32, %p_colok;
  .reg .b16 %h0;
  .reg .u32 %r_tid, %r_lane, %r_wid, %r_by, %r_ny, %r_t0, %r_t1;
  .reg .s32 %rs_mode, %rs_wbf32;
  .reg .s64 %rds_t;
  .reg .u64 %rd_dy, %rd_x, %rd_gam, %rd_bet, %rd_mean, %rd_rstd, %rd_pdg, %rd_pdb;
  .reg .u64 %rd_M, %rd_D, %rd_col, %rd_r0, %rd_r1, %rd_r, %rd_idx, %rd_t0, %rd_chunk;
  .reg .f32 %fg, %fb, %fx, %fdy, %f_mu, %f_rstd, %fxh, %fh, %fsig, %f1ms;
  .reg .f32 %f_dys, %f_dh0, %f_dh1, %f_dh, %f_adg, %f_adb, %ft0, %ft1;

  ld.param.u64 %rd_dy, [p_dy];
  ld.param.u64 %rd_x, [p_x_in];
  ld.param.u64 %rd_gam, [p_gamma];
  ld.param.u64 %rd_bet, [p_beta];
  ld.param.u64 %rd_mean, [p_mean];
  ld.param.u64 %rd_rstd, [p_rstd];
  ld.param.u64 %rd_pdg, [p_part_dg];
  ld.param.u64 %rd_pdb, [p_part_db];
{_ld_nonneg_i64("%rd_M", "p_M")}{_ld_nonneg_i64("%rd_D", "p_D")}  ld.param.s32 %rs_mode, [p_mode];
  ld.param.s32 %rs_wbf32, [p_wb_f32];

  setp.eq.u64 %p0, %rd_D, 0;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.u32 %r_wid, %r_tid, 5;
  mov.u32 %r_t0, %ctaid.x; shl.b32 %r_t0, %r_t0, 5; add.u32 %r_t0, %r_t0, %r_lane;
  cvt.u64.u32 %rd_col, %r_t0;
  setp.lt.u64 %p_colok, %rd_col, %rd_D;

  setp.ne.u64 %p_gam, %rd_gam, 0;
  setp.ne.u64 %p_bet, %rd_bet, 0;
  setp.ne.u64 %p_mean, %rd_mean, 0;
  setp.ne.u64 %p_pdg, %rd_pdg, 0;
  setp.ne.u64 %p_pdb, %rd_pdb, 0;
  and.b32 %r_t0, %rs_mode, 1; setp.ne.u32 %p_gated, %r_t0, 0;
  and.b32 %r_t0, %rs_mode, 2; setp.ne.u32 %p_rms, %r_t0, 0;
  setp.ne.u32 %p_wbf32, %rs_wbf32, 0;

  mov.f32 %fg, 0f3F800000;
  mov.f32 %fb, 0f00000000;
  @!%p_colok bra L_GB_DONE;
  @!%p_gam bra L_NO_G;
  @%p_wbf32 shl.b64 %rd_t0, %rd_col, 2; @%p_wbf32 add.u64 %rd_t0, %rd_gam, %rd_t0; @%p_wbf32 ld.global.f32 %fg, [%rd_t0];
  @!%p_wbf32 shl.b64 %rd_t0, %rd_col, 1; @!%p_wbf32 add.u64 %rd_t0, %rd_gam, %rd_t0;
  @!%p_wbf32 ld.global.u16 %h0, [%rd_t0]; @!%p_wbf32 cvt.u32.u16 %r_t0, %h0; @!%p_wbf32 shl.b32 %r_t0, %r_t0, 16; @!%p_wbf32 mov.b32 %fg, %r_t0;
L_NO_G:
  @!%p_bet bra L_GB_DONE;
  @%p_wbf32 shl.b64 %rd_t0, %rd_col, 2; @%p_wbf32 add.u64 %rd_t0, %rd_bet, %rd_t0; @%p_wbf32 ld.global.f32 %fb, [%rd_t0];
  @!%p_wbf32 shl.b64 %rd_t0, %rd_col, 1; @!%p_wbf32 add.u64 %rd_t0, %rd_bet, %rd_t0;
  @!%p_wbf32 ld.global.u16 %h0, [%rd_t0]; @!%p_wbf32 cvt.u32.u16 %r_t0, %h0; @!%p_wbf32 shl.b32 %r_t0, %r_t0, 16; @!%p_wbf32 mov.b32 %fb, %r_t0;
L_GB_DONE:

  mov.u32 %r_by, %ctaid.y;
  mov.u32 %r_ny, %nctaid.y;
  cvt.u64.u32 %rd_t0, %r_ny;
  add.u64 %rd_chunk, %rd_M, %rd_t0;
  sub.u64 %rd_chunk, %rd_chunk, 1;
  div.u64 %rd_chunk, %rd_chunk, %rd_t0;
  cvt.u64.u32 %rd_t0, %r_by;
  mul.lo.u64 %rd_r0, %rd_t0, %rd_chunk;
  add.u64 %rd_r1, %rd_r0, %rd_chunk;
  min.u64 %rd_r1, %rd_r1, %rd_M;

  mov.f32 %f_adg, 0f00000000;
  mov.f32 %f_adb, 0f00000000;
  @!%p_colok bra L_RED;
  cvt.u64.u32 %rd_t0, %r_wid;
  add.u64 %rd_r, %rd_r0, %rd_t0;
L_RLOOP:
  setp.ge.u64 %p0, %rd_r, %rd_r1;
  @%p0 bra L_RED;
  shl.b64 %rd_t0, %rd_r, 2;
  mov.f32 %f_mu, 0f00000000;
  not.pred %p_t0, %p_rms;
  and.pred %p0, %p_mean, %p_t0;
  @%p0 add.u64 %rd_idx, %rd_mean, %rd_t0;
  @%p0 ld.global.f32 %f_mu, [%rd_idx];
  add.u64 %rd_idx, %rd_rstd, %rd_t0;
  ld.global.f32 %f_rstd, [%rd_idx];
  mad.lo.u64 %rd_idx, %rd_r, %rd_D, %rd_col;
{ld_x}{ld_dy}  sub.f32 %ft1, %fx, %f_mu;
  mul.f32 %fxh, %ft1, %f_rstd;
  fma.rn.f32 %fh, %fxh, %fg, %fb;
{_emit_sigmoid_f32("%fsig", "%fh")}  sub.f32 %f1ms, 0f3F800000, %fsig;
  mul.f32 %f_dys, %fdy, %fsig;
  fma.rn.f32 %ft0, %fh, %f1ms, 0f3F800000; mul.f32 %f_dh0, %f_dys, %ft0;
  mul.f32 %ft1, %f_dys, %fx; mul.f32 %f_dh1, %ft1, %f1ms;
  selp.f32 %f_dh, %f_dh1, %f_dh0, %p_gated;
  fma.rn.f32 %f_adg, %f_dh, %fxh, %f_adg;
  add.f32 %f_adb, %f_adb, %f_dh;
  add.u64 %rd_r, %rd_r, 4;
  bra L_RLOOP;

L_RED:
  shl.b32 %r_t0, %r_tid, 2;
  mov.u32 %r_t1, smem_dg; add.u32 %r_t1, %r_t1, %r_t0; st.shared.f32 [%r_t1], %f_adg;
  mov.u32 %r_t1, smem_db; add.u32 %r_t1, %r_t1, %r_t0; st.shared.f32 [%r_t1], %f_adb;
  bar.sync 0;
  setp.ne.u32 %p0, %r_wid, 0;
  @%p0 bra L_DONE;
  @!%p_colok bra L_DONE;
  shl.b32 %r_t0, %r_lane, 2;
  mov.u32 %r_t1, smem_dg; add.u32 %r_t1, %r_t1, %r_t0;
  ld.shared.f32 %f_adg, [%r_t1];
  ld.shared.f32 %ft0, [%r_t1+128]; add.f32 %f_adg, %f_adg, %ft0;
  ld.shared.f32 %ft0, [%r_t1+256]; add.f32 %f_adg, %f_adg, %ft0;
  ld.shared.f32 %ft0, [%r_t1+384]; add.f32 %f_adg, %f_adg, %ft0;
  mov.u32 %r_t1, smem_db; add.u32 %r_t1, %r_t1, %r_t0;
  ld.shared.f32 %f_adb, [%r_t1];
  ld.shared.f32 %ft0, [%r_t1+128]; add.f32 %f_adb, %f_adb, %ft0;
  ld.shared.f32 %ft0, [%r_t1+256]; add.f32 %f_adb, %f_adb, %ft0;
  ld.shared.f32 %ft0, [%r_t1+384]; add.f32 %f_adb, %f_adb, %ft0;

  cvt.u64.u32 %rd_t0, %r_by;
  mad.lo.u64 %rd_idx, %rd_t0, %rd_D, %rd_col;
  shl.b64 %rd_idx, %rd_idx, 2;
  @%p_pdg add.u64 %rd_t0, %rd_pdg, %rd_idx;
  @%p_pdg st.global.f32 [%rd_t0], %f_adg;
  @%p_pdb add.u64 %rd_t0, %rd_pdb, %rd_idx;
  @%p_pdb st.global.f32 [%rd_t0], %f_adb;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_swish_ln_bwd_dwdb_s2_ptx(out_dt: str = "f32", abi: str = "plan") -> Tuple[str, str]:
    """Stage 2 deterministic final reduction: sums `part_dg[0..tiles-1, c]` -> `dgamma[c]` & `dbeta[c]`."""
    if out_dt not in ("f32", "bf16"):
        raise ValueError(f"Unsupported out_dt={out_dt!r}")
    name = f"alien_swishln_bwd_dwdb_s2_{out_dt}_sm_80"
    params = _ptr_params(["part_dg", "part_db", "dgamma", "dbeta"], abi) + [
        ".param .s64 p_D",
        ".param .s64 p_tiles",
    ]
    st_dg = _emit_st_elem("%f_dg", "%rd_dg", "%rd_col", out_dt)
    st_db = _emit_st_elem("%f_db", "%rd_db", "%rd_col", out_dt)
    ptx = f"""{PTX_HEADER_SM80}
.visible .entry {name}(
  {",".join(chr(10) + "  " + p for p in params)}
) {{
  .reg .pred %p0, %p_dg, %p_db;
  .reg .b16 %h0;
  .reg .u32 %r_t0;
  .reg .s64 %rds_t;
  .reg .u64 %rd_pdg, %rd_pdb, %rd_dg, %rd_db, %rd_D, %rd_tiles, %rd_col, %rd_t, %rd_idx, %rd_t0;
  .reg .f32 %f_dg, %f_db, %ft0;

  ld.param.u64 %rd_pdg, [p_part_dg];
  ld.param.u64 %rd_pdb, [p_part_db];
  ld.param.u64 %rd_dg, [p_dgamma];
  ld.param.u64 %rd_db, [p_dbeta];
{_ld_nonneg_i64("%rd_D", "p_D")}{_ld_nonneg_i64("%rd_tiles", "p_tiles")}
  mov.u32 %r_t0, %ctaid.x; cvt.u64.u32 %rd_col, %r_t0;
  mul.lo.u64 %rd_col, %rd_col, 256;
  mov.u32 %r_t0, %tid.x; cvt.u64.u32 %rd_t0, %r_t0;
  add.u64 %rd_col, %rd_col, %rd_t0;
  setp.ge.u64 %p0, %rd_col, %rd_D;
  @%p0 bra L_DONE;

  setp.ne.u64 %p_dg, %rd_dg, 0;
  setp.ne.u64 %p_db, %rd_db, 0;
  mov.f32 %f_dg, 0f00000000;
  mov.f32 %f_db, 0f00000000;
  mov.u64 %rd_t, 0;
L_T:
  setp.ge.u64 %p0, %rd_t, %rd_tiles;
  @%p0 bra L_ST;
  mad.lo.u64 %rd_idx, %rd_t, %rd_D, %rd_col;
  shl.b64 %rd_idx, %rd_idx, 2;
  @%p_dg add.u64 %rd_t0, %rd_pdg, %rd_idx;
  @%p_dg ld.global.f32 %ft0, [%rd_t0];
  @%p_dg add.f32 %f_dg, %f_dg, %ft0;
  @%p_db add.u64 %rd_t0, %rd_pdb, %rd_idx;
  @%p_db ld.global.f32 %ft0, [%rd_t0];
  @%p_db add.f32 %f_db, %f_db, %ft0;
  add.u64 %rd_t, %rd_t, 1;
  bra L_T;

L_ST:
  @!%p_dg bra L_ST_B;
{st_dg}L_ST_B:
  @!%p_db bra L_DONE;
{st_db}L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# 5. Grid helpers & Zero-Python C11 Header Generator (ext/ml/rt_cuda_swish_ln.h)
# ---------------------------------------------------------------------------


def swish_ln_grid(M: int, width: int | None = None) -> Tuple[int, int]:
    """Returns (gx, bx=256) for fast or generic SwishLN fwd / bwd_dx."""
    if M <= 0:
        return (1, 256)
    if width in (256, 384, 512, 1024):
        return (min((M + 7) // 8, 65535), 256)
    return (min(M, 65535), 256)


def _strip_ptx_header(ptx: str) -> str:
    """Strips .version/.target/.address_size and duplicate .func _sw_f32_to_* blocks when bundling."""
    out = []
    skip_fn = False
    for ln in ptx.splitlines():
        s = ln.strip()
        if s.startswith(".version ") or s.startswith(".target ") or s.startswith(".address_size "):
            continue
        if s.startswith(".func (.reg .u32 dst) _sw_f32_to_"):
            skip_fn = True
            continue
        if skip_fn:
            if s == "}":
                skip_fn = False
            continue
        out.append(ln)
    return "\n".join(out)


def _c_string_array(sym: str, text: str) -> str:
    lines = [f"static const char {sym}[] ="]
    for ln in text.splitlines():
        esc = ln.replace("\\", "\\\\").replace('"', '\\"')
        lines.append(f'    "{esc}\\n"')
    lines[-1] += ";"
    return "\n".join(lines)


def generate_rt_cuda_swish_ln_h() -> str:
    """Generates self-contained zero-Python C11 header ext/ml/rt_cuda_swish_ln.h."""
    sm80_bodies: List[str] = []
    sm89_bodies: List[str] = []

    for w in FAST_WIDTHS:
        _, p80 = emit_swish_ln_fwd_fast_ptx(w, "sm_80", "raw")
        _, p89 = emit_swish_ln_fwd_fast_ptx(w, "sm_89", "raw")
        sm80_bodies.append(_strip_ptx_header(p80))
        sm89_bodies.append(_strip_ptx_header(p89))

        _, b80 = emit_swish_ln_bwd_dx_fast_ptx(w, "sm_80", "raw")
        _, b89 = emit_swish_ln_bwd_dx_fast_ptx(w, "sm_89", "raw")
        sm80_bodies.append(_strip_ptx_header(b80))
        sm89_bodies.append(_strip_ptx_header(b89))

    for dt in ("bf16", "f32"):
        _, p80 = emit_swish_ln_fwd_generic_ptx(dt, "sm_80", "raw")
        _, p89 = emit_swish_ln_fwd_generic_ptx(dt, "sm_89", "raw")
        sm80_bodies.append(_strip_ptx_header(p80))
        sm89_bodies.append(_strip_ptx_header(p89))

        _, b80 = emit_swish_ln_bwd_dx_generic_ptx(dt, "sm_80", "raw")
        _, b89 = emit_swish_ln_bwd_dx_generic_ptx(dt, "sm_89", "raw")
        sm80_bodies.append(_strip_ptx_header(b80))
        sm89_bodies.append(_strip_ptx_header(b89))

        _, s1 = emit_swish_ln_bwd_dwdb_s1_ptx(dt, "raw")
        sm80_bodies.append(_strip_ptx_header(s1))

    for odt in ("f32", "bf16"):
        _, s2 = emit_swish_ln_bwd_dwdb_s2_ptx(odt, "raw")
        sm80_bodies.append(_strip_ptx_header(s2))

    ptx_sm80 = PTX_HEADER_SM80 + _emit_sw_fp8_funcs() + "\n".join(sm80_bodies) + "\n"
    ptx_sm89 = PTX_HEADER_SM89 + "\n".join(sm89_bodies) + "\n"

    arr_sm80 = _c_string_array("RT_CUDA_SWISH_LN_SM80_PTX", ptx_sm80)
    arr_sm89 = _c_string_array("RT_CUDA_SWISH_LN_SM89_PTX", ptx_sm89)

    return f"""/* AUTO-GENERATED by tools/py/alien_torch_backend/ptx_swish_ln.py -- DO NOT EDIT BY HAND.
 *
 * Self-contained zero-Python C11 CUDA Driver runtime for:
 *   - Fused SwishLN / SiLU-LayerNorm / SwishRMSNorm Forward & Deterministic Backward
 *   - Optional residual add, optional BF16/F32 outputs, optional fused FP8 E4M3/E5M2 quantization
 *     (static/delayed scaling with CTA-reduced global amax, or single-pass dynamic per-row scaling)
 *   - Register-resident single-pass BF16 fast paths for D in {{256, 384, 512, 1024, 2048, 4096}}
 *     + arbitrary-D / unaligned-pointer generic paths for BF16 & F32
 *   - Auto-dispatches native HW FP8 cvt (sm_89/sm_90/sm_100) vs bit-exact SW OFP8 (sm_80)
 *   - 100% static CUDA-Graph-capturable launches, 0 spills / 0 stack across sm_80/sm_89/sm_90.
 */
#ifndef ALIEN_ML_RT_CUDA_SWISH_LN_H
#define ALIEN_ML_RT_CUDA_SWISH_LN_H

#ifndef ALIEN_ML_RT_COMMON_H
#include "rt_common.h"
#endif

#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#ifndef RT_SWISHLN_CUDA_EINVAL
#define RT_SWISHLN_CUDA_EINVAL ((CUresult)1)
#endif

typedef enum {{
    RT_SWISHLN_SILU_LN   = 0, /* y = SiLU(LayerNorm(x + res))            */
    RT_SWISHLN_GATED_LN  = 1, /* y = (x + res) * sigmoid(LayerNorm(x+r)) */
    RT_SWISHLN_SILU_RMS  = 2, /* y = SiLU(RMSNorm(x + res))              */
    RT_SWISHLN_GATED_RMS = 3  /* y = (x + res) * sigmoid(RMSNorm(x+r))   */
}} RtSwishLnMode;

typedef struct {{
    CUmodule mod_sm80;
    CUmodule mod_sm89;
    int cc_major;
    int cc_minor;
    bool has_sm89;
    bool initialized;
    /* Fast BF16 single-pass [0=256, 1=384, 2=512, 3=1024, 4=2048, 5=4096] */
    CUfunction fn_fwd_bf16_fast[6];
    CUfunction fn_bwd_dx_bf16_fast[6];
    /* Generic arbitrary-D [0=bf16, 1=f32] */
    CUfunction fn_fwd_gen[2];
    CUfunction fn_bwd_dx_gen[2];
    /* Deterministic 2-stage dwdb [0=bf16, 1=f32] */
    CUfunction fn_bwd_dwdb_s1[2];
    CUfunction fn_bwd_dwdb_s2[2]; /* [0=f32 out, 1=bf16 out] */
}} RtSwishLnState;

{arr_sm80}

{arr_sm89}

static inline int rt_cuda_swish_ln_fast_idx(int64_t D) {{
    switch (D) {{
        case 256:  return 0;
        case 384:  return 1;
        case 512:  return 2;
        case 1024: return 3;
        case 2048: return 4;
        case 4096: return 5;
        default:   return -1;
    }}
}}

static inline void rt_cuda_swish_ln_free(RtState *st, RtSwishLnState *ss) {{
    if (!ss) return;
    if (st && st->cu.cuModuleUnload) {{
        if (ss->mod_sm89) st->cu.cuModuleUnload(ss->mod_sm89);
        if (ss->mod_sm80) st->cu.cuModuleUnload(ss->mod_sm80);
    }}
    memset(ss, 0, sizeof(*ss));
}}

/* Initialize once BEFORE CGRAPH_BEGIN (cuModuleLoadDataEx is disallowed during capture). */
static inline bool rt_cuda_swish_ln_init(RtState *st, RtSwishLnState *ss, char *errbuf, size_t errsz) {{
    if (!st || !ss || !st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: CUDA driver not initialized");
        return false;
    }}
    if (st->cu.is_capturing) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: call init before CGRAPH_BEGIN");
        return false;
    }}
    memset(ss, 0, sizeof(*ss));
    int maj = 8, min_cc = 0;
    if (st->cu.cuDeviceGetAttribute) {{
        (void)st->cu.cuDeviceGetAttribute(&maj, 75 /* COMPUTE_CAPABILITY_MAJOR */, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&min_cc, 76 /* COMPUTE_CAPABILITY_MINOR */, st->cu.dev);
    }}
    ss->cc_major = maj;
    ss->cc_minor = min_cc;
    ss->has_sm89 = (maj > 8) || (maj == 8 && min_cc >= 9);

    CUresult r = st->cu.cuModuleLoadDataEx(&ss->mod_sm80, RT_CUDA_SWISH_LN_SM80_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: sm_80 module load failed (%d)", (int)r);
        rt_cuda_swish_ln_free(st, ss);
        return false;
    }}
    if (ss->has_sm89) {{
        r = st->cu.cuModuleLoadDataEx(&ss->mod_sm89, RT_CUDA_SWISH_LN_SM89_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {{
            ss->mod_sm89 = NULL;
            ss->has_sm89 = false;
        }}
    }}

    CUmodule m80 = ss->mod_sm80;
    CUmodule mfp = ss->has_sm89 ? ss->mod_sm89 : ss->mod_sm80;
    const char *fp_s = ss->has_sm89 ? "sm_89" : "sm_80";
    bool ok = true;
    char kname[128];

    static const int widths[6] = {{256, 384, 512, 1024, 2048, 4096}};
    for (int i = 0; i < 6; ++i) {{
        snprintf(kname, sizeof(kname), "alien_swishln_fwd_bf16_d%d_%s", widths[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_fwd_bf16_fast[i], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_swishln_bwd_dx_bf16_d%d_%s", widths[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dx_bf16_fast[i], mfp, kname) == CUDA_SUCCESS);
    }}
    static const char *dts[2] = {{"bf16", "f32"}};
    for (int i = 0; i < 2; ++i) {{
        snprintf(kname, sizeof(kname), "alien_swishln_fwd_%s_generic_%s", dts[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_fwd_gen[i], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_swishln_bwd_dx_%s_generic_%s", dts[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dx_gen[i], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_swishln_bwd_dwdb_s1_%s_sm_80", dts[i]);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dwdb_s1[i], m80, kname) == CUDA_SUCCESS);
    }}
    ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dwdb_s2[0], m80, "alien_swishln_bwd_dwdb_s2_f32_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dwdb_s2[1], m80, "alien_swishln_bwd_dwdb_s2_bf16_sm_80") == CUDA_SUCCESS);

    if (!ok) {{
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: missing kernel symbol");
        rt_cuda_swish_ln_free(st, ss);
        return false;
    }}
    ss->initialized = true;
    return true;
}}

/* Fused SwishLN / RMSNorm Forward (+ optional residual, BF16/F32 out, FP8 E4M3 quant + amax).
 * - If fp8_inv_scale > 0.0f: static/delayed scaling using fp8_inv_scale.
 * - If fp8_inv_scale <= 0.0f: dynamic per-row scaling (writes scale_r to row_scale_f32 if non-zero).
 * - Caller must zero global_amax_u32 (uint32_t) before launch if non-zero.
 */
static inline CUresult rt_cuda_swish_ln_fwd(
    RtState *st, const RtSwishLnState *ss, bool is_f32, bool wb_is_f32,
    CUdeviceptr x, CUdeviceptr res_or_zero, CUdeviceptr gamma_or_zero, CUdeviceptr beta_or_zero,
    CUdeviceptr res_out_or_zero, CUdeviceptr y_out_or_zero, CUdeviceptr y_fp8_or_zero,
    CUdeviceptr mean_f32_or_zero, CUdeviceptr rstd_f32_or_zero,
    CUdeviceptr row_scale_f32_or_zero, CUdeviceptr global_amax_u32_or_zero,
    int64_t M, int64_t D, float eps, float fp8_inv_scale, RtSwishLnMode mode
) {{
    if (!st || !ss || !ss->initialized || !x || D < 0 || M < 0 || !(eps > 0.0f) || !isfinite(eps) ||
        !isfinite(fp8_inv_scale) || fp8_inv_scale < 0.0f || (unsigned)mode > 3u)
        return RT_SWISHLN_CUDA_EINVAL;
    /* Natural element alignment validation to prevent sticky CUDA_ERROR_MISALIGNED_ADDRESS. */
    uint64_t data_al = is_f32 ? 3ULL : 1ULL;
    uint64_t wb_al = wb_is_f32 ? 3ULL : 1ULL;
    if ((((uint64_t)x | (uint64_t)res_or_zero | (uint64_t)res_out_or_zero | (uint64_t)y_out_or_zero) & data_al) != 0ULL ||
        (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_al) != 0ULL ||
        (((uint64_t)mean_f32_or_zero | (uint64_t)rstd_f32_or_zero | (uint64_t)row_scale_f32_or_zero | (uint64_t)global_amax_u32_or_zero) & 3ULL) != 0ULL)
        return RT_SWISHLN_CUDA_EINVAL;
    if (M == 0 || D == 0) return CUDA_SUCCESS;

    int32_t m_i32 = (int32_t)mode;
    int32_t wb_i32 = wb_is_f32 ? 1 : 0;
    int fi = is_f32 ? -1 : rt_cuda_swish_ln_fast_idx(D);
    if (fi >= 0) {{
        uint64_t align_mask = (D == 384) ? 7ULL : 15ULL;
        uint64_t wb_mask = wb_is_f32 ? 15ULL : 7ULL;
        uint64_t fp8_mask = (D == 384) ? 3ULL : 7ULL;
        bool aligned =
            (((uint64_t)x | (uint64_t)res_or_zero | (uint64_t)res_out_or_zero | (uint64_t)y_out_or_zero) & align_mask) == 0ULL &&
            (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_mask) == 0ULL &&
            (((uint64_t)y_fp8_or_zero) & fp8_mask) == 0ULL;
        if (aligned) {{
            int64_t g64 = (D <= 1024) ? ((M / 8) + ((M % 8) != 0)) : M;
            unsigned int gx = (g64 > 65535LL) ? 65535u : (g64 < 1LL ? 1u : (unsigned int)g64);
            void *args[] = {{
                &x, &res_or_zero, &gamma_or_zero, &beta_or_zero, &res_out_or_zero,
                &y_out_or_zero, &y_fp8_or_zero, &mean_f32_or_zero, &rstd_f32_or_zero,
                &row_scale_f32_or_zero, &global_amax_u32_or_zero,
                &M, &eps, &fp8_inv_scale, &m_i32, &wb_i32
            }};
            return st->cu.cuLaunchKernel(ss->fn_fwd_bf16_fast[fi], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
        }}
    }}
    unsigned int gx = (M > 65535LL) ? 65535u : (unsigned int)M;
    void *args[] = {{
        &x, &res_or_zero, &gamma_or_zero, &beta_or_zero, &res_out_or_zero,
        &y_out_or_zero, &y_fp8_or_zero, &mean_f32_or_zero, &rstd_f32_or_zero,
        &row_scale_f32_or_zero, &global_amax_u32_or_zero,
        &M, &D, &eps, &fp8_inv_scale, &m_i32, &wb_i32
    }};
    return st->cu.cuLaunchKernel(ss->fn_fwd_gen[is_f32 ? 1 : 0], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

/* Fused SwishLN / RMSNorm Backward dX (+ optional fused E5M2 grad quant & amax). */
static inline CUresult rt_cuda_swish_ln_bwd_dx(
    RtState *st, const RtSwishLnState *ss, bool is_f32, bool wb_is_f32,
    CUdeviceptr dy, CUdeviceptr x_in, CUdeviceptr gamma_or_zero, CUdeviceptr beta_or_zero,
    CUdeviceptr mean_f32_or_zero, CUdeviceptr rstd_f32,
    CUdeviceptr dx_out_or_zero, CUdeviceptr dx_e5m2_or_zero,
    CUdeviceptr row_scale_f32_or_zero, CUdeviceptr global_amax_u32_or_zero,
    int64_t M, int64_t D, float fp8_inv_scale, RtSwishLnMode mode
) {{
    if (!st || !ss || !ss->initialized || !dy || !x_in || !rstd_f32 || D < 0 || M < 0 ||
        !isfinite(fp8_inv_scale) || fp8_inv_scale < 0.0f || (unsigned)mode > 3u || (((int)mode & 2) == 0 && !mean_f32_or_zero))
        return RT_SWISHLN_CUDA_EINVAL;
    uint64_t data_al = is_f32 ? 3ULL : 1ULL;
    uint64_t wb_al = wb_is_f32 ? 3ULL : 1ULL;
    if ((((uint64_t)dy | (uint64_t)x_in | (uint64_t)dx_out_or_zero) & data_al) != 0ULL ||
        (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_al) != 0ULL ||
        (((uint64_t)mean_f32_or_zero | (uint64_t)rstd_f32 | (uint64_t)row_scale_f32_or_zero | (uint64_t)global_amax_u32_or_zero) & 3ULL) != 0ULL)
        return RT_SWISHLN_CUDA_EINVAL;
    if (M == 0 || D == 0) return CUDA_SUCCESS;

    int32_t m_i32 = (int32_t)mode;
    int32_t wb_i32 = wb_is_f32 ? 1 : 0;
    int fi = is_f32 ? -1 : rt_cuda_swish_ln_fast_idx(D);
    if (fi >= 0) {{
        uint64_t align_mask = (D == 384) ? 7ULL : 15ULL;
        uint64_t wb_mask = wb_is_f32 ? 15ULL : 7ULL;
        uint64_t fp8_mask = (D == 384) ? 3ULL : 7ULL;
        bool aligned =
            (((uint64_t)dy | (uint64_t)x_in | (uint64_t)dx_out_or_zero) & align_mask) == 0ULL &&
            (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_mask) == 0ULL &&
            (((uint64_t)dx_e5m2_or_zero) & fp8_mask) == 0ULL;
        if (aligned) {{
            int64_t g64 = (D <= 1024) ? ((M / 8) + ((M % 8) != 0)) : M;
            unsigned int gx = (g64 > 65535LL) ? 65535u : (g64 < 1LL ? 1u : (unsigned int)g64);
            void *args[] = {{
                &dy, &x_in, &gamma_or_zero, &beta_or_zero, &mean_f32_or_zero, &rstd_f32,
                &dx_out_or_zero, &dx_e5m2_or_zero, &row_scale_f32_or_zero, &global_amax_u32_or_zero,
                &M, &fp8_inv_scale, &m_i32, &wb_i32
            }};
            return st->cu.cuLaunchKernel(ss->fn_bwd_dx_bf16_fast[fi], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
        }}
    }}
    unsigned int gx = (M > 65535LL) ? 65535u : (unsigned int)M;
    void *args[] = {{
        &dy, &x_in, &gamma_or_zero, &beta_or_zero, &mean_f32_or_zero, &rstd_f32,
        &dx_out_or_zero, &dx_e5m2_or_zero, &row_scale_f32_or_zero, &global_amax_u32_or_zero,
        &M, &D, &fp8_inv_scale, &m_i32, &wb_i32
    }};
    return st->cu.cuLaunchKernel(ss->fn_bwd_dx_gen[is_f32 ? 1 : 0], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}}

/* Deterministic 2-stage backward dGamma / dBeta.
 * Caller must supply scratch buffers part_dg_f32 / part_db_f32 with at least (tiles * D) float elements
 * (each 4B-aligned) when dgamma_or_zero / dbeta_or_zero are non-zero. */
static inline CUresult rt_cuda_swish_ln_bwd_dwdb(
    RtState *st, const RtSwishLnState *ss, bool is_f32, bool wb_is_f32, bool out_is_bf16,
    CUdeviceptr dy, CUdeviceptr x_in, CUdeviceptr gamma_or_zero, CUdeviceptr beta_or_zero,
    CUdeviceptr mean_f32_or_zero, CUdeviceptr rstd_f32,
    CUdeviceptr part_dg_f32, CUdeviceptr part_db_f32,
    CUdeviceptr dgamma_or_zero, CUdeviceptr dbeta_or_zero,
    int64_t M, int64_t D, int64_t tiles, RtSwishLnMode mode
) {{
    if (!st || !ss || !ss->initialized || !dy || !x_in || !rstd_f32 || D < 0 || M < 0 ||
        tiles <= 0 || tiles > 65535LL || (unsigned)mode > 3u || (((int)mode & 2) == 0 && !mean_f32_or_zero) ||
        (dgamma_or_zero && !part_dg_f32) || (dbeta_or_zero && !part_db_f32))
        return RT_SWISHLN_CUDA_EINVAL;
    uint64_t data_al = is_f32 ? 3ULL : 1ULL;
    uint64_t wb_al = wb_is_f32 ? 3ULL : 1ULL;
    uint64_t out_al = out_is_bf16 ? 1ULL : 3ULL;
    if ((((uint64_t)dy | (uint64_t)x_in) & data_al) != 0ULL ||
        (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_al) != 0ULL ||
        (((uint64_t)dgamma_or_zero | (uint64_t)dbeta_or_zero) & out_al) != 0ULL ||
        (((uint64_t)mean_f32_or_zero | (uint64_t)rstd_f32 | (uint64_t)part_dg_f32 | (uint64_t)part_db_f32) & 3ULL) != 0ULL)
        return RT_SWISHLN_CUDA_EINVAL;
    if (D == 0 || (!dgamma_or_zero && !dbeta_or_zero)) return CUDA_SUCCESS;
    int64_t gx1 = (D / 32) + ((D % 32) != 0);
    int64_t gx2 = (D / 256) + ((D % 256) != 0);
    if (gx1 > 0x7FFFFFFFLL || gx2 > 0x7FFFFFFFLL) return RT_SWISHLN_CUDA_EINVAL;
    int32_t m_i32 = (int32_t)mode;
    int32_t wb_i32 = wb_is_f32 ? 1 : 0;
    void *a1[] = {{ &dy, &x_in, &gamma_or_zero, &beta_or_zero, &mean_f32_or_zero, &rstd_f32, &part_dg_f32, &part_db_f32, &M, &D, &m_i32, &wb_i32 }};
    CUresult r = st->cu.cuLaunchKernel(ss->fn_bwd_dwdb_s1[is_f32 ? 1 : 0], (unsigned int)gx1, (unsigned int)tiles, 1u, 128u, 1u, 1u, 0u, st->cu.stream, a1, NULL);
    if (r != CUDA_SUCCESS) return r;
    void *a2[] = {{ &part_dg_f32, &part_db_f32, &dgamma_or_zero, &dbeta_or_zero, &D, &tiles }};
    return st->cu.cuLaunchKernel(ss->fn_bwd_dwdb_s2[out_is_bf16 ? 1 : 0], (unsigned int)gx2, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, a2, NULL);
}}

#endif /* ALIEN_ML_RT_CUDA_SWISH_LN_H */
"""
