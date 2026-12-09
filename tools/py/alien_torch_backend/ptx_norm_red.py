"""128-bit vectorized (ld.global.v4.b32 / v4.f32) zero-spill SM_80+ PTX kernels for
LayerNorm (fwd / bwd_dx / bwd_dwdb / bwd_dwdb_s1), Column & Last-Dim Reductions,
Multi-Tensor Concat, and Strided Copy / Transpose.

Drop-in ABI-compatible with tools/py/alien_torch_backend/ptx_codegen.py and compiler.py:
every emitter preserves the exact Python signature, PTX .entry parameter order, and
(gx, gy, bx=256) launch geometry. Runtime alignment/divisibility checks safely route
arbitrary unaligned or odd-width tensors to exact scalar fallbacks (zero OOB / UB).
"""

from __future__ import annotations

import hashlib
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


# ---------------------------------------------------------------------------
# Scalar load/store helpers (for general unaligned/odd-width fallback paths)
# ---------------------------------------------------------------------------


def _emit_load_as_f32(dst_f: str, ptr_reg: str, idx_u64: str, dt: str, tmp_u64: str, tmp_u32: str, tmp_b16: str) -> str:
    eb = DTYPE_BYTES[dt]
    shift = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    addr = (
        f"  shl.b64 {tmp_u64}, {idx_u64}, {shift};\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
        if shift else f"  add.u64 {tmp_u64}, {ptr_reg}, {idx_u64};\n"
    )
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
    shift = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    addr = (
        f"  shl.b64 {tmp_u64}, {idx_u64}, {shift};\n  add.u64 {tmp_u64}, {ptr_reg}, {tmp_u64};\n"
        if shift else f"  add.u64 {tmp_u64}, {ptr_reg}, {idx_u64};\n"
    )
    if dt == "f32":
        return addr + f"  st.global.f32 [{tmp_u64}], {src_f};\n"
    if dt == "bf16":
        return addr + f"  cvt.rn.bf16.f32 {tmp_b16}, {src_f};\n  st.global.u16 [{tmp_u64}], {tmp_b16};\n"
    if dt == "f16":
        return addr + f"  cvt.rn.f16.f32 {tmp_b16}, {src_f};\n  st.global.u16 [{tmp_u64}], {tmp_b16};\n"
    if dt == "i32":
        return addr + f"  cvt.rzi.s32.f32 %rs0, {src_f};\n  st.global.s32 [{tmp_u64}], %rs0;\n"
    if dt == "i64":
        return addr + f"  cvt.rzi.s64.f32 %rd_st, {src_f};\n  st.global.s64 [{tmp_u64}], %rd_st;\n"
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


# ---------------------------------------------------------------------------
# 128-bit BF16 / FP16 unpack & pack primitives
# ---------------------------------------------------------------------------


def _unpack_half2(dt: str, b_reg: str, f_lo: str, f_hi: str, r_tmp: str, h0: str, h1: str) -> str:
    """Unpacks 2 packed 16-bit floats in .b32 b_reg -> f_lo (low 16b), f_hi (high 16b)."""
    if dt == "bf16":
        return (
            f"  shl.b32 {r_tmp}, {b_reg}, 16;\n"
            f"  mov.b32 {f_lo}, {r_tmp};\n"
            f"  and.b32 {r_tmp}, {b_reg}, 0xffff0000;\n"
            f"  mov.b32 {f_hi}, {r_tmp};\n"
        )
    if dt == "f16":
        return (
            f"  mov.b32 {{{h0}, {h1}}}, {b_reg};\n"
            f"  cvt.f32.f16 {f_lo}, {h0};\n"
            f"  cvt.f32.f16 {f_hi}, {h1};\n"
        )
    raise ValueError(f"Expected bf16/f16, got {dt}")


def _pack_half2(dt: str, b_dst: str, f_lo: str, f_hi: str) -> str:
    """Packs (f_lo -> low 16b, f_hi -> high 16b) into .b32 b_dst."""
    if dt == "bf16":
        return f"  cvt.rn.bf16x2.f32 {b_dst}, {f_hi}, {f_lo};\n"
    if dt == "f16":
        return f"  cvt.rn.f16x2.f32 {b_dst}, {f_hi}, {f_lo};\n"
    raise ValueError(f"Expected bf16/f16, got {dt}")


# ---------------------------------------------------------------------------
# Warp & 1-barrier 256-thread block reductions
# ---------------------------------------------------------------------------


def _warp_reduce(op: str, val_reg: str, tmp_f: str) -> str:
    inst = {"sum": "add.f32", "amax": "max.NaN.f32", "amin": "min.NaN.f32"}[op]
    return (
        f"  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 16, 0x1f, 0xffffffff;\n"
        f"  {inst} {val_reg}, {val_reg}, {tmp_f};\n"
        f"  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 8, 0x1f, 0xffffffff;\n"
        f"  {inst} {val_reg}, {val_reg}, {tmp_f};\n"
        f"  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 4, 0x1f, 0xffffffff;\n"
        f"  {inst} {val_reg}, {val_reg}, {tmp_f};\n"
        f"  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 2, 0x1f, 0xffffffff;\n"
        f"  {inst} {val_reg}, {val_reg}, {tmp_f};\n"
        f"  shfl.sync.bfly.b32 {tmp_f}, {val_reg}, 1, 0x1f, 0xffffffff;\n"
        f"  {inst} {val_reg}, {val_reg}, {tmp_f};\n"
    )


def _block_reduce_1bar(
    op: str,
    val_reg: str,
    out_reg: str,
    smem_name: str,
    slot_bytes: int,
    lane: str,
    warp: str,
    tmp_f: str,
    tmp_u: str,
    p_reg: str,
) -> str:
    inst = {"sum": "add.f32", "amax": "max.NaN.f32", "amin": "min.NaN.f32"}[op]
    ident = {"sum": "0f00000000", "amax": "0fFF800000", "amin": "0f7F800000"}[op]
    return (
        _warp_reduce(op, val_reg, tmp_f)
        + f"  mov.u32 %r_smb, {smem_name};\n"
        + (f"  add.u32 %r_smb, %r_smb, {slot_bytes};\n" if slot_bytes else "")
        + f"  setp.eq.u32 {p_reg}, {lane}, 0;\n"
        + f"  shl.b32 {tmp_u}, {warp}, 2;\n"
        + f"  add.u32 {tmp_u}, %r_smb, {tmp_u};\n"
        + f"  @{p_reg} st.shared.f32 [{tmp_u}], {val_reg};\n"
        + "  bar.sync 0;\n"
        + f"  setp.lt.u32 {p_reg}, {lane}, 8;\n"
        + f"  mov.f32 {out_reg}, {ident};\n"
        + f"  shl.b32 {tmp_u}, {lane}, 2;\n"
        + f"  add.u32 {tmp_u}, %r_smb, {tmp_u};\n"
        + f"  @{p_reg} ld.shared.f32 {out_reg}, [{tmp_u}];\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 4, 0x1f, 0xffffffff;\n"
        + f"  {inst} {out_reg}, {out_reg}, {tmp_f};\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 2, 0x1f, 0xffffffff;\n"
        + f"  {inst} {out_reg}, {out_reg}, {tmp_f};\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out_reg}, 1, 0x1f, 0xffffffff;\n"
        + f"  {inst} {out_reg}, {out_reg}, {tmp_f};\n"
        + f"  shfl.sync.idx.b32 {out_reg}, {out_reg}, 0, 0x1f, 0xffffffff;\n"
    )


def _block_reduce_dual_sum_1bar(
    val1: str,
    out1: str,
    val2: str,
    out2: str,
    smem_name: str,
    lane: str,
    warp: str,
    tmp_f: str,
    tmp_u: str,
    p_reg: str,
) -> str:
    return (
        _warp_reduce("sum", val1, tmp_f)
        + _warp_reduce("sum", val2, tmp_f)
        + f"  mov.u32 %r_smb, {smem_name};\n"
        + f"  setp.eq.u32 {p_reg}, {lane}, 0;\n"
        + f"  shl.b32 {tmp_u}, {warp}, 2;\n"
        + f"  add.u32 {tmp_u}, %r_smb, {tmp_u};\n"
        + f"  @{p_reg} st.shared.f32 [{tmp_u}], {val1};\n"
        + f"  @{p_reg} st.shared.f32 [{tmp_u}+32], {val2};\n"
        + "  bar.sync 0;\n"
        + f"  setp.lt.u32 {p_reg}, {lane}, 8;\n"
        + f"  mov.f32 {out1}, 0f00000000;\n"
        + f"  mov.f32 {out2}, 0f00000000;\n"
        + f"  shl.b32 {tmp_u}, {lane}, 2;\n"
        + f"  add.u32 {tmp_u}, %r_smb, {tmp_u};\n"
        + f"  @{p_reg} ld.shared.f32 {out1}, [{tmp_u}];\n"
        + f"  @{p_reg} ld.shared.f32 {out2}, [{tmp_u}+32];\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out1}, 4, 0x1f, 0xffffffff; add.f32 {out1}, {out1}, {tmp_f};\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out1}, 2, 0x1f, 0xffffffff; add.f32 {out1}, {out1}, {tmp_f};\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out1}, 1, 0x1f, 0xffffffff; add.f32 {out1}, {out1}, {tmp_f};\n"
        + f"  shfl.sync.idx.b32 {out1}, {out1}, 0, 0x1f, 0xffffffff;\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out2}, 4, 0x1f, 0xffffffff; add.f32 {out2}, {out2}, {tmp_f};\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out2}, 2, 0x1f, 0xffffffff; add.f32 {out2}, {out2}, {tmp_f};\n"
        + f"  shfl.sync.bfly.b32 {tmp_f}, {out2}, 1, 0x1f, 0xffffffff; add.f32 {out2}, {out2}, {tmp_f};\n"
        + f"  shfl.sync.idx.b32 {out2}, {out2}, 0, 0x1f, 0xffffffff;\n"
    )


# ---------------------------------------------------------------------------
# Fast exact unsigned 32-bit magic multiply-high division (Hacker's Delight Ch. 10)
# ---------------------------------------------------------------------------


def _u32_magic(d: int) -> Tuple[int, bool, int]:
    assert d >= 3 and (d & (d - 1)) != 0
    two31 = 1 << 31
    two32 = 1 << 32
    add_flag = False
    nc = (two32 - 1) - (two32 - d) % d
    p = 31
    q1 = two31 // nc
    r1 = two31 - q1 * nc
    q2 = (two31 - 1) // d
    r2 = (two31 - 1) - q2 * d
    while True:
        p += 1
        if r1 >= nc - r1:
            q1 = 2 * q1 + 1
            r1 = 2 * r1 - nc
        else:
            q1 = 2 * q1
            r1 = 2 * r1
        if r2 + 1 >= d - r2:
            if q2 >= two31 - 1:
                add_flag = True
            q2 = 2 * q2 + 1
            r2 = 2 * r2 + 1 - d
        else:
            if q2 >= two31:
                add_flag = True
            q2 = 2 * q2
            r2 = 2 * r2 + 1
        delta = d - 1 - r2
        if not (p < 64 and (q1 < delta or (q1 == delta and r1 == 0))):
            break
    m = (q2 + 1) & 0xFFFFFFFF
    shift = p - 32
    return m, add_flag, shift


def _emit_u32_divmod(num: str, d: int, q: str, r: str, tmp: str) -> str:
    if d == 1:
        s = f"  mov.u32 {q}, {num};\n" if q != num else ""
        return s + f"  mov.u32 {r}, 0;\n"
    if (d & (d - 1)) == 0:
        sh = d.bit_length() - 1
        return f"  and.b32 {r}, {num}, {d - 1};\n  shr.u32 {q}, {num}, {sh};\n"
    assert q != num and tmp != num and q != tmp, f"divmod reg aliasing: num={num} q={q} tmp={tmp}"
    m, add_flag, sh = _u32_magic(d)
    lines = [f"  mul.hi.u32 {q}, {num}, {m};"]
    if add_flag:
        lines.append(f"  sub.u32 {tmp}, {num}, {q};")
        lines.append(f"  shr.u32 {tmp}, {tmp}, 1;")
        lines.append(f"  add.u32 {q}, {q}, {tmp};")
        if sh > 1:
            lines.append(f"  shr.u32 {q}, {q}, {sh - 1};")
    else:
        if sh > 0:
            lines.append(f"  shr.u32 {q}, {q}, {sh};")
    lines.append(f"  mul.lo.u32 {tmp}, {q}, {d};")
    lines.append(f"  sub.u32 {r}, {num}, {tmp};")
    return "\n".join(lines) + "\n"


def _emit_u32_div_only(num: str, d: int, q: str, tmp: str) -> str:
    if d == 1:
        return f"  mov.u32 {q}, {num};\n" if q != num else ""
    if (d & (d - 1)) == 0:
        return f"  shr.u32 {q}, {num}, {d.bit_length() - 1};\n"
    assert tmp != num and q != tmp, f"div_only reg aliasing: num={num} q={q} tmp={tmp}"
    m, add_flag, sh = _u32_magic(d)
    if add_flag:
        if q == num:
            lines = [
                f"  mul.hi.u32 {tmp}, {num}, {m};",
                f"  sub.u32 {q}, {num}, {tmp};",
                f"  shr.u32 {q}, {q}, 1;",
                f"  add.u32 {q}, {tmp}, {q};",
            ]
        else:
            lines = [
                f"  mul.hi.u32 {q}, {num}, {m};",
                f"  sub.u32 {tmp}, {num}, {q};",
                f"  shr.u32 {tmp}, {tmp}, 1;",
                f"  add.u32 {q}, {q}, {tmp};",
            ]
        if sh > 1:
            lines.append(f"  shr.u32 {q}, {q}, {sh - 1};")
    else:
        lines = [f"  mul.hi.u32 {q}, {num}, {m};"]
        if sh > 0:
            lines.append(f"  shr.u32 {q}, {q}, {sh};")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# 1. LayerNorm Forward (packed-b32 register-cached 1-HBM-read + 0-bar warp up to 512!)
# ---------------------------------------------------------------------------


def emit_layernorm_fwd_ptx(dt: str, has_weight: bool, has_bias: bool) -> Tuple[str, str]:
    """128-bit vectorized LayerNorm forward (1 CTA of 256 threads per row, low register pressure).

    For BF16/FP16 (cols % 8 == 0, 16B aligned):
      - Caches 2x v4.b32 (16 halfs) in 8 packed .b32 regs (halves register footprint vs f32 cache!):
        * cols <= 512:  single-warp 0-barrier 1-HBM-read path (covers 256, 384, 512!)
        * cols <= 4096: 256-thread 1-HBM-read register-cached path (covers 768..4096!)
        * cols > 4096:  128-bit streaming path
    For FP32 (cols % 4 == 0, 16B aligned):
      - Single-warp 0-barrier up to cols <= 128; block reg-cached up to cols <= 1024; v4.f32 stream above.
    Arbitrary cols or unaligned pointers route safely to exact scalar fallback.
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
    params_str = ",\n  ".join(params)
    ld_w_param = "ld.param.u64 %rdw, [pw];" if has_weight else ""
    ld_b_param = "ld.param.u64 %rdb, [pb];" if has_bias else ""

    ld_x_sc = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_w_sc = _emit_load_as_f32("%f_w", "%rdw", "%rd_c", dt, "%rd_t", "%r_t", "%bh0") if has_weight else ""
    ld_b_sc = _emit_load_as_f32("%f_b", "%rdb", "%rd_c", dt, "%rd_t", "%r_t", "%bh0") if has_bias else ""
    st_y_sc = _emit_store_from_f32("%f_out", "%rdy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0", "%p3")
    mul_w_sc = "  mul.f32 %f_out, %f_out, %f_w;\n" if has_weight else ""
    add_b_sc = "  add.f32 %f_out, %f_out, %f_b;\n" if has_bias else ""

    red_sum_1 = _block_reduce_1bar("sum", "%f_sum", "%f_mean", "smem", 0, "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    red_var_1 = _block_reduce_1bar("sum", "%f_var", "%f_vtot", "smem", 32, "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    w_red_sum = _warp_reduce("sum", "%f_sum", "%f_tmp") + "  mov.f32 %f_mean, %f_sum;\n"
    w_red_var = _warp_reduce("sum", "%f_var", "%f_tmp") + "  mov.f32 %f_vtot, %f_var;\n"

    is_half = dt in ("bf16", "f16")
    is_f32 = dt == "f32"

    def _align_check() -> str:
        if not (is_half or is_f32):
            return "  bra L_SCAL;\n"
        mask_c = 7 if is_half else 3
        lines = [
            f"  and.b64 %rd_t, %rd_cols, {mask_c};",
            "  setp.ne.u64 %p0, %rd_t, 0;",
            "  @%p0 bra L_SCAL;",
            "  or.b64 %rd_t, %rdx, %rdy;",
        ]
        if has_weight:
            lines.append("  or.b64 %rd_t, %rd_t, %rdw;")
        if has_bias:
            lines.append("  or.b64 %rd_t, %rd_t, %rdb;")
        lines.extend([
            "  and.b64 %rd_t, %rd_t, 15;",
            "  setp.ne.u64 %p0, %rd_t, 0;",
            "  @%p0 bra L_SCAL;",
        ])
        return "\n".join(lines) + "\n"

    def _half_sum_chunk(b_pre: str) -> str:
        lines = []
        for i in range(4):
            lines.append(_unpack_half2(dt, f"{b_pre}{i}", "%f0", "%f1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
            lines.append("  add.f32 %f_sum, %f_sum, %f0; add.f32 %f_sum, %f_sum, %f1;")
        return "\n".join(lines) + "\n"

    def _half_var_chunk(b_pre: str) -> str:
        lines = []
        for i in range(4):
            lines.append(_unpack_half2(dt, f"{b_pre}{i}", "%f0", "%f1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
            lines.append("  sub.f32 %f0, %f0, %f_mean; fma.rn.f32 %f_var, %f0, %f0, %f_var;")
            lines.append("  sub.f32 %f1, %f1, %f_mean; fma.rn.f32 %f_var, %f1, %f1, %f_var;")
        return "\n".join(lines) + "\n"

    def _half_norm_store_chunk(b_pre: str, off_reg: str) -> str:
        """Normalizes 4 packed .b32 regs ({b_pre}0..3) using shared %bw0..3 / %bb0..3 temps & stores v4.b32."""
        lines = []
        if has_weight:
            lines.append(f"  add.u64 %rd_t, %rdw, {off_reg};")
            lines.append("  ld.global.v4.b32 {%bw0, %bw1, %bw2, %bw3}, [%rd_t];")
        if has_bias:
            lines.append(f"  add.u64 %rd_t, %rdb, {off_reg};")
            lines.append("  ld.global.v4.b32 {%bb0, %bb1, %bb2, %bb3}, [%rd_t];")
        for i in range(4):
            lines.append(_unpack_half2(dt, f"{b_pre}{i}", "%f0", "%f1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
            lines.append("  sub.f32 %f0, %f0, %f_mean; mul.f32 %f0, %f0, %f_rstd;")
            lines.append("  sub.f32 %f1, %f1, %f_mean; mul.f32 %f1, %f1, %f_rstd;")
            if has_weight:
                lines.append(_unpack_half2(dt, f"%bw{i}", "%f_w", "%f_b", "%r_t", "%bh0", "%bh1").rstrip("\n"))
                lines.append("  mul.f32 %f0, %f0, %f_w; mul.f32 %f1, %f1, %f_b;")
            if has_bias:
                lines.append(_unpack_half2(dt, f"%bb{i}", "%f_w", "%f_b", "%r_t", "%bh0", "%bh1").rstrip("\n"))
                lines.append("  add.f32 %f0, %f0, %f_w; add.f32 %f1, %f1, %f_b;")
            lines.append(_pack_half2(dt, f"{b_pre}{i}", "%f0", "%f1").rstrip("\n"))
        lines.append(f"  add.u64 %rd_t, %rd_ry, {off_reg};")
        lines.append(f"  st.global.v4.b32 [%rd_t], {{{b_pre}0, {b_pre}1, {b_pre}2, {b_pre}3}};")
        return "\n".join(lines) + "\n"

    st_mr = """  setp.eq.u32 %p2, %r_tid, 0;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdm, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_mean;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdr, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_rstd;
"""

    vec_body = ""
    if is_half:
        vec_body = f"""
  shl.b64 %rd_t, %rd_base, 1;
  add.u64 %rd_rx, %rdx, %rd_t;
  add.u64 %rd_ry, %rdy, %rd_t;
  shr.b64 %rd_nvec, %rd_cols, 3;
  setp.le.u64 %p0, %rd_nvec, 64;
  @%p0 bra L_VWARP;
  setp.gt.u64 %p0, %rd_nvec, 512;
  @%p0 bra L_VSTREAM;

  // Tier 1b: 256-thread packed-b32 register-cached path (512 < cols <= 4096, 1 HBM read!)
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  add.u64 %rd_c2, %rd_c, 256;
  setp.lt.u64 %p5, %rd_c2, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  shl.b64 %rd_voff2, %rd_c2, 4;
  @!%p4 bra L_VB_MRED;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.b32 {{%ba0, %ba1, %ba2, %ba3}}, [%rd_t];
  @!%p5 bra L_VB_M1;
  add.u64 %rd_t, %rd_rx, %rd_voff2;
  ld.global.v4.b32 {{%bc0, %bc1, %bc2, %bc3}}, [%rd_t];
L_VB_M1:
{_half_sum_chunk("%ba")}  @!%p5 bra L_VB_MRED;
{_half_sum_chunk("%bc")}L_VB_MRED:
{red_sum_1}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  @!%p4 bra L_VB_VRED;
{_half_var_chunk("%ba")}  @!%p5 bra L_VB_VRED;
{_half_var_chunk("%bc")}L_VB_VRED:
{red_var_1}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
{st_mr}  @!%p4 bra L_NEXT_ROW;
{_half_norm_store_chunk("%ba", "%rd_voff")}  @!%p5 bra L_NEXT_ROW;
{_half_norm_store_chunk("%bc", "%rd_voff2")}  bra L_NEXT_ROW;

  // Tier 1a: Single-warp 0-barrier packed-b32 register-cached path (cols <= 512: covers 256, 384, 512!)
  // Supports both 1-row/CTA (grid >= rows: only warp 0 active) and 8-rows/CTA (grid < rows: all 8 warps active!)
L_VWARP:
  @!%p6 setp.ge.u32 %p0, %r_tid, 32;
  @%p6 setp.lt.u32 %p0, %r_tid, 0;
  @%p0 bra L_DONE;
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_lane;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  add.u64 %rd_c2, %rd_c, 32;
  setp.lt.u64 %p5, %rd_c2, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  shl.b64 %rd_voff2, %rd_c2, 4;
  @!%p4 bra L_VW_MRED;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.b32 {{%ba0, %ba1, %ba2, %ba3}}, [%rd_t];
  @!%p5 bra L_VW_M1;
  add.u64 %rd_t, %rd_rx, %rd_voff2;
  ld.global.v4.b32 {{%bc0, %bc1, %bc2, %bc3}}, [%rd_t];
L_VW_M1:
{_half_sum_chunk("%ba")}  @!%p5 bra L_VW_MRED;
{_half_sum_chunk("%bc")}L_VW_MRED:
{w_red_sum}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  @!%p4 bra L_VW_VRED;
{_half_var_chunk("%ba")}  @!%p5 bra L_VW_VRED;
{_half_var_chunk("%bc")}L_VW_VRED:
{w_red_var}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
  setp.eq.u32 %p2, %r_lane, 0;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdm, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_mean;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdr, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_rstd;
  @!%p4 bra L_NEXT_ROW;
{_half_norm_store_chunk("%ba", "%rd_voff")}  @!%p5 bra L_NEXT_ROW;
{_half_norm_store_chunk("%bc", "%rd_voff2")}  bra L_NEXT_ROW;

  // Tier 2: 128-bit streaming path (cols > 4096)
L_VSTREAM:
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_M:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VS_M_END;
  shl.b64 %rd_voff, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.b32 {{%ba0, %ba1, %ba2, %ba3}}, [%rd_t];
{_half_sum_chunk("%ba")}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_M;
L_VS_M_END:
{red_sum_1}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_V:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VS_V_END;
  shl.b64 %rd_voff, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.b32 {{%ba0, %ba1, %ba2, %ba3}}, [%rd_t];
{_half_var_chunk("%ba")}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_V;
L_VS_V_END:
{red_var_1}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
{st_mr}  cvt.u64.u32 %rd_c, %r_tid;
L_VS_N:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_NEXT_ROW;
  shl.b64 %rd_voff, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.b32 {{%ba0, %ba1, %ba2, %ba3}}, [%rd_t];
{_half_norm_store_chunk("%ba", "%rd_voff")}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_N;
"""
    elif is_f32:
        def _f32_aff_st() -> str:
            ls = []
            if has_weight:
                ls.append("  add.u64 %rd_t, %rdw, %rd_voff; ld.global.v4.f32 {%fw0, %fw1, %fw2, %fw3}, [%rd_t];")
            if has_bias:
                ls.append("  add.u64 %rd_t, %rdb, %rd_voff; ld.global.v4.f32 {%fb0, %fb1, %fb2, %fb3}, [%rd_t];")
            for i in range(4):
                ls.append(f"  sub.f32 %fx{i}, %fx{i}, %f_mean; mul.f32 %fx{i}, %fx{i}, %f_rstd;")
                if has_weight:
                    ls.append(f"  mul.f32 %fx{i}, %fx{i}, %fw{i};")
                if has_bias:
                    ls.append(f"  add.f32 %fx{i}, %fx{i}, %fb{i};")
            ls.append("  add.u64 %rd_t, %rd_ry, %rd_voff; st.global.v4.f32 [%rd_t], {%fx0, %fx1, %fx2, %fx3};")
            return "\n".join(ls) + "\n"

        f32_sum = (
            "  add.f32 %f0, %fx0, %fx1; add.f32 %f1, %fx2, %fx3;\n"
            "  add.f32 %f0, %f0, %f1; add.f32 %f_sum, %f_sum, %f0;\n"
        )
        f32_var = "".join(f"  sub.f32 %f0, %fx{i}, %f_mean; fma.rn.f32 %f_var, %f0, %f0, %f_var;\n" for i in range(4))
        vec_body = f"""
  shl.b64 %rd_t, %rd_base, 2;
  add.u64 %rd_rx, %rdx, %rd_t;
  add.u64 %rd_ry, %rdy, %rd_t;
  shr.b64 %rd_nvec, %rd_cols, 2;
  setp.le.u64 %p0, %rd_nvec, 32;
  @%p0 bra L_VWARP;
  setp.gt.u64 %p0, %rd_nvec, 256;
  @%p0 bra L_VSTREAM;

  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  @!%p4 bra L_VB_MRED;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [%rd_t];
{f32_sum}L_VB_MRED:
{red_sum_1}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  @!%p4 bra L_VB_VRED;
{f32_var}L_VB_VRED:
{red_var_1}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
{st_mr}  @!%p4 bra L_NEXT_ROW;
{_f32_aff_st()}  bra L_NEXT_ROW;

L_VWARP:
  @!%p6 setp.ge.u32 %p0, %r_tid, 32;
  @%p6 setp.lt.u32 %p0, %r_tid, 0;
  @%p0 bra L_DONE;
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_lane;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  @!%p4 bra L_VW_MRED;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [%rd_t];
{f32_sum}L_VW_MRED:
{w_red_sum}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  @!%p4 bra L_VW_VRED;
{f32_var}L_VW_VRED:
{w_red_var}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
  setp.eq.u32 %p2, %r_lane, 0;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdm, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_mean;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdr, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_rstd;
  @!%p4 bra L_NEXT_ROW;
{_f32_aff_st()}  bra L_NEXT_ROW;

L_VSTREAM:
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_M:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VS_M_END;
  shl.b64 %rd_voff, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [%rd_t];
{f32_sum}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_M;
L_VS_M_END:
{red_sum_1}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_V:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VS_V_END;
  shl.b64 %rd_voff, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [%rd_t];
{f32_var}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_V;
L_VS_V_END:
{red_var_1}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
{st_mr}  cvt.u64.u32 %rd_c, %r_tid;
L_VS_N:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_NEXT_ROW;
  shl.b64 %rd_voff, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_voff;
  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [%rd_t];
{_f32_aff_st()}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_N;
"""

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 4 .b8 smem[64];
  .reg .pred %p<7>;
  .reg .b16 %bh<2>;
  .reg .b32 %ba<4>, %bc<4>, %bw<4>, %bb<4>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdw, %rdb, %rdy, %rdm, %rdr, %rd_rows, %rd_cols, %rd_row, %rd_rstep, %rd_base, %rd_c, %rd_c2, %rd_idx, %rd_t, %rd_rx, %rd_ry, %rd_nvec, %rd_voff, %rd_voff2;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f1, %f_sum, %f_mean, %f_var, %f_vtot, %f_rstd, %f_eps, %f_invd, %f_tmp, %f_w, %f_b, %f_out;
  .reg .f32 %fx<4>, %fw<4>, %fb<4>;

  ld.param.u64 %rdx, [px];
  {ld_w_param}
  {ld_b_param}
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rdm, [pmean];
  ld.param.u64 %rdr, [prstd];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];
  ld.param.f32 %f_eps, [p_eps];

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mov.u32 %r_row, %ctaid.x;
  cvt.u64.u32 %rd_row, %r_row;
  mov.u32 %r_t, %nctaid.x;
  cvt.u64.u32 %rd_rstep, %r_t;
  setp.lt.u64 %p6, %rd_rstep, %rd_rows;
  setp.le.u64 %p0, %rd_cols, {512 if is_half else (128 if is_f32 else 0)};
  and.pred %p6, %p6, %p0;
  @%p6 shl.b64 %rd_row, %rd_row, 3;
  @%p6 cvt.u64.u32 %rd_t, %r_warp;
  @%p6 add.u64 %rd_row, %rd_row, %rd_t;
  @%p6 shl.b64 %rd_rstep, %rd_rstep, 3;

L_ROW_LOOP:
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;
  mul.lo.u64 %rd_base, %rd_row, %rd_cols;
{_align_check()}{vec_body}
L_SCAL:
  @%p6 bra L_SCAL_W;
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_M:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_M_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  add.f32 %f_sum, %f_sum, %f0;
  add.u64 %rd_c, %rd_c, 256;
  bra L_M;
L_M_END:
{red_sum_1}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_V:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_V_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  sub.f32 %f0, %f0, %f_mean;
  fma.rn.f32 %f_var, %f0, %f0, %f_var;
  add.u64 %rd_c, %rd_c, 256;
  bra L_V;
L_V_END:
{red_var_1}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
{st_mr}  cvt.u64.u32 %rd_c, %r_tid;
L_N:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_NEXT_ROW;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  sub.f32 %f_out, %f0, %f_mean;
  mul.f32 %f_out, %f_out, %f_rstd;
{ld_w_sc}{mul_w_sc}{ld_b_sc}{add_b_sc}{st_y_sc}  add.u64 %rd_c, %rd_c, 256;
  bra L_N;
L_SCAL_W:
  mov.f32 %f_sum, 0f00000000;
  cvt.u64.u32 %rd_c, %r_lane;
L_WM:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_WM_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  add.f32 %f_sum, %f_sum, %f0;
  add.u64 %rd_c, %rd_c, 32;
  bra L_WM;
L_WM_END:
{w_red_sum}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_mean, %f_mean, %f_invd;
  mov.f32 %f_var, 0f00000000;
  cvt.u64.u32 %rd_c, %r_lane;
L_WV:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_WV_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  sub.f32 %f0, %f0, %f_mean;
  fma.rn.f32 %f_var, %f0, %f0, %f_var;
  add.u64 %rd_c, %rd_c, 32;
  bra L_WV;
L_WV_END:
{w_red_var}  mul.f32 %f_vtot, %f_vtot, %f_invd;
  add.f32 %f_vtot, %f_vtot, %f_eps;
  sqrt.rn.f32 %f_rstd, %f_vtot;
  rcp.rn.f32 %f_rstd, %f_rstd;
  setp.eq.u32 %p2, %r_lane, 0;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdm, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_mean;
  @%p2 shl.b64 %rd_t, %rd_row, 2;
  @%p2 add.u64 %rd_t, %rdr, %rd_t;
  @%p2 st.global.f32 [%rd_t], %f_rstd;
  cvt.u64.u32 %rd_c, %r_lane;
L_WN:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_NEXT_ROW;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  sub.f32 %f_out, %f0, %f_mean;
  mul.f32 %f_out, %f_out, %f_rstd;
{ld_w_sc}{mul_w_sc}{ld_b_sc}{add_b_sc}{st_y_sc}  add.u64 %rd_c, %rd_c, 32;
  bra L_WN;
L_NEXT_ROW:
  add.u64 %rd_row, %rd_row, %rd_rstep;
  setp.lt.u64 %p0, %rd_row, %rd_rows;
  @!%p0 bra L_DONE;
  @!%p6 bar.sync 0;
  bra L_ROW_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# 2. LayerNorm Backward dx (packed-b32 reg-cached: 0-bar warp up to 512, 1-HBM-read up to 4096!)
# ---------------------------------------------------------------------------


def emit_layernorm_bwd_dx_ptx(dt: str, has_weight: bool) -> Tuple[str, str]:
    """128-bit vectorized LayerNorm backward dx (1 CTA of 256 threads per row).

    For BF16/FP16 (cols % 8 == 0, 16B aligned):
      - Caches packed .b32 dy & x in registers (0-barrier single-warp for cols <= 512;
        1-HBM-read 1-barrier block-cached for 512 < cols <= 4096; 128-bit streaming above).
      - Dual-channel single-barrier reduction for (s1, s2).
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
    params_str = ",\n  ".join(params)
    ld_w_param = "ld.param.u64 %rdw, [pw];" if has_weight else ""

    ld_dy_sc = _emit_load_as_f32("%f_dy", "%rddy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_x_sc = _emit_load_as_f32("%f_x", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_w_sc = _emit_load_as_f32("%f_w", "%rdw", "%rd_c", dt, "%rd_t", "%r_t", "%bh0") if has_weight else ""
    st_dx_sc = _emit_store_from_f32("%f_out", "%rddx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0", "%p3")
    mul_dy_w_sc = "  mul.f32 %f_dy, %f_dy, %f_w;\n" if has_weight else ""

    red_dual = _block_reduce_dual_sum_1bar("%f_s1", "%f_ds1", "%f_s2", "%f_ds2", "smem", "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    w_red_dual = (
        _warp_reduce("sum", "%f_s1", "%f_tmp")
        + "  mov.f32 %f_ds1, %f_s1;\n"
        + _warp_reduce("sum", "%f_s2", "%f_tmp")
        + "  mov.f32 %f_ds2, %f_s2;\n"
    )

    is_half = dt in ("bf16", "f16")
    is_f32 = dt == "f32"

    def _align_check() -> str:
        if not (is_half or is_f32):
            return "  bra L_SCAL;\n"
        mask_c = 7 if is_half else 3
        lines = [
            f"  and.b64 %rd_t, %rd_cols, {mask_c};",
            "  setp.ne.u64 %p0, %rd_t, 0;",
            "  @%p0 bra L_SCAL;",
            "  or.b64 %rd_t, %rddy, %rdx;",
            "  or.b64 %rd_t, %rd_t, %rddx;",
        ]
        if has_weight:
            lines.append("  or.b64 %rd_t, %rd_t, %rdw;")
        lines.extend([
            "  and.b64 %rd_t, %rd_t, 15;",
            "  setp.ne.u64 %p0, %rd_t, 0;",
            "  @%p0 bra L_SCAL;",
        ])
        return "\n".join(lines) + "\n"

    def _half_acc_chunk(bd_pre: str, bx_pre: str, off_reg: str) -> str:
        """Loads dy, x, [w] at off_reg into packed regs, accumulates %f_s1, %f_s2."""
        lines = [
            f"  add.u64 %rd_t, %rd_rdy, {off_reg}; ld.global.v4.b32 {{{bd_pre}0, {bd_pre}1, {bd_pre}2, {bd_pre}3}}, [%rd_t];",
            f"  add.u64 %rd_t, %rd_rx, {off_reg};  ld.global.v4.b32 {{{bx_pre}0, {bx_pre}1, {bx_pre}2, {bx_pre}3}}, [%rd_t];",
        ]
        if has_weight:
            lines.append(f"  add.u64 %rd_t, %rdw, {off_reg}; ld.global.v4.b32 {{%bw0, %bw1, %bw2, %bw3}}, [%rd_t];")
        for i in range(4):
            lines.append(_unpack_half2(dt, f"{bd_pre}{i}", "%f_dy", "%f_dy1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
            lines.append(_unpack_half2(dt, f"{bx_pre}{i}", "%f_x", "%f_x1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
            if has_weight:
                lines.append(_unpack_half2(dt, f"%bw{i}", "%f_w", "%f_w1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
                lines.append("  mul.f32 %f_dy, %f_dy, %f_w; mul.f32 %f_dy1, %f_dy1, %f_w1;")
            lines.append("  sub.f32 %f_x, %f_x, %f_mean; mul.f32 %f_x, %f_x, %f_rstd;")
            lines.append("  sub.f32 %f_x1, %f_x1, %f_mean; mul.f32 %f_x1, %f_x1, %f_rstd;")
            lines.append("  add.f32 %f_s1, %f_s1, %f_dy; fma.rn.f32 %f_s2, %f_dy, %f_x, %f_s2;")
            lines.append("  add.f32 %f_s1, %f_s1, %f_dy1; fma.rn.f32 %f_s2, %f_dy1, %f_x1, %f_s2;")
        return "\n".join(lines) + "\n"

    def _half_store_chunk(bd_pre: str, bx_pre: str, off_reg: str) -> str:
        """Computes dx from cached packed dy & x regs (w re-read from L1 if present) & stores v4.b32."""
        lines = []
        if has_weight:
            lines.append(f"  add.u64 %rd_t, %rdw, {off_reg}; ld.global.v4.b32 {{%bw0, %bw1, %bw2, %bw3}}, [%rd_t];")
        for i in range(4):
            lines.append(_unpack_half2(dt, f"{bd_pre}{i}", "%f_dy", "%f_dy1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
            lines.append(_unpack_half2(dt, f"{bx_pre}{i}", "%f_x", "%f_x1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
            if has_weight:
                lines.append(_unpack_half2(dt, f"%bw{i}", "%f_w", "%f_w1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
                lines.append("  mul.f32 %f_dy, %f_dy, %f_w; mul.f32 %f_dy1, %f_dy1, %f_w1;")
            lines.append("  sub.f32 %f_x, %f_x, %f_mean; mul.f32 %f_x, %f_x, %f_rstd;")
            lines.append("  sub.f32 %f_x1, %f_x1, %f_mean; mul.f32 %f_x1, %f_x1, %f_rstd;")
            lines.append("  sub.f32 %f_dy, %f_dy, %f_ds1; fma.rn.f32 %f_dy, %f_x, %f_nds2, %f_dy; mul.f32 %f_dy, %f_dy, %f_rstd;")
            lines.append("  sub.f32 %f_dy1, %f_dy1, %f_ds1; fma.rn.f32 %f_dy1, %f_x1, %f_nds2, %f_dy1; mul.f32 %f_dy1, %f_dy1, %f_rstd;")
            lines.append(_pack_half2(dt, f"{bd_pre}{i}", "%f_dy", "%f_dy1").rstrip("\n"))
        lines.append(f"  add.u64 %rd_t, %rd_rdx, {off_reg};")
        lines.append(f"  st.global.v4.b32 [%rd_t], {{{bd_pre}0, {bd_pre}1, {bd_pre}2, {bd_pre}3}};")
        return "\n".join(lines) + "\n"

    vec_body = ""
    if is_half:
        vec_body = f"""
  shl.b64 %rd_t, %rd_base, 1;
  add.u64 %rd_rdy, %rddy, %rd_t;
  add.u64 %rd_rx, %rdx, %rd_t;
  add.u64 %rd_rdx, %rddx, %rd_t;
  shr.b64 %rd_nvec, %rd_cols, 3;
  setp.le.u64 %p0, %rd_nvec, 64;
  @%p0 bra L_VWARP;
  setp.gt.u64 %p0, %rd_nvec, 512;
  @%p0 bra L_VSTREAM;

  // Tier 1b: 256-thread packed-b32 reg-cached 1-barrier path (512 < cols <= 4096)
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  add.u64 %rd_c2, %rd_c, 256;
  setp.lt.u64 %p5, %rd_c2, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  shl.b64 %rd_voff2, %rd_c2, 4;
  @!%p4 bra L_VB_RED;
{_half_acc_chunk("%bda", "%bxa", "%rd_voff")}  @!%p5 bra L_VB_RED;
{_half_acc_chunk("%bdb", "%bxb", "%rd_voff2")}L_VB_RED:
{red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  neg.f32 %f_nds2, %f_ds2;
  @!%p4 bra L_NEXT_ROW;
{_half_store_chunk("%bda", "%bxa", "%rd_voff")}  @!%p5 bra L_NEXT_ROW;
{_half_store_chunk("%bdb", "%bxb", "%rd_voff2")}  bra L_NEXT_ROW;

  // Tier 1a: Single-warp 0-barrier packed-b32 reg-cached path (cols <= 512: covers 256, 384, 512!)
  // Supports both 1-row/CTA (grid >= rows) and 8-rows/CTA (grid < rows: all 8 warps active!)
L_VWARP:
  @!%p6 setp.ge.u32 %p0, %r_tid, 32;
  @%p6 setp.lt.u32 %p0, %r_tid, 0;
  @%p0 bra L_DONE;
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_lane;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  add.u64 %rd_c2, %rd_c, 32;
  setp.lt.u64 %p5, %rd_c2, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  shl.b64 %rd_voff2, %rd_c2, 4;
  @!%p4 bra L_VW_RED;
{_half_acc_chunk("%bda", "%bxa", "%rd_voff")}  @!%p5 bra L_VW_RED;
{_half_acc_chunk("%bdb", "%bxb", "%rd_voff2")}L_VW_RED:
{w_red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  neg.f32 %f_nds2, %f_ds2;
  @!%p4 bra L_NEXT_ROW;
{_half_store_chunk("%bda", "%bxa", "%rd_voff")}  @!%p5 bra L_NEXT_ROW;
{_half_store_chunk("%bdb", "%bxb", "%rd_voff2")}  bra L_NEXT_ROW;

  // Tier 2: 128-bit streaming path (cols > 4096)
L_VSTREAM:
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_R:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VS_R_END;
  shl.b64 %rd_voff, %rd_c, 4;
{_half_acc_chunk("%bda", "%bxa", "%rd_voff")}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_R;
L_VS_R_END:
{red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  neg.f32 %f_nds2, %f_ds2;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_W:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_NEXT_ROW;
  shl.b64 %rd_voff, %rd_c, 4;
  add.u64 %rd_t, %rd_rdy, %rd_voff; ld.global.v4.b32 {{%bda0, %bda1, %bda2, %bda3}}, [%rd_t];
  add.u64 %rd_t, %rd_rx, %rd_voff;  ld.global.v4.b32 {{%bxa0, %bxa1, %bxa2, %bxa3}}, [%rd_t];
{_half_store_chunk("%bda", "%bxa", "%rd_voff")}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_W;
"""
    elif is_f32:
        def _f32_lp() -> str:
            ls = [
                "  add.u64 %rd_t, %rd_rdy, %rd_voff; ld.global.v4.f32 {%fd0, %fd1, %fd2, %fd3}, [%rd_t];",
                "  add.u64 %rd_t, %rd_rx, %rd_voff;  ld.global.v4.f32 {%fx0, %fx1, %fx2, %fx3}, [%rd_t];",
            ]
            if has_weight:
                ls.append("  add.u64 %rd_t, %rdw, %rd_voff; ld.global.v4.f32 {%fw0, %fw1, %fw2, %fw3}, [%rd_t];")
            for i in range(4):
                if has_weight:
                    ls.append(f"  mul.f32 %fd{i}, %fd{i}, %fw{i};")
                ls.append(f"  sub.f32 %fx{i}, %fx{i}, %f_mean; mul.f32 %fx{i}, %fx{i}, %f_rstd;")
                ls.append(f"  add.f32 %f_s1, %f_s1, %fd{i}; fma.rn.f32 %f_s2, %fd{i}, %fx{i}, %f_s2;")
            return "\n".join(ls) + "\n"

        def _f32_fs() -> str:
            ls = ["  neg.f32 %f_nds2, %f_ds2;"]
            for i in range(4):
                ls.append(f"  sub.f32 %fd{i}, %fd{i}, %f_ds1; fma.rn.f32 %fd{i}, %fx{i}, %f_nds2, %fd{i}; mul.f32 %fd{i}, %fd{i}, %f_rstd;")
            ls.append("  add.u64 %rd_t, %rd_rdx, %rd_voff; st.global.v4.f32 [%rd_t], {%fd0, %fd1, %fd2, %fd3};")
            return "\n".join(ls) + "\n"

        vec_body = f"""
  shl.b64 %rd_t, %rd_base, 2;
  add.u64 %rd_rdy, %rddy, %rd_t;
  add.u64 %rd_rx, %rdx, %rd_t;
  add.u64 %rd_rdx, %rddx, %rd_t;
  shr.b64 %rd_nvec, %rd_cols, 2;
  setp.le.u64 %p0, %rd_nvec, 32;
  @%p0 bra L_VWARP;
  setp.gt.u64 %p0, %rd_nvec, 256;
  @%p0 bra L_VSTREAM;

  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  @!%p4 bra L_VB_RED;
{_f32_lp()}L_VB_RED:
{red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  @!%p4 bra L_NEXT_ROW;
{_f32_fs()}  bra L_NEXT_ROW;

L_VWARP:
  @!%p6 setp.ge.u32 %p0, %r_tid, 32;
  @%p6 setp.lt.u32 %p0, %r_tid, 0;
  @%p0 bra L_DONE;
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_lane;
  setp.lt.u64 %p4, %rd_c, %rd_nvec;
  shl.b64 %rd_voff, %rd_c, 4;
  @!%p4 bra L_VW_RED;
{_f32_lp()}L_VW_RED:
{w_red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  @!%p4 bra L_NEXT_ROW;
{_f32_fs()}  bra L_NEXT_ROW;

L_VSTREAM:
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_R:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VS_R_END;
  shl.b64 %rd_voff, %rd_c, 4;
{_f32_lp()}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_R;
L_VS_R_END:
{red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  cvt.u64.u32 %rd_c, %r_tid;
L_VS_W:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_NEXT_ROW;
  shl.b64 %rd_voff, %rd_c, 4;
{_f32_lp()}{_f32_fs()}  add.u64 %rd_c, %rd_c, 256;
  bra L_VS_W;
"""

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .shared .align 4 .b8 smem[64];
  .reg .pred %p<7>;
  .reg .b16 %bh<2>;
  .reg .b32 %bda<4>, %bdb<4>, %bxa<4>, %bxb<4>, %bw<4>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rddy, %rdx, %rdm, %rdr, %rdw, %rddx, %rd_rows, %rd_cols, %rd_row, %rd_rstep, %rd_base, %rd_c, %rd_c2, %rd_idx, %rd_t, %rd_rdy, %rd_rx, %rd_rdx, %rd_nvec, %rd_voff, %rd_voff2;
  .reg .s64 %rd_st;
  .reg .f32 %f_dy, %f_dy1, %f_x, %f_x1, %f_w, %f_w1, %f_mean, %f_rstd, %f_xhat, %f_s1, %f_s2, %f_ds1, %f_ds2, %f_nds2, %f_invd, %f_tmp, %f_out;
  .reg .f32 %fd<4>, %fx<4>, %fw<4>;

  ld.param.u64 %rddy, [pdy];
  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdm, [pmean];
  ld.param.u64 %rdr, [prstd];
  {ld_w_param}
  ld.param.u64 %rddx, [pdx];
  ld.param.u64 %rd_rows, [p_rows];
  ld.param.u64 %rd_cols, [p_cols];

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_lane, %r_tid, 31;
  shr.b32 %r_warp, %r_tid, 5;
  mov.u32 %r_row, %ctaid.x;
  cvt.u64.u32 %rd_row, %r_row;
  mov.u32 %r_t, %nctaid.x;
  cvt.u64.u32 %rd_rstep, %r_t;
  setp.lt.u64 %p6, %rd_rstep, %rd_rows;
  setp.le.u64 %p0, %rd_cols, {512 if is_half else (128 if is_f32 else 0)};
  and.pred %p6, %p6, %p0;
  @%p6 shl.b64 %rd_row, %rd_row, 3;
  @%p6 cvt.u64.u32 %rd_t, %r_warp;
  @%p6 add.u64 %rd_row, %rd_row, %rd_t;
  @%p6 shl.b64 %rd_rstep, %rd_rstep, 3;

L_ROW_LOOP:
  setp.ge.u64 %p0, %rd_row, %rd_rows;
  @%p0 bra L_DONE;
  mul.lo.u64 %rd_base, %rd_row, %rd_cols;
  shl.b64 %rd_t, %rd_row, 2;
  add.u64 %rd_idx, %rdm, %rd_t;
  ld.global.f32 %f_mean, [%rd_idx];
  add.u64 %rd_idx, %rdr, %rd_t;
  ld.global.f32 %f_rstd, [%rd_idx];
{_align_check()}{vec_body}
L_SCAL:
  @%p6 bra L_SCAL_W;
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_tid;
L_R:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_R_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy_sc}{ld_x_sc}{ld_w_sc}{mul_dy_w_sc}  sub.f32 %f_xhat, %f_x, %f_mean;
  mul.f32 %f_xhat, %f_xhat, %f_rstd;
  add.f32 %f_s1, %f_s1, %f_dy;
  fma.rn.f32 %f_s2, %f_dy, %f_xhat, %f_s2;
  add.u64 %rd_c, %rd_c, 256;
  bra L_R;
L_R_END:
{red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  cvt.u64.u32 %rd_c, %r_tid;
L_W:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_NEXT_ROW;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy_sc}{ld_x_sc}{ld_w_sc}{mul_dy_w_sc}  sub.f32 %f_xhat, %f_x, %f_mean;
  mul.f32 %f_xhat, %f_xhat, %f_rstd;
  sub.f32 %f_out, %f_dy, %f_ds1;
  neg.f32 %f_tmp, %f_ds2;
  fma.rn.f32 %f_out, %f_xhat, %f_tmp, %f_out;
  mul.f32 %f_out, %f_out, %f_rstd;
{st_dx_sc}  add.u64 %rd_c, %rd_c, 256;
  bra L_W;
L_SCAL_W:
  mov.f32 %f_s1, 0f00000000;
  mov.f32 %f_s2, 0f00000000;
  cvt.u64.u32 %rd_c, %r_lane;
L_WR:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_WR_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy_sc}{ld_x_sc}{ld_w_sc}{mul_dy_w_sc}  sub.f32 %f_xhat, %f_x, %f_mean;
  mul.f32 %f_xhat, %f_xhat, %f_rstd;
  add.f32 %f_s1, %f_s1, %f_dy;
  fma.rn.f32 %f_s2, %f_dy, %f_xhat, %f_s2;
  add.u64 %rd_c, %rd_c, 32;
  bra L_WR;
L_WR_END:
{w_red_dual}  cvt.rn.f32.u64 %f_invd, %rd_cols;
  rcp.rn.f32 %f_invd, %f_invd;
  mul.f32 %f_ds1, %f_ds1, %f_invd;
  mul.f32 %f_ds2, %f_ds2, %f_invd;
  cvt.u64.u32 %rd_c, %r_lane;
L_WW:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_NEXT_ROW;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_dy_sc}{ld_x_sc}{ld_w_sc}{mul_dy_w_sc}  sub.f32 %f_xhat, %f_x, %f_mean;
  mul.f32 %f_xhat, %f_xhat, %f_rstd;
  sub.f32 %f_out, %f_dy, %f_ds1;
  neg.f32 %f_tmp, %f_ds2;
  fma.rn.f32 %f_out, %f_xhat, %f_tmp, %f_out;
  mul.f32 %f_out, %f_out, %f_rstd;
{st_dx_sc}  add.u64 %rd_c, %rd_c, 32;
  bra L_WW;
L_NEXT_ROW:
  add.u64 %rd_row, %rd_row, %rd_rstep;
  setp.lt.u64 %p0, %rd_row, %rd_rows;
  @!%p0 bra L_DONE;
  @!%p6 bar.sync 0;
  bra L_ROW_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# 3 & 4. LayerNorm Backward dw/db (2x-unrolled 8-row/warp 128-bit v4.b32 & 4-row/warp v4.f32)
# ---------------------------------------------------------------------------


def _emit_ln_dwdb_core(dt: str, want_dw: bool, want_db: bool, split: bool) -> Tuple[str, str]:
    name = (
        f"alien_ln_bwd_dwdb_s1_{dt}_w{int(want_dw)}_b{int(want_db)}"
        if split else f"alien_ln_bwd_dwdb_{dt}_w{int(want_dw)}_b{int(want_db)}"
    )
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
    params_str = ",\n  ".join(params)
    ld_dw_p = "ld.param.u64 %rddw, [pdw];" if want_dw else ""
    ld_db_p = "ld.param.u64 %rddb, [pdb];" if want_db else ""

    is_half = dt in ("bf16", "f16")
    is_f32 = dt == "f32"
    v_lanes = 8 if is_half else (4 if is_f32 else 0)

    ld_dy_sc = _emit_load_as_f32("%f_dy", "%rddy", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0")
    ld_x_sc = _emit_load_as_f32("%f_x", "%rdx", "%rd_idx", dt, "%rd_t", "%r_t", "%bh0") if want_dw else ""
    acc_db_sc = "  add.f32 %f_db, %f_db, %f_dy;\n" if want_db else ""
    acc_dw_sc = (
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

    if split:
        st_dw_ep = (
            "  mad.lo.u64 %rd_out, %rd_cy, %rd_cols, %rd_c;\n"
            "  shl.b64 %rd_t, %rd_out, 2;\n"
            "  add.u64 %rd_t, %rddw, %rd_t;\n"
            "  st.global.f32 [%rd_t], %f_dw;\n"
        ) if want_dw else ""
        st_db_ep = (
            "  mad.lo.u64 %rd_out, %rd_cy, %rd_cols, %rd_c;\n"
            "  shl.b64 %rd_t, %rd_out, 2;\n"
            "  add.u64 %rd_t, %rddb, %rd_t;\n"
            "  st.global.f32 [%rd_t], %f_db;\n"
        ) if want_db else ""
    else:
        st_dw_ep = _emit_store_from_f32("%f_dw", "%rddw", "%rd_c", dt, "%rd_t", "%r_t", "%bh0", "%p3") if want_dw else ""
        st_db_ep = _emit_store_from_f32("%f_db", "%rddb", "%rd_c", dt, "%rd_t", "%r_t", "%bh0", "%p3") if want_db else ""

    smem_decl = (
        ("  .shared .align 16 .b8 smem_dw[1024];\n" if want_dw else "")
        + ("  .shared .align 16 .b8 smem_db[1024];\n" if want_db else "")
    )

    if split:
        row_range_setup = """  mov.u32 %r_ctay, %ctaid.y;
  mov.u32 %r_ny, %nctaid.y;
  cvt.u64.u32 %rd_cy, %r_ctay;
  cvt.u64.u32 %rd_ny, %r_ny;
  add.u64 %rd_chunk, %rd_rows, %rd_ny;
  sub.u64 %rd_chunk, %rd_chunk, 1;
  div.u64 %rd_chunk, %rd_chunk, %rd_ny;
  mul.lo.u64 %rd_r0, %rd_cy, %rd_chunk;
  add.u64 %rd_end, %rd_r0, %rd_chunk;
  min.u64 %rd_end, %rd_end, %rd_rows;
"""
    else:
        row_range_setup = """  mov.u64 %rd_r0, 0;
  mov.u64 %rd_end, %rd_rows;
"""

    def _fold_smem(sname: str, dst: str) -> str:
        return (
            f"  mov.u32 %r_smb, {sname};\n"
            "  shl.b32 %r_sm, %r_lane, 2;\n"
            "  add.u32 %r_sm, %r_smb, %r_sm;\n"
            f"  ld.shared.f32 {dst}, [%r_sm];\n"
            f"  ld.shared.f32 %f_tmp, [%r_sm+128]; add.f32 {dst}, {dst}, %f_tmp;\n"
            f"  ld.shared.f32 %f_tmp, [%r_sm+256]; add.f32 {dst}, {dst}, %f_tmp;\n"
            f"  ld.shared.f32 %f_tmp, [%r_sm+384]; add.f32 {dst}, {dst}, %f_tmp;\n"
            f"  ld.shared.f32 %f_tmp, [%r_sm+512]; add.f32 {dst}, {dst}, %f_tmp;\n"
            f"  ld.shared.f32 %f_tmp, [%r_sm+640]; add.f32 {dst}, {dst}, %f_tmp;\n"
            f"  ld.shared.f32 %f_tmp, [%r_sm+768]; add.f32 {dst}, {dst}, %f_tmp;\n"
            f"  ld.shared.f32 %f_tmp, [%r_sm+896]; add.f32 {dst}, {dst}, %f_tmp;\n"
        )

    red_dw = _fold_smem("smem_dw", "%f_dw") if want_dw else ""
    red_db = _fold_smem("smem_db", "%f_db") if want_db else ""

    vec_section = ""
    if is_half or is_f32:
        mask_c = 7 if is_half else 3
        elem_shift = 1 if is_half else 2
        row_step = 64 if is_half else 32
        row_step_shift = 6 if is_half else 5
        bfly_masks = (16, 8, 4) if is_half else (16, 8)
        cg_mask = 3 if is_half else 7
        sr_shift = 2 if is_half else 3
        v_shift = 3 if is_half else 2
        subrow0_lim = 4 if is_half else 8

        align_lines = [
            f"  and.b64 %rd_t, %rd_cols, {mask_c};",
            "  setp.ne.u64 %p1, %rd_t, 0;",
            "  @%p1 bra L_SCAL;",
            "  mov.u64 %rd_t, %rddy;",
        ]
        if want_dw:
            align_lines.append("  or.b64 %rd_t, %rd_t, %rdx;")
        align_lines.extend([
            "  and.b64 %rd_t, %rd_t, 15;",
            "  setp.ne.u64 %p1, %rd_t, 0;",
            "  @%p1 bra L_SCAL;",
        ])

        init_accs = []
        for i in range(v_lanes):
            if want_dw:
                init_accs.append(f"  mov.f32 %adw{i}, 0f00000000;")
            if want_db:
                init_accs.append(f"  mov.f32 %adb{i}, 0f00000000;")

        def _half_acc_regs(bd_pre: str, bx_pre: str, m_reg: str, r_reg: str) -> str:
            lines = []
            for i in range(4):
                lo, hi = 2 * i, 2 * i + 1
                lines.append(_unpack_half2(dt, f"{bd_pre}{i}", "%fd0", "%fd1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
                if want_db:
                    lines.append(f"  add.f32 %adb{lo}, %adb{lo}, %fd0; add.f32 %adb{hi}, %adb{hi}, %fd1;")
                if want_dw:
                    lines.append(_unpack_half2(dt, f"{bx_pre}{i}", "%fx0", "%fx1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
                    lines.append(f"  sub.f32 %fx0, %fx0, {m_reg}; mul.f32 %fx0, %fx0, {r_reg};")
                    lines.append(f"  sub.f32 %fx1, %fx1, {m_reg}; mul.f32 %fx1, %fx1, {r_reg};")
                    lines.append(f"  fma.rn.f32 %adw{lo}, %fd0, %fx0, %adw{lo}; fma.rn.f32 %adw{hi}, %fd1, %fx1, %adw{hi};")
            return "\n".join(lines) + "\n"

        def _f32_row_body(dy_ptr: str, x_ptr: str, row_reg: str) -> str:
            lines = [f"  ld.global.v4.f32 {{%fd0, %fd1, %fd2, %fd3}}, [{dy_ptr}];"]
            if want_dw:
                lines.append(f"  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [{x_ptr}];")
                lines.append(f"  shl.b64 %rd_t, {row_reg}, 2; add.u64 %rd_t, %rdm, %rd_t; ld.global.f32 %f_mean, [%rd_t];")
                lines.append(f"  shl.b64 %rd_t, {row_reg}, 2; add.u64 %rd_t, %rdr, %rd_t; ld.global.f32 %f_rstd, [%rd_t];")
            for i in range(4):
                if want_db:
                    lines.append(f"  add.f32 %adb{i}, %adb{i}, %fd{i};")
                if want_dw:
                    lines.append(f"  sub.f32 %fx{i}, %fx{i}, %f_mean; mul.f32 %fx{i}, %fx{i}, %f_rstd;")
                    lines.append(f"  fma.rn.f32 %adw{i}, %fd{i}, %fx{i}, %adw{i};")
            return "\n".join(lines) + "\n"

        if is_half:
            # 2x unrolled main loop: hoists BOTH row0 and row0+64 v4.b32 loads in flight simultaneously!
            mr_u2 = (
                "  shl.b64 %rd_t, %rd_r, 2; add.u64 %rd_t, %rdm, %rd_t; ld.global.f32 %f_mean, [%rd_t];\n"
                "  shl.b64 %rd_t, %rd_r, 2; add.u64 %rd_t, %rdr, %rd_t; ld.global.f32 %f_rstd, [%rd_t];\n"
                "  shl.b64 %rd_t, %rd_r2, 2; add.u64 %rd_t, %rdm, %rd_t; ld.global.f32 %f_mean2, [%rd_t];\n"
                "  shl.b64 %rd_t, %rd_r2, 2; add.u64 %rd_t, %rdr, %rd_t; ld.global.f32 %f_rstd2, [%rd_t];\n"
            ) if want_dw else ""
            ld_x_u2 = (
                "  ld.global.v4.b32 {%bx0, %bx1, %bx2, %bx3}, [%rd_px];\n"
                "  add.u64 %rd_t, %rd_px, %rd_bstr; ld.global.v4.b32 {%bx4, %bx5, %bx6, %bx7}, [%rd_t];\n"
            ) if want_dw else ""
            mr_u1 = (
                "  shl.b64 %rd_t, %rd_r, 2; add.u64 %rd_t, %rdm, %rd_t; ld.global.f32 %f_mean, [%rd_t];\n"
                "  shl.b64 %rd_t, %rd_r, 2; add.u64 %rd_t, %rdr, %rd_t; ld.global.f32 %f_rstd, [%rd_t];\n"
            ) if want_dw else ""
            ld_x_u1 = "  ld.global.v4.b32 {%bx0, %bx1, %bx2, %bx3}, [%rd_px];\n" if want_dw else ""
            row_loop = f"""  shl.b64 %rd_bstr2, %rd_bstr, 1;
L_V_ROW2:
  add.u64 %rd_r2, %rd_r, {row_step};
  setp.ge.u64 %p1, %rd_r2, %rd_end;
  @%p1 bra L_V_ROW1;
  ld.global.v4.b32 {{%bd0, %bd1, %bd2, %bd3}}, [%rd_pdy];
  add.u64 %rd_t, %rd_pdy, %rd_bstr; ld.global.v4.b32 {{%bd4, %bd5, %bd6, %bd7}}, [%rd_t];
{ld_x_u2}{mr_u2}{_half_acc_regs("%bd", "%bx", "%f_mean", "%f_rstd")}{_half_acc_regs("%bd", "%bx", "%f_mean2", "%f_rstd2").replace("%bd0", "%bd4").replace("%bd1", "%bd5").replace("%bd2", "%bd6").replace("%bd3", "%bd7").replace("%bx0", "%bx4").replace("%bx1", "%bx5").replace("%bx2", "%bx6").replace("%bx3", "%bx7")}  add.u64 %rd_r, %rd_r, {row_step * 2};
  add.u64 %rd_pdy, %rd_pdy, %rd_bstr2;
  add.u64 %rd_px, %rd_px, %rd_bstr2;
  bra L_V_ROW2;
L_V_ROW1:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_V_BFLY;
  ld.global.v4.b32 {{%bd0, %bd1, %bd2, %bd3}}, [%rd_pdy];
{ld_x_u1}{mr_u1}{_half_acc_regs("%bd", "%bx", "%f_mean", "%f_rstd")}  add.u64 %rd_r, %rd_r, {row_step};
  add.u64 %rd_pdy, %rd_pdy, %rd_bstr;
  add.u64 %rd_px, %rd_px, %rd_bstr;
  bra L_V_ROW1;
"""
        else:
            row_loop = f"""L_V_ROW1:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_V_BFLY;
{_f32_row_body("%rd_pdy", "%rd_px", "%rd_r")}  add.u64 %rd_r, %rd_r, {row_step};
  add.u64 %rd_pdy, %rd_pdy, %rd_bstr;
  add.u64 %rd_px, %rd_px, %rd_bstr;
  bra L_V_ROW1;
"""

        bfly_lines = []
        for m in bfly_masks:
            for i in range(v_lanes):
                if want_dw:
                    bfly_lines.append(f"  shfl.sync.bfly.b32 %f_tmp, %adw{i}, {m}, 0x1f, 0xffffffff; add.f32 %adw{i}, %adw{i}, %f_tmp;")
                if want_db:
                    bfly_lines.append(f"  shfl.sync.bfly.b32 %f_tmp, %adb{i}, {m}, 0x1f, 0xffffffff; add.f32 %adb{i}, %adb{i}, %f_tmp;")

        sm_st = [
            f"  setp.ge.u32 %p2, %r_lane, {subrow0_lim};",
            "  @%p2 bra L_V_SYNC;",
            "  shl.b32 %r_sm, %r_warp, 7;",
            f"  shl.b32 %r_t, %r_cg, {v_shift + 2};",
            "  add.u32 %r_sm, %r_sm, %r_t;",
        ]
        if want_dw:
            sm_st.append("  mov.u32 %r_smb, smem_dw; add.u32 %r_t, %r_smb, %r_sm;")
            sm_st.append("  st.shared.v4.f32 [%r_t], {%adw0, %adw1, %adw2, %adw3};")
            if is_half:
                sm_st.append("  st.shared.v4.f32 [%r_t+16], {%adw4, %adw5, %adw6, %adw7};")
        if want_db:
            sm_st.append("  mov.u32 %r_smb, smem_db; add.u32 %r_t, %r_smb, %r_sm;")
            sm_st.append("  st.shared.v4.f32 [%r_t], {%adb0, %adb1, %adb2, %adb3};")
            if is_half:
                sm_st.append("  st.shared.v4.f32 [%r_t+16], {%adb4, %adb5, %adb6, %adb7};")

        vec_section = (
            "\n".join(align_lines)
            + "\n"
            + "\n".join(init_accs)
            + f"""
  and.b32 %r_cg, %r_lane, {cg_mask};
  shr.b32 %r_sr, %r_lane, {sr_shift};
  shl.b32 %r_t, %r_cta, 5;
  shl.b32 %r_sm, %r_cg, {v_shift};
  add.u32 %r_sm, %r_t, %r_sm;
  cvt.u64.u32 %rd_vc, %r_sm;
  setp.ge.u64 %p4, %rd_vc, %rd_cols;
  @%p4 bra L_V_BFLY;

  shl.b32 %r_t, %r_warp, {5 - sr_shift};
  add.u32 %r_t, %r_t, %r_sr;
  cvt.u64.u32 %rd_t, %r_t;
  add.u64 %rd_r, %rd_r0, %rd_t;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_vc;
  shl.b64 %rd_t, %rd_idx, {elem_shift};
  add.u64 %rd_pdy, %rddy, %rd_t;
  add.u64 %rd_px, %rdx, %rd_t;
  shl.b64 %rd_bstr, %rd_cols, {elem_shift + row_step_shift};
{row_loop}
L_V_BFLY:
"""
            + "\n".join(bfly_lines)
            + "\n"
            + "\n".join(sm_st)
            + "\nL_V_SYNC:\n  bra L_EPILOGUE;\n"
        )
    else:
        vec_section = "  bra L_SCAL;\n"

    smem_dw_sc = (
        "  mov.u32 %r_smb, smem_dw;\n"
        "  shl.b32 %r_sm, %r_tid, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  st.shared.f32 [%r_sm], %f_dw;\n"
    ) if want_dw else ""
    smem_db_sc = (
        "  mov.u32 %r_smb, smem_db;\n"
        "  shl.b32 %r_sm, %r_tid, 2;\n"
        "  add.u32 %r_sm, %r_smb, %r_sm;\n"
        "  st.shared.f32 [%r_sm], %f_db;\n"
    ) if want_db else ""

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
{smem_decl}  .reg .pred %p<6>;
  .reg .b16 %bh<2>;
  .reg .b32 %bd<8>, %bx<8>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_cta, %r_ctay, %r_ny, %r_col, %r_smb, %r_sm, %r_t, %r_cg, %r_sr;
  .reg .s32 %rs0;
  .reg .u64 %rddy, %rdx, %rdm, %rdr, %rddw, %rddb, %rd_rows, %rd_cols, %rd_c, %rd_vc, %rd_r0, %rd_r, %rd_r2, %rd_end, %rd_idx, %rd_stride, %rd_bstr, %rd_bstr2, %rd_pdy, %rd_px, %rd_t, %rd_out, %rd_cy, %rd_ny, %rd_chunk;
  .reg .s64 %rd_st;
  .reg .f32 %f_dy, %f_x, %f_mean, %f_rstd, %f_mean2, %f_rstd2, %f_xhat, %f_dw, %f_db, %f_tmp;
  .reg .f32 %fd<4>, %fx<4>, %adw<8>, %adb<8>;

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
  setp.ge.u64 %p0, %rd_c, %rd_cols;
{row_range_setup}{vec_section}
L_SCAL:
  mov.f32 %f_dw, 0f00000000;
  mov.f32 %f_db, 0f00000000;
  @%p0 bra L_SCAL_SMEM;
  cvt.u64.u32 %rd_t, %r_warp;
  add.u64 %rd_r, %rd_r0, %rd_t;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_c;
  shl.b64 %rd_stride, %rd_cols, 3;
L_ROW:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_SCAL_SMEM;
{ld_dy_sc}{ld_x_sc}{acc_db_sc}{acc_dw_sc}  add.u64 %rd_r, %rd_r, 8;
  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_ROW;

L_SCAL_SMEM:
{smem_dw_sc}{smem_db_sc}
L_EPILOGUE:
  bar.sync 0;
  setp.ne.u32 %p2, %r_warp, 0;
  @%p2 bra L_DONE;
  @%p0 bra L_DONE;
{red_dw}{red_db}{st_dw_ep}{st_db_ep}L_DONE:
  ret;
}}
"""
    return name, ptx


def layernorm_row_grid(dt: str, rows: int, cols: int) -> int:
    """Optimal grid.x for emit_layernorm_fwd_ptx / emit_layernorm_bwd_dx_ptx (bx=256).

    Returns ceil(rows / 8) for narrow rows (cols <= 512 BF16/FP16 or cols <= 128 FP32)
    so all 8 warps per CTA normalize 8 distinct rows concurrently with 0 barriers (~2x faster
    than gx=rows); returns rows otherwise. Both gx=rows and gx=ceil(rows/8) are accepted.
    """
    if rows <= 1:
        return max(1, rows)
    if (dt in ("bf16", "f16") and cols <= 512) or (dt == "f32" and cols <= 128):
        return (rows + 7) // 8
    return rows


def emit_layernorm_bwd_dwdb_ptx(dt: str, want_dw: bool, want_db: bool) -> Tuple[str, str]:
    return _emit_ln_dwdb_core(dt, want_dw, want_db, split=False)


def emit_layernorm_bwd_dwdb_split_ptx(dt: str, want_dw: bool, want_db: bool) -> Tuple[str, str]:
    return _emit_ln_dwdb_core(dt, want_dw, want_db, split=True)


# ---------------------------------------------------------------------------
# 5 & 6. Column Reductions (2x-unrolled 8-row/warp 128-bit v4.b32 & 4-row/warp v4.f32)
# ---------------------------------------------------------------------------


def _emit_reduce_col_core(op: str, in_dt: str, out_dt: str, split: bool) -> Tuple[str, str]:
    """128-bit vectorized column reduction [rows, cols] -> [cols] (or FP32 [n_splits, cols]).

    Launch ABI (exact drop-in): gx = ceil(cols / 32), gy = (n_splits if split else 1), bx = 256.
    Supports ops: sum, mean (non-split), amax, amin. Handles partial column tiles (e.g. cols=8,16,24)
    at full 128-bit width and routes unaligned or odd-width inputs safely to scalar fallback.
    """
    name = f"alien_red_col_s1_{op}_{in_dt}" if split else f"alien_red_col_{op}_{in_dt}_{out_dt}"
    if op in ("sum", "mean"):
        init_v = "0f00000000"
        comb = "add.f32"
    elif op == "amax":
        init_v = "0fFF800000"
        comb = "max.NaN.f32"
    elif op == "amin":
        init_v = "0f7F800000"
        comb = "min.NaN.f32"
    else:
        raise ValueError(f"Unsupported reduce_col op: {op}")

    is_half = in_dt in ("bf16", "f16")
    is_f32 = in_dt == "f32"
    v_lanes = 8 if is_half else (4 if is_f32 else 0)

    ld_x_sc = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", in_dt, "%rd_t", "%r_t", "%bh0")
    post = "  cvt.rn.f32.u64 %f_d, %rd_rows;\n  div.rn.f32 %f_acc, %f_acc, %f_d;\n" if (not split and op == "mean") else ""
    if split:
        st_y = (
            "  mad.lo.u64 %rd_out, %rd_cy, %rd_cols, %rd_c;\n"
            "  shl.b64 %rd_t, %rd_out, 2;\n"
            "  add.u64 %rd_t, %rdy, %rd_t;\n"
            "  st.global.f32 [%rd_t], %f_acc;\n"
        )
    else:
        st_y = _emit_store_from_f32("%f_acc", "%rdy", "%rd_c", out_dt, "%rd_t", "%r_t", "%bh0", "%p3")

    if split:
        row_range_setup = """  mov.u32 %r_ctay, %ctaid.y;
  mov.u32 %r_ny, %nctaid.y;
  cvt.u64.u32 %rd_cy, %r_ctay;
  cvt.u64.u32 %rd_ny, %r_ny;
  add.u64 %rd_chunk, %rd_rows, %rd_ny;
  sub.u64 %rd_chunk, %rd_chunk, 1;
  div.u64 %rd_chunk, %rd_chunk, %rd_ny;
  mul.lo.u64 %rd_r0, %rd_cy, %rd_chunk;
  add.u64 %rd_end, %rd_r0, %rd_chunk;
  min.u64 %rd_end, %rd_end, %rd_rows;
"""
    else:
        row_range_setup = """  mov.u64 %rd_r0, 0;
  mov.u64 %rd_end, %rd_rows;
"""

    vec_section = ""
    if is_half or is_f32:
        mask_c = 7 if is_half else 3
        elem_shift = 1 if is_half else 2
        row_step = 64 if is_half else 32
        row_step_shift = 6 if is_half else 5
        bfly_masks = (16, 8, 4) if is_half else (16, 8)
        cg_mask = 3 if is_half else 7
        sr_shift = 2 if is_half else 3
        v_shift = 3 if is_half else 2
        subrow0_lim = 4 if is_half else 8

        init_accs = "\n".join(f"  mov.f32 %a{i}, {init_v};" for i in range(v_lanes))

        def _half_upd(b_pre: str) -> str:
            lines = []
            for i in range(4):
                lo, hi = 2 * i, 2 * i + 1
                lines.append(_unpack_half2(in_dt, f"{b_pre}{i}", "%f0", "%f1", "%r_t", "%bh0", "%bh1").rstrip("\n"))
                lines.append(f"  {comb} %a{lo}, %a{lo}, %f0; {comb} %a{hi}, %a{hi}, %f1;")
            return "\n".join(lines) + "\n"

        if is_half:
            row_loop = f"""  shl.b64 %rd_bstr2, %rd_bstr, 1;
L_V_ROW2:
  add.u64 %rd_r2, %rd_r, {row_step};
  setp.ge.u64 %p1, %rd_r2, %rd_end;
  @%p1 bra L_V_ROW1;
  ld.global.v4.b32 {{%bx0, %bx1, %bx2, %bx3}}, [%rd_px];
  add.u64 %rd_t, %rd_px, %rd_bstr; ld.global.v4.b32 {{%bx4, %bx5, %bx6, %bx7}}, [%rd_t];
{_half_upd("%bx")}{_half_upd("%bx").replace("%bx0", "%bx4").replace("%bx1", "%bx5").replace("%bx2", "%bx6").replace("%bx3", "%bx7")}  add.u64 %rd_r, %rd_r, {row_step * 2};
  add.u64 %rd_px, %rd_px, %rd_bstr2;
  bra L_V_ROW2;
L_V_ROW1:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_V_BFLY;
  ld.global.v4.b32 {{%bx0, %bx1, %bx2, %bx3}}, [%rd_px];
{_half_upd("%bx")}  add.u64 %rd_r, %rd_r, {row_step};
  add.u64 %rd_px, %rd_px, %rd_bstr;
  bra L_V_ROW1;
"""
        else:
            f32_u = "".join(f"  {comb} %a{i}, %a{i}, %fx{i};\n" for i in range(4))
            f32_u2 = "".join(f"  {comb} %a{i}, %a{i}, %fy{i};\n" for i in range(4))
            row_loop = f"""  shl.b64 %rd_bstr2, %rd_bstr, 1;
L_V_ROW2:
  add.u64 %rd_r2, %rd_r, {row_step};
  setp.ge.u64 %p1, %rd_r2, %rd_end;
  @%p1 bra L_V_ROW1;
  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [%rd_px];
  add.u64 %rd_t, %rd_px, %rd_bstr; ld.global.v4.f32 {{%fy0, %fy1, %fy2, %fy3}}, [%rd_t];
{f32_u}{f32_u2}  add.u64 %rd_r, %rd_r, {row_step * 2};
  add.u64 %rd_px, %rd_px, %rd_bstr2;
  bra L_V_ROW2;
L_V_ROW1:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_V_BFLY;
  ld.global.v4.f32 {{%fx0, %fx1, %fx2, %fx3}}, [%rd_px];
{f32_u}  add.u64 %rd_r, %rd_r, {row_step};
  add.u64 %rd_px, %rd_px, %rd_bstr;
  bra L_V_ROW1;
"""

        bfly = "\n".join(
            f"  shfl.sync.bfly.b32 %f_tmp, %a{i}, {m}, 0x1f, 0xffffffff; {comb} %a{i}, %a{i}, %f_tmp;"
            for m in bfly_masks
            for i in range(v_lanes)
        )
        sm_st = (
            f"  setp.ge.u32 %p2, %r_lane, {subrow0_lim};\n"
            "  @%p2 bra L_EPILOGUE;\n"
            "  shl.b32 %r_sm, %r_warp, 7;\n"
            f"  shl.b32 %r_t, %r_cg, {v_shift + 2};\n"
            "  add.u32 %r_sm, %r_sm, %r_t;\n"
            "  mov.u32 %r_smb, smem; add.u32 %r_t, %r_smb, %r_sm;\n"
            "  st.shared.v4.f32 [%r_t], {%a0, %a1, %a2, %a3};\n"
            + ("  st.shared.v4.f32 [%r_t+16], {%a4, %a5, %a6, %a7};\n" if is_half else "")
            + "  bra L_EPILOGUE;\n"
        )
        vec_section = f"""  and.b64 %rd_t, %rd_cols, {mask_c};
  setp.ne.u64 %p1, %rd_t, 0;
  @%p1 bra L_SCAL;
  and.b64 %rd_t, %rdx, 15;
  setp.ne.u64 %p1, %rd_t, 0;
  @%p1 bra L_SCAL;
{init_accs}
  and.b32 %r_cg, %r_lane, {cg_mask};
  shr.b32 %r_sr, %r_lane, {sr_shift};
  shl.b32 %r_t, %r_cta, 5;
  shl.b32 %r_sm, %r_cg, {v_shift};
  add.u32 %r_sm, %r_t, %r_sm;
  cvt.u64.u32 %rd_vc, %r_sm;
  setp.ge.u64 %p4, %rd_vc, %rd_cols;
  @%p4 bra L_V_BFLY;

  shl.b32 %r_t, %r_warp, {5 - sr_shift};
  add.u32 %r_t, %r_t, %r_sr;
  cvt.u64.u32 %rd_t, %r_t;
  add.u64 %rd_r, %rd_r0, %rd_t;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_vc;
  shl.b64 %rd_t, %rd_idx, {elem_shift};
  add.u64 %rd_px, %rdx, %rd_t;
  shl.b64 %rd_bstr, %rd_cols, {elem_shift + row_step_shift};
{row_loop}
L_V_BFLY:
{bfly}
{sm_st}"""
    else:
        vec_section = "  bra L_SCAL;\n"

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_rows,
  .param .s64 p_cols
)
{{
  .shared .align 16 .b8 smem[1024];
  .reg .pred %p<6>;
  .reg .b16 %bh<2>;
  .reg .b32 %bx<8>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_cta, %r_ctay, %r_ny, %r_col, %r_smb, %r_sm, %r_t, %r_cg, %r_sr;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdy, %rd_rows, %rd_cols, %rd_c, %rd_vc, %rd_r0, %rd_r, %rd_r2, %rd_end, %rd_idx, %rd_stride, %rd_bstr, %rd_bstr2, %rd_px, %rd_t, %rd_out, %rd_cy, %rd_ny, %rd_chunk;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f1, %f_acc, %f_tmp, %f_d;
  .reg .f32 %a<8>, %fx<4>, %fy<4>;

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
  setp.ge.u64 %p0, %rd_c, %rd_cols;
{row_range_setup}{vec_section}
L_SCAL:
  mov.f32 %f_acc, {init_v};
  @%p0 bra L_SCAL_SMEM;
  cvt.u64.u32 %rd_t, %r_warp;
  add.u64 %rd_r, %rd_r0, %rd_t;
  mad.lo.u64 %rd_idx, %rd_r, %rd_cols, %rd_c;
  shl.b64 %rd_stride, %rd_cols, 3;
L_ROW:
  setp.ge.u64 %p1, %rd_r, %rd_end;
  @%p1 bra L_SCAL_SMEM;
{ld_x_sc}  {comb} %f_acc, %f_acc, %f0;
  add.u64 %rd_r, %rd_r, 8;
  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_ROW;

L_SCAL_SMEM:
  mov.u32 %r_smb, smem;
  shl.b32 %r_sm, %r_tid, 2;
  add.u32 %r_sm, %r_smb, %r_sm;
  st.shared.f32 [%r_sm], %f_acc;

L_EPILOGUE:
  bar.sync 0;
  setp.ne.u32 %p2, %r_warp, 0;
  @%p2 bra L_DONE;
  @%p0 bra L_DONE;
  mov.u32 %r_smb, smem;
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


def emit_reduce_col_ptx(op: str, in_dt: str, out_dt: str) -> Tuple[str, str]:
    return _emit_reduce_col_core(op, in_dt, out_dt, split=False)


def emit_reduce_col_split_ptx(op: str, in_dt: str) -> Tuple[str, str]:
    return _emit_reduce_col_core(op, in_dt, "f32", split=True)


# ---------------------------------------------------------------------------
# 7. Last-Dim Reduction (128-bit v4.b32 / v4.f32 + 0-barrier single-warp fast path)
# ---------------------------------------------------------------------------


def emit_reduce_last_ptx(op: str, in_dt: str, out_dt: str) -> Tuple[str, str]:
    """128-bit vectorized warp/block last-dim reduction [rows, cols] -> [rows]."""
    name = f"alien_red_last_{op}_{in_dt}_{out_dt}"
    if op in ("sum", "mean"):
        init_v = "0f00000000"
        comb = "add.f32"
        red_op = "sum"
    elif op == "amax":
        init_v = "0fFF800000"
        comb = "max.NaN.f32"
        red_op = "amax"
    else:
        raise ValueError(f"Unsupported reduce_last op: {op}")

    ld_x_sc = _emit_load_as_f32("%f0", "%rdx", "%rd_idx", in_dt, "%rd_t", "%r_t", "%bh0")
    st_y = _emit_store_from_f32("%f_res", "%rdy", "%rd_row", out_dt, "%rd_t", "%r_t", "%bh0", "%p3")
    post = "  cvt.rn.f32.u64 %f_d, %rd_cols;\n  div.rn.f32 %f_res, %f_res, %f_d;\n" if op == "mean" else ""
    red_1 = _block_reduce_1bar(red_op, "%f_acc", "%f_res", "smem", 0, "%r_lane", "%r_warp", "%f_tmp", "%r_sm", "%p1")
    w_red = _warp_reduce(red_op, "%f_acc", "%f_tmp") + "  mov.f32 %f_res, %f_acc;\n"

    is_half = in_dt in ("bf16", "f16")
    is_f32 = in_dt == "f32"

    vec_body = ""
    if is_half or is_f32:
        mask_c = 7 if is_half else 3
        vec_shift = 3 if is_half else 2
        elem_shift = 1 if is_half else 2
        if is_half:
            load_upd = (
                "  ld.global.v4.b32 {%bx0, %bx1, %bx2, %bx3}, [%rd_t];\n"
                + "".join(
                    _unpack_half2(in_dt, f"%bx{i}", "%f0", "%f1", "%r_t", "%bh0", "%bh1")
                    + f"  {comb} %f_acc, %f_acc, %f0; {comb} %f_acc, %f_acc, %f1;\n"
                    for i in range(4)
                )
            )
        else:
            load_upd = (
                "  ld.global.v4.f32 {%fx0, %fx1, %fx2, %fx3}, [%rd_t];\n"
                + "".join(f"  {comb} %f_acc, %f_acc, %fx{i};\n" for i in range(4))
            )
        vec_body = f"""  and.b64 %rd_t, %rd_cols, {mask_c};
  setp.ne.u64 %p0, %rd_t, 0;
  @%p0 bra L_SCAL;
  and.b64 %rd_t, %rdx, 15;
  setp.ne.u64 %p0, %rd_t, 0;
  @%p0 bra L_SCAL;
  shl.b64 %rd_t, %rd_base, {elem_shift};
  add.u64 %rd_rx, %rdx, %rd_t;
  shr.b64 %rd_nvec, %rd_cols, {vec_shift};
  setp.le.u64 %p0, %rd_nvec, 64;
  @%p0 bra L_VWARP;

  mov.f32 %f_acc, {init_v};
  cvt.u64.u32 %rd_c, %r_tid;
L_VC:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VC_END;
  shl.b64 %rd_t, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_t;
{load_upd}  add.u64 %rd_c, %rd_c, 256;
  bra L_VC;
L_VC_END:
{red_1}  setp.ne.u32 %p2, %r_tid, 0;
  @%p2 bra L_DONE;
{post}{st_y}  bra L_DONE;

L_VWARP:
  setp.ge.u32 %p0, %r_tid, 32;
  @%p0 bra L_DONE;
  mov.f32 %f_acc, {init_v};
  cvt.u64.u32 %rd_c, %r_tid;
L_VWC:
  setp.ge.u64 %p0, %rd_c, %rd_nvec;
  @%p0 bra L_VWC_END;
  shl.b64 %rd_t, %rd_c, 4;
  add.u64 %rd_t, %rd_rx, %rd_t;
{load_upd}  add.u64 %rd_c, %rd_c, 32;
  bra L_VWC;
L_VWC_END:
{w_red}  setp.ne.u32 %p2, %r_tid, 0;
  @%p2 bra L_DONE;
{post}{st_y}  bra L_DONE;
"""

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
  .reg .b32 %bx<4>;
  .reg .u32 %r_tid, %r_lane, %r_warp, %r_sm, %r_smb, %r_t, %r_row;
  .reg .s32 %rs0;
  .reg .u64 %rdx, %rdy, %rd_rows, %rd_cols, %rd_row, %rd_base, %rd_c, %rd_idx, %rd_t, %rd_rx, %rd_nvec;
  .reg .s64 %rd_st;
  .reg .f32 %f0, %f1, %f_acc, %f_res, %f_tmp, %f_d, %fx<4>;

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
{vec_body}
L_SCAL:
  setp.le.u64 %p0, %rd_cols, 32;
  @%p0 bra L_SWARP;
  mov.f32 %f_acc, {init_v};
  cvt.u64.u32 %rd_c, %r_tid;
L_C:
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_C_END;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  {comb} %f_acc, %f_acc, %f0;
  add.u64 %rd_c, %rd_c, 256;
  bra L_C;
L_C_END:
{red_1}  setp.ne.u32 %p2, %r_tid, 0;
  @%p2 bra L_DONE;
{post}{st_y}  bra L_DONE;

L_SWARP:
  setp.ge.u32 %p0, %r_tid, 32;
  @%p0 bra L_DONE;
  mov.f32 %f_acc, {init_v};
  cvt.u64.u32 %rd_c, %r_tid;
  setp.ge.u64 %p0, %rd_c, %rd_cols;
  @%p0 bra L_SW_RED;
  add.u64 %rd_idx, %rd_base, %rd_c;
{ld_x_sc}  {comb} %f_acc, %f_acc, %f0;
L_SW_RED:
{w_red}  setp.ne.u32 %p2, %r_tid, 0;
  @%p2 bra L_DONE;
{post}{st_y}L_DONE:
  ret;
}}
"""
    return name, ptx


# ---------------------------------------------------------------------------
# 8. Multi-Tensor Concat (128-bit v4.b32 + magic u32 divmod + binary-search dispatch!)
# ---------------------------------------------------------------------------


def _emit_bst_chunks(
    lo: int,
    hi: int,
    cums: List[int],
    widths: List[int],
    col_reg: str,
    row_reg: str,
    shift_bytes: int,
    prefix: str,
    is_u32: bool,
    out_lines: List[str],
    store_lbl: str,
) -> None:
    """Emits balanced binary search over chunk intervals [cums[i], cums[i+1])."""
    if lo == hi:
        i = lo
        out_lines.append(f"{prefix}_L{i}:")
        if is_u32:
            out_lines.append(f"  sub.u32 %r_lc, {col_reg}, {cums[i]};")
            out_lines.append(f"  cvt.u64.u32 %rd_r, {row_reg};")
            out_lines.append("  cvt.u64.u32 %rd_lc, %r_lc;")
            out_lines.append(f"  mad.lo.u64 %rd_src, %rd_r, {widths[i]}, %rd_lc;")
        else:
            out_lines.append(f"  sub.u64 %rd_lc, {col_reg}, {cums[i]};")
            out_lines.append(f"  mad.lo.u64 %rd_src, {row_reg}, {widths[i]}, %rd_lc;")
        if shift_bytes:
            out_lines.append(f"  shl.b64 %rd_t, %rd_src, {shift_bytes};")
        else:
            out_lines.append("  mov.u64 %rd_t, %rd_src;")
        out_lines.append(f"  add.u64 %rd_t, %pin{i}, %rd_t;")
        out_lines.append(f"  bra {store_lbl};")
        return
    mid = (lo + hi) // 2
    split_val = cums[mid + 1]
    lbl_hi = f"{prefix}_L{hi}" if (mid + 1) == hi else f"{prefix}_N{mid + 1}_{hi}"
    out_lines.append(f"{prefix}_N{lo}_{hi}:")
    if is_u32:
        out_lines.append(f"  setp.ge.u32 %p1, {col_reg}, {split_val};")
    else:
        out_lines.append(f"  setp.ge.u64 %p1, {col_reg}, {split_val};")
    out_lines.append(f"  @%p1 bra {lbl_hi};")
    _emit_bst_chunks(lo, mid, cums, widths, col_reg, row_reg, shift_bytes, prefix, is_u32, out_lines, store_lbl)
    _emit_bst_chunks(mid + 1, hi, cums, widths, col_reg, row_reg, shift_bytes, prefix, is_u32, out_lines, store_lbl)


def emit_concat_multi_ptx(dt: str, chunk_widths: Sequence[int]) -> Tuple[str, str]:
    """128-bit vectorized fused multi-tensor concat with exact u32 magic divmod & binary search."""
    widths = [int(w) for w in chunk_widths]
    k = len(widths)
    eb = DTYPE_BYTES[dt]
    shift_sc = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    total_w = sum(widths)
    tag = f"{dt}_k{k}_" + "_".join(str(w) for w in widths)
    name = f"alien_cat_{dt}_{hashlib.sha256(tag.encode('utf-8')).hexdigest()[:12]}"

    params = [f".param .u64 p_in{i}, .param .s64 n_in{i}" for i in range(k)]
    params.extend([".param .u64 py, .param .s64 ny", ".param .s64 p_total"])
    params_str = ",\n  ".join(params)
    if k == 0 or total_w <= 0:
        ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  ret;
}}
"""
        return name, ptx

    v_max = 16 // eb
    vec_v = 1
    cand = v_max
    while cand > 1:
        if all((w % cand) == 0 for w in widths):
            vec_v = cand
            break
        cand //= 2
    vec_bytes = vec_v * eb
    vec_shift_elems = vec_v.bit_length() - 1
    vec_shift_bytes = vec_bytes.bit_length() - 1

    def _copy_inst(nbytes: int) -> str:
        if nbytes == 16:
            return "  ld.global.v4.b32 {%b0, %b1, %b2, %b3}, [%rd_t];\n  st.global.v4.b32 [%rd_u], {%b0, %b1, %b2, %b3};\n"
        if nbytes == 8:
            return "  ld.global.v2.b32 {%b0, %b1}, [%rd_t];\n  st.global.v2.b32 [%rd_u], {%b0, %b1};\n"
        if nbytes == 4:
            return "  ld.global.u32 %r_v, [%rd_t];\n  st.global.u32 [%rd_u], %r_v;\n"
        if nbytes == 2:
            return "  ld.global.u16 %bh0, [%rd_t];\n  st.global.u16 [%rd_u], %bh0;\n"
        return "  ld.global.u8 %r_v, [%rd_t];\n  st.global.u8 [%rd_u], %r_v;\n"

    ld_params = "\n".join(f"  ld.param.u64 %pin{i}, [p_in{i}];" for i in range(k))

    def _build_loop(lbl_pre: str, w_list: List[int], elem_bytes: int, elem_shift_b: int, is_u32: bool) -> str:
        tw = sum(w_list)
        cums = [0]
        for w in w_list:
            cums.append(cums[-1] + w)
        bst: List[str] = []
        _emit_bst_chunks(
            0, k - 1, cums, w_list,
            "%r_col" if is_u32 else "%rd_col",
            "%r_row" if is_u32 else "%rd_row",
            elem_shift_b, f"{lbl_pre}_B", is_u32, bst, f"{lbl_pre}_ST",
        )
        if is_u32:
            div_code = "  cvt.u32.u64 %r_i, %rd_idx;\n" + _emit_u32_divmod("%r_i", tw, "%r_row", "%r_col", "%r_tmp")
        else:
            if (tw & (tw - 1)) == 0:
                sh = tw.bit_length() - 1
                div_code = f"  shr.u64 %rd_row, %rd_idx, {sh};\n  and.b64 %rd_col, %rd_idx, {tw - 1};\n"
            else:
                div_code = f"  div.u64 %rd_row, %rd_idx, {tw};\n  rem.u64 %rd_col, %rd_idx, {tw};\n"
        sh_dst = f"  shl.b64 %rd_u, %rd_idx, {elem_shift_b};\n" if elem_shift_b else "  mov.u64 %rd_u, %rd_idx;\n"
        return (
            f"{lbl_pre}_LOOP:\n"
            f"  setp.ge.u64 %p0, %rd_idx, %rd_lim;\n"
            f"  @%p0 bra L_DONE;\n"
            f"{div_code}"
            + "\n".join(bst)
            + f"\n{lbl_pre}_ST:\n"
            + f"{sh_dst}  add.u64 %rd_u, %rdy, %rd_u;\n"
            + _copy_inst(elem_bytes)
            + "  add.u64 %rd_idx, %rd_idx, %rd_stride;\n"
            + f"  bra {lbl_pre}_LOOP;\n"
        )

    vec_block = ""
    if vec_v > 1:
        w_vec = [w >> vec_shift_elems for w in widths]
        tw_vec = sum(w_vec)
        align_or = ["  mov.u64 %rd_t, %rdy;"] + [f"  or.b64 %rd_t, %rd_t, %pin{i};" for i in range(k)]
        vec_u32_loop = _build_loop("L_VU32", w_vec, vec_bytes, vec_shift_bytes, is_u32=True) if tw_vec <= 0x7FFFFFFF else ""
        vec_u64_loop = _build_loop("L_VU64", w_vec, vec_bytes, vec_shift_bytes, is_u32=False)
        u32_guard = (
            "  setp.le.u64 %p0, %rd_lim, 4294967295;\n  @%p0 bra L_VU32_LOOP;\n  bra L_VU64_LOOP;\n"
            if tw_vec <= 0x7FFFFFFF else "  bra L_VU64_LOOP;\n"
        )
        vec_block = (
            "\n".join(align_or)
            + f"\n  and.b64 %rd_t, %rd_t, {vec_bytes - 1};\n"
            + "  setp.ne.u64 %p0, %rd_t, 0;\n"
            + "  @%p0 bra L_SCAL;\n"
            + f"  and.b64 %rd_t, %rd_tot, {vec_v - 1};\n"
            + "  setp.ne.u64 %p0, %rd_t, 0;\n"
            + "  @%p0 bra L_SCAL;\n"
            + f"  shr.b64 %rd_lim, %rd_tot, {vec_shift_elems};\n"
            + u32_guard
            + vec_u32_loop
            + vec_u64_loop
        )
    else:
        vec_block = "  bra L_SCAL;\n"

    sc_u32_loop = _build_loop("L_SU32", widths, eb, shift_sc, is_u32=True) if total_w <= 0x7FFFFFFF else ""
    sc_u64_loop = _build_loop("L_SU64", widths, eb, shift_sc, is_u32=False)
    sc_guard = (
        "  setp.le.u64 %p0, %rd_lim, 4294967295;\n  @%p0 bra L_SU32_LOOP;\n  bra L_SU64_LOOP;\n"
        if total_w <= 0x7FFFFFFF else "  bra L_SU64_LOOP;\n"
    )

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  {params_str}
)
{{
  .reg .pred %p<3>;
  .reg .b16 %bh<2>;
  .reg .b32 %b<4>;
  .reg .u32 %r0, %r1, %r2, %r3, %r4, %r5, %r_v, %r_i, %r_row, %r_col, %r_lc, %r_tmp;
  .reg .u64 %pin<{k}>;
  .reg .u64 %rdy, %rd_tot, %rd_lim, %rd_idx, %rd_stride, %rd_row, %rd_col, %rd_r, %rd_lc, %rd_src, %rd_t, %rd_u, %rd_v;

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
{vec_block}
L_SCAL:
  mov.u64 %rd_lim, %rd_tot;
{sc_guard}{sc_u32_loop}{sc_u64_loop}
L_DONE:
  ret;
}}
"""
    return name, ptx


emit_cat_ptx = emit_concat_multi_ptx


# ---------------------------------------------------------------------------
# 9. Strided Copy / Transpose (coalesced dims + 128-bit v4.b32 + 32x33 smem tile transpose + magic div!)
# ---------------------------------------------------------------------------


def _coalesce_strided_dims(shape: Tuple[int, ...], strides: Tuple[int, ...]) -> Tuple[Tuple[int, ...], Tuple[int, ...]]:
    """Drops size-1 dims and merges adjacent contiguous or broadcast dimensions (preserves zero dims)."""
    if any(int(d) == 0 for d in shape):
        return (0,), (0,)
    dims = [(int(d), int(s)) for d, s in zip(shape, strides) if int(d) > 1]
    if not dims:
        return (1,), (0,)
    merged: List[Tuple[int, int]] = [dims[0]]
    for d, s in dims[1:]:
        pd, ps = merged[-1]
        if ps == 0 and s == 0:
            merged[-1] = (pd * d, 0)
        elif ps == s * d:
            merged[-1] = (pd * d, s)
        else:
            merged.append((d, s))
    return tuple(x[0] for x in merged), tuple(x[1] for x in merged)


def emit_strided_copy_ptx(dt: str, shape: Tuple[int, ...], strides: Tuple[int, ...], offset: int) -> Tuple[str, str]:
    """128-bit vectorized N-D strided copy, contiguous clone, broadcast, and coalesced 32x33 smem transpose.

    Requires bx == 256 (matching compiler.py's fixed 256-thread strided-copy launch ABI).
    """
    eb = DTYPE_BYTES[dt]
    shift_sc = {1: 0, 2: 1, 4: 2, 8: 3}[eb]
    has_zero = any(int(d) == 0 for d in shape)
    total_elems = 0 if has_zero else 1
    for d in shape:
        total_elems *= int(d)
    tag = f"{dt}_n{len(shape)}_" + "_".join(f"{d}x{s}" for d, s in zip(shape, strides)) + f"_o{offset}"
    h = hashlib.sha256(tag.encode("utf-8")).hexdigest()[:12]
    name = f"alien_scopy_{dt}_{h}"

    if has_zero:
        ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_total
)
{{
  ret;
}}
"""
        return name, ptx

    c_shape, c_strides = _coalesce_strided_dims(shape, strides)
    c_ndim = len(c_shape)

    # Fast Path B: Coalesced 32x33 shared-memory transpose for 2D (M,N) (1, sn) or 3D (B,M,N) (sb, 1, sn)
    # Note: strictly requires bx == 256 (32x8 threads per CTA) and p_total > 0.
    is_t2d = (c_ndim == 2 and c_strides[0] == 1 and c_strides[1] > 0 and eb in (2, 4) and c_shape[0] >= 8 and c_shape[1] >= 8)
    is_t3d = (c_ndim == 3 and c_strides[1] == 1 and c_strides[2] > 0 and c_strides[0] >= 0 and eb in (2, 4) and c_shape[1] >= 8 and c_shape[2] >= 8)
    if (is_t2d or is_t3d) and total_elems <= 0x7FFFFFFF:
        b_dim = 1 if is_t2d else c_shape[0]
        m_dim = c_shape[0] if is_t2d else c_shape[1]
        n_dim = c_shape[1] if is_t2d else c_shape[2]
        sb = 0 if is_t2d else c_strides[0]
        sn = c_strides[1] if is_t2d else c_strides[2]
        tm = (m_dim + 31) // 32
        tn = (n_dim + 31) // 32
        tmn = tm * tn
        total_tiles = b_dim * tmn
        smem_bytes = 32 * 33 * eb
        reg_t = "%bh0" if eb == 2 else "%r_v"
        ld_g = f"ld.global.u16 {reg_t}" if eb == 2 else f"ld.global.u32 {reg_t}"
        st_g = f"st.global.u16 [%rd_u], {reg_t}" if eb == 2 else f"st.global.u32 [%rd_u], {reg_t}"
        st_s = f"st.shared.u16 [%r_sm], {reg_t}" if eb == 2 else f"st.shared.u32 [%r_sm], {reg_t}"
        ld_s = f"ld.shared.u16 {reg_t}, [%r_sm]" if eb == 2 else f"ld.shared.u32 {reg_t}, [%r_sm]"
        decode_tile = ""
        if b_dim > 1:
            decode_tile += _emit_u32_divmod("%r_tile", tmn, "%r_b", "%r_rem", "%r_tmp")
            decode_tile += _emit_u32_divmod("%r_rem", tn, "%r_mt", "%r_nt", "%r_tmp")
        else:
            decode_tile += "  mov.u32 %r_b, 0;\n"
            decode_tile += _emit_u32_divmod("%r_tile", tn, "%r_mt", "%r_nt", "%r_tmp")

        load_k = []
        store_k = []
        for k_i in range(4):
            off_k = k_i * 8
            load_k.append(f"""  add.u32 %r_n, %r_nb, %r_ty;
  add.u32 %r_n, %r_n, {off_k};
  setp.lt.u32 %p1, %r_m, {m_dim};
  setp.lt.u32 %p2, %r_n, {n_dim};
  and.pred %p1, %p1, %p2;
  @!%p1 bra L_TL_SKIP_{k_i};
  cvt.u64.u32 %rd_c, %r_n;
  mad.lo.u64 %rd_src, %rd_c, {sn}, %rd_src_base;
  shl.b64 %rd_t, %rd_src, {shift_sc};
  add.u64 %rd_t, %rdx, %rd_t;
  {ld_g}, [%rd_t];
  add.u32 %r_sm, %r_ty, {off_k};
  mul.lo.u32 %r_sm, %r_sm, 33;
  add.u32 %r_sm, %r_sm, %r_tx;
  shl.b32 %r_sm, %r_sm, {shift_sc};
  add.u32 %r_sm, %r_smb, %r_sm;
  {st_s};
L_TL_SKIP_{k_i}:""")
            store_k.append(f"""  add.u32 %r_mo, %r_mb, %r_ty;
  add.u32 %r_mo, %r_mo, {off_k};
  setp.lt.u32 %p1, %r_mo, {m_dim};
  setp.lt.u32 %p2, %r_no, {n_dim};
  and.pred %p1, %p1, %p2;
  @!%p1 bra L_TS_SKIP_{k_i};
  mul.lo.u32 %r_sm, %r_tx, 33;
  add.u32 %r_tmp, %r_ty, {off_k};
  add.u32 %r_sm, %r_sm, %r_tmp;
  shl.b32 %r_sm, %r_sm, {shift_sc};
  add.u32 %r_sm, %r_smb, %r_sm;
  {ld_s};
  cvt.u64.u32 %rd_c, %r_mo;
  mad.lo.u64 %rd_u, %rd_c, {n_dim}, %rd_dst_base;
  shl.b64 %rd_u, %rd_u, {shift_sc};
  add.u64 %rd_u, %rdy, %rd_u;
  {st_g};
L_TS_SKIP_{k_i}:""")

        ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_total
)
{{
  .shared .align 4 .b8 smem[{smem_bytes}];
  .reg .pred %p<4>;
  .reg .b16 %bh<2>;
  .reg .u32 %r_tid, %r_tx, %r_ty, %r_tile, %r_ntiles, %r_b, %r_rem, %r_mt, %r_nt, %r_mb, %r_nb, %r_m, %r_n, %r_mo, %r_no, %r_sm, %r_smb, %r_tmp, %r_v;
  .reg .u64 %rdx, %rdy, %rd_tot, %rd_c, %rd_src, %rd_src_base, %rd_dst_base, %rd_t, %rd_u;

  ld.param.u64 %rdx, [px];
  ld.param.u64 %rdy, [py];
  ld.param.u64 %rd_tot, [p_total];
  setp.eq.u64 %p0, %rd_tot, 0;
  @%p0 bra L_DONE;

  mov.u32 %r_tid, %tid.x;
  and.b32 %r_tx, %r_tid, 31;
  shr.b32 %r_ty, %r_tid, 5;
  mov.u32 %r_smb, smem;
  mov.u32 %r_tile, %ctaid.x;
  mov.u32 %r_ntiles, %nctaid.x;

L_TILE:
  setp.ge.u32 %p0, %r_tile, {total_tiles};
  @%p0 bra L_DONE;
{decode_tile}  shl.b32 %r_mb, %r_mt, 5;
  shl.b32 %r_nb, %r_nt, 5;
  add.u32 %r_m, %r_mb, %r_tx;
  add.u32 %r_no, %r_nb, %r_tx;
  mov.u64 %rd_src_base, {offset};
  cvt.u64.u32 %rd_c, %r_b;
  mad.lo.u64 %rd_src_base, %rd_c, {sb}, %rd_src_base;
  cvt.u64.u32 %rd_t, %r_m;
  add.u64 %rd_src_base, %rd_src_base, %rd_t;
  mul.lo.u64 %rd_dst_base, %rd_c, {m_dim * n_dim};
  cvt.u64.u32 %rd_t, %r_no;
  add.u64 %rd_dst_base, %rd_dst_base, %rd_t;
{chr(10).join(load_k)}
  bar.sync 0;
{chr(10).join(store_k)}
  bar.sync 0;
  add.u32 %r_tile, %r_tile, %r_ntiles;
  bra L_TILE;
L_DONE:
  ret;
}}
"""
        return name, ptx

    # Fast Path A (vectorized inner contiguous) & Fast Path C (general N-D with magic u32 divmod)
    vec_v = 1
    if c_strides[-1] == 1:
        cand = 16 // eb
        while cand > 1:
            if (c_shape[-1] % cand) == 0 and (offset % cand) == 0 and all((s % cand) == 0 for s in c_strides[:-1]):
                vec_v = cand
                break
            cand //= 2
    vec_bytes = vec_v * eb
    vec_shift_elems = vec_v.bit_length() - 1
    vec_shift_bytes = vec_bytes.bit_length() - 1

    def _copy_inst(nbytes: int) -> str:
        if nbytes == 16:
            return "  ld.global.v4.b32 {%b0, %b1, %b2, %b3}, [%rd_t];\n  st.global.v4.b32 [%rd_u], {%b0, %b1, %b2, %b3};\n"
        if nbytes == 8:
            return "  ld.global.v2.b32 {%b0, %b1}, [%rd_t];\n  st.global.v2.b32 [%rd_u], {%b0, %b1};\n"
        if nbytes == 4:
            return "  ld.global.u32 %r_v, [%rd_t];\n  st.global.u32 [%rd_u], %r_v;\n"
        if nbytes == 2:
            return "  ld.global.u16 %bh0, [%rd_t];\n  st.global.u16 [%rd_u], %bh0;\n"
        return "  ld.global.u8 %r_v, [%rd_t];\n  st.global.u8 [%rd_u], %r_v;\n"

    def _add_scaled(dst: str, idx: str, st: int, tmp: str) -> List[str]:
        if st > 0:
            return [f"  mad.lo.u64 {dst}, {idx}, {st}, {dst};"]
        if st < 0:
            return [f"  mul.lo.u64 {tmp}, {idx}, {-st};", f"  sub.u64 {dst}, {dst}, {tmp};"]
        return []

    def _build_idx_code(sh_t: Tuple[int, ...], st_t: Tuple[int, ...], off_v: int, use_u32: bool) -> str:
        nd = len(sh_t)
        if nd == 1 and st_t[0] == 1:
            return f"  add.u64 %rd_src, %rd_idx, {off_v};\n" if off_v else "  mov.u64 %rd_src, %rd_idx;\n"
        if nd == 1 and st_t[0] == 0:
            return f"  mov.u64 %rd_src, {off_v};\n"
        lines = [f"  mov.u64 %rd_src, {off_v};"]
        if use_u32:
            lines.append("  cvt.u32.u64 %r_rem, %rd_idx;")
            for d in range(nd - 1, -1, -1):
                dim = sh_t[d]
                st = st_t[d]
                if d == 0:
                    if st != 0:
                        lines.append("  cvt.u64.u32 %rd_c, %r_rem;")
                        lines.extend(_add_scaled("%rd_src", "%rd_c", st, "%rd_t"))
                elif dim == 1:
                    continue
                elif st == 0:
                    lines.append(_emit_u32_div_only("%r_rem", dim, "%r_q", "%r_tmp").rstrip("\n"))
                    lines.append("  mov.u32 %r_rem, %r_q;")
                else:
                    lines.append(_emit_u32_divmod("%r_rem", dim, "%r_q", "%r_c", "%r_tmp").rstrip("\n"))
                    lines.append("  mov.u32 %r_rem, %r_q;")
                    lines.append("  cvt.u64.u32 %rd_c, %r_c;")
                    lines.extend(_add_scaled("%rd_src", "%rd_c", st, "%rd_t"))
        else:
            lines.append("  mov.u64 %rd_rem, %rd_idx;")
            for d in range(nd - 1, -1, -1):
                dim = sh_t[d]
                st = st_t[d]
                if d == 0:
                    if st != 0:
                        lines.extend(_add_scaled("%rd_src", "%rd_rem", st, "%rd_t"))
                elif dim == 1:
                    continue
                elif (dim & (dim - 1)) == 0:
                    if st != 0:
                        lines.append(f"  and.b64 %rd_c, %rd_rem, {dim - 1};")
                        lines.extend(_add_scaled("%rd_src", "%rd_c", st, "%rd_t"))
                    lines.append(f"  shr.u64 %rd_rem, %rd_rem, {dim.bit_length() - 1};")
                else:
                    if st != 0:
                        lines.append(f"  rem.u64 %rd_c, %rd_rem, {dim};")
                        lines.extend(_add_scaled("%rd_src", "%rd_c", st, "%rd_t"))
                    lines.append(f"  div.u64 %rd_rem, %rd_rem, {dim};")
        return "\n".join(lines) + "\n"

    use_u32_sc = total_elems <= 0xFFFFFFFF and all(d <= 0x7FFFFFFF for d in c_shape)
    sc_idx = _build_idx_code(c_shape, c_strides, offset, use_u32_sc)
    sh_src_sc = f"  shl.b64 %rd_t, %rd_src, {shift_sc};\n" if shift_sc else "  mov.u64 %rd_t, %rd_src;\n"
    sh_dst_sc = f"  shl.b64 %rd_u, %rd_idx, {shift_sc};\n" if shift_sc else "  mov.u64 %rd_u, %rd_idx;\n"

    vec_block = ""
    if vec_v > 1:
        v_shape = c_shape[:-1] + (c_shape[-1] >> vec_shift_elems,)
        v_strides = tuple(s // vec_v for s in c_strides[:-1]) + (1,)
        v_off = offset // vec_v
        v_total = total_elems >> vec_shift_elems
        use_u32_v = v_total <= 0xFFFFFFFF and all(d <= 0x7FFFFFFF for d in v_shape)
        v_idx = _build_idx_code(v_shape, v_strides, v_off, use_u32_v)
        sh_src_v = f"  shl.b64 %rd_t, %rd_src, {vec_shift_bytes};\n"
        sh_dst_v = f"  shl.b64 %rd_u, %rd_idx, {vec_shift_bytes};\n"
        vec_block = f"""  or.b64 %rd_t, %rdx, %rdy;
  and.b64 %rd_t, %rd_t, {vec_bytes - 1};
  setp.ne.u64 %p0, %rd_t, 0;
  @%p0 bra L_SCAL;
  and.b64 %rd_t, %rd_tot, {vec_v - 1};
  setp.ne.u64 %p0, %rd_t, 0;
  @%p0 bra L_SCAL;
  shr.b64 %rd_lim, %rd_tot, {vec_shift_elems};
L_VLOOP:
  setp.ge.u64 %p0, %rd_idx, %rd_lim;
  @%p0 bra L_DONE;
{v_idx}{sh_src_v}  add.u64 %rd_t, %rdx, %rd_t;
{sh_dst_v}  add.u64 %rd_u, %rdy, %rd_u;
{_copy_inst(vec_bytes)}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_VLOOP;
"""
    else:
        vec_block = "  bra L_SCAL;\n"

    ptx = f"""{PTX_HEADER}
.visible .entry {name}(
  .param .u64 px, .param .s64 nx,
  .param .u64 py, .param .s64 ny,
  .param .s64 p_total
)
{{
  .reg .pred %p<2>;
  .reg .b16 %bh<2>;
  .reg .b32 %b<4>;
  .reg .u32 %r0, %r1, %r2, %r3, %r4, %r5, %r_v, %r_rem, %r_q, %r_c, %r_tmp;
  .reg .u64 %rdx, %rdy, %rd_tot, %rd_lim, %rd_idx, %rd_stride, %rd_src, %rd_rem, %rd_c, %rd_t, %rd_u, %rd_v;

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
{vec_block}
L_SCAL:
L_LOOP:
  setp.ge.u64 %p0, %rd_idx, %rd_tot;
  @%p0 bra L_DONE;
{sc_idx}{sh_src_sc}  add.u64 %rd_t, %rdx, %rd_t;
{sh_dst_sc}  add.u64 %rd_u, %rdy, %rd_u;
{_copy_inst(eb)}  add.u64 %rd_idx, %rd_idx, %rd_stride;
  bra L_LOOP;
L_DONE:
  ret;
}}
"""
    return name, ptx
