"""Zero-spill SM_80+ PTX kernel generators for the OSS Alien PyTorch backend.

All generated PTX kernels follow libalien_ml_rt.so's KERNEL_LAUNCH parameter ABI:
  - Each slice argument (r:/w:) maps to two .param entries: (.param .u64 ptr, .param .s64 len).
  - Each scalar argument (s:) maps to one .param entry matching its Alien dtype.
"""

from __future__ import annotations

import hashlib
import struct
from typing import Dict, List, Sequence, Tuple

PTX_HEADER = """.version 7.8
.target sm_80
.address_size 64
"""

DTYPE_BYTES: Dict[str, int] = {
    "f32": 4,
    "f64": 8,
    "i32": 4,
    "u32": 4,
    "i64": 8,
    "u64": 8,
    "bool": 1,
    "f16": 2,
    "bf16": 2,
    "u8": 1,
}


def f32_hex(val: float) -> str:
    """Formats a Python float as a PTX 32-bit hex literal (0fXXXXXXXX)."""
    return "0f" + struct.pack(">f", float(val)).hex().upper()


def f32_scalar_tok(val: float) -> str:
    """Formats a Python float as an Alien PLAN scalar token (0xXXXXXXXX)."""
    return "0x" + struct.pack(">f", float(val)).hex().lower()


def _emit_load_as_f32(dst_f: str, ptr_reg: str, idx_u64: str, dt: str, tmp_u64: str, tmp_u32: str, tmp_b16: str) -> str:
    eb = DTYPE_BYTES[dt]
    if eb == 1:
        addr = f"  add.u64 {tmp_u64}, {ptr_reg}, {idx_u64};\n"
    elif eb == 2:
        addr = f"  shl.b64 {tmp_u64}, {idx_u64}, 1;\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
    elif eb == 4:
        addr = f"  shl.b64 {tmp_u64}, {idx_u64}, 2;\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
    else:
        addr = f"  shl.b64 {tmp_u64}, {idx_u64}, 3;\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
    if dt == "f32":
        return addr + f"  ld.global.f32 {dst_f}, [{tmp_u64}];\n"
    if dt == "bf16":
        return (
            addr
            + f"  ld.global.u16 {tmp_b16}, [{tmp_u64}];\n"
            + f"  cvt.u32.u16 {tmp_u32}, {tmp_b16};\n"
            + f"  shl.b32 {tmp_u32}, {tmp_u32}, 16;\n"
            + f"  mov.b32 {dst_f}, {tmp_u32};\n"
        )
    if dt == "f16":
        return addr + f"  ld.global.u16 {tmp_b16}, [{tmp_u64}];\n  cvt.f32.f16 {dst_f}, {tmp_b16};\n"
    if dt == "i32":
        return addr + f"  ld.global.s32 %rs0, [{tmp_u64}];\n  cvt.rn.f32.s32 {dst_f}, %rs0;\n"
    if dt == "i64":
        return addr + f"  ld.global.s64 %rd_st, [{tmp_u64}];\n  cvt.rn.f32.s64 {dst_f}, %rd_st;\n"
    if dt in ("bool", "u8"):
        return addr + f"  ld.global.u8 {tmp_u32}, [{tmp_u64}];\n  cvt.rn.f32.u32 {dst_f}, {tmp_u32};\n"
    raise ValueError(f"Unsupported load dtype: {dt}")


def _emit_store_from_f32(src_f: str, ptr_reg: str, idx_u64: str, dt: str, tmp_u64: str, tmp_u32: str, tmp_b16: str, tmp_p: str) -> str:
    eb = DTYPE_BYTES[dt]
    if eb == 1:
        addr = f"  add.u64 {tmp_u64}, {ptr_reg}, {idx_u64};\n"
    elif eb == 2:
        addr = f"  shl.b64 {tmp_u64}, {idx_u64}, 1;\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
    elif eb == 4:
        addr = f"  shl.b64 {tmp_u64}, {idx_u64}, 2;\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
    else:
        addr = f"  shl.b64 {tmp_u64}, {idx_u64}, 3;\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
    if dt == "f32":
        return addr + f"  st.global.f32 [{tmp_u64}], {src_f};\n"
    if dt == "bf16":
        return addr + f"  cvt.rn.bf16.f32 {tmp_b16}, {src_f};\n  st.global.u16 [{tmp_u64}], {tmp_b16};\n"
    if dt == "f16":
        return addr + f"  cvt.rn.f16.f32 {tmp_b16}, {src_f};\n  st.global.u16 [{tmp_u64}], {tmp_b16};\n"
    if dt == "i32":
        return addr + f"  cvt.rzi.s32.f32 %rs0, {src_f};\n  st.global.s32 [{tmp_u64}], %rs0;\n"
    if dt == "i64":
        return (
            addr
            + f"  cvt.rzi.s64.f32 %rd_st, {src_f};\n"
            + f"  st.global.s64 [{tmp_u64}], %rd_st;\n"
        )
    if dt == "bool":
        return (
            addr
            + f"  setp.neu.f32 {tmp_p}, {src_f}, 0f00000000;\n"
            + f"  selp.u32 {tmp_u32}, 1, 0, {tmp_p};\n"
            + f"  st.global.u8 [{tmp_u64}], {tmp_u32};\n"
        )
    if dt == "u8":
        return addr + f"  cvt.rzi.u32.f32 {tmp_u32}, {src_f};\n  st.global.u8 [{tmp_u64}], {tmp_u32};\n"
    raise ValueError(f"Unsupported store dtype: {dt}")


def _emit_activation(op: str, dst: str, x: str, t0: str, t1: str, t2: str, t3: str, p0: str) -> str:
    if op == "none":
        return "" if dst == x else f"  mov.f32 {dst}, {x};\n"
    if op == "relu":
        return f"  max.f32 {dst}, {x}, 0f00000000;\n"
    if op == "neg":
        return f"  neg.f32 {dst}, {x};\n"
    if op == "abs":
        return f"  abs.f32 {dst}, {x};\n"
    if op == "square":
        return f"  mul.f32 {dst}, {x}, {x};\n"
    if op == "sqrt":
        return f"  sqrt.rn.f32 {dst}, {x};\n"
    if op == "rsqrt":
        return f"  sqrt.rn.f32 {t0}, {x};\n  rcp.rn.f32 {dst}, {t0};\n"
    if op == "reciprocal":
        return f"  rcp.rn.f32 {dst}, {x};\n"
    if op == "exp":
        return f"  mul.f32 {t0}, {x}, 0f3FB8AA3B;\n  ex2.approx.f32 {dst}, {t0};\n"
    if op == "log":
        return f"  lg2.approx.f32 {t0}, {x};\n  mul.f32 {dst}, {t0}, 0f3F317218;\n"
    if op == "log1p":
        return f"  add.f32 {t0}, {x}, 0f3F800000;\n  lg2.approx.f32 {t0}, {t0};\n  mul.f32 {dst}, {t0}, 0f3F317218;\n"
    if op == "sin":
        return f"  sin.approx.f32 {dst}, {x};\n"
    if op == "cos":
        return f"  cos.approx.f32 {dst}, {x};\n"
    if op == "tanh":
        return f"  tanh.approx.f32 {dst}, {x};\n"
    if op == "sigmoid":
        return (
            f"  mul.f32 {t0}, {x}, 0fBFB8AA3B;\n"
            f"  ex2.approx.f32 {t0}, {t0};\n"
            f"  add.f32 {t0}, {t0}, 0f3F800000;\n"
            f"  rcp.rn.f32 {dst}, {t0};\n"
        )
    if op == "silu":
        return (
            f"  mul.f32 {t0}, {x}, 0fBFB8AA3B;\n"
            f"  ex2.approx.f32 {t0}, {t0};\n"
            f"  add.f32 {t0}, {t0}, 0f3F800000;\n"
            f"  rcp.rn.f32 {t0}, {t0};\n"
            f"  mul.f32 {dst}, {x}, {t0};\n"
        )
    if op == "gelu_tanh":
        # 0.5 * x * (1 + tanh(sqrt(2/pi) * (x + 0.044715 * x^3)))
        return (
            f"  mul.f32 {t0}, {x}, {x};\n"
            f"  mul.f32 {t0}, {t0}, {x};\n"
            f"  fma.rn.f32 {t0}, {t0}, 0f3D372713, {x};\n"
            f"  mul.f32 {t0}, {t0}, 0f3F4C422A;\n"
            f"  tanh.approx.f32 {t0}, {t0};\n"
            f"  add.f32 {t0}, {t0}, 0f3F800000;\n"
            f"  mul.f32 {t0}, {t0}, 0f3F000000;\n"
            f"  mul.f32 {dst}, {x}, {t0};\n"
        )
    if op == "gelu":
        # Exact GELU via Abramowitz-Stegun 7.1.26 erf(|x|/sqrt(2)) (max err < 1.5e-7).
        # z = |x| * 0.7071067811865475; t = 1 / (1 + 0.3275911 * z)
        # poly = (((((1.061405429*t - 1.453152027)*t + 1.421413741)*t - 0.284496736)*t + 0.254829592)*t)
        # erf_abs = 1 - poly * exp(-z*z); erf = copysign(erf_abs, x); y = 0.5 * x * (1 + erf)
        return (
            f"  abs.f32 {t0}, {x};\n"
            f"  mul.f32 {t0}, {t0}, 0f3F3504F3;\n"
            f"  fma.rn.f32 {t1}, {t0}, 0f3EA7BA05, 0f3F800000;\n"
            f"  rcp.rn.f32 {t1}, {t1};\n"
            f"  mov.f32 {t2}, 0f3F87DC22;\n"
            f"  fma.rn.f32 {t2}, {t2}, {t1}, 0fBFBA00E3;\n"
            f"  fma.rn.f32 {t2}, {t2}, {t1}, 0f3FB5F0E3;\n"
            f"  fma.rn.f32 {t2}, {t2}, {t1}, 0fBE91A98E;\n"
            f"  fma.rn.f32 {t2}, {t2}, {t1}, 0f3E827906;\n"
            f"  mul.f32 {t2}, {t2}, {t1};\n"
            f"  mul.f32 {t3}, {t0}, {t0};\n"
            f"  mul.f32 {t3}, {t3}, 0fBFB8AA3B;\n"
            f"  ex2.approx.f32 {t3}, {t3};\n"
            f"  mul.f32 {t2}, {t2}, {t3};\n"
            f"  sub.f32 {t2}, 0f3F800000, {t2};\n"
            f"  setp.lt.f32 {p0}, {x}, 0f00000000;\n"
            f"  neg.f32 {t3}, {t2};\n"
            f"  selp.f32 {t2}, {t3}, {t2}, {p0};\n"
            f"  add.f32 {t2}, {t2}, 0f3F800000;\n"
            f"  mul.f32 {t2}, {t2}, 0f3F000000;\n"
            f"  mul.f32 {dst}, {x}, {t2};\n"
        )
    if op == "softplus":
        # softplus(x) = x if x > 20 else log(1 + exp(x))
        return (
            f"  setp.gt.f32 {p0}, {x}, 0f41A00000;\n"
            f"  mul.f32 {t0}, {x}, 0f3FB8AA3B;\n"
            f"  ex2.approx.f32 {t0}, {t0};\n"
            f"  add.f32 {t0}, {t0}, 0f3F800000;\n"
            f"  lg2.approx.f32 {t0}, {t0};\n"
            f"  mul.f32 {t0}, {t0}, 0f3F317218;\n"
            f"  selp.f32 {dst}, {x}, {t0}, {p0};\n"
        )
    if op == "isnan":
        return f"  setp.nan.f32 {p0}, {x}, {x};\n  selp.f32 {dst}, 0f3F800000, 0f00000000, {p0};\n"
    if op == "logical_not":
        return f"  setp.eq.f32 {p0}, {x}, 0f00000000;\n  selp.f32 {dst}, 0f3F800000, 0f00000000, {p0};\n"
    raise ValueError(f"Unsupported unary op: {op}")


# ---------------------------------------------------------------------------
# 1. Dynamic Fused Elementwise DAG PTX Generator
# ---------------------------------------------------------------------------

def emit_fused_ew_ptx(
    name: str,
    in_specs: Sequence[Tuple[str, Tuple[int, ...]]],
    out_specs: Sequence[Tuple[str, int]],
    ops: Sequence[Tuple],
    out_shape: Tuple[int, ...],
) -> str:
    """Emits a single fused PTX kernel for an elementwise DAG with N-D broadcasting.

    in_specs: list of (dtype_name, element_strides_matching_out_shape).
              Stride 0 broadcasts that dimension; all-zero strides mean scalar.
    out_specs: list of (dtype_name, val_reg_id).
    ops: list of tuples describing SSA f32 registers:
         - ("load", dst_id, in_idx)
         - ("const", dst_id, float_val)
         - ("unary", dst_id, op_name, src_id, extra_params_tuple)
         - ("binary", dst_id, op_name, lhs_id, rhs_id, extra_params_tuple)
         - ("ternary", dst_id, op_name, a_id, b_id, c_id)
    """
    n_in = len(in_specs)
    n_out = len(out_specs)
    ndim = len(out_shape)
    total_elems = 1
    for d in out_shape:
        total_elems *= d

    max_vreg = 0
    for op in ops:
        if op[1] > max_vreg:
            max_vreg = op[1]
    for _, v in out_specs:
        if v > max_vreg:
            max_vreg = v
    n_vregs = max_vreg + 1

    params: List[str] = []
    for i in range(n_in):
        params.append(f"  .param .u64 p_in{i}, .param .s64 n_in{i}")
    for j in range(n_out):
        params.append(f"  .param .u64 p_out{j}, .param .s64 n_out{j}")
    params.append("  .param .s64 p_total")

    lines: List[str] = [
        PTX_HEADER,
        f".visible .entry {name}(\n" + ",\n".join(params) + "\n)\n{",
        "  .reg .pred %p<6>;",
        "  .reg .b16 %bh<4>;",
        "  .reg .u32 %r<12>;",
        "  .reg .s32 %rs<3>;",
        "  .reg .u64 %rd<12>;",
        "  .reg .s64 %rd_st;",
        f"  .reg .u64 %pin<{max(1, n_in)}>;",
        f"  .reg .u64 %pout<{max(1, n_out)}>;",
        f"  .reg .f32 %v<{max(1, n_vregs)}>;",
        "  .reg .f32 %ft<8>;",
    ]
    for i in range(n_in):
        lines.append(f"  ld.param.u64 %pin{i}, [p_in{i}];")
    for j in range(n_out):
        lines.append(f"  ld.param.u64 %pout{j}, [p_out{j}];")
    lines.append("  ld.param.u64 %rd0, [p_total];")

    # Compute grid-stride loop indices: %rd1 = idx, %rd2 = stride
    lines.extend([
        "  mov.u32 %r0, %ctaid.x;",
        "  mov.u32 %r1, %ntid.x;",
        "  mov.u32 %r2, %tid.x;",
        "  mad.lo.u32 %r3, %r0, %r1, %r2;",
        "  cvt.u64.u32 %rd1, %r3;",
        "  mov.u32 %r4, %nctaid.x;",
        "  mul.lo.u32 %r5, %r4, %r1;",
        "  cvt.u64.u32 %rd2, %r5;",
        "L_LOOP:",
        "  setp.ge.u64 %p0, %rd1, %rd0;",
        "  @%p0 bra L_DONE;",
    ])

    # Pre-check if we need per-dimension coordinates for general strided broadcast.
    # Fast cases: contiguous (exact idx), scalar (idx 0), last-dim broadcast (idx % D), row broadcast (idx / D).
    contig_strides: List[int] = [1] * ndim
    acc = 1
    for d in range(ndim - 1, -1, -1):
        contig_strides[d] = acc
        acc *= max(1, out_shape[d])

    use_u32 = total_elems < (1 << 31)

    def _emit_in_index(strides: Tuple[int, ...]) -> str:
        # Output offset into %rd3
        if all(s == 0 for s in strides):
            return "  mov.u64 %rd3, 0;\n"
        if ndim == 0 or list(strides) == contig_strides:
            return "  mov.u64 %rd3, %rd1;\n"
        # Fast 2D col-vector broadcast [1, ..., D]: strides == [0, ..., 0, 1]
        if ndim >= 2 and all(s == 0 for s in strides[:-1]) and strides[-1] == 1 and out_shape[-1] > 0:
            d_last = out_shape[-1]
            if d_last == 1:
                return "  mov.u64 %rd3, 0;\n"
            if (d_last & (d_last - 1)) == 0:
                return f"  and.b64 %rd3, %rd1, {d_last - 1};\n"
            if use_u32:
                return f"  cvt.u32.u64 %r8, %rd1;\n  rem.u32 %r9, %r8, {d_last};\n  cvt.u64.u32 %rd3, %r9;\n"
            return f"  rem.u64 %rd3, %rd1, {d_last};\n"
        # Fast 2D row-vector broadcast [M, 1]: strides == [1, 0]
        if ndim == 2 and strides == (1, 0) and out_shape[1] > 0:
            d1 = out_shape[1]
            if d1 == 1:
                return "  mov.u64 %rd3, %rd1;\n"
            if (d1 & (d1 - 1)) == 0:
                return f"  shr.u64 %rd3, %rd1, {d1.bit_length() - 1};\n"
            if use_u32:
                return f"  cvt.u32.u64 %r8, %rd1;\n  div.u32 %r9, %r8, {d1};\n  cvt.u64.u32 %rd3, %r9;\n"
            return f"  div.u64 %rd3, %rd1, {d1};\n"
        # General N-D decomposition from linear index %rd1 (32-bit + pow2 bitmask/shift fast path)
        if use_u32:
            code = ["  cvt.u32.u64 %r8, %rd1;", "  mov.u64 %rd3, 0;"]
            for d in range(ndim - 1, -1, -1):
                dim = max(1, out_shape[d])
                st = strides[d]
                if d == 0:
                    if st != 0:
                        code.append("  cvt.u64.u32 %rd5, %r8;")
                        code.append(f"  mad.lo.u64 %rd3, %rd5, {st}, %rd3;")
                elif dim == 1:
                    continue
                elif (dim & (dim - 1)) == 0:
                    if st != 0:
                        code.append(f"  and.b32 %r9, %r8, {dim - 1};")
                        code.append("  cvt.u64.u32 %rd5, %r9;")
                        code.append(f"  mad.lo.u64 %rd3, %rd5, {st}, %rd3;")
                    code.append(f"  shr.u32 %r8, %r8, {dim.bit_length() - 1};")
                else:
                    if st != 0:
                        code.append(f"  rem.u32 %r9, %r8, {dim};")
                        code.append("  cvt.u64.u32 %rd5, %r9;")
                        code.append(f"  mad.lo.u64 %rd3, %rd5, {st}, %rd3;")
                    code.append(f"  div.u32 %r8, %r8, {dim};")
            return "\n".join(code) + "\n"
        code = ["  mov.u64 %rd4, %rd1;", "  mov.u64 %rd3, 0;"]
        for d in range(ndim - 1, -1, -1):
            dim = max(1, out_shape[d])
            st = strides[d]
            if d == 0:
                if st != 0:
                    code.append(f"  mad.lo.u64 %rd3, %rd4, {st}, %rd3;")
            elif dim == 1:
                continue
            elif (dim & (dim - 1)) == 0:
                if st != 0:
                    code.append(f"  and.b64 %rd5, %rd4, {dim - 1};")
                    code.append(f"  mad.lo.u64 %rd3, %rd5, {st}, %rd3;")
                code.append(f"  shr.u64 %rd4, %rd4, {dim.bit_length() - 1};")
            else:
                if st != 0:
                    code.append(f"  rem.u64 %rd5, %rd4, {dim};")
                    code.append(f"  mad.lo.u64 %rd3, %rd5, {st}, %rd3;")
                code.append(f"  div.u64 %rd4, %rd4, {dim};")
        return "\n".join(code) + "\n"

    for op in ops:
        kind = op[0]
        dst = f"%v{op[1]}"
        if kind == "load":
            in_i = op[2]
            dt, strides = in_specs[in_i]
            lines.append(_emit_in_index(strides).rstrip("\n"))
            lines.append(_emit_load_as_f32(dst, f"%pin{in_i}", "%rd3", dt, "%rd6", "%r6", "%bh0").rstrip("\n"))
        elif kind == "const":
            lines.append(f"  mov.f32 {dst}, {f32_hex(op[2])};")
        elif kind == "unary":
            op_name, src_id, extra = op[2], op[3], op[4]
            src = f"%v{src_id}"
            if op_name == "leaky_relu":
                slope = f32_hex(extra[0])
                lines.append(
                    f"  setp.gt.f32 %p1, {src}, 0f00000000;\n"
                    f"  mul.f32 %ft0, {src}, {slope};\n"
                    f"  selp.f32 {dst}, {src}, %ft0, %p1;"
                )
            elif op_name == "clamp":
                lo, hi = extra
                cur = src
                if lo is not None:
                    lines.append(f"  max.f32 {dst}, {cur}, {f32_hex(lo)};")
                    cur = dst
                if hi is not None:
                    lines.append(f"  min.f32 {dst}, {cur}, {f32_hex(hi)};")
                    cur = dst
                if cur != dst:
                    lines.append(f"  mov.f32 {dst}, {cur};")
            elif op_name == "cast":
                target_dt = extra[0]
                if target_dt == "bf16":
                    lines.append(
                        f"  cvt.rn.bf16.f32 %bh0, {src};\n"
                        f"  cvt.u32.u16 %r6, %bh0;\n"
                        f"  shl.b32 %r6, %r6, 16;\n"
                        f"  mov.b32 {dst}, %r6;"
                    )
                elif target_dt == "f16":
                    lines.append(f"  cvt.rn.f16.f32 %bh0, {src};\n  cvt.f32.f16 {dst}, %bh0;")
                elif target_dt == "bool":
                    lines.append(f"  setp.neu.f32 %p1, {src}, 0f00000000;\n  selp.f32 {dst}, 0f3F800000, 0f00000000, %p1;")
                elif target_dt == "i32":
                    lines.append(f"  cvt.rzi.s32.f32 %rs0, {src};\n  cvt.rn.f32.s32 {dst}, %rs0;")
                elif target_dt == "i64":
                    lines.append(f"  cvt.rzi.s64.f32 %rd_st, {src};\n  cvt.rn.f32.s64 {dst}, %rd_st;")
                elif target_dt == "u8":
                    lines.append(f"  cvt.rzi.s32.f32 %rs0, {src};\n  and.b32 %r6, %rs0, 255;\n  cvt.rn.f32.u32 {dst}, %r6;")
                else:
                    if dst != src:
                        lines.append(f"  mov.f32 {dst}, {src};")
            else:
                lines.append(_emit_activation(op_name, dst, src, "%ft0", "%ft1", "%ft2", "%ft3", "%p1").rstrip("\n"))
        elif kind == "binary":
            op_name, lhs_id, rhs_id, extra = op[2], op[3], op[4], op[5]
            a, b = f"%v{lhs_id}", f"%v{rhs_id}"
            if op_name == "add":
                lines.append(f"  add.f32 {dst}, {a}, {b};")
            elif op_name == "sub":
                lines.append(f"  sub.f32 {dst}, {a}, {b};")
            elif op_name == "mul":
                lines.append(f"  mul.f32 {dst}, {a}, {b};")
            elif op_name == "div":
                lines.append(f"  div.rn.f32 {dst}, {a}, {b};")
            elif op_name == "maximum":
                lines.append(f"  max.f32 {dst}, {a}, {b};")
            elif op_name == "minimum":
                lines.append(f"  min.f32 {dst}, {a}, {b};")
            elif op_name == "pow":
                # IEEE-safe pow(a, b): b==0 -> 1; a==0 -> (0 if b>0 else +inf);
                # a<0 -> (-1)^b * |a|^b if integer b else NaN; a>0 -> exp2(b * log2(a)).
                lines.append(
                    f"  abs.f32 %ft0, {a};\n"
                    f"  lg2.approx.f32 %ft0, %ft0;\n"
                    f"  mul.f32 %ft0, %ft0, {b};\n"
                    f"  ex2.approx.f32 %ft0, %ft0;\n"
                    f"  setp.lt.f32 %p1, {a}, 0f00000000;\n"
                    f"  cvt.rzi.f32.f32 %ft1, {b};\n"
                    f"  setp.eq.f32 %p2, %ft1, {b};\n"
                    f"  cvt.rzi.s32.f32 %rs0, %ft1;\n"
                    f"  and.b32 %r6, %rs0, 1;\n"
                    f"  setp.ne.u32 %p3, %r6, 0;\n"
                    f"  neg.f32 %ft2, %ft0;\n"
                    f"  selp.f32 %ft2, %ft2, %ft0, %p3;\n"
                    f"  selp.f32 %ft2, %ft2, 0f7FC00000, %p2;\n"
                    f"  selp.f32 %ft0, %ft2, %ft0, %p1;\n"
                    f"  setp.eq.f32 %p1, {a}, 0f00000000;\n"
                    f"  setp.gt.f32 %p2, {b}, 0f00000000;\n"
                    f"  selp.f32 %ft3, 0f00000000, 0f7F800000, %p2;\n"
                    f"  selp.f32 %ft0, %ft3, %ft0, %p1;\n"
                    f"  setp.eq.f32 %p1, {b}, 0f00000000;\n"
                    f"  selp.f32 {dst}, 0f3F800000, %ft0, %p1;"
                )
            elif op_name in ("eq", "ne", "lt", "le", "gt", "ge"):
                ptx_cmp = {"eq": "eq", "ne": "neu", "lt": "lt", "le": "le", "gt": "gt", "ge": "ge"}[op_name]
                lines.append(f"  setp.{ptx_cmp}.f32 %p1, {a}, {b};\n  selp.f32 {dst}, 0f3F800000, 0f00000000, %p1;")
            elif op_name == "threshold_backward":
                # (grad_out, self, threshold) -> grad_out if self > threshold else 0
                thr = f32_hex(extra[0])
                lines.append(f"  setp.gt.f32 %p1, {b}, {thr};\n  selp.f32 {dst}, {a}, 0f00000000, %p1;")
            elif op_name == "leaky_relu_backward":
                slope = f32_hex(extra[0])
                lines.append(
                    f"  setp.gt.f32 %p1, {b}, 0f00000000;\n"
                    f"  mul.f32 %ft0, {a}, {slope};\n"
                    f"  selp.f32 {dst}, {a}, %ft0, %p1;"
                )
            elif op_name == "sigmoid_backward":
                # grad_out * y * (1 - y)
                lines.append(
                    f"  sub.f32 %ft0, 0f3F800000, {b};\n"
                    f"  mul.f32 %ft0, {b}, %ft0;\n"
                    f"  mul.f32 {dst}, {a}, %ft0;"
                )
            elif op_name == "tanh_backward":
                # grad_out * (1 - y * y)
                lines.append(
                    f"  mul.f32 %ft0, {b}, {b};\n"
                    f"  sub.f32 %ft0, 0f3F800000, %ft0;\n"
                    f"  mul.f32 {dst}, {a}, %ft0;"
                )
            elif op_name == "silu_backward":
                # grad_out * sig(x) * (1 + x * (1 - sig(x)))
                lines.append(
                    f"  mul.f32 %ft0, {b}, 0fBFB8AA3B;\n"
                    f"  ex2.approx.f32 %ft0, %ft0;\n"
                    f"  add.f32 %ft0, %ft0, 0f3F800000;\n"
                    f"  rcp.rn.f32 %ft0, %ft0;\n"
                    f"  sub.f32 %ft1, 0f3F800000, %ft0;\n"
                    f"  fma.rn.f32 %ft1, {b}, %ft1, 0f3F800000;\n"
                    f"  mul.f32 %ft0, %ft0, %ft1;\n"
                    f"  mul.f32 {dst}, {a}, %ft0;"
                )
            elif op_name == "gelu_backward":
                # Exact GELU backward: grad * (0.5*(1+erf(x/sqrt(2))) + x * exp(-0.5*x^2) / sqrt(2*pi))
                lines.append(
                    f"  abs.f32 %ft0, {b};\n"
                    f"  mul.f32 %ft0, %ft0, 0f3F3504F3;\n"
                    f"  fma.rn.f32 %ft1, %ft0, 0f3EA7BA05, 0f3F800000;\n"
                    f"  rcp.rn.f32 %ft1, %ft1;\n"
                    f"  mov.f32 %ft2, 0f3F87DC22;\n"
                    f"  fma.rn.f32 %ft2, %ft2, %ft1, 0fBFBA00E3;\n"
                    f"  fma.rn.f32 %ft2, %ft2, %ft1, 0f3FB5F0E3;\n"
                    f"  fma.rn.f32 %ft2, %ft2, %ft1, 0fBE91A98E;\n"
                    f"  fma.rn.f32 %ft2, %ft2, %ft1, 0f3E827906;\n"
                    f"  mul.f32 %ft2, %ft2, %ft1;\n"
                    f"  mul.f32 %ft3, %ft0, %ft0;\n"
                    f"  mul.f32 %ft3, %ft3, 0fBFB8AA3B;\n"
                    f"  ex2.approx.f32 %ft3, %ft3;\n"
                    f"  mul.f32 %ft2, %ft2, %ft3;\n"
                    f"  sub.f32 %ft2, 0f3F800000, %ft2;\n"
                    f"  setp.lt.f32 %p1, {b}, 0f00000000;\n"
                    f"  neg.f32 %ft4, %ft2;\n"
                    f"  selp.f32 %ft2, %ft4, %ft2, %p1;\n"
                    f"  add.f32 %ft2, %ft2, 0f3F800000;\n"
                    f"  mul.f32 %ft2, %ft2, 0f3F000000;\n"
                    f"  mul.f32 %ft4, {b}, 0f3ECC422A;\n"
                    f"  fma.rn.f32 %ft2, %ft4, %ft3, %ft2;\n"
                    f"  mul.f32 {dst}, {a}, %ft2;"
                )
            elif op_name == "gelu_tanh_backward":
                # k = sqrt(2/pi) = 0.7978845608 (0f3F4C422A), c = 0.044715 (0f3D372713)
                # inner = k * (x + c * x^3); t = tanh(inner); sech2 = 1 - t^2
                # d = 0.5*(1+t) + 0.5*x*sech2*k*(1 + 3*c*x^2)
                lines.append(
                    f"  mul.f32 %ft0, {b}, {b};\n"
                    f"  mul.f32 %ft1, %ft0, {b};\n"
                    f"  fma.rn.f32 %ft1, %ft1, 0f3D372713, {b};\n"
                    f"  mul.f32 %ft1, %ft1, 0f3F4C422A;\n"
                    f"  tanh.approx.f32 %ft1, %ft1;\n"
                    f"  mul.f32 %ft2, %ft1, %ft1;\n"
                    f"  sub.f32 %ft2, 0f3F800000, %ft2;\n"
                    f"  fma.rn.f32 %ft3, %ft0, 0f3E09986E, 0f3F800000;\n"
                    f"  mul.f32 %ft3, %ft3, 0f3ECC422A;\n"
                    f"  mul.f32 %ft3, %ft3, {b};\n"
                    f"  add.f32 %ft4, %ft1, 0f3F800000;\n"
                    f"  mul.f32 %ft4, %ft4, 0f3F000000;\n"
                    f"  fma.rn.f32 %ft4, %ft3, %ft2, %ft4;\n"
                    f"  mul.f32 {dst}, {a}, %ft4;"
                )
            else:
                raise ValueError(f"Unsupported binary op: {op_name}")
        elif kind == "ternary":
            op_name, a_id, b_id, c_id = op[2], op[3], op[4], op[5]
            a, b, c = f"%v{a_id}", f"%v{b_id}", f"%v{c_id}"
            if op_name == "where":
                lines.append(f"  setp.neu.f32 %p1, {a}, 0f00000000;\n  selp.f32 {dst}, {b}, {c}, %p1;")
            elif op_name == "lerp":
                lines.append(f"  sub.f32 %ft0, {b}, {a};\n  fma.rn.f32 {dst}, {c}, %ft0, {a};")
            elif op_name == "addcmul":
                lines.append(f"  fma.rn.f32 {dst}, {b}, {c}, {a};")
            else:
                raise ValueError(f"Unsupported ternary op: {op_name}")
        else:
            raise ValueError(f"Unknown fused EW op kind: {kind}")

    for j, (dt, val_id) in enumerate(out_specs):
        lines.append(_emit_store_from_f32(f"%v{val_id}", f"%pout{j}", "%rd1", dt, "%rd6", "%r6", "%bh0", "%p2").rstrip("\n"))

    lines.extend([
        "  add.u64 %rd1, %rd1, %rd2;",
        "  bra L_LOOP;",
        "L_DONE:",
        "  ret;",
        "}",
    ])
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# 2. Parameterized Reusable Core PTX Kernels (bx = 256, 8 warps)
# ---------------------------------------------------------------------------

def _block_reduce_sum_256(val_reg: str, out_reg: str, smem_name: str, tid: str, lane: str, warp: str, tmp_f: str, tmp_u: str, p_reg: str) -> str:
    """Reduces val_reg across 256 threads (8 warps); result broadcast to out_reg in all threads."""
    return f"""  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 16, 0x1f, 0xffffffff;
  add.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 8, 0x1f, 0xffffffff;
  add.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 4, 0x1f, 0xffffffff;
  add.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 2, 0x1f, 0xffffffff;
  add.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 1, 0x1f, 0xffffffff;
  add.f32 {val_reg}, {val_reg}, {tmp_f};
  mov.u32 %r_smb, {smem_name};
  setp.eq.u32 {p_reg}, {lane}, 0;
  shl.b32 {tmp_u}, {warp}, 2;
  add.u32 {tmp_u}, %r_smb, {tmp_u};
  @{p_reg} st.shared.f32 [{tmp_u}], {val_reg};
  bar.sync 0;
  setp.lt.u32 {p_reg}, {tid}, 8;
  mov.f32 {out_reg}, 0f00000000;
  shl.b32 {tmp_u}, {tid}, 2;
  add.u32 {tmp_u}, %r_smb, {tmp_u};
  @{p_reg} ld.shared.f32 {out_reg}, [{tmp_u}];
  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 4, 0x1f, 0xffffffff;
  add.f32 {out_reg}, {out_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 2, 0x1f, 0xffffffff;
  add.f32 {out_reg}, {out_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 1, 0x1f, 0xffffffff;
  add.f32 {out_reg}, {out_reg}, {tmp_f};
  setp.eq.u32 {p_reg}, {tid}, 0;
  @{p_reg} st.shared.f32 [%r_smb], {out_reg};
  bar.sync 0;
  ld.shared.f32 {out_reg}, [%r_smb];
  bar.sync 0;
"""


def _block_reduce_max_256(val_reg: str, out_reg: str, smem_name: str, tid: str, lane: str, warp: str, tmp_f: str, tmp_u: str, p_reg: str) -> str:
    """Reduces val_reg (max, NaN-propagating) across 256 threads (8 warps); result broadcast to out_reg."""
    return f"""  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 16, 0x1f, 0xffffffff;
  max.NaN.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 8, 0x1f, 0xffffffff;
  max.NaN.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 4, 0x1f, 0xffffffff;
  max.NaN.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 2, 0x1f, 0xffffffff;
  max.NaN.f32 {val_reg}, {val_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 1, 0x1f, 0xffffffff;
  max.NaN.f32 {val_reg}, {val_reg}, {tmp_f};
  mov.u32 %r_smb, {smem_name};
  setp.eq.u32 {p_reg}, {lane}, 0;
  shl.b32 {tmp_u}, {warp}, 2;
  add.u32 {tmp_u}, %r_smb, {tmp_u};
  @{p_reg} st.shared.f32 [{tmp_u}], {val_reg};
  bar.sync 0;
  setp.lt.u32 {p_reg}, {tid}, 8;
  mov.f32 {out_reg}, 0fFF800000;
  shl.b32 {tmp_u}, {tid}, 2;
  add.u32 {tmp_u}, %r_smb, {tmp_u};
  @{p_reg} ld.shared.f32 {out_reg}, [{tmp_u}];
  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 4, 0x1f, 0xffffffff;
  max.NaN.f32 {out_reg}, {out_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 2, 0x1f, 0xffffffff;
  max.NaN.f32 {out_reg}, {out_reg}, {tmp_f};
  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 1, 0x1f, 0xffffffff;
  max.NaN.f32 {out_reg}, {out_reg}, {tmp_f};
  setp.eq.u32 {p_reg}, {tid}, 0;
  @{p_reg} st.shared.f32 [%r_smb], {out_reg};
  bar.sync 0;
  ld.shared.f32 {out_reg}, [%r_smb];
  bar.sync 0;
"""


def emit_layernorm_fwd_ptx(dt: str, has_weight: bool, has_bias: bool) -> Tuple[str, str]:
    """Single-pass warp-shuffle LayerNorm forward (1 CTA of 256 threads per row).

    Params: x, [w], [b], out_y, out_mean(f32), out_rstd(f32), rows(i64), cols(i64), eps(f32).
    """
    name = f"alien_ln_fwd_{dt}_w{int(has_weight)}_b{int(has_bias)}"
    params = [".param .u64 px, .param .s64 nx"]
    if has_weight:
        params.append(".param .u64 pw, .param .s64 nw")
    if has_bias:
        params.append(".param .u64 pb, .param .s64 nb")
    params.extend([
        ".param .u64 py, .param .s64 ny",
        ".param .u64 pmean, .param .s64 nmean",
        ".param .u64 prstd, .param .s64 nrstd",
        ".param .s64 p_rows",
        ".param .s64 p_cols",
        ".param .f32 p_eps",
    ])
    ld_x = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_w = _emit_load_as_f32("%f_w", "%rdw", "%rd_c", dt, "%rd_t", "%r_t", "%bh0") if has_weight else ""
    ld_b = _emit_load_as_f32("%f_b", "%rdb", "%rd_c", dt, "%rd_t", "%r_t", "%bh0") if has_bias else ""
    st_y = _emit_store_from_f32("%f_out", "%rdy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0", "%p3")
    red_sum = _block_reduce_sum_256("%f_sum", "%f_mean", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    red_var = _block_reduce_sum_256("%f_var", "%f_vtot", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")

    params_str = ",\n  ".join(params)
    ld_w_param = "ld.param.u64 %rdw, [pw];" if has_weight else ""
    ld_b_param = "ld.param.u64 %rdb, [pb];" if has_bias else ""
    mul_w = "  mul.f32 %f_out, %f_out, %f_w;\n" if has_weight else ""
    add_b = "  add.f32 %f_out, %f_out, %f_b;\n" if has_bias else ""

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 4 .b8 smem[32];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdw, %rdb, %rdy, %rdm, %rdr, %rd_rows, %rd_cols, %rd_row, %rd_base, %rd_c, %rd_idx, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f_sum, %f_mean, %f_var, %f_vtot, %f_rstd, %f_eps, %f_invd, %f_tmp, %f_w, %f_b, %f_out;

  ld.param.u64 %rdx, [px];
  {ld_w_param}
  {ld_b_param}
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rdm, [pmean];
  ld.param.u64 %rdr, [prstd];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];
  ld.param.f32 %f_eps, [p_eps];

  mov.u32 %r_row, %ctaid.x;
  cvt.u64.u32 %rd_row, %r_row;
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mul.lo.u64 %rd_base, %rd_row, %rd_cols;

  // Pass 1: mean
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_M:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_M_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x}  add.f32 %f_sum, %f_sum, %f0;
  add.u64 %rd_c, %rd_c, 256;
  bra L_M;
L_M_END:
{red_sum}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;

  // Pass 2: centered variance (numerically stable)
  mov.f32 %f_var, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_V:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_V_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x}  sub.f32 %f0, %f0, %f_mean;
  fma.rn.f32 %f_var, %f0, %f0, %f_var;
  add.u64 %rd_c, %rd_c, 256;
  bra L_V;
L_V_END:
{red_var}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;

  setp.eq.u32 %p2, %r_tid, 0;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdm, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_mean;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdr, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_rstd;

  // Pass 3: normalize + affine
  cvt.u64.u32 %rd_c, %r_tid;
L_N:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_DONE;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x}  sub.f32 %f_out, %f0, %f_mean;
  mul.f32 %f_out, %f_out, %f_rstd;
{ld_w}{mul_w}{ld_b}{add_b}{st_y}  add.u64 %rd_c, %rd_c, 256;
  bra L_N;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_layernorm_bwd_dx_ptx(dt: str, has_weight: bool) -> Tuple[str, str]:
    """LayerNorm backward dx kernel (1 CTA of 256 threads per row).

    Params: dy, x, mean(f32), rstd(f32), [w], dx, rows(i64), cols(i64).
    """
    name = f"alien_ln_bwd_dx_{dt}_w{int(has_weight)}"
    params = [
        ".param .u64 pdy, .param .s64 ndy",
        ".param .u64 px, .param .s64 nx",
        ".param .u64 pmean, .param .s64 nmean",
        ".param .u64 prstd, .param .s64 nrstd",
    ]
    if has_weight:
        params.append(".param .u64 pw, .param .s64 nw")
    params.extend([
        ".param .u64 pdx, .param .s64 ndx",
        ".param .s64 p_rows",
        ".param .s64 p_cols",
    ])
    ld_dy = _emit_load_as_f32("%f_dy", "%rddy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_x = _emit_load_as_f32("%f_x", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_w = _emit_load_as_f32("%f_w", "%rdw", "%rd_c", dt, "%rd_t", "%r_t", "%bh0") if has_weight else ""
    st_dx = _emit_store_from_f32("%f_out", "%rddx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0", "%p3")
    red1 = _block_reduce_sum_256("%f_s1", "%f_ds1", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    red2 = _block_reduce_sum_256("%f_s2", "%f_ds2", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")

    params_str = ",\n  ".join(params)
    ld_w_param = "ld.param.u64 %rdw, [pw];" if has_weight else ""
    mul_dy_w = "  mul.f32 %f_dy, %f_dy, %f_w;\n" if has_weight else ""

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 4 .b8 smem[32];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rddy, %rdx, %rdm, %rdr, %rdw, %rddx, %rd_rows, %rd_cols, %rd_row, %rd_base, %rd_c, %rd_idx, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f_dy, %f_x, %f_w, %f_mean, %f_rstd, %f_xhat, %f_s1, %f_s2, %f_ds1, %f_ds2, %f_invd, %f_tmp, %f_out;

  ld.param.u64 %rddy, [pdy];
  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdm, [pmean];
  ld.param.u64 %rdr, [prstd];
  {ld_w_param}
  ld.param.u64 %rddx, [pdx];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_row, %ctaid.x;
  cvt.u64.u32 %rd_row, %r_row;
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mul.lo.u64 %rd_base, %rd_row, %rd_cols;
  shl.b64 %rd_t, %rd_row, 2;
  add.u64 %rd_idx, %rdm, %rd_t;
  ld.global.f32 %f_mean, [%rd_idx];
  add.u64 %rd_idx, %rdr, %rd_t;
  ld.global.f32 %f_rstd, [%rd_idx];

  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_R:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_R_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy}{ld_x}{ld_w}{mul_dy_w}  sub.f32 %f_xhat, %f_x, %f_mean;
  mul.f32 %f_xhat, %f_xhat, %f_rstd;
  add.f32 %f_s1, %f_s1, %f_dy;
  fma.rn.f32 %f_s2, %f_dy, %f_xhat, %f_s2;
  add.u64 %rd_c, %rd_c, 256;
  bra L_R;
L_R_END:
{red1}{red2}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;

  cvt.u64.u32 %rd_c, %r_tid;
L_W:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_DONE;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy}{ld_x}{ld_w}{mul_dy_w}  sub.f32 %f_xhat, %f_x, %f_mean;
  mul.f32 %f_xhat, %f_xhat, %f_rstd;
  sub.f32 %f_out, %f_dy, %f_ds1;
  neg.f32 %f_tmp, %f_ds2;
  fma.rn.f32 %f_out, %f_xhat, %f_tmp, %f_out;
  mul.f32 %f_out, %f_out, %f_rstd;
{st_dx}  add.u64 %rd_c, %rd_c, 256;
  bra L_W;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_layernorm_bwd_dwdb_ptx(dt: str, want_dw: bool, want_db: bool) -> Tuple[str, str]:
    """2D warp-tiled LayerNorm backward dweight/dbias kernel (32 cols x 8 warps = 256 threads/CTA).

    Each CTA processes 32 contiguous columns with 8 warps striding across rows (100% coalesced
    loads, shared-memory reduction across 8 warps, 0 atomics). Launch with gx = ceil(cols / 32), bx = 256.
    Params: dy, x, mean(f32), rstd(f32), [dw], [db], rows(i64), cols(i64).
    """
    name = f"alien_ln_bwd_dwdb_{dt}_w{int(want_dw)}_b{int(want_db)}"
    params = [
        ".param .u64 pdy, .param .s64 ndy",
        ".param .u64 px, .param .s64 nx",
        ".param .u64 pmean, .param .s64 nmean",
        ".param .u64 prstd, .param .s64 nrstd",
    ]
    if want_dw:
        params.append(".param .u64 pdw, .param .s64 ndw")
    if want_db:
        params.append(".param .u64 pdb, .param .s64 ndb")
    params.extend([".param .s64 p_rows", ".param .s64 p_cols"])
    ld_dy = _emit_load_as_f32("%f_dy", "%rddy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_x = _emit_load_as_f32("%f_x", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0") if want_dw else ""
    st_dw = _emit_store_from_f32("%f_dw", "%rddw", "%rd_c", dt, "%rd_t", "%r_t", "%bh0", "%p3") if want_dw else ""
    st_db = _emit_store_from_f32("%f_db", "%rddb", "%rd_c", dt, "%rd_t", "%r_t", "%bh0", "%p3") if want_db else ""

    params_str = ",\n  ".join(params)
    ld_dw_p = "ld.param.u64 %rddw, [pdw];" if want_dw else ""
    ld_db_p = "ld.param.u64 %rddb, [pdb];" if want_db else ""
    acc_db = "  add.f32 %f_db, %f_db, %f_dy;\n" if want_db else ""
    acc_dw = (
        "  shl.b64 %rd_t, %rd_r, 2;\n"
        "  add.u64 %rd_t, %rdm, %rd_t;\n"
        "  ld.global.f32 %f_mean, [%rd_t];\n"
        "  shl.b64 %rd_t, %rd_r, 2;\n"
        "  add.u64 %rd_t, %rdr, %rd_t;\n"
        "  ld.global.f32 %f_rstd, [%rd_t];\n"
        "  sub.f32 %f_xhat, %f_x, %f_mean;\n"
        "  mul.f32 %f_xhat, %f_xhat, %f_rstd;\n"
        "  fma.rn.f32 %f_dw, %f_dy, %f_xhat, %f_dw;\n"
    ) if want_dw else ""

    smem_dw = (
        "  mov.u32 %r_smb, smem_dw;\n"
        "  shl.b32 %r_sm, %r_tid, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  st.shared.f32 [%r_sm], %f_dw;\n"
    ) if want_dw else ""
    smem_db = (
        "  mov.u32 %r_smb, smem_db;\n"
        "  shl.b32 %r_sm, %r_tid, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  st.shared.f32 [%r_sm], %f_db;\n"
    ) if want_db else ""

    red_dw = (
        "  mov.u32 %r_smb, smem_dw;\n"
        "  shl.b32 %r_sm, %r_lane, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  ld.shared.f32 %f_dw, [%r_sm];\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+128]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+256]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+384]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+512]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+640]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+768]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+896]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
    ) if want_dw else ""
    red_db = (
        "  mov.u32 %r_smb, smem_db;\n"
        "  shl.b32 %r_sm, %r_lane, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  ld.shared.f32 %f_db, [%r_sm];\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+128]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+256]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+384]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+512]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+640]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+768]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+896]; add.f32 %f_db, %f_db, %f_tmp;\n"
    ) if want_db else ""

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 4 .b8 smem_dw[1024];
  .shared .align 4 .b8 smem_db[1024];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_cta, %r_col, %r_smb, %r_sm, %r_t;
  .reg .s32 %rs0;
  .reg .u64 %rddy, %rdx, %rdm, %rdr, %rddw, %rddb, %rd_rows, %rd_cols, %rd_c, %rd_r, %rd_idx, %rd_stride, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f_dy, %f_x, %f_mean, %f_rstd, %f_dw, %f_db, %f_xhat, %f_tmp;

  ld.param.u64 %rddy, [pdy];
  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdm, [pmean];
  ld.param.u64 %rdr, [prstd];
  {ld_dw_p}
  {ld_db_p}
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mov.u32 %r_cta, %ctaid.x;
  shl.b32 %r_col, %r_cta, 5;
  add.u32 %r_col, %r_col, %r_lane;
  cvt.u64.u32 %rd_c, %r_col;

  mov.f32 %f_dw, 0f00000000;
  mov.f32 %f_db, 0f00000000;
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_SMEM;

  cvt.u64.u32 %rd_r, %r_warp;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_c;
  shl.b64 %rd_stride, %rd_cols, 3;
L_ROW:
  setp.ge.u64 %p1, %rd_r, %rd_rows;
  @%p1 bra L_SMEM;
{ld_dy}{acc_db}{ld_x}{acc_dw}  add.u64 %rd_r, %rd_r, 8;
  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_ROW;

L_SMEM:
{smem_dw}{smem_db}  bar.sync 0;
  setp.ne.u32 %p2, %r_warp, 0;
  @%p2 bra L_DONE;
  @%p0 bra L_DONE;
{red_dw}{red_db}{st_dw}{st_db}L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_softmax_fwd_ptx(dt: str, log_mode: bool) -> Tuple[str, str]:
    """Single-pass warp-shuffle Softmax / LogSoftmax along last dimension (1 CTA of 256 threads per row).

    Params: x, y, rows(i64), cols(i64).
    """
    name = f"alien_{'log_' if log_mode else ''}softmax_fwd_{dt}"
    ld_x = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    st_y = _emit_store_from_f32("%f_out", "%rdy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0", "%p3")
    red_max = _block_reduce_max_256("%f_max", "%f_rmax", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    red_sum = _block_reduce_sum_256("%f_sum", "%f_rsum", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    final_body = (
        "  lg2.approx.f32 %f_logsum, %f_rsum;\n"
        "  mul.f32 %f_logsum, %f_logsum, 0f3F317218;\n"
        "  add.f32 %f_logsum, %f_rmax, %f_logsum;\n"
    ) if log_mode else "  rcp.rn.f32 %f_inv, %f_rsum;\n"
    out_expr = (
        "  sub.f32 %f_out, %f0, %f_logsum;\n"
    ) if log_mode else (
        "  sub.f32 %f_out, %f0, %f_rmax;\n"
        "  mul.f32 %f_out, %f_out, 0f3FB8AA3B;\n"
        "  ex2.approx.f32 %f_out, %f_out;\n"
        "  mul.f32 %f_out, %f_out, %f_inv;\n"
    )
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_rows,
  .param .s64 p_cols
)
{{
  .shared .align 4 .b8 smem[32];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdy, %rd_rows, %rd_cols, %rd_row, %rd_base, %rd_c, %rd_idx, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f_max, %f_rmax, %f_sum, %f_rsum, %f_inv, %f_logsum, %f_tmp, %f_out;

  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_row, %ctaid.x;
  cvt.u64.u32 %rd_row, %r_row;
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mul.lo.u64 %rd_base, %rd_row, %rd_cols;

  mov.f32 %f_max, 0fFF800000;
  cvt.u64.u32 %rd_c, %r_tid;
L_MAX:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_MAX_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x}  max.NaN.f32 %f_max, %f_max, %f0;
  add.u64 %rd_c, %rd_c, 256;
  bra L_MAX;
L_MAX_END:
{red_max}
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_SUM:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_SUM_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x}  sub.f32 %f0, %f0, %f_rmax;
  mul.f32 %f0, %f0, 0f3FB8AA3B;
  ex2.approx.f32 %f0, %f0;
  add.f32 %f_sum, %f_sum, %f0;
  add.u64 %rd_c, %rd_c, 256;
  bra L_SUM;
L_SUM_END:
{red_sum}{final_body}
  cvt.u64.u32 %rd_c, %r_tid;
L_OUT:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_DONE;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x}{out_expr}{st_y}  add.u64 %rd_c, %rd_c, 256;
  bra L_OUT;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_softmax_bwd_ptx(dt: str) -> Tuple[str, str]:
    """Softmax backward dx = y * (dy - sum(dy * y)) along last dim (1 CTA of 256 threads per row)."""
    name = f"alien_softmax_bwd_{dt}"
    ld_dy = _emit_load_as_f32("%f_dy", "%rddy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_y = _emit_load_as_f32("%f_y", "%rdy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    st_dx = _emit_store_from_f32("%f_out", "%rddx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0", "%p3")
    red_sum = _block_reduce_sum_256("%f_sum", "%f_dot", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 pdy, .param .s64 ndy,
  .param .u64 py, .param .s64 ny,
  .param .u64 pdx, .param .s64 ndx,
  .param .s64 p_rows,
  .param .s64 p_cols
)
{{
  .shared .align 4 .b8 smem[32];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rddy, %rdy, %rddx, %rd_rows, %rd_cols, %rd_row, %rd_base, %rd_c, %rd_idx, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f_dy, %f_y, %f_sum, %f_dot, %f_tmp, %f_out;

  ld.param.u64 %rddy, [pdy];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rddx, [pdx];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_row, %ctaid.x;
  cvt.u64.u32 %rd_row, %r_row;
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mul.lo.u64 %rd_base, %rd_row, %rd_cols;

  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_S:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_S_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy}{ld_y}  fma.rn.f32 %f_sum, %f_dy, %f_y, %f_sum;
  add.u64 %rd_c, %rd_c, 256;
  bra L_S;
L_S_END:
{red_sum}
  cvt.u64.u32 %rd_c, %r_tid;
L_W:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_DONE;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy}{ld_y}  sub.f32 %f_out, %f_dy, %f_dot;
  mul.f32 %f_out, %f_y, %f_out;
{st_dx}  add.u64 %rd_c, %rd_c, 256;
  bra L_W;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_reduce_col_ptx(op: str, in_dt: str, out_dt: str) -> Tuple[str, str]:
    """2D warp-tiled column reduction [rows, cols] -> [cols] (32 cols x 8 warps = 256 threads/CTA).

    Coalesced 128B warp loads + 8-way row parallelism + 0 atomics. Launch gx = ceil(cols / 32), bx = 256.
    """
    name = f"alien_red_col_{op}_{in_dt}_{out_dt}"
    ld_x = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", in_dt, "%rd_t", "%r_t", "%bh0")
    st_y = _emit_store_from_f32("%f_acc", "%rdy", "%rd_c", out_dt, "%rd_t", "%r_t", "%bh0", "%p3")
    if op in ("sum", "mean"):
        init_v = "0f00000000"
        upd = "  add.f32 %f_acc, %f_acc, %f0;\n"
        comb = "add.f32"
    elif op == "amax":
        init_v = "0fFF800000"
        upd = "  max.NaN.f32 %f_acc, %f_acc, %f0;\n"
        comb = "max.NaN.f32"
    elif op == "amin":
        init_v = "0f7F800000"
        upd = "  min.NaN.f32 %f_acc, %f_acc, %f0;\n"
        comb = "min.NaN.f32"
    else:
        raise ValueError(f"Unsupported reduce_col op: {op}")
    post = "  cvt.rn.f32.u64 %f_d, %rd_rows;\n  div.rn.f32 %f_acc, %f_acc, %f_d;\n" if op == "mean" else ""
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_rows,
  .param .s64 p_cols
)
{{
  .shared .align 4 .b8 smem[1024];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_cta, %r_col, %r_smb, %r_sm, %r_t;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdy, %rd_rows, %rd_cols, %rd_c, %rd_r, %rd_idx, %rd_stride, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f_acc, %f_tmp, %f_d;

  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mov.u32 %r_cta, %ctaid.x;
  shl.b32 %r_col, %r_cta, 5;
  add.u32 %r_col, %r_col, %r_lane;
  cvt.u64.u32 %rd_c, %r_col;

  mov.f32 %f_acc, {init_v};
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_SMEM;

  cvt.u64.u32 %rd_r, %r_warp;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_c;
  shl.b64 %rd_stride, %rd_cols, 3;
L_ROW:
  setp.ge.u64 %p1, %rd_r, %rd_rows;
  @%p1 bra L_SMEM;
{ld_x}{upd}  add.u64 %rd_r, %rd_r, 8;
  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_ROW;

L_SMEM:
  mov.u32 %r_smb, smem;
  shl.b32 %r_sm, %r_tid, 2;
  add.u32 %r_sm, %r_smb, %r_sm;
  st.shared.f32 [%r_sm], %f_acc;
  bar.sync 0;
  setp.ne.u32 %p2, %r_warp, 0;
  @%p2 bra L_DONE;
  @%p0 bra L_DONE;
  shl.b32 %r_sm, %r_lane, 2;
  add.u32 %r_sm, %r_smb, %r_sm;
  ld.shared.f32 %f_acc, [%r_sm];
  ld.shared.f32 %f_tmp, [%r_sm+128]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+256]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+384]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+512]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+640]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+768]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+896]; {comb} %f_acc, %f_acc, %f_tmp;
{post}{st_y}L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_reduce_axis_ptx(op: str, in_dt: str, out_dt: str) -> Tuple[str, str]:
    """General axis reduction [outer, red_len, inner] -> [outer, inner] (bx=256).

    op in ("sum", "mean", "amax", "amin"). Uses 1 CTA per row when inner==1 (fast warp reduce)
    via emit_reduce_last_ptx; this kernel handles arbitrary inner >= 1 cleanly.
    """
    name = f"alien_red_axis_{op}_{in_dt}_{out_dt}"
    ld_x = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", in_dt, "%rd_t", "%r_t", "%bh0")
    st_y = _emit_store_from_f32("%f_acc", "%rdy", "%rd_out", out_dt, "%rd_t", "%r_t", "%bh0", "%p3")
    if op in ("sum", "mean"):
        init_v = "0f00000000"
        upd = "  add.f32 %f_acc, %f_acc, %f0;\n"
    elif op == "amax":
        init_v = "0fFF800000"
        upd = "  max.NaN.f32 %f_acc, %f_acc, %f0;\n"
    elif op == "amin":
        init_v = "0f7F800000"
        upd = "  min.NaN.f32 %f_acc, %f_acc, %f0;\n"
    else:
        raise ValueError(f"Unsupported reduce op: {op}")
    post = "  cvt.rn.f32.u64 %f_d, %rd_red;\n  div.rn.f32 %f_acc, %f_acc, %f_d;\n" if op == "mean" else ""
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_outer,
  .param .s64 p_red,
  .param .s64 p_inner
)
{{
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r0, %r1, %r2, %r3, %r_t;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdy, %rd_outer, %rd_red, %rd_inner, %rd_total, %rd_out, %rd_o, %rd_i, %rd_k, %rd_idx, %rd_t, %rd_base;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f_acc, %f_d;

  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_outer, [p_outer];
  ld.param.u64 %rd_red, [p_red];
  ld.param.u64 %rd_inner, [p_inner];
  mul.lo.u64 %rd_total, %rd_outer, %rd_inner;

  mov.u32 %r0, %ctaid.x;
  mov.u32 %r1, %ntid.x;
  mov.u32 %r2, %tid.x;
  mad.lo.u32 %r3, %r0, %r1, %r2;
  cvt.u64.u32 %rd_out, %r3;
  setp.ge.u64 %p0, %rd_out, %rd_total;
  @%p0 bra L_DONE;

  div.u64 %rd_o, %rd_out, %rd_inner;
  rem.u64 %rd_i, %rd_out, %rd_inner;
  mul.lo.u64 %rd_base, %rd_o, %rd_red;
  mul.lo.u64 %rd_base, %rd_base, %rd_inner;
  add.u64 %rd_idx, %rd_base, %rd_i;

  mov.f32 %f_acc, {init_v};
  mov.u64 %rd_k, 0;
L_K:
  setp.ge.u64 %p0, %rd_k, %rd_red;
  @%p0 bra L_END;
{ld_x}{upd}  add.u64 %rd_idx, %rd_idx, %rd_inner;
  add.u64 %rd_k, %rd_k, 1;
  bra L_K;
L_END:
{post}{st_y}L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_reduce_last_ptx(op: str, in_dt: str, out_dt: str) -> Tuple[str, str]:
    """Warp-shuffle last-dim reduction [rows, cols] -> [rows] (1 CTA of 256 threads per row)."""
    name = f"alien_red_last_{op}_{in_dt}_{out_dt}"
    ld_x = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", in_dt, "%rd_t", "%r_t", "%bh0")
    st_y = _emit_store_from_f32("%f_res", "%rdy", "%rd_row", out_dt, "%rd_t", "%r_t", "%bh0", "%p3")
    if op in ("sum", "mean"):
        init_v = "0f00000000"
        upd = "  add.f32 %f_acc, %f_acc, %f0;\n"
        red = _block_reduce_sum_256("%f_acc", "%f_res", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    elif op == "amax":
        init_v = "0fFF800000"
        upd = "  max.NaN.f32 %f_acc, %f_acc, %f0;\n"
        red = _block_reduce_max_256("%f_acc", "%f_res", "smem", "%r_tid", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    else:
        raise ValueError(f"Unsupported reduce_last op: {op}")
    post = "  cvt.rn.f32.u64 %f_d, %rd_cols;\n  div.rn.f32 %f_res, %f_res, %f_d;\n" if op == "mean" else ""
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_rows,
  .param .s64 p_cols
)
{{
  .shared .align 4 .b8 smem[32];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdy, %rd_rows, %rd_cols, %rd_row, %rd_base, %rd_c, %rd_idx, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f_acc, %f_res, %f_tmp, %f_d;

  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_row, %ctaid.x;
  cvt.u64.u32 %rd_row, %r_row;
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mul.lo.u64 %rd_base, %rd_row, %rd_cols;

  mov.f32 %f_acc, {init_v};
  cvt.u64.u32 %rd_c, %r_tid;
L_C:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_C_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x}{upd}  add.u64 %rd_c, %rd_c, 256;
  bra L_C;
L_C_END:
{red}  setp.ne.u32 %p2, %r_tid, 0;
  @%p2 bra L_DONE;
{post}{st_y}L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_bias_act_res_ptx(dt: str, act: str, has_bias: bool, has_res: bool) -> Tuple[str, str]:
    """Fused GEMM epilogue: out[r, c] = act(x[r, c] + bias[c]) + res[r, c] (bx=256, grid-stride)."""
    name = f"alien_epi_{act}_{dt}_b{int(has_bias)}_r{int(has_res)}"
    params = [".param .u64 px, .param .s64 nx"]
    if has_bias:
        params.append(".param .u64 pb, .param .s64 nb")
    if has_res:
        params.append(".param .u64 pr, .param .s64 nr")
    params.extend([
        ".param .u64 py, .param .s64 ny",
        ".param .s64 p_total",
        ".param .s64 p_cols",
    ])
    ld_x = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_b = _emit_load_as_f32("%f_b", "%rdb", "%rd_c", dt, "%rd_t", "%r_t", "%bh0") if has_bias else ""
    ld_r = _emit_load_as_f32("%f_r", "%rdr", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0") if has_res else ""
    act_code = _emit_activation(act, "%f0", "%f0", "%ft0", "%ft1", "%ft2", "%ft3", "%p1")
    st_y = _emit_store_from_f32("%f0", "%rdy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0", "%p2")
    params_str = ",\n  ".join(params)
    ld_b_p = "ld.param.u64 %rdb, [pb];" if has_bias else ""
    ld_r_p = "ld.param.u64 %rdr, [pr];" if has_res else ""
    bias_add = ("  rem.u64 %rd_c, %rd_idx, %rd_cols;\n" + ld_b + "  add.f32 %f0, %f0, %f_b;\n") if has_bias else ""
    res_add = (ld_r + "  add.f32 %f0, %f0, %f_r;\n") if has_res else ""
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .reg .pred %p<4>;
  .reg .b16 %bh<2>;
  .reg .u32 %r0, %r1, %r2, %r3, %r4, %r5, %r_t;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdb, %rdr, %rdy, %rd_tot, %rd_cols, %rd_idx, %rd_stride, %rd_c, %rd_t;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f_b, %f_r, %ft<4>;

  ld.param.u64 %rdx, [px];
  {ld_b_p}
  {ld_r_p}
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_tot, [p_total];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r0, %ctaid.x;
  mov.u32 %r1, %ntid.x;
  mov.u32 %r2, %tid.x;
  mad.lo.u32 %r3, %r0, %r1, %r2;
  cvt.u64.u32 %rd_idx, %r3;
  mov.u32 %r4, %nctaid.x;
  mul.lo.u32 %r5, %r4, %r1;
  cvt.u64.u32 %rd_stride, %r5;

L_LOOP:
  setp.ge.u64 %p0, %rd_idx, %rd_tot;
  @%p0 bra L_DONE;
{ld_x}{bias_add}{act_code}{res_add}{st_y}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_strided_copy_ptx(dt: str, shape: Tuple[int, ...], strides: Tuple[int, ...], offset: int) -> Tuple[str, str]:
    """General N-D strided-to-contiguous copy / transpose / permute / slice / expand kernel."""
    eb = DTYPE_BYTES[dt]
    ndim = len(shape)
    total_elems = 1
    for d in shape:
        total_elems *= max(1, d)
    use_u32 = total_elems < (1 << 31)
    tag = f"{dt}_n{ndim}_" + "_".join(f"{d}x{s}" for d, s in zip(shape, strides)) + f"_o{offset}"
    h = hashlib.sha256(tag.encode("utf-8")).hexdigest()[:12]
    name = f"alien_scopy_{dt}_{h}"

    if use_u32:
        idx_lines = [f"  mov.u64 %rd_src, {offset};", "  cvt.u32.u64 %r_rem, %rd_idx;"]
        for d in range(ndim - 1, -1, -1):
            dim = max(1, shape[d])
            st = strides[d]
            if d == 0:
                if st != 0:
                    idx_lines.append("  cvt.u64.u32 %rd_c, %r_rem;")
                    idx_lines.append(f"  mad.lo.u64 %rd_src, %rd_c, {st}, %rd_src;")
            elif dim == 1:
                continue
            elif (dim & (dim - 1)) == 0:
                if st != 0:
                    idx_lines.append(f"  and.b32 %r_c, %r_rem, {dim - 1};")
                    idx_lines.append("  cvt.u64.u32 %rd_c, %r_c;")
                    idx_lines.append(f"  mad.lo.u64 %rd_src, %rd_c, {st}, %rd_src;")
                idx_lines.append(f"  shr.u32 %r_rem, %r_rem, {dim.bit_length() - 1};")
            else:
                if st != 0:
                    idx_lines.append(f"  rem.u32 %r_c, %r_rem, {dim};")
                    idx_lines.append("  cvt.u64.u32 %rd_c, %r_c;")
                    idx_lines.append(f"  mad.lo.u64 %rd_src, %rd_c, {st}, %rd_src;")
                idx_lines.append(f"  div.u32 %r_rem, %r_rem, {dim};")
    else:
        idx_lines = [f"  mov.u64 %rd_src, {offset};", "  mov.u64 %rd_rem, %rd_idx;"]
        for d in range(ndim - 1, -1, -1):
            dim = max(1, shape[d])
            st = strides[d]
            if d == 0:
                if st != 0:
                    idx_lines.append(f"  mad.lo.u64 %rd_src, %rd_rem, {st}, %rd_src;")
            elif dim == 1:
                continue
            elif (dim & (dim - 1)) == 0:
                if st != 0:
                    idx_lines.append(f"  and.b64 %rd_c, %rd_rem, {dim - 1};")
                    idx_lines.append(f"  mad.lo.u64 %rd_src, %rd_c, {st}, %rd_src;")
                idx_lines.append(f"  shr.u64 %rd_rem, %rd_rem, {dim.bit_length() - 1};")
            else:
                if st != 0:
                    idx_lines.append(f"  rem.u64 %rd_c, %rd_rem, {dim};")
                    idx_lines.append(f"  mad.lo.u64 %rd_src, %rd_c, {st}, %rd_src;")
                idx_lines.append(f"  div.u64 %rd_rem, %rd_rem, {dim};")

    shift = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    sh_src = f"  shl.b64 %rd_t, %rd_src, {shift};\n" if shift else "  mov.u64 %rd_t, %rd_src;\n"
    sh_dst = f"  shl.b64 %rd_u, %rd_idx, {shift};\n" if shift else "  mov.u64 %rd_u, %rd_idx;\n"
    if eb == 1:
        cp = "  ld.global.u8 %r_v, [%rd_t];\n  st.global.u8 [%rd_u], %r_v;\n"
    elif eb == 2:
        cp = "  ld.global.u16 %bh0, [%rd_t];\n  st.global.u16 [%rd_u], %bh0;\n"
    elif eb == 4:
        cp = "  ld.global.u32 %r_v, [%rd_t];\n  st.global.u32 [%rd_u], %r_v;\n"
    else:
        cp = "  ld.global.u64 %rd_v, [%rd_t];\n  st.global.u64 [%rd_u], %rd_v;\n"

    idx_str = "\n".join(idx_lines)
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_total
)
{{
  .reg .pred %p<2>;
  .reg .b16 %bh<2>;
  .reg .u32 %r0, %r1, %r2, %r3, %r4, %r5, %r_v, %r_rem, %r_c;
  .reg .u64 %rdx, %rdy, %rd_tot, %rd_idx, %rd_stride, %rd_src, %rd_rem, %rd_c, %rd_t, %rd_u, %rd_v;

  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_tot, [p_total];

  mov.u32 %r0, %ctaid.x;
  mov.u32 %r1, %ntid.x;
  mov.u32 %r2, %tid.x;
  mad.lo.u32 %r3, %r0, %r1, %r2;
  cvt.u64.u32 %rd_idx, %r3;
  mov.u32 %r4, %nctaid.x;
  mul.lo.u32 %r5, %r4, %r1;
  cvt.u64.u32 %rd_stride, %r5;

L_LOOP:
  setp.ge.u64 %p0, %rd_idx, %rd_tot;
  @%p0 bra L_DONE;
{idx_str}
{sh_src}  add.u64 %rd_t, %rdx, %rd_t;
{sh_dst}  add.u64 %rd_u, %rdy, %rd_u;
{cp}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_concat_multi_ptx(dt: str, chunk_widths: Sequence[int]) -> Tuple[str, str]:
    """Fused multi-tensor concat along a flattened [outer, sum(chunk_widths)] layout in 1 launch."""
    k = len(chunk_widths)
    eb = DTYPE_BYTES[dt]
    shift = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    total_w = sum(chunk_widths)
    tag = f"{dt}_k{k}_" + "_".join(str(w) for w in chunk_widths)
    name = f"alien_cat_{dt}_{hashlib.sha256(tag.encode('utf-8')).hexdigest()[:12]}"

    params = [f".param .u64 p_in{i}, .param .s64 n_in{i}" for i in range(k)]
    params.extend([".param .u64 py, .param .s64 ny", ".param .s64 p_total"])
    if eb == 1:
        cp = "  ld.global.u8 %r_v, [%rd_t];\n  st.global.u8 [%rd_u], %r_v;\n"
    elif eb == 2:
        cp = "  ld.global.u16 %bh0, [%rd_t];\n  st.global.u16 [%rd_u], %bh0;\n"
    elif eb == 4:
        cp = "  ld.global.u32 %r_v, [%rd_t];\n  st.global.u32 [%rd_u], %r_v;\n"
    else:
        cp = "  ld.global.u64 %rd_v, [%rd_t];\n  st.global.u64 [%rd_u], %rd_v;\n"

    branches: List[str] = []
    cum = 0
    for i, w in enumerate(chunk_widths):
        nxt = cum + w
        branches.append(f"L_B{i}:")
        if i < k - 1:
            branches.append(f"  setp.ge.u64 %p1, %rd_col, {nxt};")
            branches.append(f"  @%p1 bra L_B{i + 1};")
        branches.append(f"  sub.u64 %rd_lc, %rd_col, {cum};")
        branches.append(f"  mad.lo.u64 %rd_src, %rd_row, {w}, %rd_lc;")
        if shift:
            branches.append(f"  shl.b64 %rd_t, %rd_src, {shift};")
        else:
            branches.append("  mov.u64 %rd_t, %rd_src;")
        branches.append(f"  add.u64 %rd_t, %pin{i}, %rd_t;")
        branches.append("  bra L_STORE;")
        cum = nxt

    sh_dst = f"  shl.b64 %rd_u, %rd_idx, {shift};\n" if shift else "  mov.u64 %rd_u, %rd_idx;\n"
    ld_params = "\n".join(f"  ld.param.u64 %pin{i}, [p_in{i}];" for i in range(k))
    params_str = ",\n  ".join(params)
    branches_str = "\n".join(branches)
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .reg .pred %p<3>;
  .reg .b16 %bh<2>;
  .reg .u32 %r0, %r1, %r2, %r3, %r4, %r5, %r_v;
  .reg .u64 %pin<{k}>;
  .reg .u64 %rdy, %rd_tot, %rd_idx, %rd_stride, %rd_row, %rd_col, %rd_lc, %rd_src, %rd_t, %rd_u, %rd_v;

{ld_params}
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_tot, [p_total];

  mov.u32 %r0, %ctaid.x;
  mov.u32 %r1, %ntid.x;
  mov.u32 %r2, %tid.x;
  mad.lo.u32 %r3, %r0, %r1, %r2;
  cvt.u64.u32 %rd_idx, %r3;
  mov.u32 %r4, %nctaid.x;
  mul.lo.u32 %r5, %r4, %r1;
  cvt.u64.u32 %rd_stride, %r5;

L_LOOP:
  setp.ge.u64 %p0, %rd_idx, %rd_tot;
  @%p0 bra L_DONE;
  div.u64 %rd_row, %rd_idx, {total_w};
  rem.u64 %rd_col, %rd_idx, {total_w};
{branches_str}
L_STORE:
{sh_dst}  add.u64 %rd_u, %rdy, %rd_u;
{cp}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_slice_scatter_ptx(
    dt: str,
    d_dim: int,
    inner: int,
    start: int,
    end: int,
    step: int,
    src_dim: int,
    total_numel: int,
) -> Tuple[str, str]:
    """Fused aten.slice_scatter along flattened [outer, d_dim, inner] in 1 launch."""
    eb = DTYPE_BYTES[dt]
    shift = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    if start < end and step > (end - start):
        step = end - start
    total_w = d_dim * inner
    src_w = src_dim * inner
    use_u32 = (
        total_numel <= 0x7FFFFFFF
        and total_w <= 0x7FFFFFFF
        and src_w <= 0x7FFFFFFF
        and step <= 0x7FFFFFFF
    )
    tag = f"{dt}_d{d_dim}_i{inner}_s{start}_e{end}_st{step}_sd{src_dim}_u{int(use_u32)}"
    name = f"alien_sscat_{dt}_{hashlib.sha256(tag.encode('utf-8')).hexdigest()[:12]}"

    if eb == 1:
        cp_self = "  ld.global.u8 %r_v, [%rd_t];\n  st.global.u8 [%rd_u], %r_v;\n"
        cp_src = "  ld.global.u8 %r_v, [%rd_t];\n  st.global.u8 [%rd_u], %r_v;\n"
    elif eb == 2:
        cp_self = "  ld.global.u16 %bh0, [%rd_t];\n  st.global.u16 [%rd_u], %bh0;\n"
        cp_src = "  ld.global.u16 %bh0, [%rd_t];\n  st.global.u16 [%rd_u], %bh0;\n"
    elif eb == 4:
        cp_self = "  ld.global.u32 %r_v, [%rd_t];\n  st.global.u32 [%rd_u], %r_v;\n"
        cp_src = "  ld.global.u32 %r_v, [%rd_t];\n  st.global.u32 [%rd_u], %r_v;\n"
    else:
        cp_self = "  ld.global.u64 %rd_v, [%rd_t];\n  st.global.u64 [%rd_u], %rd_v;\n"
        cp_src = "  ld.global.u64 %rd_v, [%rd_t];\n  st.global.u64 [%rd_u], %rd_v;\n"

    sh_dst = f"  shl.b64 %rd_u, %rd_idx, {shift};\n" if shift else "  mov.u64 %rd_u, %rd_idx;\n"
    sh_src = f"  shl.b64 %rd_t, %rd_src, {shift};\n" if shift else "  mov.u64 %rd_t, %rd_src;\n"
    sh_self = f"  shl.b64 %rd_t, %rd_idx, {shift};\n" if shift else "  mov.u64 %rd_t, %rd_idx;\n"

    def _u32_divrem(num: str, dval: int, q: str, r: str) -> str:
        if dval == 1:
            return f"  mov.u32 {q}, {num};\n  mov.u32 {r}, 0;\n"
        if (dval & (dval - 1)) == 0:
            sh = dval.bit_length() - 1
            return f"  shr.u32 {q}, {num}, {sh};\n  and.b32 {r}, {num}, {dval - 1};\n"
        return f"  div.u32 {q}, {num}, {dval};\n  rem.u32 {r}, {num}, {dval};\n"

    def _u64_divrem(num: str, dval: int, q: str, r: str) -> str:
        if dval == 1:
            return f"  mov.u64 {q}, {num};\n  mov.u64 {r}, 0;\n"
        if (dval & (dval - 1)) == 0:
            sh = dval.bit_length() - 1
            return f"  shr.u64 {q}, {num}, {sh};\n  and.b64 {r}, {num}, {dval - 1};\n"
        return f"  div.u64 {q}, {num}, {dval};\n  rem.u64 {r}, {num}, {dval};\n"

    if use_u32:
        decomp = (
            "  cvt.u32.u64 %r_i, %rd_idx;\n"
            + _u32_divrem("%r_i", total_w, "%r_row", "%r_col")
            + _u32_divrem("%r_col", inner, "%r_d", "%r_inn")
            + f"  setp.lt.u32 %p1, %r_d, {start};\n"
            + f"  setp.ge.u32 %p2, %r_d, {end};\n"
            + "  or.pred %p1, %p1, %p2;\n"
            + "  @%p1 bra L_SELF;\n"
            + f"  sub.u32 %r_rel, %r_d, {start};\n"
        )
        if step > 1:
            decomp += (
                _u32_divrem("%r_rel", step, "%r_sd", "%r_rm")
                + "  setp.ne.u32 %p1, %r_rm, 0;\n"
                + "  @%p1 bra L_SELF;\n"
            )
        else:
            decomp += "  mov.u32 %r_sd, %r_rel;\n"
        decomp += (
            f"  mad.lo.u32 %r_s0, %r_row, {src_dim}, %r_sd;\n"
            + (f"  mad.lo.u32 %r_s1, %r_s0, {inner}, %r_inn;\n" if inner != 1 else "  mov.u32 %r_s1, %r_s0;\n")
            + "  cvt.u64.u32 %rd_src, %r_s1;\n"
        )
    else:
        decomp = (
            _u64_divrem("%rd_idx", total_w, "%rd_row", "%rd_col")
            + _u64_divrem("%rd_col", inner, "%rd_d", "%rd_inn")
            + f"  setp.lt.u64 %p1, %rd_d, {start};\n"
            + f"  setp.ge.u64 %p2, %rd_d, {end};\n"
            + "  or.pred %p1, %p1, %p2;\n"
            + "  @%p1 bra L_SELF;\n"
            + f"  sub.u64 %rd_rel, %rd_d, {start};\n"
        )
        if step > 1:
            decomp += (
                _u64_divrem("%rd_rel", step, "%rd_sd", "%rd_rm")
                + "  setp.ne.u64 %p1, %rd_rm, 0;\n"
                + "  @%p1 bra L_SELF;\n"
            )
        else:
            decomp += "  mov.u64 %rd_sd, %rd_rel;\n"
        decomp += (
            f"  mad.lo.u64 %rd_s0, %rd_row, {src_dim}, %rd_sd;\n"
            + (f"  mad.lo.u64 %rd_src, %rd_s0, {inner}, %rd_inn;\n" if inner != 1 else "  mov.u64 %rd_src, %rd_s0;\n")
        )

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 p_self, .param .s64 n_self,
  .param .u64 p_src, .param .s64 n_src,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_total
)
{{
  .reg .pred %p<3>;
  .reg .b16 %bh<2>;
  .reg .u32 %r0, %r1, %r2, %r3, %r4, %r5, %r_v, %r_i, %r_row, %r_col, %r_d, %r_inn, %r_rel, %r_sd, %r_rm, %r_s0, %r_s1;
  .reg .u64 %rd_self, %rd_psrc, %rdy, %rd_tot, %rd_idx, %rd_stride, %rd_row, %rd_col, %rd_d, %rd_inn, %rd_rel, %rd_sd, %rd_rm, %rd_s0, %rd_src, %rd_t, %rd_u, %rd_v;

  ld.param.u64 %rd_self, [p_self];
  ld.param.u64 %rd_psrc, [p_src];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_tot, [p_total];

  mov.u32 %r0, %ctaid.x;
  mov.u32 %r1, %ntid.x;
  mov.u32 %r2, %tid.x;
  mad.lo.u32 %r3, %r0, %r1, %r2;
  cvt.u64.u32 %rd_idx, %r3;
  mov.u32 %r4, %nctaid.x;
  mul.lo.u32 %r5, %r4, %r1;
  cvt.u64.u32 %rd_stride, %r5;

L_LOOP:
  setp.ge.u64 %p0, %rd_idx, %rd_tot;
  @%p0 bra L_DONE;
{decomp}{sh_src}  add.u64 %rd_t, %rd_psrc, %rd_t;
{sh_dst}  add.u64 %rd_u, %rdy, %rd_u;
{cp_src}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_LOOP;
L_SELF:
{sh_self}  add.u64 %rd_t, %rd_self, %rd_t;
{sh_dst}  add.u64 %rd_u, %rdy, %rd_u;
{cp_self}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_embedding_fwd_ptx(dt: str, idx_dt: str) -> Tuple[str, str]:
    """Coalesced embedding table lookup out[i, d] = weight[indices[i], d] (bx=256)."""
    name = f"alien_emb_fwd_{dt}_{idx_dt}"
    eb = DTYPE_BYTES[dt]
    shift = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    if idx_dt == "i64":
        ld_i = (
            "  shl.b64 %rd_t, %rd_row, 3;\n"
            "  add.u64 %rd_t, %rd_i, %rd_t;\n"
            "  ld.global.s64 %rds_e, [%rd_t];\n"
            "  mov.b64 %rd_e, %rds_e;\n"
        )
    else:
        ld_i = (
            "  shl.b64 %rd_t, %rd_row, 2;\n"
            "  add.u64 %rd_t, %rd_i, %rd_t;\n"
            "  ld.global.s32 %rs_e, [%rd_t];\n"
            "  cvt.s64.s32 %rds_e, %rs_e;\n"
            "  mov.b64 %rd_e, %rds_e;\n"
        )
    if eb == 2:
        cp = "  ld.global.u16 %bh0, [%rd_t];\n  st.global.u16 [%rd_u], %bh0;\n"
    elif eb == 4:
        cp = "  ld.global.u32 %r_v, [%rd_t];\n  st.global.u32 [%rd_u], %r_v;\n"
    else:
        cp = "  ld.global.u64 %rd_v, [%rd_t];\n  st.global.u64 [%rd_u], %rd_v;\n"
    sh_src = f"  shl.b64 %rd_t, %rd_src, {shift};\n" if shift else "  mov.u64 %rd_t, %rd_src;\n"
    sh_dst = f"  shl.b64 %rd_u, %rd_idx, {shift};\n" if shift else "  mov.u64 %rd_u, %rd_idx;\n"
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 pw, .param .s64 nw,
  .param .u64 pi, .param .s64 ni,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_total,
  .param .s64 p_dim
)
{{
  .reg .pred %p<2>;
  .reg .b16 %bh<2>;
  .reg .u32 %r0, %r1, %r2, %r3, %r4, %r5, %r_v;
  .reg .s32 %rs_e;
  .reg .s64 %rds_e;
  .reg .u64 %rdw, %rd_i, %rdy, %rd_tot, %rd_dim, %rd_idx, %rd_stride, %rd_row, %rd_col, %rd_e, %rd_src, %rd_t, %rd_u, %rd_v;

  ld.param.u64 %rdw, [pw];
  ld.param.u64 %rd_i, [pi];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_tot, [p_total];
  ld.param.u64 %rd_dim, [p_dim];

  mov.u32 %r0, %ctaid.x;
  mov.u32 %r1, %ntid.x;
  mov.u32 %r2, %tid.x;
  mad.lo.u32 %r3, %r0, %r1, %r2;
  cvt.u64.u32 %rd_idx, %r3;
  mov.u32 %r4, %nctaid.x;
  mul.lo.u32 %r5, %r4, %r1;
  cvt.u64.u32 %rd_stride, %r5;

L_LOOP:
  setp.ge.u64 %p0, %rd_idx, %rd_tot;
  @%p0 bra L_DONE;
  div.u64 %rd_row, %rd_idx, %rd_dim;
  rem.u64 %rd_col, %rd_idx, %rd_dim;
{ld_i}  mad.lo.u64 %rd_src, %rd_e, %rd_dim, %rd_col;
{sh_src}  add.u64 %rd_t, %rdw, %rd_t;
{sh_dst}  add.u64 %rd_u, %rdy, %rd_u;
{cp}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_layernorm_bwd_dwdb_split_ptx(dt: str, want_dw: bool, want_db: bool) -> Tuple[str, str]:
    """2D split-row LayerNorm backward dw/db stage-1 kernel (deterministic, zero atomics).

    Launch with gx = ceil(cols / 32), gy = n_splits, bx = 256. Each (cx, cy) CTA reduces
    disjoint rows [row_start .. row_end) across 32 columns into FP32 partial [n_splits, cols].
    """
    name = f"alien_ln_bwd_dwdb_s1_{dt}_w{int(want_dw)}_b{int(want_db)}"
    params = [
        ".param .u64 pdy, .param .s64 ndy",
        ".param .u64 px, .param .s64 nx",
        ".param .u64 pmean, .param .s64 nmean",
        ".param .u64 prstd, .param .s64 nrstd",
    ]
    if want_dw:
        params.append(".param .u64 pdw, .param .s64 ndw")
    if want_db:
        params.append(".param .u64 pdb, .param .s64 ndb")
    params.extend([".param .s64 p_rows", ".param .s64 p_cols"])
    ld_dy = _emit_load_as_f32("%f_dy", "%rddy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_x = _emit_load_as_f32("%f_x", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0") if want_dw else ""
    params_str = ",\n  ".join(params)
    ld_dw_p = "ld.param.u64 %rddw, [pdw];" if want_dw else ""
    ld_db_p = "ld.param.u64 %rddb, [pdb];" if want_db else ""
    acc_db = "  add.f32 %f_db, %f_db, %f_dy;\n" if want_db else ""
    acc_dw = (
        "  shl.b64 %rd_t, %rd_r, 2;\n"
        "  add.u64 %rd_t, %rdm, %rd_t;\n"
        "  ld.global.f32 %f_mean, [%rd_t];\n"
        "  shl.b64 %rd_t, %rd_r, 2;\n"
        "  add.u64 %rd_t, %rdr, %rd_t;\n"
        "  ld.global.f32 %f_rstd, [%rd_t];\n"
        "  sub.f32 %f_xhat, %f_x, %f_mean;\n"
        "  mul.f32 %f_xhat, %f_xhat, %f_rstd;\n"
        "  fma.rn.f32 %f_dw, %f_dy, %f_xhat, %f_dw;\n"
    ) if want_dw else ""
    smem_dw = (
        "  mov.u32 %r_smb, smem_dw;\n"
        "  shl.b32 %r_sm, %r_tid, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  st.shared.f32 [%r_sm], %f_dw;\n"
    ) if want_dw else ""
    smem_db = (
        "  mov.u32 %r_smb, smem_db;\n"
        "  shl.b32 %r_sm, %r_tid, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  st.shared.f32 [%r_sm], %f_db;\n"
    ) if want_db else ""
    red_dw = (
        "  mov.u32 %r_smb, smem_dw;\n"
        "  shl.b32 %r_sm, %r_lane, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  ld.shared.f32 %f_dw, [%r_sm];\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+128]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+256]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+384]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+512]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+640]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+768]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+896]; add.f32 %f_dw, %f_dw, %f_tmp;\n"
        "  shl.b64 %rd_t, %rd_out, 2;\n"
        "  add.u64 %rd_t, %rddw, %rd_t;\n"
        "  st.global.f32 [%rd_t], %f_dw;\n"
    ) if want_dw else ""
    red_db = (
        "  mov.u32 %r_smb, smem_db;\n"
        "  shl.b32 %r_sm, %r_lane, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  ld.shared.f32 %f_db, [%r_sm];\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+128]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+256]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+384]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+512]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+640]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+768]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  ld.shared.f32 %f_tmp, [%r_sm+896]; add.f32 %f_db, %f_db, %f_tmp;\n"
        "  shl.b64 %rd_t, %rd_out, 2;\n"
        "  add.u64 %rd_t, %rddb, %rd_t;\n"
        "  st.global.f32 [%rd_t], %f_db;\n"
    ) if want_db else ""
    smem_decl = (
        ("  .shared .align 4 .b8 smem_dw[1024];\n" if want_dw else "")
        + ("  .shared .align 4 .b8 smem_db[1024];\n" if want_db else "")
    )
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
{smem_decl}  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_cta, %r_ctay, %r_ny, %r_col, %r_smb, %r_sm, %r_t;
  .reg .s32 %rs0;
  .reg .u64 %rddy, %rdx, %rdm, %rdr, %rddw, %rddb, %rd_rows, %rd_cols, %rd_c, %rd_r, %rd_end, %rd_idx, %rd_stride, %rd_t, %rd_out, %rd_cy, %rd_ny, %rd_chunk;
  .reg .s64 %rd_st;
  .reg .f32 %f_dy, %f_x, %f_mean, %f_rstd, %f_xhat, %f_dw, %f_db, %f_tmp;

  ld.param.u64 %rddy, [pdy];
  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdm, [pmean];
  ld.param.u64 %rdr, [prstd];
  {ld_dw_p}
  {ld_db_p}
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mov.u32 %r_cta, %ctaid.x;
  mov.u32 %r_ctay, %ctaid.y;
  mov.u32 %r_ny, %nctaid.y;
  shl.b32 %r_col, %r_cta, 5;
  add.u32 %r_col, %r_col, %r_lane;
  cvt.u64.u32 %rd_c, %r_col;
  cvt.u64.u32 %rd_cy, %r_ctay;
  cvt.u64.u32 %rd_ny, %r_ny;

  mov.f32 %f_dw, 0f00000000;
  mov.f32 %f_db, 0f00000000;
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_SMEM;

  add.u64 %rd_chunk, %rd_rows, %rd_ny;
  sub.u64 %rd_chunk, %rd_chunk, 1;
  div.u64 %rd_chunk, %rd_chunk, %rd_ny;
  mul.lo.u64 %rd_r, %rd_cy, %rd_chunk;
  add.u64 %rd_end, %rd_r, %rd_chunk;
  min.u64 %rd_end, %rd_end, %rd_rows;
  cvt.u64.u32 %rd_t, %r_warp;
  add.u64 %rd_r, %rd_r, %rd_t;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_c;
  shl.b64 %rd_stride, %rd_cols, 3;
L_ROW:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_SMEM;
{ld_dy}{ld_x}{acc_db}{acc_dw}  add.u64 %rd_r, %rd_r, 8;
  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_ROW;

L_SMEM:
{smem_dw}{smem_db}  bar.sync 0;
  setp.ne.u32 %p2, %r_warp, 0;
  @%p2 bra L_DONE;
  @%p0 bra L_DONE;
  mad.lo.u64 %rd_out, %rd_cy, %rd_cols, %rd_c;
{red_dw}{red_db}L_DONE:
  ret;
}}
"""
    return name, ptx


def emit_reduce_col_split_ptx(op: str, in_dt: str) -> Tuple[str, str]:
    """2D split-row column reduction stage-1 kernel [rows, cols] -> FP32 partial [n_splits, cols].

    Deterministic, zero atomics. Launch gx = ceil(cols / 32), gy = n_splits, bx = 256.
    """
    name = f"alien_red_col_s1_{op}_{in_dt}"
    ld_x = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", in_dt, "%rd_t", "%r_t", "%bh0")
    if op in ("sum", "mean"):
        init_v = "0f00000000"
        upd = "  add.f32 %f_acc, %f_acc, %f0;\n"
        comb = "add.f32"
    elif op == "amax":
        init_v = "0fFF800000"
        upd = "  max.NaN.f32 %f_acc, %f_acc, %f0;\n"
        comb = "max.NaN.f32"
    elif op == "amin":
        init_v = "0f7F800000"
        upd = "  min.NaN.f32 %f_acc, %f_acc, %f0;\n"
        comb = "min.NaN.f32"
    else:
        raise ValueError(f"Unsupported reduce_col_split op: {op}")
    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_rows,
  .param .s64 p_cols
)
{{
  .shared .align 4 .b8 smem[1024];
  .reg .pred %p<5>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_cta, %r_ctay, %r_ny, %r_col, %r_smb, %r_sm, %r_t;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdy, %rd_rows, %rd_cols, %rd_c, %rd_r, %rd_end, %rd_idx, %rd_stride, %rd_t, %rd_out, %rd_cy, %rd_ny, %rd_chunk;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f_acc, %f_tmp;

  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mov.u32 %r_cta, %ctaid.x;
  mov.u32 %r_ctay, %ctaid.y;
  mov.u32 %r_ny, %nctaid.y;
  shl.b32 %r_col, %r_cta, 5;
  add.u32 %r_col, %r_col, %r_lane;
  cvt.u64.u32 %rd_c, %r_col;
  cvt.u64.u32 %rd_cy, %r_ctay;
  cvt.u64.u32 %rd_ny, %r_ny;

  mov.f32 %f_acc, {init_v};
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_SMEM;

  add.u64 %rd_chunk, %rd_rows, %rd_ny;
  sub.u64 %rd_chunk, %rd_chunk, 1;
  div.u64 %rd_chunk, %rd_chunk, %rd_ny;
  mul.lo.u64 %rd_r, %rd_cy, %rd_chunk;
  add.u64 %rd_end, %rd_r, %rd_chunk;
  min.u64 %rd_end, %rd_end, %rd_rows;
  cvt.u64.u32 %rd_t, %r_warp;
  add.u64 %rd_r, %rd_r, %rd_t;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_c;
  shl.b64 %rd_stride, %rd_cols, 3;
L_ROW:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_SMEM;
{ld_x}{upd}  add.u64 %rd_r, %rd_r, 8;
  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_ROW;

L_SMEM:
  mov.u32 %r_smb, smem;
  shl.b32 %r_sm, %r_tid, 2;
  add.u32 %r_sm, %r_smb, %r_sm;
  st.shared.f32 [%r_sm], %f_acc;
  bar.sync 0;
  setp.ne.u32 %p2, %r_warp, 0;
  @%p2 bra L_DONE;
  @%p0 bra L_DONE;
  shl.b32 %r_sm, %r_lane, 2;
  add.u32 %r_sm, %r_smb, %r_sm;
  ld.shared.f32 %f_acc, [%r_sm];
  ld.shared.f32 %f_tmp, [%r_sm+128]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+256]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+384]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+512]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+640]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+768]; {comb} %f_acc, %f_acc, %f_tmp;
  ld.shared.f32 %f_tmp, [%r_sm+896]; {comb} %f_acc, %f_acc, %f_tmp;
  mad.lo.u64 %rd_out, %rd_cy, %rd_cols, %rd_c;
  shl.b64 %rd_t, %rd_out, 2;
  add.u64 %rd_t, %rdy, %rd_t;
  st.global.f32 [%rd_t], %f_acc;
L_DONE:
  ret;
}}
"""
    return name, ptx
