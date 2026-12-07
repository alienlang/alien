# [Alien pure view (python) | 146 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)

# Concatenate a list of raw byte integers into a binary string for `(ascii ...)`.
# local
def xa_aead_bytes_loop(bs, acc):
    if (bs is None):
        return bytes_concat(reverse(acc))
    else:
        return xa_aead_bytes_loop(tail(bs), cons(bytes_byte(head(bs)), acc))

# Emit raw x86-64 instruction bytes onto an xa-asm accumulator.
# local
def xa_aead_emit_bytes(acc, bs):
    return xa_asm(acc, ascii(xa_aead_bytes_loop(bs, None)))

# Store a list of 32-bit little-endian words to `[rsp + off]` using scratch GPR `tmp`.
# local
def xa_aead_store_u32s(acc, tmp, off, ws):
    if (ws is None):
        return acc
    else:
        return xa_aead_store_u32s(xa_asm(acc, mov_ri(tmp, head(ws)), mov_mr32(4, off, tmp)), tmp, (off + 4), tail(ws))

# Materialize a 128-bit constant via instructions into `[rsp + off]` and load into `xmm` (clobbers `tmp`).
# local
def xa_aead_load_xmm128(acc, xmm, tmp, off, ws):
    return xa_asm(xa_aead_store_u32s(acc, tmp, off, ws), movdqu_xm(xmm, 4, off))

# Materialize a 256-bit constant via instructions into `[rsp + off]` and load into `ymm` (clobbers `tmp`).
# local
def xa_aead_load_ymm256(acc, ymm, tmp, off, ws):
    return xa_asm(xa_aead_store_u32s(acc, tmp, off, ws), vmovdqu_ym(ymm, 4, off))

# Compute optional REX prefix (0 when unnecessary) for two register indices (reg, rm).
# local
def xa_aead_rex(reg, rm):
    r = (4 if (reg >= 8) else 0)
    b = (1 if (rm >= 8) else 0)
    if (al_num_eq(r, 0) and al_num_eq(b, 0)):
        return 0
    else:
        return (64 + r + b)

# Compute register-to-register ModRM byte (`11 reg[2:0] rm[2:0]`).
# local
def xa_aead_modrm(reg, rm):
    return (192 + ((reg % 8) * 8) + (rm % 8))

# Emit `66 [REX] 0F opc2 ModRM` (e.g., pand=0xDB, por=0xEB).
# local
def xa_aead_sse2(acc, opc2, dst, src):
    rex = xa_aead_rex(dst, src)
    m = xa_aead_modrm(dst, src)
    return xa_aead_emit_bytes(acc, ([102, 15, opc2, m] if al_num_eq(rex, 0) else [102, rex, 15, opc2, m]))

# Emit `66 [REX] 0F 38 opc3 ModRM` (aesenc=0xDC, aesenclast=0xDD).
# local
def xa_aead_sse38(acc, opc3, dst, src):
    rex = xa_aead_rex(dst, src)
    m = xa_aead_modrm(dst, src)
    return xa_aead_emit_bytes(acc, ([102, 15, 56, opc3, m] if al_num_eq(rex, 0) else [102, rex, 15, 56, opc3, m]))

# Emit `66 [REX] 0F 3A opc3 ModRM imm8` (aeskeygenassist=0xDF, pclmulqdq=0x44).
# local
def xa_aead_sse3a_imm(acc, opc3, dst, src, imm):
    rex = xa_aead_rex(dst, src)
    m = xa_aead_modrm(dst, src)
    return xa_aead_emit_bytes(acc, ([102, 15, 58, opc3, m, imm] if al_num_eq(rex, 0) else [102, rex, 15, 58, opc3, m, imm]))

# Emit `66 [REX.B] 0F opc /ext dst, imm8` (pslldq/psrldq/psllq/psrlq/psrad).
# local
def xa_aead_sse_shift(acc, opc, ext, dst, imm):
    rex = xa_aead_rex(0, dst)
    m = xa_aead_modrm(ext, dst)
    return xa_aead_emit_bytes(acc, ([102, 15, opc, m, imm] if al_num_eq(rex, 0) else [102, rex, 15, opc, m, imm]))

# Emit 3-byte VEX (L=1, pp=66, W=0) instruction with optional trailing imm8 (imm < 0 omits imm8).
# local
def xa_aead_vex256(acc, mmmmm, vvvv, opc, reg, rm, imm):
    r_inv = (0 if (reg >= 8) else 128)
    b_inv = (0 if (rm >= 8) else 32)
    b1 = (r_inv + 64 + b_inv + mmmmm)
    b2 = (((15 - vvvv) * 8) + 5)
    m = xa_aead_modrm(reg, rm)
    return xa_aead_emit_bytes(acc, ([196, b1, b2, opc, m] if (imm < 0) else [196, b1, b2, opc, m, imm]))

# Emit `aesenc dst, src`.
# local
def xa_aead_aesenc(acc, dst, src):
    return xa_aead_sse38(acc, 220, dst, src)

# Emit `aesenclast dst, src`.
# local
def xa_aead_aesenclast(acc, dst, src):
    return xa_aead_sse38(acc, 221, dst, src)

# Emit `aeskeygenassist dst, src, imm8`.
# local
def xa_aead_aeskeygen(acc, dst, src, imm):
    return xa_aead_sse3a_imm(acc, 223, dst, src, imm)

# Emit `pclmulqdq dst, src, imm8`.
# local
def xa_aead_pclmul(acc, dst, src, imm):
    return xa_aead_sse3a_imm(acc, 68, dst, src, imm)

# Emit `pslldq dst, imm8` (byte shift left).
# local
def xa_aead_pslldq(acc, dst, imm):
    return xa_aead_sse_shift(acc, 115, 7, dst, imm)

# Emit `psrldq dst, imm8` (byte shift right).
# local
def xa_aead_psrldq(acc, dst, imm):
    return xa_aead_sse_shift(acc, 115, 3, dst, imm)

# Emit `psllq dst, imm8` (64-bit lane shift left).
# local
def xa_aead_psllq(acc, dst, imm):
    return xa_aead_sse_shift(acc, 115, 6, dst, imm)

# Emit `psrlq dst, imm8` (64-bit lane shift right).
# local
def xa_aead_psrlq(acc, dst, imm):
    return xa_aead_sse_shift(acc, 115, 2, dst, imm)

# Emit `psrad dst, imm8` (32-bit lane arithmetic shift right).
# local
def xa_aead_psrad(acc, dst, imm):
    return xa_aead_sse_shift(acc, 114, 4, dst, imm)

# Emit `pand dst, src`.
# local
def xa_aead_pand(acc, dst, src):
    return xa_aead_sse2(acc, 219, dst, src)

# Emit `por dst, src`.
# local
def xa_aead_por(acc, dst, src):
    return xa_aead_sse2(acc, 235, dst, src)

# Emit `vpshufb dst, src1, src2` (256-bit AVX2).
# local
def xa_aead_vpshufb(acc, dst, src1, src2):
    return xa_aead_vex256(acc, 2, src1, 0, dst, src2, -1)

# Emit `vpshufd dst, src, imm8` (256-bit AVX2).
# local
def xa_aead_vpshufd(acc, dst, src, imm):
    return xa_aead_vex256(acc, 1, 0, 112, dst, src, imm)

# Emit `vpslld dst, src, imm8` (256-bit AVX2).
# local
def xa_aead_vpslld(acc, dst, src, imm):
    return xa_aead_vex256(acc, 1, dst, 114, 6, src, imm)

# Emit `vpsrld dst, src, imm8` (256-bit AVX2).
# local
def xa_aead_vpsrld(acc, dst, src, imm):
    return xa_aead_vex256(acc, 1, dst, 114, 2, src, imm)

# Emit `vpor dst, src1, src2` (256-bit AVX2).
# local
def xa_aead_vpor(acc, dst, src1, src2):
    return xa_aead_vex256(acc, 1, src1, 235, dst, src2, -1)

# Emit `vinserti128 dst, src1, xmm_src2, imm8`.
# local
def xa_aead_vinserti128(acc, dst, src1, src2, imm):
    return xa_aead_vex256(acc, 3, src1, 56, dst, src2, imm)

# Emit `vextracti128 xmm_dst, ymm_src, imm8`.
# local
def xa_aead_vextracti128(acc, dst, src, imm):
    return xa_aead_vex256(acc, 3, 0, 57, src, dst, imm)

# Little-endian bytes of the displacement `v` as disp8 (`n` = 1) or disp32 (`n` = 4).
# local
def xa_aead_le(v, n):
    if al_num_eq(n, 1):
        return [(v & 255)]
    else:
        return [(v & 255), ((v >> 8) & 255), ((v >> 16) & 255), ((v >> 24) & 255)]

# ModRM [+ SIB] + displacement bytes for `[base + disp]` with ModRM.reg = `reg` (disp8 when it fits, else disp32;
# an rsp/r12 base takes the SIB byte 0x24, and rbp/r13 never use the displacement-free mod 00 form).
# local
def xa_aead_memop(reg, base, disp):
    rm = (base % 8)
    n = (1 if ((disp >= -128) and (disp <= 127)) else 4)
    m = ((64 if al_num_eq(n, 1) else 128) + ((reg % 8) * 8) + rm)
    return cons(m, (cons(36, xa_aead_le(disp, n)) if al_num_eq(rm, 4) else xa_aead_le(disp, n)))

# Emit a REX.W general-purpose instruction with opcode bytes `opcs`, ModRM.reg `reg`, a `[base + disp]` operand
# and trailing bytes `tail` (an imm8 or nil).
# local
def xa_aead_gm(acc, opcs, reg, base, disp, tail_2):
    return xa_aead_emit_bytes(acc, cons(
        (72 + (4 if (reg >= 8) else 0) + (1 if (base >= 8) else 0)),
        append(opcs, append(xa_aead_memop(reg, base, disp), tail_2))
    ))

# Emit `mov r64, [base + disp]`.
# local
def xa_aead_ldq(acc, r, base, disp):
    return xa_aead_gm(acc, [139], r, base, disp, None)

# Emit `mov [base + disp], r64`.
# local
def xa_aead_stq(acc, base, disp, r):
    return xa_aead_gm(acc, [137], r, base, disp, None)

# Emit `add r64, [base + disp]`.
# local
def xa_aead_addq_m(acc, r, base, disp):
    return xa_aead_gm(acc, [3], r, base, disp, None)

# Emit `adc r64, [base + disp]`.
# local
def xa_aead_adcq_m(acc, r, base, disp):
    return xa_aead_gm(acc, [19], r, base, disp, None)

# Emit `xor r64, [base + disp]`.
# local
def xa_aead_xorq_m(acc, r, base, disp):
    return xa_aead_gm(acc, [51], r, base, disp, None)

# Emit unsigned `mul qword [base + disp]` (rdx:rax = rax * m64).
# local
def xa_aead_mulq_m(acc, base, disp):
    return xa_aead_gm(acc, [247], 4, base, disp, None)

# Emit `imul r64, [base + disp]` (low 64 bits of the product).
# local
def xa_aead_imulq_m(acc, r, base, disp):
    return xa_aead_gm(acc, [15, 175], r, base, disp, None)

# Emit `adc r64, imm8` (sign-extended imm8).
# local
def xa_aead_adc_ri8(acc, r, imm):
    return xa_aead_emit_bytes(acc, [(72 + (1 if (r >= 8) else 0)), 131, (208 + (r % 8)), (imm & 255)])

# Emit a 3-byte VEX instruction: `l` = 0 (xmm) or 1 (ymm), `pp` (1 = 66, 2 = F3), map `mm` (1 = 0F, 2 = 0F38,
# 3 = 0F3A), second source `v` (register 0 when unused), ModRM.reg `reg` and register `rm`; `imm` < 0 omits imm8.
# local
def xa_aead_vx(acc, l, pp, mm, v, opc, reg, rm, imm):
    b1 = ((0 if (reg >= 8) else 128) + 64 + (0 if (rm >= 8) else 32) + mm)
    b2 = (((15 - v) * 8) + (l * 4) + pp)
    m = xa_aead_modrm(reg, rm)
    return xa_aead_emit_bytes(acc, ([196, b1, b2, opc, m] if (imm < 0) else [196, b1, b2, opc, m, imm]))

# As `xa-aead-vx` with a `[base + disp]` memory operand in place of the register `rm`.
# local
def xa_aead_vxm(acc, l, pp, mm, v, opc, reg, base, disp, imm):
    b1 = ((0 if (reg >= 8) else 128) + 64 + (0 if (base >= 8) else 32) + mm)
    b2 = (((15 - v) * 8) + (l * 4) + pp)
    return xa_aead_emit_bytes(acc, cons(
        196,
        cons(
            b1,
            cons(b2, cons(opc, append(xa_aead_memop(reg, base, disp), (None if (imm < 0) else [imm]))))
        )
    ))

# Emit `vmovdqu ymm, [base + disp]`.
# local
def xa_aead_yld(acc, y, base, disp):
    return xa_aead_vxm(acc, 1, 2, 1, 0, 111, y, base, disp, -1)

# Emit `vmovdqu [base + disp], ymm`.
# local
def xa_aead_yst(acc, base, disp, y):
    return xa_aead_vxm(acc, 1, 2, 1, 0, 127, y, base, disp, -1)

# Emit `vpaddd ymm_dst, ymm_src, [base + disp]`.
# local
def xa_aead_ypaddd_m(acc, dst, src, base, disp):
    return xa_aead_vxm(acc, 1, 1, 1, src, 254, dst, base, disp, -1)

# Emit `vpxor ymm_dst, ymm_src, [base + disp]`.
# local
def xa_aead_ypxor_m(acc, dst, src, base, disp):
    return xa_aead_vxm(acc, 1, 1, 1, src, 239, dst, base, disp, -1)

# Emit `vpshufb ymm_dst, ymm_src, [base + disp]`.
# local
def xa_aead_ypshufb_m(acc, dst, src, base, disp):
    return xa_aead_vxm(acc, 1, 1, 2, src, 0, dst, base, disp, -1)

# Emit `vbroadcasti128 ymm, [base + disp]`.
# local
def xa_aead_ybcast_m(acc, y, base, disp):
    return xa_aead_vxm(acc, 1, 1, 2, 0, 90, y, base, disp, -1)

# Emit `vperm2i128 ymm_dst, ymm_src1, ymm_src2, imm8`.
# local
def xa_aead_vperm2i128(acc, dst, src1, src2, imm):
    return xa_aead_vx(acc, 1, 1, 3, src1, 70, dst, src2, imm)

# Emit EVEX `vprold ymm_dst, ymm_src, imm8` (AVX-512VL rotate left within 32-bit lanes; registers 0..15).
# local
def xa_aead_vprold(acc, dst, src, imm):
    return xa_aead_emit_bytes(acc, [98, (209 + (0 if (src >= 8) else 32)), (((15 - dst) * 8) + 5), 40, 114, (200 + (src % 8)), imm])

# Emit BMI2 `mulx hi, lo, src` (hi:lo = rdx * src, flags untouched).
# local
def xa_aead_mulx(acc, hi, lo, src):
    return xa_aead_emit_bytes(acc, [
        196,
        ((0 if (hi >= 8) else 128) + 64 + (0 if (src >= 8) else 32) + 2),
        (128 + ((15 - lo) * 8) + 3),
        246,
        xa_aead_modrm(hi, src)
    ])

# Emit BMI2 `mulx hi, lo, [base + disp]`.
# local
def xa_aead_mulx_m(acc, hi, lo, base, disp):
    return xa_aead_emit_bytes(acc, cons(
        196,
        cons(
            ((0 if (hi >= 8) else 128) + 64 + (0 if (base >= 8) else 32) + 2),
            cons((128 + ((15 - lo) * 8) + 3), cons(246, xa_aead_memop(hi, base, disp)))
        )
    ))

# Emit `vzeroall` (clears every ymm register, including key and keystream material).
# local
def xa_aead_vzeroall(acc):
    return xa_aead_emit_bytes(acc, [197, 252, 119])

# Store `n` zero 16-byte words (xmm1 must be zero) from `[rsp + off]` with legacy SSE stores.
# local
def xa_aead_wipe16(acc, off, n):
    if al_num_eq(n, 0):
        return acc
    else:
        return xa_aead_wipe16(xa_asm(acc, movdqu_mx(4, off, 1)), (off + 16), (n - 1))

# Zero xmm`i`..xmm15 with legacy `pxor` (no AVX requirement).
# local
def xa_aead_zero_xmms(acc, i):
    if (i > 15):
        return acc
    else:
        return xa_aead_zero_xmms(xa_asm(acc, pxor_xx(i, i)), (i + 1))

# Store `n` zero ymm words (ymm0 must be zero) from `[rsp + off]`, wiping a stack frame region.
# local
def xa_aead_wipe_frame(acc, off, n):
    if al_num_eq(n, 0):
        return acc
    else:
        return xa_aead_wipe_frame(xa_aead_yst(acc, 4, off, 0), (off + 32), (n - 1))

# Emit `rt_aead_hw_probe(rdi=dummy) -> rax=flags` (bit layout above; 1 = portable only).
# `ALIEN_NO_HW_AEAD=1` forces 1 and `ALIEN_NO_HW_AEAD=2` clears bits 3 and 4 (the 4-block AES-NI and AVX2 leaves),
# so tests can check every leaf against the portable code bit-for-bit on one host.
# local
def xa_rt_aead_probe_onto(acc):
    return xa_asm(
        acc,
        label("rt_aead_hw_probe"),
        xor_rr(7, 7),
        mov_rrip(8, "rt_cli_envp"),
        cmp_ri(8, 0),
        jcc("e", ".Laead_probe_cpuid"),
        sub_ri(4, 24),
        mov_ri(0, 1162431553),
        mov_mr32(4, 0, 0),
        mov_ri(0, 1330536270),
        mov_mr32(4, 4, 0),
        mov_ri(0, 1599555679),
        mov_mr32(4, 8, 0),
        mov_ri(0, 1145128257),
        mov_mr32(4, 12, 0),
        mov_ri(0, 61),
        mov_mr8(4, 16, 0),
        label(".Laead_env_lp"),
        mov_rm(9, 8, 0),
        cmp_ri(9, 0),
        jcc("e", ".Laead_env_none"),
        add_ri(8, 8),
        mov_rr(10, 4),
        mov_ri(11, 17),
        label(".Laead_env_cmp"),
        cmp_ri(11, 0),
        jcc("e", ".Laead_env_hit"),
        movzx_rm8(0, 9, 0),
        movzx_rm8(2, 10, 0),
        cmp_rr(0, 2),
        jcc("ne", ".Laead_env_lp"),
        add_ri(9, 1),
        add_ri(10, 1),
        sub_ri(11, 1),
        jmp(".Laead_env_cmp"),
        label(".Laead_env_hit"),
        movzx_rm8(0, 9, 1),
        cmp_ri(0, 0),
        jcc("ne", ".Laead_env_lp"),
        movzx_rm8(0, 9, 0),
        cmp_ri(0, 49),
        jcc("e", ".Laead_env_sw"),
        cmp_ri(0, 50),
        jcc("ne", ".Laead_env_lp"),
        mov_ri(7, 1),
        jmp(".Laead_env_none"),
        label(".Laead_env_sw"),
        add_ri(4, 24),
        mov_ri(0, 1),
        ret(),
        label(".Laead_env_none"),
        add_ri(4, 24),
        label(".Laead_probe_cpuid"),
        push(3),
        mov_ri(8, 1),
        mov_ri(0, 1),
        xor_rr(1, 1),
        cpuid(),
        mov_rr(9, 1),
        mov_rr(10, 9),
        and_ri(10, 33554946),
        cmp_ri(10, 33554946),
        jcc("ne", ".Laead_probe_chk_avx2"),
        or_ri(8, 2),
        label(".Laead_probe_chk_avx2"),
        mov_rr(10, 9),
        and_ri(10, 402653184),
        cmp_ri(10, 402653184),
        jcc("ne", ".Laead_probe_done"),
        xor_rr(1, 1),
        xgetbv(),
        mov_rr(11, 0),
        and_ri(0, 6),
        cmp_ri(0, 6),
        jcc("ne", ".Laead_probe_done"),
        xor_rr(0, 0),
        cpuid(),
        cmp_ri(0, 7),
        jcc("b", ".Laead_probe_done"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 32),
        jcc("e", ".Laead_probe_done"),
        or_ri(8, 4),
        mov_rr(10, 1),
        and_ri(10, 1536),
        cmp_ri(10, 1536),
        jcc("ne", ".Laead_probe_avx512"),
        test_ri(8, 2),
        jcc("e", ".Laead_probe_avx512"),
        or_ri(8, 8),
        label(".Laead_probe_avx512"),
        mov_ri(9, 2147549440),
        mov_rr(10, 3),
        and_rr(10, 9),
        cmp_rr(10, 9),
        jcc("ne", ".Laead_probe_done"),
        and_ri(11, 230),
        cmp_ri(11, 230),
        jcc("ne", ".Laead_probe_done"),
        or_ri(8, 16),
        label(".Laead_probe_done"),
        test_rr(7, 7),
        jcc("e", ".Laead_probe_ret"),
        and_ri(8, -25),
        label(".Laead_probe_ret"),
        xor_rr(11, 11),
        pop(3),
        mov_rr(0, 8),
        ret()
    )

# Expand one AES round key into xmm `dst` from lane `shuf` of aeskeygenassist(`src`, rcon) and store it to
# `[rsp + off]` (clobbers xmm1, xmm2). AES-128 uses dst = src = xmm0 with lane 0xFF.
# local
def xa_aead_rk_step(acc, dst, src, rcon, shuf, off):
    a1 = xa_aead_aeskeygen(acc, 1, src, rcon)
    a2 = xa_asm(a1, pshufd_xxi(1, 1, shuf), movdqa_xx(2, dst))
    a3 = xa_aead_pslldq(a2, 2, 4)
    a4 = xa_asm(a3, pxor_xx(dst, 2))
    a5 = xa_aead_pslldq(a4, 2, 4)
    a6 = xa_asm(a5, pxor_xx(dst, 2))
    a7 = xa_aead_pslldq(a6, 2, 4)
    return xa_asm(a7, pxor_xx(dst, 2), pxor_xx(dst, 1), movdqu_mx(4, off, dst))

# Expand AES-128 round keys 1..10 from `xmm0` (key) into `[rsp + 16..175]`.
# local
def xa_aead_aes128_expand_loop(acc, rcons, off):
    if (rcons is None):
        return acc
    else:
        return xa_aead_aes128_expand_loop(xa_aead_rk_step(acc, 0, 0, head(rcons), 255, off), tail(rcons), (off + 16))

# Emit AES-128 key expansion from `[rdi]` (key_ptr) into `[rsp + 0..175]`.
# local
def xa_aead_aes128_expand_onto(acc):
    return xa_aead_aes128_expand_loop(xa_asm(acc, movdqu_xm(0, 7, 0), movdqu_mx(4, 0, 0)), [1, 2, 4, 8, 16, 32, 64, 128, 27, 54], 16)

# Expand AES-256 round-key pairs into `[rsp + off]`: even keys take SubWord(RotWord) + rcon of xmm3's last word,
# odd keys take SubWord of xmm0's last word (FIPS 197 section 5.2, Nk = 8).
# local
def xa_aead_aes256_expand_loop(acc, rcons, off):
    a1 = xa_aead_rk_step(acc, 0, 3, head(rcons), 255, off)
    if (tail(rcons) is None):
        return a1
    else:
        return xa_aead_aes256_expand_loop(xa_aead_rk_step(a1, 3, 0, 0, 170, (off + 16)), tail(rcons), (off + 32))

# Emit AES-256 key expansion from `[rdi]` (32-byte key_ptr) into `[rsp + 0..239]`.
# local
def xa_aead_aes256_expand_onto(acc):
    return xa_aead_aes256_expand_loop(xa_asm(acc, movdqu_xm(0, 7, 0), movdqu_xm(3, 7, 16), movdqu_mx(4, 0, 0), movdqu_mx(4, 16, 3)), [1, 2, 4, 8, 16, 32, 64], 32)

# Emit the AES-128 (`nr` = 10) or AES-256 (`nr` = 14) key schedule from `[rdi]` into `[rsp + 0 .. 16 * nr + 15]`.
# local
def xa_aead_expand_onto(acc, nr):
    if al_num_eq(nr, 14):
        return xa_aead_aes256_expand_onto(acc)
    else:
        return xa_aead_aes128_expand_onto(acc)

# Apply the remaining AES rounds to `xmm_blk` using round keys at `[rsp + rk-off .. last]` (clobbers xmm15).
# local
def xa_aead_enc1_loop(acc, blk, rk_off, last):
    if al_num_eq(rk_off, last):
        return xa_aead_aesenclast(xa_asm(acc, movdqu_xm(15, 4, last)), blk, 15)
    else:
        return xa_aead_enc1_loop(xa_aead_aesenc(xa_asm(acc, movdqu_xm(15, 4, rk_off)), blk, 15), blk, (rk_off + 16), last)

# Encrypt 1 block in `xmm_blk` with `nr` rounds using round keys at `[rsp + 0..]`.
# local
def xa_aead_enc1(acc, blk, nr):
    return xa_aead_enc1_loop(xa_asm(acc, movdqu_xm(15, 4, 0), pxor_xx(blk, 15)), blk, 16, (nr * 16))

# Apply the remaining AES rounds to 4 independent blocks in `xmm0..xmm3` (4 aesenc chains in flight, clobbers xmm15).
# local
def xa_aead_enc4_loop(acc, rk_off, last):
    if al_num_eq(rk_off, last):
        a0 = xa_asm(acc, movdqu_xm(15, 4, last))
        a1 = xa_aead_aesenclast(a0, 0, 15)
        a2 = xa_aead_aesenclast(a1, 1, 15)
        a3 = xa_aead_aesenclast(a2, 2, 15)
        return xa_aead_aesenclast(a3, 3, 15)
    else:
        a0 = xa_asm(acc, movdqu_xm(15, 4, rk_off))
        a1 = xa_aead_aesenc(a0, 0, 15)
        a2 = xa_aead_aesenc(a1, 1, 15)
        a3 = xa_aead_aesenc(a2, 2, 15)
        a4 = xa_aead_aesenc(a3, 3, 15)
        return xa_aead_enc4_loop(a4, (rk_off + 16), last)

# Encrypt 4 blocks in `xmm0..xmm3` with `nr` rounds using round keys at `[rsp + 0..]`.
# local
def xa_aead_enc4(acc, nr):
    return xa_aead_enc4_loop(xa_asm(acc, movdqu_xm(15, 4, 0), pxor_xx(0, 15), pxor_xx(1, 15), pxor_xx(2, 15), pxor_xx(3, 15)), 16, (nr * 16))

# Emit `rt_aead_aes128_ecb_hw(rdi=ctx) -> 0`: ctx = {key_ptr, in_ptr, out_ptr}.
# local
def xa_rt_aead_ecb_onto(acc):
    a0 = xa_asm(acc, label("rt_aead_aes128_ecb_hw"), sub_ri(4, 184), mov_rr(8, 7), mov_rm(7, 8, 0))
    a1 = xa_aead_aes128_expand_onto(a0)
    a2 = xa_asm(a1, mov_rm(6, 8, 8), movdqu_xm(3, 6, 0))
    a3 = xa_aead_enc1(a2, 3, 10)
    return xa_asm(
        xa_aead_zero_xmms(xa_aead_wipe16(xa_asm(a3, mov_rm(2, 8, 16), movdqu_mx(2, 0, 3), pxor_xx(1, 1)), 0, 11), 0),
        add_ri(4, 184),
        xor_rr(0, 0),
        ret()
    )

# Reduce the 256-bit product [xmm13 : xmm12] modulo the reflected GCM polynomial (xmm7) into xmm10
# with two PCLMULQDQ folds (clobbers xmm12, xmm14).
# local
def xa_aead_ghash_reduce(acc):
    a8 = xa_asm(acc, movdqa_xx(14, 12))
    a9 = xa_aead_pclmul(a8, 14, 7, 0)
    a10 = xa_asm(a9, pshufd_xxi(12, 12, 78), pxor_xx(12, 14), movdqa_xx(14, 12))
    a11 = xa_aead_pclmul(a10, 14, 7, 0)
    return xa_asm(a11, pshufd_xxi(12, 12, 78), pxor_xx(12, 14), movdqa_xx(10, 13), pxor_xx(10, 12))

# Fold the accumulated Karatsuba middle (xmm14, before the lo/hi correction) into [xmm13 : xmm12], then reduce
# into xmm10 (clobbers xmm12..xmm15). Reduction is linear, so 4 accumulated products need only one fold.
# local
def xa_aead_ghash_fold(acc):
    a4 = xa_asm(acc, pxor_xx(14, 12), pxor_xx(14, 13), movdqa_xx(15, 14))
    a5 = xa_aead_pslldq(a4, 15, 8)
    a6 = xa_aead_psrldq(a5, 14, 8)
    return xa_aead_ghash_reduce(xa_asm(a6, pxor_xx(12, 15), pxor_xx(13, 14)))

# Emit reflected GF(2^128) multiply-reduce: xmm10 = GHASH_mul(xmm10, xmm8=H1, xmm9=H_mid, xmm7=poly).
# Clobbers xmm12, xmm13, xmm14, xmm15.
# local
def xa_aead_ghash_mul(acc):
    a0 = xa_asm(acc, movdqa_xx(12, 10), movdqa_xx(13, 10), pshufd_xxi(14, 10, 78), pxor_xx(14, 10))
    a1 = xa_aead_pclmul(a0, 12, 8, 0)
    a2 = xa_aead_pclmul(a1, 13, 8, 17)
    a3 = xa_aead_pclmul(a2, 14, 9, 0)
    return xa_aead_ghash_fold(a3)

# Emit `H1 = (H_ref << 1) mod P_r` from `xmm8 = H_ref`, and `xmm9 = pshufd(H1, 0x4E) ^ H1`.
# Clobbers xmm12, xmm13, xmm14 and the `[rsp + 256]` scratch.
# local
def xa_aead_ghash_init_h(acc):
    a0 = xa_asm(acc, pshufd_xxi(12, 8, 255))
    a1 = xa_aead_psrad(a0, 12, 31)
    a2 = xa_asm(a1, movdqa_xx(13, 8), movdqa_xx(14, 8))
    a3 = xa_aead_psllq(a2, 13, 1)
    a4 = xa_aead_psrlq(a3, 14, 63)
    a5 = xa_aead_pslldq(a4, 14, 8)
    a6 = xa_aead_por(a5, 13, 14)
    a7 = xa_aead_load_xmm128(a6, 14, 0, 256, [1, 0, 0, 3254779904])
    a8 = xa_aead_pand(a7, 12, 14)
    return xa_asm(a8, movdqa_xx(8, 13), pxor_xx(8, 12), pshufd_xxi(9, 8, 78), pxor_xx(9, 8))

# Store xmm10 as H^k' at `[rsp + hoff]` and its Karatsuba middle at `[rsp + hoff + 64]` (clobbers xmm12).
# local
def xa_aead_store_hpow(acc, hoff):
    return xa_asm(
        acc,
        movdqu_mx(4, hoff, 10),
        pshufd_xxi(12, 10, 78),
        pxor_xx(12, 10),
        movdqu_mx(4, (hoff + 64), 12)
    )

# Precompute H^1'..H^4' (H^(k+1)' = GHASH_mul(H^k', H)) and their Karatsuba middles into `[rsp + 320..447]`.
# local
def xa_aead_gcm_hpowers_onto(acc):
    a0 = xa_asm(acc, movdqu_mx(4, 320, 8), movdqu_mx(4, 384, 9), movdqa_xx(10, 8))
    a1 = xa_aead_store_hpow(xa_aead_ghash_mul(a0), 336)
    a2 = xa_aead_store_hpow(xa_aead_ghash_mul(a1), 352)
    return xa_aead_store_hpow(xa_aead_ghash_mul(a2), 368)

# Emit GHASH feed of a single 16-byte big-endian block in `xmm_blk` into `xmm10` (clobbers xmm_blk, xmm12..15).
# local
def xa_aead_ghash_block(acc, blk):
    return xa_aead_ghash_mul(xa_asm(acc, pshufb_xx(blk, 6), pxor_xx(10, blk)))

# Accumulate the Karatsuba partial products of byte-swapped `xmm_blk` times H^k' (`[rsp + hoff]`, middle at
# `[rsp + moff]`) into lo/hi/mid xmm12/xmm13/xmm14; `first` initializes them (clobbers xmm_blk, xmm4, xmm5, xmm15).
# local
def xa_aead_ghash_acc(acc, blk, hoff, moff, first):
    a0 = xa_asm(acc, movdqu_xm(15, 4, hoff), movdqa_xx(4, blk), movdqa_xx(5, blk))
    a1 = xa_aead_pclmul(xa_aead_pclmul(a0, 4, 15, 0), 5, 15, 17)
    a2 = xa_asm(a1, pshufd_xxi(15, blk, 78), pxor_xx(15, blk), movdqu_xm(blk, 4, moff))
    a3 = xa_aead_pclmul(a2, 15, blk, 0)
    if al_truthy(first):
        return xa_asm(a3, movdqa_xx(12, 4), movdqa_xx(13, 5), movdqa_xx(14, 15))
    else:
        return xa_asm(a3, pxor_xx(12, 4), pxor_xx(13, 5), pxor_xx(14, 15))

# Emit aggregated 4-block GHASH of big-endian blocks in `xmm0..xmm3`:
# X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H with a single reduction (clobbers xmm0..xmm5, xmm12..xmm15).
# local
def xa_aead_ghash4(acc):
    a0 = xa_asm(acc, pshufb_xx(0, 6), pshufb_xx(1, 6), pshufb_xx(2, 6), pshufb_xx(3, 6), pxor_xx(0, 10))
    a1 = xa_aead_ghash_acc(a0, 0, 368, 432, True)
    a2 = xa_aead_ghash_acc(a1, 1, 352, 416, None)
    a3 = xa_aead_ghash_acc(a2, 2, 336, 400, None)
    a4 = xa_aead_ghash_acc(a3, 3, 320, 384, None)
    return xa_aead_ghash_fold(a4)

# Emit a zero-padded partial-block copy (rsi=src, rcx=rem in 1..15) into `[rsp+256..271]`, load to `xmm0`, and GHASH.
# local
def xa_aead_ghash_partial(acc, lbl_pfx):
    return xa_aead_ghash_block(xa_asm(
        acc,
        pxor_xx(0, 0),
        movdqu_mx(4, 256, 0),
        xor_rr(2, 2),
        label((lbl_pfx + "_cp")),
        movzx_rm8(0, 6, 0),
        mov_rr(10, 4),
        add_ri(10, 256),
        add_rr(10, 2),
        mov_mr8(10, 0, 0),
        add_ri(6, 1),
        add_ri(2, 1),
        cmp_rr(2, 1),
        jcc("b", (lbl_pfx + "_cp")),
        movdqu_xm(0, 4, 256)
    ), 0)

# Emit `vaesenc ymm, ymm, [rsp + off]` (`last` selects vaesenclast).
# local
def xa_aead_yaes_m(acc, y, off, last):
    return xa_aead_vxm(acc, 1, 1, 2, y, (221 if al_truthy(last) else 220), y, 4, off, -1)

# Emit `vpclmulqdq ymm_dst, ymm_src, [rsp + off], imm8`.
# local
def xa_aead_yclmul_m(acc, dst, src, off, imm):
    return xa_aead_vxm(acc, 1, 1, 3, src, 68, dst, 4, off, imm)

# Emit a VEX.128 `vpxor xmm_dst, xmm_a, xmm_b` (zeroes the upper lane of the destination).
# local
def xa_aead_xvpxor(acc, dst, a, b):
    return xa_aead_vx(acc, 0, 1, 1, a, 239, dst, b, -1)

# Apply AES rounds r..nr to ymm0..ymm3 with the broadcast round keys at `[rsp + 448 + 32 r]`.
# local
def xa_aead_yenc4_loop(acc, r, nr):
    off = (448 + (32 * r))
    lst = al_bool(al_num_eq(r, nr))
    a0 = xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(acc, 0, off, lst), 1, off, lst), 2, off, lst), 3, off, lst)
    if al_truthy(lst):
        return a0
    else:
        return xa_aead_yenc4_loop(a0, (r + 1), nr)

# Encrypt the 8 counter blocks in ymm0..ymm3 with `nr` rounds (round 0 is the key whitening XOR).
# local
def xa_aead_yenc4(acc, nr):
    return xa_aead_yenc4_loop(xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(acc, 0, 0, 4, 448), 1, 1, 4, 448), 2, 2, 4, 448), 3, 3, 4, 448), 1, nr)

# Accumulate the 4 carry-less products of block pair ymm `c` by H pair slot `j` into lo ymm12, hi ymm13 and middle
# ymm14 (`first` initializes them; temporary ymm15, and `c` is consumed).
# local
def xa_aead_yghash_acc(acc, c, j, first):
    off = (928 + (32 * j))
    if al_truthy(first):
        return xa_asm(
            xa_aead_yclmul_m(xa_aead_yclmul_m(xa_aead_yclmul_m(xa_aead_yclmul_m(acc, 12, c, off, 0), 13, c, off, 17), 14, c, off, 1), 15, c, off, 16),
            vpxor_yyy(14, 14, 15)
        )
    else:
        a0 = xa_asm(xa_aead_yclmul_m(acc, 15, c, off, 0), vpxor_yyy(12, 12, 15))
        a1 = xa_asm(xa_aead_yclmul_m(a0, 15, c, off, 17), vpxor_yyy(13, 13, 15))
        a2 = xa_asm(xa_aead_yclmul_m(a1, 15, c, off, 1), vpxor_yyy(14, 14, 15))
        return xa_asm(xa_aead_yclmul_m(a2, c, c, off, 16), vpxor_yyy(14, 14, c))

# Fold the two 128-bit lanes of ymm `r` into xmm `r` (VEX.128, temporary xmm15).
# local
def xa_aead_yfold_lanes(acc, r):
    return xa_aead_xvpxor(xa_aead_vextracti128(acc, 15, r, 1), r, r, 15)

# Emit the aggregated 8-block GHASH of the big-endian block pairs in ymm `c0`..`c3` (memory order) into xmm10:
# X = (X ^ C0) * H^8 ^ C1 * H^7 ^ ... ^ C7 * H. The block products do not depend on X; X * H^8 is added after the
# lane fold, so the loop-carried chain is one 128-bit multiply plus the reduction. VEX-encoded throughout.
# local
def xa_aead_yghash8(acc, c0, c1, c2, c3):
    a0 = xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(acc, c0, c0, 4, 1216), c1, c1, 4, 1216), c2, c2, 4, 1216), c3, c3, 4, 1216)
    a1 = xa_aead_yghash_acc(xa_aead_yghash_acc(a0, c0, 0, True), c1, 1, None)
    a2 = xa_aead_yghash_acc(xa_aead_yghash_acc(a1, c2, 2, None), c3, 3, None)
    a3 = xa_aead_yfold_lanes(xa_aead_yfold_lanes(xa_aead_yfold_lanes(a2, 12), 13), 14)
    a4 = xa_aead_xvpxor(xa_aead_vxm(a3, 0, 1, 3, 10, 68, 15, 4, 928, 0), 12, 12, 15)
    a5 = xa_aead_xvpxor(xa_aead_vxm(a4, 0, 1, 3, 10, 68, 15, 4, 928, 17), 13, 13, 15)
    a6 = xa_aead_xvpxor(xa_aead_vxm(a5, 0, 1, 3, 10, 68, 15, 4, 928, 1), 14, 14, 15)
    a7 = xa_aead_xvpxor(xa_aead_vxm(a6, 0, 1, 3, 10, 68, 15, 4, 928, 16), 14, 14, 15)
    a8 = xa_aead_xvpxor(xa_aead_xvpxor(xa_aead_vx(xa_aead_vx(a7, 0, 1, 1, 15, 115, 7, 14, 8), 0, 1, 1, 14, 115, 3, 14, 8), 12, 12, 15), 13, 13, 14)
    a9 = xa_aead_xvpxor(xa_aead_vx(xa_aead_vx(a8, 0, 1, 3, 12, 68, 14, 7, 0), 0, 1, 1, 0, 112, 12, 12, 78), 12, 12, 14)
    a10 = xa_aead_xvpxor(xa_aead_vx(xa_aead_vx(a9, 0, 1, 3, 12, 68, 14, 7, 0), 0, 1, 1, 0, 112, 12, 12, 78), 12, 12, 14)
    return xa_aead_xvpxor(a10, 10, 13, 12)

# Move up to `k` instructions from the forward list `xs` onto the reverse accumulator `acc`; returns (acc . rest).
# local
def xa_aead_push_n(acc, xs, k):
    if (al_num_eq(k, 0) or (xs is None)):
        return cons(acc, xs)
    else:
        return xa_aead_push_n(cons(head(xs), acc), tail(xs), (k - 1))

# Emit AES round group `r` (0 = whitening XOR, `nr` = vaesenclast) on ymm0..ymm3.
# local
def xa_aead_yround(acc, r, nr):
    if al_num_eq(r, 0):
        return xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(acc, 0, 0, 4, 448), 1, 1, 4, 448), 2, 2, 4, 448), 3, 3, 4, 448)
    else:
        off = (448 + (32 * r))
        lst = al_bool(al_num_eq(r, nr))
        return xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(acc, 0, off, lst), 1, off, lst), 2, off, lst), 3, off, lst)

# Emit AES rounds r..nr on ymm0..ymm3, each followed by the next `k` instructions of the forward list `g` (the
# stitched GHASH), so the AES and carry-less multiply pipes overlap; any leftover instructions follow the last round.
# local
def xa_aead_ystitch(acc, r, nr, g, k):
    pr = xa_aead_push_n(xa_aead_yround(acc, r, nr), g, k)
    if al_num_eq(r, nr):
        return head(xa_aead_push_n(head(pr), tail(pr), 1000000))
    else:
        return xa_aead_ystitch(head(pr), (r + 1), nr, tail(pr), k)

# Emit 8 AES-CTR blocks with `nr` rounds stitched with the 8-block GHASH of ymm4, ymm5, ymm8, ymm9.
# local
def xa_aead_yenc_ghash(acc, nr):
    g = reverse(xa_aead_yghash8(None, 4, 5, 8, 9))
    k = al_div((al_len(g) + nr), (nr + 1))
    return xa_aead_ystitch(acc, 0, nr, g, k)

# Emit the 4 next counter-block pairs into ymm0..ymm3 (byte-swapped to big-endian) and advance ymm11 by 8.
# local
def xa_aead_yctr(acc):
    a0 = xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(acc, 0, 11, 4, 1056), 1, 11, 4, 1088), 2, 11, 4, 1120), 3, 11, 4, 1152)
    return xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypaddd_m(a0, 11, 11, 4, 1184), 0, 0, 4, 1216), 1, 1, 4, 1216), 2, 2, 4, 1216), 3, 3, 4, 1216)

# Emit `ymm(d_i) = ymm_i ^ [rsi + 32 i]; [rdx + 32 i] = ymm(d_i)` for the 4 keystream pairs into registers `ds`.
# local
def xa_aead_yxor_out(acc, ds, i):
    if (ds is None):
        return acc
    else:
        return xa_aead_yxor_out(xa_aead_yst(xa_aead_vxm(acc, 1, 1, 1, i, 239, head(ds), 6, (32 * i), -1), 2, (32 * i), head(ds)), tail(ds), (i + 1))

# Emit `rsi += 128; rdx += 128; rcx -= 128`.
# local
def xa_aead_yadvance(acc):
    return xa_asm(acc, add_ri(6, 128), add_ri(2, 128), sub_ri(1, 128))

# Duplicate the 128-bit value at `[rsp + src]` into both lanes of the 32-byte slot at `[rsp + dst]` (clobbers xmm15).
# local
def xa_aead_dup_slot(acc, src, dst):
    return xa_asm(acc, movdqu_xm(15, 4, src), movdqu_mx(4, dst, 15), movdqu_mx(4, (dst + 16), 15))

# Copy round keys rk[r..nr] into their broadcast slots.
# local
def xa_aead_yrk_loop(acc, r, nr):
    if (r > nr):
        return acc
    else:
        return xa_aead_yrk_loop(xa_aead_dup_slot(acc, (16 * r), (448 + (32 * r))), (r + 1), nr)

# Store the H^k' values at `[rsp + lo-src]` and `[rsp + hi-src]` as one 32-byte pair slot at `[rsp + dst]`.
# local
def xa_aead_hpair(acc, lo_src, hi_src, dst):
    return xa_asm(
        acc,
        movdqu_xm(15, 4, lo_src),
        movdqu_mx(4, dst, 15),
        movdqu_xm(15, 4, hi_src),
        movdqu_mx(4, (dst + 16), 15)
    )

# With flags bit 3 (r8 = ctx, xmm10 = H^4'), compute H^5'..H^8' and fill the VAES frame: broadcast round keys,
# H pairs, counter steps and the ymm byte-swap mask (label prefix `p`).
# local
def xa_aead_vaes_setup(acc, nr, p):
    a0 = xa_asm(acc, mov_rm(0, 8, 72), test_ri(0, 8), jcc("e", (p + "_novaes")))
    a1 = xa_asm(xa_aead_ghash_mul(a0), movdqu_mx(4, 1248, 10))
    a2 = xa_asm(xa_aead_ghash_mul(a1), movdqu_mx(4, 1264, 10))
    a3 = xa_asm(xa_aead_ghash_mul(a2), movdqu_mx(4, 1280, 10))
    a4 = xa_asm(xa_aead_ghash_mul(a3), movdqu_mx(4, 1296, 10))
    a5 = xa_aead_hpair(xa_aead_hpair(xa_aead_hpair(xa_aead_hpair(a4, 1296, 1280, 928), 1264, 1248, 960), 368, 352, 992), 336, 320, 1024)
    a6 = xa_aead_store_u32s(xa_aead_store_u32s(xa_aead_yrk_loop(a5, 0, nr), 0, 1056, [1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0, 4, 0, 0, 0]), 0, 1120, [5, 0, 0, 0, 6, 0, 0, 0, 7, 0, 0, 0, 8, 0, 0, 0])
    a7 = xa_aead_store_u32s(a6, 0, 1184, [8, 0, 0, 0, 8, 0, 0, 0])
    return xa_asm(
        xa_aead_store_u32s(a7, 0, 1216, [202182159, 134810123, 67438087, 66051, 202182159, 134810123, 67438087, 66051]),
        label((p + "_novaes"))
    )

# Emit the VAES CTR loops (128 bytes per iteration), entered with rsi = in, rdx = out, rcx = remaining,
# r9 = is_decrypt, r8 = ctx; both fall through to the 4-block loop with fewer than 128 bytes left. Seal hashes the
# previous iteration's ciphertext (kept in ymm4, ymm5, ymm8, ymm9) while encrypting the next 8 blocks; open hashes the
# 8 ciphertext blocks it is decrypting.
# local
def xa_aead_vaes_ctr(acc, nr, p):
    a0 = xa_asm(
        xa_aead_vinserti128(xa_asm(
            acc,
            mov_rm(0, 8, 72),
            test_ri(0, 8),
            jcc("e", (p + "_bulk4")),
            cmp_ri(1, 128),
            jcc("b", (p + "_bulk4")),
            vzeroupper()
        ), 11, 11, 11, 1),
        cmp_ri(9, 0),
        jcc("ne", (p + "_v8o"))
    )
    a1 = xa_aead_yadvance(xa_aead_yxor_out(xa_aead_yenc4(xa_aead_yctr(a0), nr), [4, 5, 8, 9], 0))
    a2 = xa_asm(a1, label((p + "_v8s")), cmp_ri(1, 128), jcc("b", (p + "_v8s_end")))
    a3 = xa_aead_yadvance(xa_aead_yxor_out(xa_aead_yenc_ghash(xa_aead_yctr(a2), nr), [4, 5, 8, 9], 0))
    a4 = xa_aead_yghash8(xa_asm(a3, jmp((p + "_v8s")), label((p + "_v8s_end"))), 4, 5, 8, 9)
    a5 = xa_asm(a4, jmp((p + "_v8_end")), label((p + "_v8o")), cmp_ri(1, 128), jcc("b", (p + "_v8_end")))
    a6 = xa_aead_yctr(xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a5, 4, 6, 0), 5, 6, 32), 8, 6, 64), 9, 6, 96))
    a7 = xa_aead_yadvance(xa_aead_yxor_out(xa_aead_yenc_ghash(a6, nr), [0, 1, 2, 3], 0))
    return xa_asm(
        a7,
        jmp((p + "_v8o")),
        label((p + "_v8_end")),
        vzeroupper(),
        movdqu_xm(8, 4, 320),
        movdqu_xm(9, 4, 384)
    )

# Emit the 4-block (64 B per iteration) AES-CTR + aggregated GHASH bulk loop with `nr` rounds and label prefix `p`.
# On entry: rsi=in_ptr, rdx=out_ptr, rcx=rem_len, r9=is_decrypt.
# local
def xa_aead_gcm_bulk4_onto(acc, nr, p):
    a0 = xa_asm(
        acc,
        label((p + "_bulk4")),
        cmp_ri(1, 64),
        jcc("b", (p + "_bulk1")),
        movdqu_xm(12, 4, 304),
        paddd_xx(11, 12),
        movdqa_xx(0, 11),
        pshufb_xx(0, 6),
        paddd_xx(11, 12),
        movdqa_xx(1, 11),
        pshufb_xx(1, 6),
        paddd_xx(11, 12),
        movdqa_xx(2, 11),
        pshufb_xx(2, 6),
        paddd_xx(11, 12),
        movdqa_xx(3, 11),
        pshufb_xx(3, 6)
    )
    a1 = xa_aead_enc4(a0, nr)
    a2 = xa_asm(
        a1,
        movdqu_xm(4, 6, 0),
        movdqu_xm(5, 6, 16),
        pxor_xx(0, 4),
        pxor_xx(1, 5),
        movdqu_mx(2, 0, 0),
        movdqu_mx(2, 16, 1),
        movdqu_xm(12, 6, 32),
        movdqu_xm(13, 6, 48),
        pxor_xx(2, 12),
        pxor_xx(3, 13),
        movdqu_mx(2, 32, 2),
        movdqu_mx(2, 48, 3),
        cmp_ri(9, 0),
        jcc("e", (p + "_bulk4_h")),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48),
        label((p + "_bulk4_h"))
    )
    a3 = xa_aead_ghash4(a2)
    return xa_asm(a3, add_ri(6, 64), add_ri(2, 64), sub_ri(1, 64), jmp((p + "_bulk4")))

# Emit the 1-block + partial-tail AES-CTR + GHASH epilogue with `nr` rounds and label prefix `p` (seal hashes the
# ciphertext it writes, open the ciphertext it reads).
# local
def xa_aead_gcm_tail_onto(acc, nr, p):
    a0 = xa_asm(
        acc,
        label((p + "_bulk1")),
        cmp_ri(1, 16),
        jcc("b", (p + "_rem")),
        movdqu_xm(12, 4, 304),
        paddd_xx(11, 12),
        movdqa_xx(0, 11),
        pshufb_xx(0, 6)
    )
    a1 = xa_aead_enc1(a0, 0, nr)
    a2 = xa_asm(
        a1,
        movdqu_xm(4, 6, 0),
        pxor_xx(0, 4),
        movdqu_mx(2, 0, 0),
        cmp_ri(9, 0),
        jcc("e", (p + "_bulk1_h")),
        movdqa_xx(0, 4),
        label((p + "_bulk1_h"))
    )
    a3 = xa_aead_ghash_block(a2, 0)
    a4 = xa_asm(
        a3,
        add_ri(6, 16),
        add_ri(2, 16),
        sub_ri(1, 16),
        jmp((p + "_bulk1")),
        label((p + "_rem")),
        cmp_ri(1, 0),
        jcc("e", (p + "_payload_done")),
        movdqu_xm(12, 4, 304),
        paddd_xx(11, 12),
        movdqa_xx(0, 11),
        pshufb_xx(0, 6)
    )
    a5 = xa_aead_enc1(a4, 0, nr)
    a6 = xa_asm(
        a5,
        movdqu_mx(4, 256, 0),
        pxor_xx(1, 1),
        movdqu_mx(4, 288, 1),
        xor_rr(10, 10),
        label((p + "_rem_lp")),
        movzx_rm8(0, 6, 0),
        mov_rr(11, 4),
        add_ri(11, 256),
        add_rr(11, 10),
        movzx_rm8(8, 11, 0),
        xor_rr(8, 0),
        mov_mr8(2, 0, 8),
        cmp_ri(9, 0),
        cmovcc("ne", 8, 0),
        mov_rr(11, 4),
        add_ri(11, 288),
        add_rr(11, 10),
        mov_mr8(11, 0, 8),
        add_ri(6, 1),
        add_ri(2, 1),
        add_ri(10, 1),
        cmp_rr(10, 1),
        jcc("b", (p + "_rem_lp")),
        movdqu_xm(0, 4, 288)
    )
    return xa_aead_ghash_block(a6, 0)

# Emit GCM setup for `nr` rounds: key schedule, constants, H^1..H^4, J0 and E(K, J0), zero X, then GHASH the AAD.
# Leaves r8 = ctx.
# local
def xa_aead_gcm_setup_onto(acc, nr, p):
    a1 = xa_aead_expand_onto(acc, nr)
    a1b = xa_aead_store_u32s(a1, 0, 304, [1, 0, 0, 0])
    a1c = xa_aead_load_xmm128(a1b, 6, 0, 256, [202182159, 134810123, 67438087, 66051])
    a1d = xa_aead_load_xmm128(a1c, 7, 0, 256, [0, 3254779904, 0, 0])
    a3 = xa_aead_enc1(xa_asm(a1d, pxor_xx(8, 8)), 8, nr)
    a4 = xa_aead_gcm_hpowers_onto(xa_aead_ghash_init_h(xa_asm(a3, pshufb_xx(8, 6))))
    a5 = xa_asm(
        a4,
        mov_rm(8, 4, 272),
        mov_rm(6, 8, 8),
        mov_rm(0, 6, 0),
        mov_mr(4, 256, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 264, 0),
        mov_ri(0, 16777216),
        mov_mr32(4, 268, 0),
        movdqu_xm(11, 4, 256),
        movdqa_xx(0, 11)
    )
    a6 = xa_aead_enc1(a5, 0, nr)
    a7 = xa_asm(
        xa_aead_vaes_setup(a6, nr, p),
        movdqu_mx(4, 240, 0),
        pshufb_xx(11, 6),
        pxor_xx(10, 10),
        mov_rm(6, 8, 16),
        mov_rm(1, 8, 24),
        label((p + "_aad_lp")),
        cmp_ri(1, 16),
        jcc("b", (p + "_aad_rem")),
        movdqu_xm(0, 6, 0)
    )
    a8 = xa_aead_ghash_block(a7, 0)
    a9 = xa_asm(
        a8,
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp((p + "_aad_lp")),
        label((p + "_aad_rem")),
        cmp_ri(1, 0),
        jcc("e", (p + "_aad_done"))
    )
    return xa_asm(xa_aead_ghash_partial(a9, (p + "_aad")), label((p + "_aad_done")), mov_rm(8, 4, 272))

# Zero the 1312-byte GCM frame (round keys, H powers, keystream and tag scratch) and xmm0..xmm15 before return
# (legacy SSE only, so the AES-NI path never needs AVX; the VAES loop already ran vzeroupper).
# local
def xa_aead_gcm_wipe(acc):
    return xa_aead_zero_xmms(xa_aead_wipe16(xa_asm(acc, pxor_xx(1, 1)), 0, 82), 0)

# Emit AES-NI/PCLMULQDQ GCM `name` with `nr` rounds and local label prefix `p`, one pass over the payload. Seal
# writes the tag; open hashes the ciphertext while decrypting, compares the tag in constant time and wipes the output
# on mismatch. Return 1 on success, 0 on tag mismatch.
# local
def xa_rt_aead_gcm_onto(acc, nr, name, p):
    a0 = xa_asm(acc, label(name), sub_ri(4, 1312), mov_mr(4, 272, 7), mov_rm(7, 7, 0))
    a11 = xa_asm(
        xa_aead_gcm_setup_onto(a0, nr, p),
        mov_rm(8, 4, 272),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        mov_rm(2, 8, 48),
        mov_rm(9, 8, 64)
    )
    a13 = xa_aead_gcm_tail_onto(xa_aead_gcm_bulk4_onto(xa_aead_vaes_ctr(a11, nr, p), nr, p), nr, p)
    a14 = xa_asm(
        a13,
        label((p + "_payload_done")),
        mov_rm(8, 4, 272),
        mov_rm(0, 8, 40),
        shl_ri(0, 3),
        mov_mr(4, 256, 0),
        mov_rm(0, 8, 24),
        shl_ri(0, 3),
        mov_mr(4, 264, 0),
        movdqu_xm(0, 4, 256),
        pxor_xx(10, 0)
    )
    a15 = xa_aead_ghash_mul(a14)
    return xa_asm(
        a15,
        pshufb_xx(10, 6),
        movdqu_xm(0, 4, 240),
        pxor_xx(10, 0),
        mov_rm(2, 8, 56),
        cmp_ri(9, 0),
        jcc("e", (p + "_store_tag")),
        movdqu_xm(0, 2, 0),
        pxor_xx(10, 0),
        movdqu_mx(4, 256, 10),
        mov_rm(0, 4, 256),
        mov_rm(2, 4, 264),
        or_rr(0, 2),
        jcc("e", (p + "_success")),
        mov_rm(1, 8, 40),
        mov_rm(7, 8, 48),
        xor_rr(0, 0),
        ascii(xa_aead_bytes_loop([243, 170], None)),
        xor_rr(0, 0),
        jmp((p + "_exit")),
        label((p + "_store_tag")),
        movdqu_mx(2, 0, 10),
        label((p + "_success")),
        mov_ri(0, 1),
        label((p + "_exit")),
        xa_aead_gcm_wipe,
        add_ri(4, 1312),
        ret()
    )

# Emit the AES-128-GCM leaf `rt_aead_aes128_gcm_hw` (10 rounds).
# local
def xa_rt_aead_gcm128_onto(acc):
    return xa_rt_aead_gcm_onto(acc, 10, "rt_aead_aes128_gcm_hw", ".Lgcm")

# Emit the AES-256-GCM leaf `rt_aead_aes256_gcm_hw` (14 rounds).
# local
def xa_rt_aead_gcm256_onto(acc):
    return xa_rt_aead_gcm_onto(acc, 14, "rt_aead_aes256_gcm_hw", ".Lg256")

# Emit the Poly1305 multiply head for `h + m + 2^128` (m = 16 bytes at `[base + disp]`): with `bmi2` via mulx,
# else via mul. Leaves d0 = r8:r14 = h0*r0 + h1*s1 and r10:r9 = h0*r1 + h1*r0 (clobbers rax, rdx).
# local
def xa_aead_poly_head(acc, base, disp, bmi2):
    a0 = xa_aead_adc_ri8(xa_aead_adcq_m(xa_aead_addq_m(acc, 14, base, disp), 3, base, (disp + 8)), 5, 1)
    if al_truthy(bmi2):
        a1 = xa_aead_mulx_m(xa_aead_mulx(xa_asm(a0, mov_rr(2, 14)), 8, 14, 11), 10, 9, 4, 920)
        a2 = xa_aead_mulx_m(xa_asm(a1, mov_rr(2, 3)), 3, 0, 4, 928)
        return xa_asm(xa_aead_mulx(xa_asm(a2, add_rr(14, 0), adc_rr(8, 3)), 3, 0, 11), add_rr(9, 0), adc_rr(10, 3))
    else:
        a1 = xa_asm(
            xa_aead_ldq(a0, 0, 4, 920),
            mul_r(14),
            mov_rr(9, 0),
            mov_rr(10, 2),
            mov_rr(0, 11),
            mul_r(14),
            mov_rr(14, 0),
            mov_rr(8, 2),
            mov_rr(0, 11),
            mul_r(3),
            add_rr(9, 0),
            adc_rr(10, 2)
        )
        return xa_asm(xa_aead_ldq(a1, 0, 4, 928), mul_r(3), add_rr(14, 0), adc_rr(8, 2))

# Emit one Poly1305 block `h = (h + m + 2^128) * r mod 2^130 - 5` (partially reduced, h2 <= 4) for the 16 bytes at
# `[base + disp]` (clobbers rax, rdx, r8..r10).
# local
def xa_aead_poly_blk(acc, base, disp, bmi2):
    a0 = xa_aead_adc_ri8(xa_asm(
        xa_aead_imulq_m(xa_asm(xa_aead_poly_head(acc, base, disp, bmi2), mov_rr(3, 5)), 3, 4, 928),
        add_rr(9, 3),
        mov_rr(3, 8)
    ), 10, 0)
    return xa_aead_adc_ri8(xa_aead_adc_ri8(xa_asm(
        a0,
        imul_rr(5, 11),
        add_rr(3, 9),
        mov_ri(0, -4),
        adc_rr(10, 5),
        and_rr(0, 10),
        mov_rr(5, 10),
        shr_ri(10, 2),
        and_ri(5, 3),
        add_rr(0, 10),
        add_rr(14, 0)
    ), 3, 0), 5, 0)

# Emit a padded Poly1305 pass over `rsi` bytes at `rcx` (16-byte blocks, then a zero-padded final block built at
# `[rsp + 896]`); label prefix `p` (advances rcx, clobbers rsi, rdi, rax, rdx, r8..r10).
# local
def xa_aead_poly_buf(acc, p):
    a0 = xa_asm(acc, label((p + "_16")), cmp_ri(6, 16), jcc("b", (p + "_rem")))
    a1 = xa_asm(
        xa_aead_poly_blk(a0, 1, 0, None),
        add_ri(1, 16),
        sub_ri(6, 16),
        jmp((p + "_16")),
        label((p + "_rem")),
        cmp_ri(6, 0),
        jcc("e", (p + "_done")),
        xor_rr(0, 0)
    )
    a2 = xa_asm(
        xa_aead_stq(xa_aead_stq(a1, 4, 896, 0), 4, 904, 0),
        mov_rr(7, 4),
        add_ri(7, 896),
        label((p + "_cp")),
        movzx_rm8(0, 1, 0),
        mov_mr8(7, 0, 0),
        add_ri(1, 1),
        add_ri(7, 1),
        sub_ri(6, 1),
        jcc("ne", (p + "_cp"))
    )
    return xa_asm(xa_aead_poly_blk(a2, 4, 896, None), label((p + "_done")))

# Emit `ymm_b <<<= n` within 32-bit lanes: one AVX-512VL vprold when `v512`, else shifts through `tmp`.
# local
def xa_aead_yrot(acc, b, tmp, n, v512):
    if al_truthy(v512):
        return xa_aead_vprold(acc, b, b, n)
    else:
        return xa_aead_vpor(xa_aead_vpslld(xa_aead_vpsrld(acc, tmp, b, (32 - n)), b, b, n), b, b, tmp)

# Emit `a += b; d ^= a; d <<<= (16 or 8)` for all 4 groups: vprold when `v512`, else the vpshufb byte-rotate mask
# at `[rsp + moff]` (224 for 16, 256 for 8).
# local
def xa_aead_cc8_ad(acc, moff, v512):
    a0 = xa_asm(
        acc,
        vpaddd_yyy(0, 0, 1),
        vpaddd_yyy(4, 4, 5),
        vpaddd_yyy(8, 8, 9),
        vpaddd_yyy(12, 12, 13),
        vpxor_yyy(3, 3, 0),
        vpxor_yyy(7, 7, 4),
        vpxor_yyy(11, 11, 8),
        vpxor_yyy(15, 15, 12)
    )
    n = (16 if al_num_eq(moff, 224) else 8)
    if al_truthy(v512):
        return xa_aead_vprold(xa_aead_vprold(xa_aead_vprold(xa_aead_vprold(a0, 3, 3, n), 7, 7, n), 11, 11, n), 15, 15, n)
    else:
        return xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(a0, 3, 3, 4, moff), 7, 7, 4, moff), 11, 11, 4, moff), 15, 15, 4, moff)

# Emit `c += d; b ^= c; b <<<= n` for all 4 groups; without `v512`, ymm11/ymm15 are spilled and borrowed as
# rotate temporaries.
# local
def xa_aead_cc8_cb(acc, n, v512):
    a0 = xa_asm(
        acc,
        vpaddd_yyy(2, 2, 3),
        vpaddd_yyy(6, 6, 7),
        vpaddd_yyy(10, 10, 11),
        vpaddd_yyy(14, 14, 15),
        vpxor_yyy(1, 1, 2),
        vpxor_yyy(5, 5, 6),
        vpxor_yyy(9, 9, 10),
        vpxor_yyy(13, 13, 14)
    )
    if al_truthy(v512):
        return xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(a0, 1, 0, n, True), 5, 0, n, True), 9, 0, n, True), 13, 0, n, True)
    else:
        a1 = xa_aead_yst(xa_aead_yst(a0, 4, 320, 11), 4, 352, 15)
        a2 = xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(a1, 1, 11, n, None), 5, 15, n, None), 9, 11, n, None), 13, 15, n, None)
        return xa_aead_yld(xa_aead_yld(a2, 11, 4, 320), 15, 4, 352)

# Emit `vpshufd` lane rotations `ib`, `ic`, `id` of rows b, c, d in all 4 groups (diagonalize / undiagonalize).
# local
def xa_aead_cc8_shuf(acc, ib, ic, id):
    a0 = xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(acc, 1, 1, ib), 5, 5, ib), 9, 9, ib), 13, 13, ib)
    a1 = xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(a0, 2, 2, ic), 6, 6, ic), 10, 10, ic), 14, 14, ic)
    return xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(a1, 3, 3, id), 7, 7, id), 11, 11, id), 15, 15, id)

# Emit one Poly1305 block at `[rcx + disp]` when `poly` is true (interleaved with the vector rounds; mulx with
# `fast`).
# local
def xa_aead_cc8_maybe_poly(acc, poly, disp, fast):
    if al_truthy(poly):
        return xa_aead_poly_blk(acc, 1, disp, fast)
    else:
        return acc

# Emit one ChaCha20 double round on all 8 blocks; with `poly`, also hash 3 ciphertext blocks at `[rcx + 0..47]`.
# `fast` selects the AVX-512VL rotates and the BMI2 multiplies.
# local
def xa_aead_cc8_dround(acc, poly, fast):
    a0 = xa_aead_cc8_maybe_poly(xa_aead_cc8_cb(xa_aead_cc8_ad(acc, 224, fast), 12, fast), poly, 0, fast)
    a1 = xa_aead_cc8_maybe_poly(xa_aead_cc8_cb(xa_aead_cc8_ad(a0, 256, fast), 7, fast), poly, 16, fast)
    a2 = xa_aead_cc8_cb(xa_aead_cc8_ad(xa_aead_cc8_shuf(a1, 57, 78, 147), 224, fast), 12, fast)
    a3 = xa_aead_cc8_cb(xa_aead_cc8_ad(xa_aead_cc8_maybe_poly(a2, poly, 32, fast), 256, fast), 7, fast)
    return xa_aead_cc8_shuf(a3, 147, 78, 57)

# Emit the feed-forward and output of group `g` using the temporary `t`: XOR with `[rsi]` into `[rdi]` (`ks` nil)
# or store the raw keystream to `[rsp + 384]` (`ks` true). Block 2g lands at offset 128g, block 2g + 1 at 128g + 64.
# local
def xa_aead_cc8_out(acc, g, t, ks):
    a = (4 * g)
    b = (a + 1)
    c = (a + 2)
    d = (a + 3)
    off = (128 * g)
    a0 = xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(acc, a, a, 4, 0), b, b, 4, 32), c, c, 4, 64), d, d, 4, (96 + (32 * g)))
    a1 = xa_aead_vperm2i128(xa_aead_vperm2i128(xa_aead_vperm2i128(xa_aead_vperm2i128(a0, t, a, b, 32), a, a, b, 49), b, c, d, 32), c, c, d, 49)
    if al_truthy(ks):
        return xa_aead_yst(xa_aead_yst(xa_aead_yst(xa_aead_yst(a1, 4, (384 + off), t), 4, (416 + off), b), 4, (448 + off), a), 4, (480 + off), c)
    else:
        x0 = xa_aead_yst(xa_aead_ypxor_m(a1, t, t, 6, off), 7, off, t)
        x1 = xa_aead_yst(xa_aead_ypxor_m(x0, b, b, 6, (off + 32)), 7, (off + 32), b)
        x2 = xa_aead_yst(xa_aead_ypxor_m(x1, a, a, 6, (off + 64)), 7, (off + 64), a)
        return xa_aead_yst(xa_aead_ypxor_m(x2, c, c, 6, (off + 96)), 7, (off + 96), c)

# Emit `[rsp + off] += 8 blocks` for the 4 row-3 counter words at `[rsp + 96..223]` (clobbers ymm0).
# local
def xa_aead_cc8_step_ctrs(acc, off):
    if (off > 192):
        return acc
    else:
        return xa_aead_cc8_step_ctrs(xa_aead_yst(xa_aead_ypaddd_m(xa_aead_yld(acc, 0, 4, off), 0, 0, 4, 288), 4, off, 0), (off + 32))

# Emit one 512-byte ChaCha20 batch with label prefix `p`: 10 double rounds (hashing the 32 ciphertext blocks at
# `[rcx]` when `poly`, advancing rcx by 512), output per `ks`, and the 4 row-3 counters advanced by 8 blocks.
# local
def xa_aead_cc8_batch(acc, p, poly, ks, fast):
    a0 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(acc, 0, 4, 0), 1, 4, 32), 2, 4, 64), 3, 4, 96)
    a1 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a0, 4, 4, 0), 5, 4, 32), 6, 4, 64), 7, 4, 128)
    a2 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a1, 8, 4, 0), 9, 4, 32), 10, 4, 64), 11, 4, 160)
    a3 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a2, 12, 4, 0), 13, 4, 32), 14, 4, 64), 15, 4, 192)
    a4 = xa_aead_cc8_dround(xa_asm(xa_aead_stq(xa_asm(a3, mov_ri(0, 10)), 4, 960, 0), label((p + "_rnd"))), poly, fast)
    a5 = xa_aead_stq(xa_asm(xa_aead_ldq((xa_asm(a4, add_ri(1, 48)) if al_truthy(poly) else a4), 0, 4, 960), sub_ri(0, 1)), 4, 960, 0)
    a6 = xa_asm(a5, jcc("ne", (p + "_rnd")))
    a7 = (
        xa_asm(xa_aead_poly_blk(xa_aead_poly_blk(a6, 1, 0, fast), 1, 16, fast), add_ri(1, 32))
        if al_truthy(poly)
        else a6
    )
    a8 = xa_aead_cc8_out(xa_aead_cc8_out(xa_aead_cc8_out(xa_aead_yst(a7, 4, 320, 15), 0, 15, ks), 1, 15, ks), 2, 15, ks)
    a9 = xa_aead_cc8_out(xa_aead_yld(a8, 15, 4, 320), 3, 0, ks)
    return xa_aead_cc8_step_ctrs(a9, 96)

# Emit the Poly1305 key setup from otk (`[ctx + 72]`, ctx in rdi): clamped r0 in r11, r1 and s1 at `[rsp + 920/928]`,
# pad s at `[rsp + 936..951]`, and h = 0.
# local
def xa_aead_cc8_poly_key(acc):
    a0 = xa_aead_ldq(xa_aead_ldq(acc, 0, 7, 72), 11, 0, 0)
    a1 = xa_aead_ldq(xa_asm(a0, mov_ri(8, 1152921487695413247), and_rr(11, 8)), 9, 0, 8)
    a2 = xa_aead_stq(xa_asm(a1, mov_ri(8, 1152921487695413244), and_rr(9, 8)), 4, 920, 9)
    a3 = xa_aead_stq(xa_asm(a2, mov_rr(10, 9), shr_ri(10, 2), add_rr(10, 9)), 4, 928, 10)
    a4 = xa_aead_stq(xa_aead_ldq(xa_aead_stq(xa_aead_ldq(a3, 8, 0, 16), 4, 936, 8), 8, 0, 24), 4, 944, 8)
    return xa_asm(a4, xor_rr(14, 14), xor_rr(3, 3), xor_rr(5, 5))

# Emit the leaf prologue: callee-saved pushes, frame, ChaCha20 rows, counters and masks, Poly1305 key and zero h.
# local
def xa_aead_cc8_setup(acc):
    a0 = xa_aead_stq(xa_asm(acc, label("rt_aead_chacha20_avx2"), push(3), push(5), push(14), sub_ri(4, 992)), 4, 912, 7)
    a1 = xa_aead_store_u32s(a0, 0, 0, [1634760805, 857760878, 2036477234, 1797285236, 1634760805, 857760878, 2036477234, 1797285236])
    a2 = xa_aead_ybcast_m(xa_aead_ldq(a1, 0, 7, 0), 0, 0, 0)
    a3 = xa_aead_yst(xa_aead_ybcast_m(xa_aead_yst(a2, 4, 32, 0), 0, 0, 16), 4, 64, 0)
    a4 = xa_asm(
        xa_aead_ldq(a3, 6, 7, 8),
        mov_ri(0, 1),
        mov_mr32(4, 896, 0),
        mov_rm32(0, 6, 0),
        mov_mr32(4, 900, 0),
        mov_rm32(0, 6, 4),
        mov_mr32(4, 904, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 908, 0)
    )
    a5 = xa_aead_ypaddd_m(xa_aead_store_u32s(xa_aead_ybcast_m(a4, 0, 4, 896), 0, 320, [0, 0, 0, 0, 1, 0, 0, 0]), 0, 0, 4, 320)
    a6 = xa_aead_store_u32s(xa_aead_yst(a5, 4, 96, 0), 0, 320, [2, 0, 0, 0, 2, 0, 0, 0])
    a7 = xa_aead_yst(xa_aead_ypaddd_m(xa_aead_yst(xa_aead_ypaddd_m(a6, 0, 0, 4, 320), 4, 128, 0), 0, 0, 4, 320), 4, 160, 0)
    a8 = xa_aead_yst(xa_aead_ypaddd_m(a7, 0, 0, 4, 320), 4, 192, 0)
    a9 = xa_aead_store_u32s(a8, 0, 224, [16777986, 84150022, 151522058, 218894094, 16777986, 84150022, 151522058, 218894094])
    a10 = xa_aead_store_u32s(a9, 0, 256, [33619971, 100992007, 168364043, 235736079, 33619971, 100992007, 168364043, 235736079])
    return xa_aead_cc8_poly_key(xa_aead_store_u32s(a10, 0, 288, [8, 0, 0, 0, 8, 0, 0, 0]))

# Emit the AAD pass and the CTR state: rsi = in, rdi = out, rcx = ciphertext base (in for open, out for seal),
# remaining length at `[rsp + 952]`, ciphertext base at `[rsp + 968]`.
# local
def xa_aead_cc8_aad(acc):
    a0 = xa_aead_ldq(xa_aead_ldq(acc, 1, 7, 16), 6, 7, 24)
    a1 = xa_aead_ldq(xa_aead_poly_buf(a0, ".Lcc_aad"), 0, 4, 912)
    a2 = xa_aead_ldq(xa_aead_ldq(xa_aead_ldq(a1, 6, 0, 32), 7, 0, 48), 8, 0, 40)
    a3 = xa_aead_ldq(xa_asm(xa_aead_stq(a2, 4, 952, 8), mov_rr(1, 7)), 8, 0, 64)
    return xa_aead_stq(xa_asm(a3, test_rr(8, 8), cmovcc("ne", 1, 6)), 4, 968, 1)

# Emit `rsi += 512; rdi += 512; [rsp + 952] -= 512`.
# local
def xa_aead_cc8_advance(acc):
    return xa_aead_stq(xa_asm(xa_aead_ldq(xa_asm(acc, add_ri(6, 512), add_ri(7, 512)), 0, 4, 952), sub_ri(0, 512)), 4, 952, 0)

# Emit a batch loop with label prefix `p` (`fast` = AVX-512VL + BMI2): a first batch without hashing, then batches
# that hash the previous batch's ciphertext; exits to `.Lcc_tail` with fewer than 512 bytes left.
# local
def xa_aead_cc8_bulk(acc, p, fast):
    a0 = xa_asm(xa_aead_ldq(acc, 0, 4, 952), cmp_ri(0, 512), jcc("b", ".Lcc_tail"))
    a1 = xa_aead_cc8_advance(xa_aead_cc8_batch(a0, (p + "_b0"), None, None, fast))
    a2 = xa_asm(
        xa_aead_ldq(xa_asm(a1, label((p + "_loop"))), 0, 4, 952),
        cmp_ri(0, 512),
        jcc("b", ".Lcc_tail")
    )
    return xa_asm(
        xa_aead_cc8_advance(xa_aead_cc8_batch(a2, (p + "_b1"), True, None, fast)),
        jmp((p + "_loop"))
    )

# Emit the 1..511-byte tail (one keystream batch into `[rsp + 384]`, XOR 8 then 1 bytes at a time), the remaining
# ciphertext hash from rcx to the end, and the length block.
# local
def xa_aead_cc8_tail(acc):
    a0 = xa_asm(
        xa_aead_ldq(xa_asm(acc, label(".Lcc_tail")), 0, 4, 952),
        cmp_ri(0, 0),
        jcc("e", ".Lcc_hrest")
    )
    a1 = xa_asm(
        xa_aead_ldq(xa_aead_cc8_batch(a0, ".Lcc_bt", None, True, None), 0, 4, 952),
        mov_rr(9, 4),
        add_ri(9, 384),
        label(".Lcc_t8"),
        cmp_ri(0, 8),
        jcc("b", ".Lcc_t1"),
        mov_rm(10, 6, 0)
    )
    a2 = xa_asm(
        xa_aead_xorq_m(a1, 10, 9, 0),
        mov_mr(7, 0, 10),
        add_ri(6, 8),
        add_ri(7, 8),
        add_ri(9, 8),
        sub_ri(0, 8),
        jmp(".Lcc_t8"),
        label(".Lcc_t1"),
        cmp_ri(0, 0),
        jcc("e", ".Lcc_hrest"),
        label(".Lcc_t1l"),
        movzx_rm8(10, 6, 0),
        movzx_rm8(2, 9, 0),
        xor_rr(10, 2),
        mov_mr8(7, 0, 10),
        add_ri(6, 1),
        add_ri(7, 1),
        add_ri(9, 1),
        sub_ri(0, 1),
        jcc("ne", ".Lcc_t1l"),
        label(".Lcc_hrest")
    )
    a3 = xa_aead_ldq(xa_aead_addq_m(xa_aead_ldq(xa_aead_ldq(a2, 0, 4, 912), 6, 0, 40), 6, 4, 968), 0, 4, 912)
    a4 = xa_aead_poly_buf(xa_asm(a3, sub_rr(6, 1)), ".Lcc_ct")
    a5 = xa_aead_ldq(xa_aead_stq(xa_aead_ldq(xa_aead_ldq(a4, 0, 4, 912), 8, 0, 24), 4, 896, 8), 8, 0, 40)
    return xa_aead_poly_blk(xa_aead_stq(a5, 4, 904, 8), 4, 896, None)

# Emit the final reduction, tag store (seal) or constant-time compare with output wipe on mismatch (open), frame
# wipe, `vzeroall`, scratch GPR clears and the epilogue.
# local
def xa_aead_cc8_final(acc):
    a0 = xa_aead_adc_ri8(xa_asm(acc, mov_rr(8, 14), add_ri(8, 5), mov_rr(9, 3)), 9, 0)
    a1 = xa_asm(xa_aead_adc_ri8(a0, 5, 0), shr_ri(5, 2), cmovcc("ne", 14, 8), cmovcc("ne", 3, 9))
    a2 = xa_aead_adcq_m(xa_aead_addq_m(a1, 14, 4, 936), 3, 4, 944)
    a3 = xa_aead_ldq(xa_aead_ldq(xa_aead_ldq(a2, 0, 4, 912), 2, 0, 56), 8, 0, 64)
    a4 = xa_asm(
        xa_aead_stq(xa_aead_stq(xa_asm(a3, test_rr(8, 8), jcc("ne", ".Lcc_chk")), 2, 0, 14), 2, 8, 3),
        mov_ri(8, 1),
        jmp(".Lcc_exit"),
        label(".Lcc_chk")
    )
    a5 = xa_asm(
        xa_aead_xorq_m(xa_aead_xorq_m(a4, 14, 2, 0), 3, 2, 8),
        mov_ri(8, 1),
        or_rr(14, 3),
        jcc("e", ".Lcc_exit")
    )
    a6 = xa_asm(xa_aead_ldq(xa_aead_ldq(a5, 1, 0, 40), 7, 0, 48), xor_rr(0, 0))
    a7 = xa_aead_wipe_frame(xa_asm(xa_aead_emit_bytes(a6, [243, 170]), xor_rr(8, 8), label(".Lcc_exit"), vpxor_yyy(0, 0, 0)), 0, 31)
    return xa_asm(
        xa_aead_vzeroall(a7),
        mov_rr(0, 8),
        xor_rr(11, 11),
        xor_rr(10, 10),
        xor_rr(9, 9),
        xor_rr(8, 8),
        xor_rr(2, 2),
        add_ri(4, 992),
        pop(14),
        pop(5),
        pop(3),
        ret()
    )

# Emit the fused ChaCha20-Poly1305 leaf `rt_aead_chacha20_avx2(rdi = ctx) -> rax = 1 ok / 0 tag mismatch`.
# local
def xa_rt_aead_chacha20_onto(acc):
    a0 = xa_aead_ldq(xa_aead_cc8_aad(xa_aead_cc8_setup(acc)), 0, 4, 912)
    return xa_aead_cc8_final(xa_aead_cc8_tail(xa_aead_cc8_bulk(xa_asm(
        xa_aead_cc8_bulk(xa_asm(xa_aead_ldq(a0, 0, 0, 80), test_ri(0, 16), jcc("e", ".Lcc_avx2")), ".Lcz", True),
        label(".Lcc_avx2")
    ), ".Lcc", None)))

# Emit BMI2 `rorx dst, src, imm8` (64-bit rotate right without flags).
# local
def xa_aead_rorx(acc, dst, src, imm):
    return xa_aead_emit_bytes(acc, [
        196,
        ((0 if (dst >= 8) else 128) + 64 + (0 if (src >= 8) else 32) + 3),
        251,
        240,
        xa_aead_modrm(dst, src),
        imm
    ])

# Emit BMI1 `andn dst, a, b` (dst = ~a & b).
# local
def xa_aead_andn(acc, dst, a, b):
    return xa_aead_emit_bytes(acc, [
        196,
        ((0 if (dst >= 8) else 128) + 64 + (0 if (b >= 8) else 32) + 2),
        (128 + ((15 - a) * 8)),
        242,
        xa_aead_modrm(dst, b)
    ])

# Emit VEX.128 `vpsrlq` (`ext` 2) or `vpsllq` (`ext` 6) `xmm_dst, xmm_src, imm8`.
# local
def xa_aead_xshq(acc, ext, dst, src, imm):
    return xa_aead_vx(acc, 0, 1, 1, dst, 115, ext, src, imm)

# Emit VEX.128 `vpaddq xmm_dst, xmm_a, xmm_b`.
# local
def xa_aead_xpaddq(acc, dst, a, b):
    return xa_aead_vx(acc, 0, 1, 1, a, 212, dst, b, -1)

# Emit `t ^= rotr(x, r)` on both 64-bit lanes of xmm `x` (temporary `u`).
# local
def xa_aead_xrotr_acc(acc, t, u, x, r):
    return xa_aead_xvpxor(xa_aead_xvpxor(xa_aead_xshq(xa_aead_xshq(acc, 2, u, x, r), 6, 12, x, (64 - r)), t, t, u), t, t, 12)

# Emit `t = rotr(x, r1) ^ rotr(x, r2) ^ (x >> s)` on both lanes of xmm `x` (temporaries `u`, xmm12): s0 or s1.
# local
def xa_aead_xsigma(acc, t, u, x, r1, r2, s):
    return xa_aead_xrotr_acc(xa_aead_xrotr_acc(xa_aead_xshq(acc, 2, t, x, s), t, u, x, r1), t, u, x, r2)

# Emit schedule step `s` (0..31) for words 2s + 16 and 2s + 17 into the ring register xmm(s mod 8), then store
# W + K for them at [rsp + 128 + 16 s] (K from its frame copy at [rsp + 704]).
# local
def xa_aead_sha512_xsched(acc, s):
    j = (s % 8)
    x0 = j
    x1 = ((j + 1) % 8)
    x4 = ((j + 4) % 8)
    x5 = ((j + 5) % 8)
    x7 = ((j + 7) % 8)
    a0 = xa_aead_vx(xa_aead_vx(acc, 0, 1, 3, x1, 15, 8, x0, 8), 0, 1, 3, x5, 15, 9, x4, 8)
    a1 = xa_aead_xsigma(xa_aead_xsigma(a0, 10, 11, 8, 1, 8, 7), 8, 11, x7, 19, 61, 6)
    a2 = xa_aead_xpaddq(xa_aead_xpaddq(xa_aead_xpaddq(a1, x0, x0, 10), x0, x0, 9), x0, x0, 8)
    return xa_aead_vxm(xa_aead_vxm(a2, 0, 1, 1, x0, 212, 9, 4, (832 + (16 * s)), -1), 0, 2, 1, 0, 127, 9, 4, (128 + (16 * s)), -1)

# Emit the 16 big-endian message words of the block at rsi into xmm0..xmm7 and W + K into [rsp + 0..127].
# local
def xa_aead_sha512_xload(acc, i):
    if (i > 7):
        return acc
    else:
        a0 = xa_aead_vxm(xa_aead_vxm(acc, 0, 2, 1, 0, 111, i, 6, (16 * i), -1), 0, 1, 2, i, 0, i, 4, 640, -1)
        a1 = xa_aead_vxm(xa_aead_vxm(a0, 0, 1, 1, i, 212, 9, 4, (704 + (16 * i)), -1), 0, 2, 1, 0, 127, 9, 4, (16 * i), -1)
        return xa_aead_sha512_xload(a1, (i + 1))

# Emit round `t` on state registers `sv` = (a b c d e f g h); `bc` holds b ^ c and receives a ^ b for the next round
# in `ab` (the two alternate), temporaries r10, r11.
# local
def xa_aead_sha512_round(acc, t, sv, bc, ab):
    a = nth(0, sv)
    b = nth(1, sv)
    c = nth(2, sv)
    d = nth(3, sv)
    e = nth(4, sv)
    f = nth(5, sv)
    g = nth(6, sv)
    h = nth(7, sv)
    a0 = xa_aead_addq_m(xa_aead_rorx(xa_aead_rorx(acc, 10, e, 14), 11, e, 18), h, 4, (8 * t))
    a1 = xa_aead_andn(xa_asm(xa_aead_rorx(xa_asm(a0, xor_rr(10, 11)), 11, e, 41), xor_rr(10, 11)), 11, e, g)
    a2 = xa_asm(
        a1,
        add_rr(10, 11),
        mov_rr(11, e),
        and_rr(11, f),
        add_rr(10, 11),
        add_rr(h, 10),
        add_rr(d, h)
    )
    a3 = xa_asm(
        xa_aead_rorx(xa_asm(xa_aead_rorx(xa_aead_rorx(a2, 10, a, 28), 11, a, 34), xor_rr(10, 11)), 11, a, 39),
        xor_rr(10, 11)
    )
    return xa_asm(
        a3,
        add_rr(h, 10),
        mov_rr(ab, a),
        xor_rr(ab, b),
        and_rr(bc, ab),
        xor_rr(bc, b),
        add_rr(h, bc)
    )

# Move items alternately from the forward lists `r` (2 at a time) and `v` (1 at a time) onto the reverse
# accumulator until both are empty.
# local
def xa_aead_interleave(acc, r, v):
    if ((r is None) and (v is None)):
        return acc
    else:
        pr = xa_aead_push_n(acc, r, 2)
        pv = xa_aead_push_n(head(pr), v, 1)
        return xa_aead_interleave(head(pv), tail(pr), tail(pv))

# State register names after one round: (h a b c d e f g).
# local
def xa_aead_sha512_rot(sv):
    return [nth(7, sv), nth(0, sv), nth(1, sv), nth(2, sv), nth(3, sv), nth(4, sv), nth(5, sv), nth(6, sv)]

# Emit rounds t..79 two at a time; while t < 64 each pair is interleaved with schedule step t / 2.
# local
def xa_aead_sha512_rounds(acc, t, sv, bc, ab):
    if (t > 79):
        return acc
    else:
        r = reverse(xa_aead_sha512_round(xa_aead_sha512_round(None, t, sv, bc, ab), (t + 1), xa_aead_sha512_rot(sv), ab, bc))
        v = (reverse(xa_aead_sha512_xsched(None, al_div(t, 2))) if (t < 64) else None)
        return xa_aead_sha512_rounds(xa_aead_interleave(acc, r, v), (t + 2), xa_aead_sha512_rot(xa_aead_sha512_rot(sv)), bc, ab)

# Emit `[r14 + 8 i] += reg` for the state registers `regs` from word i (r14 = st).
# local
def xa_aead_sha512_addback(acc, regs, i):
    if (regs is None):
        return acc
    else:
        return xa_aead_sha512_addback(xa_aead_gm(acc, [1], head(regs), 14, (8 * i), None), tail(regs), (i + 1))

# Emit `reg = [r14 + 8 i]` for the state registers `regs` from word i.
# local
def xa_aead_sha512_loadst(acc, regs, i):
    if (regs is None):
        return acc
    else:
        return xa_aead_sha512_loadst(xa_aead_ldq(acc, head(regs), 14, (8 * i)), tail(regs), (i + 1))

# Copy the 640-byte K table at rcx into [rsp + 704..1343] (16 bytes at a time through xmm8), so the interleaved
# schedule addresses it from rsp while every other GPR holds round state.
# local
def xa_aead_sha512_kcopy(acc, i):
    if (i > 39):
        return acc
    else:
        return xa_aead_sha512_kcopy(xa_asm(acc, movdqu_xm(8, 1, (16 * i)), movdqu_mx(4, (704 + (16 * i)), 8)), (i + 1))

# Zero the 1344-byte SHA-512 frame (W + K, mask, saved pointers and K copy; xmm1 = 0) and then xmm0..xmm15.
# local
def xa_aead_sha512_wipe(acc):
    return xa_aead_zero_xmms(xa_aead_wipe16(acc, 0, 84), 0)

# Emit `rt_sha512_blocks_hw` (state a..h in rax, rbx, rcx, rdx, rsi, rdi, r8, r9; after 80 rounds the names have
# rotated back to the start, since 80 is a multiple of 8). The frame and every xmm register are zeroed before return.
# local
def xa_rt_sha512_blocks_onto(acc):
    sv = [0, 3, 1, 2, 6, 7, 8, 9]
    a0 = xa_aead_sha512_kcopy(xa_asm(acc, label("rt_sha512_blocks_hw"), push(3), push(5), push(14), sub_ri(4, 1344)), 0)
    a1 = xa_aead_stq(xa_aead_stq(xa_aead_stq(xa_aead_stq(a0, 4, 656, 7), 4, 664, 6), 4, 672, 2), 4, 680, 1)
    a2 = xa_aead_store_u32s(a1, 0, 640, [67438087, 66051, 202182159, 134810123])
    a3 = xa_asm(a2, label(".Lsha512_blk"), mov_rm(6, 4, 664))
    a4 = xa_aead_sha512_loadst(xa_asm(xa_aead_sha512_xload(a3, 0), mov_rm(14, 4, 656)), sv, 0)
    a5 = xa_aead_sha512_rounds(xa_asm(a4, mov_rr(5, 3), xor_rr(5, 1)), 0, sv, 5, 14)
    a6 = xa_aead_sha512_addback(xa_asm(a5, mov_rm(14, 4, 656)), sv, 0)
    return xa_asm(
        a6,
        mov_rm(0, 4, 664),
        add_ri(0, 128),
        mov_mr(4, 664, 0),
        mov_rm(0, 4, 672),
        sub_ri(0, 1),
        mov_mr(4, 672, 0),
        jcc("ne", ".Lsha512_blk"),
        pxor_xx(1, 1),
        xa_aead_sha512_wipe,
        xor_rr(10, 10),
        xor_rr(11, 11),
        xor_rr(9, 9),
        xor_rr(8, 8),
        xor_rr(7, 7),
        xor_rr(6, 6),
        xor_rr(2, 2),
        xor_rr(1, 1),
        mov_ri(0, 1),
        add_ri(4, 1344),
        pop(14),
        pop(5),
        pop(3),
        ret()
    )

# Emit `rt_sha512_hw_probe(rdi) -> rax`: 3 when AVX is usable, CPUID.7.0:EBX has BMI1 (bit 3) and BMI2 (bit 8) and
# the environment has no `ALIEN_NO_HW_SHA=1`, else 1 (portable).
# local
def xa_rt_sha512_probe_onto(acc):
    return xa_asm(
        acc,
        label("rt_sha512_hw_probe"),
        mov_rrip(8, "rt_cli_envp"),
        cmp_ri(8, 0),
        jcc("e", ".Lshap_cpuid"),
        sub_ri(4, 24),
        mov_ri(0, 1162431553),
        mov_mr32(4, 0, 0),
        mov_ri(0, 1330536270),
        mov_mr32(4, 4, 0),
        mov_ri(0, 1599555679),
        mov_mr32(4, 8, 0),
        mov_ri(0, 1027688531),
        mov_mr32(4, 12, 0),
        label(".Lshap_env_lp"),
        mov_rm(9, 8, 0),
        cmp_ri(9, 0),
        jcc("e", ".Lshap_env_none"),
        add_ri(8, 8),
        mov_rr(10, 4),
        mov_ri(11, 16),
        label(".Lshap_env_cmp"),
        cmp_ri(11, 0),
        jcc("e", ".Lshap_env_hit"),
        movzx_rm8(0, 9, 0),
        movzx_rm8(2, 10, 0),
        cmp_rr(0, 2),
        jcc("ne", ".Lshap_env_lp"),
        add_ri(9, 1),
        add_ri(10, 1),
        sub_ri(11, 1),
        jmp(".Lshap_env_cmp"),
        label(".Lshap_env_hit"),
        movzx_rm8(0, 9, 0),
        cmp_ri(0, 49),
        jcc("ne", ".Lshap_env_lp"),
        movzx_rm8(0, 9, 1),
        cmp_ri(0, 0),
        jcc("ne", ".Lshap_env_lp"),
        add_ri(4, 24),
        mov_ri(0, 1),
        ret(),
        label(".Lshap_env_none"),
        add_ri(4, 24),
        label(".Lshap_cpuid"),
        push(3),
        mov_ri(8, 1),
        mov_ri(0, 1),
        xor_rr(1, 1),
        cpuid(),
        and_ri(1, 402653184),
        cmp_ri(1, 402653184),
        jcc("ne", ".Lshap_done"),
        xor_rr(1, 1),
        xgetbv(),
        and_ri(0, 6),
        cmp_ri(0, 6),
        jcc("ne", ".Lshap_done"),
        xor_rr(0, 0),
        xor_rr(1, 1),
        cpuid(),
        cmp_ri(0, 7),
        jcc("b", ".Lshap_done"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        and_ri(3, 264),
        cmp_ri(3, 264),
        jcc("ne", ".Lshap_done"),
        mov_ri(8, 3),
        label(".Lshap_done"),
        pop(3),
        mov_rr(0, 8),
        ret()
    )

# True when any AEAD runtime entry is present in the shaken runtime routine set `rt-names`.
def xa_rt_aead_needed_p(rt_names):
    return (
        al_bool((not (xa_sb_has_p("rt_b_bytes_aes128_ecb_block", rt_names) is None))) or
        (
            al_bool((not (xa_sb_has_p("rt_b_bytes_aes128_gcm_seal", rt_names) is None))) or
            (
                al_bool((not (xa_sb_has_p("rt_b_bytes_aes128_gcm_open", rt_names) is None))) or
                (
                    al_bool((not (xa_sb_has_p("rt_b_bytes_aes256_gcm_seal", rt_names) is None))) or
                    (
                        al_bool((not (xa_sb_has_p("rt_b_bytes_aes256_gcm_open", rt_names) is None))) or
                        (
                            al_bool((not (xa_sb_has_p("rt_b_bytes_chacha20_poly1305_seal", rt_names) is None))) or
                            (
                                al_bool((not (xa_sb_has_p("rt_b_bytes_chacha20_poly1305_open", rt_names) is None))) or
                                (
                                    al_bool((not (xa_sb_has_p("rt_b_bytes_sha512", rt_names) is None))) or
                                    al_bool((not (xa_sb_has_p("rt_b_bytes_sha384", rt_names) is None)))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Emit all x86-64 hardware AEAD leaves as an xa-asm IR list (constants materialized via instructions).
def xa_rt_aead_x64_ir():
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (lambda __th_7: xa_rt_sha512_blocks_onto(__th_7))(xa_rt_sha512_probe_onto(__th_6))
                                                )(xa_rt_aead_chacha20_onto(__th_5))
                                        )(xa_rt_aead_gcm256_onto(__th_4))
                                )(xa_rt_aead_gcm128_onto(__th_3))
                        )(xa_rt_aead_ecb_onto(__th_2))
                )(xa_rt_aead_probe_onto(__th_1))
        )(None)
    )

