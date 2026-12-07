// [Alien pure view (rust) | 146 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

/// Concatenate a list of raw byte integers into a binary string for `(ascii ...)`.
// local
fn xa_aead_bytes_loop(bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xa_aead_bytes_loop(tail(bs), cons(bytes_byte(head(bs)), acc))
    }
}

/// Emit raw x86-64 instruction bytes onto an xa-asm accumulator.
// local
fn xa_aead_emit_bytes(acc: Val, bs: Val) -> Val {
    xa_asm(acc, ascii(xa_aead_bytes_loop(bs, None)))
}

/// Store a list of 32-bit little-endian words to `[rsp + off]` using scratch GPR `tmp`.
// local
fn xa_aead_store_u32s(acc: Val, tmp: Val, off: Val, ws: Val) -> Val {
    if ws.is_none() {
        acc
    } else {
        xa_aead_store_u32s(xa_asm(acc, mov_ri(tmp, head(ws)), mov_mr32(4, off, tmp)), tmp, (off + 4), tail(ws))
    }
}

/// Materialize a 128-bit constant via instructions into `[rsp + off]` and load into `xmm` (clobbers `tmp`).
// local
fn xa_aead_load_xmm128(acc: Val, xmm: Val, tmp: Val, off: Val, ws: Val) -> Val {
    xa_asm(xa_aead_store_u32s(acc, tmp, off, ws), movdqu_xm(xmm, 4, off))
}

/// Materialize a 256-bit constant via instructions into `[rsp + off]` and load into `ymm` (clobbers `tmp`).
// local
fn xa_aead_load_ymm256(acc: Val, ymm: Val, tmp: Val, off: Val, ws: Val) -> Val {
    xa_asm(xa_aead_store_u32s(acc, tmp, off, ws), vmovdqu_ym(ymm, 4, off))
}

/// Compute optional REX prefix (0 when unnecessary) for two register indices (reg, rm).
// local
fn xa_aead_rex(reg: Val, rm: Val) -> Val {
    let r = (if (reg >= 8) { 4 } else { 0 });
    let b = (if (rm >= 8) { 1 } else { 0 });
    if ((r == 0) && (b == 0)) {
        0
    } else {
        (64 + r + b)
    }
}

/// Compute register-to-register ModRM byte (`11 reg[2:0] rm[2:0]`).
// local
fn xa_aead_modrm(reg: Val, rm: Val) -> Val {
    (192 + (al_mod(reg, 8) * 8) + al_mod(rm, 8))
}

/// Emit `66 [REX] 0F opc2 ModRM` (e.g., pand=0xDB, por=0xEB).
// local
fn xa_aead_sse2(acc: Val, opc2: Val, dst: Val, src: Val) -> Val {
    let rex = xa_aead_rex(dst, src);
    let m = xa_aead_modrm(dst, src);
    xa_aead_emit_bytes(acc, (if (rex == 0) { vec![102, 15, opc2, m] } else { vec![102, rex, 15, opc2, m] }))
}

/// Emit `66 [REX] 0F 38 opc3 ModRM` (aesenc=0xDC, aesenclast=0xDD).
// local
fn xa_aead_sse38(acc: Val, opc3: Val, dst: Val, src: Val) -> Val {
    let rex = xa_aead_rex(dst, src);
    let m = xa_aead_modrm(dst, src);
    xa_aead_emit_bytes(acc, (if (rex == 0) { vec![102, 15, 56, opc3, m] } else { vec![102, rex, 15, 56, opc3, m] }))
}

/// Emit `66 [REX] 0F 3A opc3 ModRM imm8` (aeskeygenassist=0xDF, pclmulqdq=0x44).
// local
fn xa_aead_sse3a_imm(acc: Val, opc3: Val, dst: Val, src: Val, imm: Val) -> Val {
    let rex = xa_aead_rex(dst, src);
    let m = xa_aead_modrm(dst, src);
    xa_aead_emit_bytes(acc, if (rex == 0) {
        vec![102, 15, 58, opc3, m, imm]
    } else {
        vec![102, rex, 15, 58, opc3, m, imm]
    })
}

/// Emit `66 [REX.B] 0F opc /ext dst, imm8` (pslldq/psrldq/psllq/psrlq/psrad).
// local
fn xa_aead_sse_shift(acc: Val, opc: Val, ext: Val, dst: Val, imm: Val) -> Val {
    let rex = xa_aead_rex(0, dst);
    let m = xa_aead_modrm(ext, dst);
    xa_aead_emit_bytes(acc, (if (rex == 0) { vec![102, 15, opc, m, imm] } else { vec![102, rex, 15, opc, m, imm] }))
}

/// Emit 3-byte VEX (L=1, pp=66, W=0) instruction with optional trailing imm8 (imm < 0 omits imm8).
// local
fn xa_aead_vex256(acc: Val, mmmmm: Val, vvvv: Val, opc: Val, reg: Val, rm: Val, imm: Val) -> Val {
    let r_inv = (if (reg >= 8) { 0 } else { 128 });
    let b_inv = (if (rm >= 8) { 0 } else { 32 });
    let b1 = (r_inv + 64 + b_inv + mmmmm);
    let b2 = (((15 - vvvv) * 8) + 5);
    let m = xa_aead_modrm(reg, rm);
    xa_aead_emit_bytes(acc, (if (imm < 0) { vec![196, b1, b2, opc, m] } else { vec![196, b1, b2, opc, m, imm] }))
}

/// Emit `aesenc dst, src`.
// local
fn xa_aead_aesenc(acc: Val, dst: Val, src: Val) -> Val {
    xa_aead_sse38(acc, 220, dst, src)
}

/// Emit `aesenclast dst, src`.
// local
fn xa_aead_aesenclast(acc: Val, dst: Val, src: Val) -> Val {
    xa_aead_sse38(acc, 221, dst, src)
}

/// Emit `aeskeygenassist dst, src, imm8`.
// local
fn xa_aead_aeskeygen(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_sse3a_imm(acc, 223, dst, src, imm)
}

/// Emit `pclmulqdq dst, src, imm8`.
// local
fn xa_aead_pclmul(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_sse3a_imm(acc, 68, dst, src, imm)
}

/// Emit `pslldq dst, imm8` (byte shift left).
// local
fn xa_aead_pslldq(acc: Val, dst: Val, imm: Val) -> Val {
    xa_aead_sse_shift(acc, 115, 7, dst, imm)
}

/// Emit `psrldq dst, imm8` (byte shift right).
// local
fn xa_aead_psrldq(acc: Val, dst: Val, imm: Val) -> Val {
    xa_aead_sse_shift(acc, 115, 3, dst, imm)
}

/// Emit `psllq dst, imm8` (64-bit lane shift left).
// local
fn xa_aead_psllq(acc: Val, dst: Val, imm: Val) -> Val {
    xa_aead_sse_shift(acc, 115, 6, dst, imm)
}

/// Emit `psrlq dst, imm8` (64-bit lane shift right).
// local
fn xa_aead_psrlq(acc: Val, dst: Val, imm: Val) -> Val {
    xa_aead_sse_shift(acc, 115, 2, dst, imm)
}

/// Emit `psrad dst, imm8` (32-bit lane arithmetic shift right).
// local
fn xa_aead_psrad(acc: Val, dst: Val, imm: Val) -> Val {
    xa_aead_sse_shift(acc, 114, 4, dst, imm)
}

/// Emit `pand dst, src`.
// local
fn xa_aead_pand(acc: Val, dst: Val, src: Val) -> Val {
    xa_aead_sse2(acc, 219, dst, src)
}

/// Emit `por dst, src`.
// local
fn xa_aead_por(acc: Val, dst: Val, src: Val) -> Val {
    xa_aead_sse2(acc, 235, dst, src)
}

/// Emit `vpshufb dst, src1, src2` (256-bit AVX2).
// local
fn xa_aead_vpshufb(acc: Val, dst: Val, src1: Val, src2: Val) -> Val {
    xa_aead_vex256(acc, 2, src1, 0, dst, src2, -1)
}

/// Emit `vpshufd dst, src, imm8` (256-bit AVX2).
// local
fn xa_aead_vpshufd(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_vex256(acc, 1, 0, 112, dst, src, imm)
}

/// Emit `vpslld dst, src, imm8` (256-bit AVX2).
// local
fn xa_aead_vpslld(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_vex256(acc, 1, dst, 114, 6, src, imm)
}

/// Emit `vpsrld dst, src, imm8` (256-bit AVX2).
// local
fn xa_aead_vpsrld(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_vex256(acc, 1, dst, 114, 2, src, imm)
}

/// Emit `vpor dst, src1, src2` (256-bit AVX2).
// local
fn xa_aead_vpor(acc: Val, dst: Val, src1: Val, src2: Val) -> Val {
    xa_aead_vex256(acc, 1, src1, 235, dst, src2, -1)
}

/// Emit `vinserti128 dst, src1, xmm_src2, imm8`.
// local
fn xa_aead_vinserti128(acc: Val, dst: Val, src1: Val, src2: Val, imm: Val) -> Val {
    xa_aead_vex256(acc, 3, src1, 56, dst, src2, imm)
}

/// Emit `vextracti128 xmm_dst, ymm_src, imm8`.
// local
fn xa_aead_vextracti128(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_vex256(acc, 3, 0, 57, src, dst, imm)
}

/// Little-endian bytes of the displacement `v` as disp8 (`n` = 1) or disp32 (`n` = 4).
// local
fn xa_aead_le(v: Val, n: Val) -> Val {
    if (n == 1) {
        vec![(v & 255)]
    } else {
        vec![(v & 255), ((v >> 8) & 255), ((v >> 16) & 255), ((v >> 24) & 255)]
    }
}

/// ModRM [+ SIB] + displacement bytes for `[base + disp]` with ModRM.reg = `reg` (disp8 when it fits, else disp32;
/// an rsp/r12 base takes the SIB byte 0x24, and rbp/r13 never use the displacement-free mod 00 form).
// local
fn xa_aead_memop(reg: Val, base: Val, disp: Val) -> Val {
    let rm = al_mod(base, 8);
    let n = (if ((disp >= -128) && (disp <= 127)) { 1 } else { 4 });
    let m = ((if (n == 1) { 64 } else { 128 }) + (al_mod(reg, 8) * 8) + rm);
    cons(m, (if (rm == 4) { cons(36, xa_aead_le(disp, n)) } else { xa_aead_le(disp, n) }))
}

/// Emit a REX.W general-purpose instruction with opcode bytes `opcs`, ModRM.reg `reg`, a `[base + disp]` operand
/// and trailing bytes `tail` (an imm8 or nil).
// local
fn xa_aead_gm(acc: Val, opcs: Val, reg: Val, base: Val, disp: Val, tail_2: Val) -> Val {
    xa_aead_emit_bytes(acc, cons(
        (72 + (if (reg >= 8) { 4 } else { 0 }) + (if (base >= 8) { 1 } else { 0 })),
        append(opcs, append(xa_aead_memop(reg, base, disp), tail_2))
    ))
}

/// Emit `mov r64, [base + disp]`.
// local
fn xa_aead_ldq(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_aead_gm(acc, vec![139], r, base, disp, None)
}

/// Emit `mov [base + disp], r64`.
// local
fn xa_aead_stq(acc: Val, base: Val, disp: Val, r: Val) -> Val {
    xa_aead_gm(acc, vec![137], r, base, disp, None)
}

/// Emit `add r64, [base + disp]`.
// local
fn xa_aead_addq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_aead_gm(acc, vec![3], r, base, disp, None)
}

/// Emit `adc r64, [base + disp]`.
// local
fn xa_aead_adcq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_aead_gm(acc, vec![19], r, base, disp, None)
}

/// Emit `xor r64, [base + disp]`.
// local
fn xa_aead_xorq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_aead_gm(acc, vec![51], r, base, disp, None)
}

/// Emit unsigned `mul qword [base + disp]` (rdx:rax = rax * m64).
// local
fn xa_aead_mulq_m(acc: Val, base: Val, disp: Val) -> Val {
    xa_aead_gm(acc, vec![247], 4, base, disp, None)
}

/// Emit `imul r64, [base + disp]` (low 64 bits of the product).
// local
fn xa_aead_imulq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_aead_gm(acc, vec![15, 175], r, base, disp, None)
}

/// Emit `adc r64, imm8` (sign-extended imm8).
// local
fn xa_aead_adc_ri8(acc: Val, r: Val, imm: Val) -> Val {
    xa_aead_emit_bytes(acc, vec![(72 + (if (r >= 8) { 1 } else { 0 })), 131, (208 + al_mod(r, 8)), (imm & 255)])
}

/// Emit a 3-byte VEX instruction: `l` = 0 (xmm) or 1 (ymm), `pp` (1 = 66, 2 = F3), map `mm` (1 = 0F, 2 = 0F38,
/// 3 = 0F3A), second source `v` (register 0 when unused), ModRM.reg `reg` and register `rm`; `imm` < 0 omits imm8.
// local
fn xa_aead_vx(acc: Val, l: Val, pp: Val, mm: Val, v: Val, opc: Val, reg: Val, rm: Val, imm: Val) -> Val {
    let b1 = ((if (reg >= 8) { 0 } else { 128 }) + 64 + (if (rm >= 8) { 0 } else { 32 }) + mm);
    let b2 = (((15 - v) * 8) + (l * 4) + pp);
    let m = xa_aead_modrm(reg, rm);
    xa_aead_emit_bytes(acc, (if (imm < 0) { vec![196, b1, b2, opc, m] } else { vec![196, b1, b2, opc, m, imm] }))
}

/// As `xa-aead-vx` with a `[base + disp]` memory operand in place of the register `rm`.
// local
fn xa_aead_vxm(acc: Val, l: Val, pp: Val, mm: Val, v: Val, opc: Val, reg: Val, base: Val, disp: Val, imm: Val) -> Val {
    let b1 = ((if (reg >= 8) { 0 } else { 128 }) + 64 + (if (base >= 8) { 0 } else { 32 }) + mm);
    let b2 = (((15 - v) * 8) + (l * 4) + pp);
    xa_aead_emit_bytes(acc, cons(
        196,
        cons(
            b1,
            cons(
                b2,
                cons(opc, append(xa_aead_memop(reg, base, disp), (if (imm < 0) { None } else { vec![imm] })))
            )
        )
    ))
}

/// Emit `vmovdqu ymm, [base + disp]`.
// local
fn xa_aead_yld(acc: Val, y: Val, base: Val, disp: Val) -> Val {
    xa_aead_vxm(acc, 1, 2, 1, 0, 111, y, base, disp, -1)
}

/// Emit `vmovdqu [base + disp], ymm`.
// local
fn xa_aead_yst(acc: Val, base: Val, disp: Val, y: Val) -> Val {
    xa_aead_vxm(acc, 1, 2, 1, 0, 127, y, base, disp, -1)
}

/// Emit `vpaddd ymm_dst, ymm_src, [base + disp]`.
// local
fn xa_aead_ypaddd_m(acc: Val, dst: Val, src: Val, base: Val, disp: Val) -> Val {
    xa_aead_vxm(acc, 1, 1, 1, src, 254, dst, base, disp, -1)
}

/// Emit `vpxor ymm_dst, ymm_src, [base + disp]`.
// local
fn xa_aead_ypxor_m(acc: Val, dst: Val, src: Val, base: Val, disp: Val) -> Val {
    xa_aead_vxm(acc, 1, 1, 1, src, 239, dst, base, disp, -1)
}

/// Emit `vpshufb ymm_dst, ymm_src, [base + disp]`.
// local
fn xa_aead_ypshufb_m(acc: Val, dst: Val, src: Val, base: Val, disp: Val) -> Val {
    xa_aead_vxm(acc, 1, 1, 2, src, 0, dst, base, disp, -1)
}

/// Emit `vbroadcasti128 ymm, [base + disp]`.
// local
fn xa_aead_ybcast_m(acc: Val, y: Val, base: Val, disp: Val) -> Val {
    xa_aead_vxm(acc, 1, 1, 2, 0, 90, y, base, disp, -1)
}

/// Emit `vperm2i128 ymm_dst, ymm_src1, ymm_src2, imm8`.
// local
fn xa_aead_vperm2i128(acc: Val, dst: Val, src1: Val, src2: Val, imm: Val) -> Val {
    xa_aead_vx(acc, 1, 1, 3, src1, 70, dst, src2, imm)
}

/// Emit EVEX `vprold ymm_dst, ymm_src, imm8` (AVX-512VL rotate left within 32-bit lanes; registers 0..15).
// local
fn xa_aead_vprold(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_emit_bytes(acc, vec![
        98,
        (209 + (if (src >= 8) { 0 } else { 32 })),
        (((15 - dst) * 8) + 5),
        40,
        114,
        (200 + al_mod(src, 8)),
        imm
    ])
}

/// Emit BMI2 `mulx hi, lo, src` (hi:lo = rdx * src, flags untouched).
// local
fn xa_aead_mulx(acc: Val, hi: Val, lo: Val, src: Val) -> Val {
    xa_aead_emit_bytes(acc, vec![
        196,
        ((if (hi >= 8) { 0 } else { 128 }) + 64 + (if (src >= 8) { 0 } else { 32 }) + 2),
        (128 + ((15 - lo) * 8) + 3),
        246,
        xa_aead_modrm(hi, src)
    ])
}

/// Emit BMI2 `mulx hi, lo, [base + disp]`.
// local
fn xa_aead_mulx_m(acc: Val, hi: Val, lo: Val, base: Val, disp: Val) -> Val {
    xa_aead_emit_bytes(acc, cons(
        196,
        cons(
            ((if (hi >= 8) { 0 } else { 128 }) + 64 + (if (base >= 8) { 0 } else { 32 }) + 2),
            cons((128 + ((15 - lo) * 8) + 3), cons(246, xa_aead_memop(hi, base, disp)))
        )
    ))
}

/// Emit `vzeroall` (clears every ymm register, including key and keystream material).
// local
fn xa_aead_vzeroall(acc: Val) -> Val {
    xa_aead_emit_bytes(acc, vec![197, 252, 119])
}

/// Store `n` zero 16-byte words (xmm1 must be zero) from `[rsp + off]` with legacy SSE stores.
// local
fn xa_aead_wipe16(acc: Val, off: Val, n: Val) -> Val {
    if (n == 0) {
        acc
    } else {
        xa_aead_wipe16(xa_asm(acc, movdqu_mx(4, off, 1)), (off + 16), (n - 1))
    }
}

/// Zero xmm`i`..xmm15 with legacy `pxor` (no AVX requirement).
// local
fn xa_aead_zero_xmms(acc: Val, i: Val) -> Val {
    if (i > 15) {
        acc
    } else {
        xa_aead_zero_xmms(xa_asm(acc, pxor_xx(i, i)), (i + 1))
    }
}

/// Store `n` zero ymm words (ymm0 must be zero) from `[rsp + off]`, wiping a stack frame region.
// local
fn xa_aead_wipe_frame(acc: Val, off: Val, n: Val) -> Val {
    if (n == 0) {
        acc
    } else {
        xa_aead_wipe_frame(xa_aead_yst(acc, 4, off, 0), (off + 32), (n - 1))
    }
}

/// Emit `rt_aead_hw_probe(rdi=dummy) -> rax=flags` (bit layout above; 1 = portable only).
/// `ALIEN_NO_HW_AEAD=1` forces 1 and `ALIEN_NO_HW_AEAD=2` clears bits 3 and 4 (the 4-block AES-NI and AVX2 leaves),
/// so tests can check every leaf against the portable code bit-for-bit on one host.
// local
fn xa_rt_aead_probe_onto(acc: Val) -> Val {
    xa_asm(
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
}

/// Expand one AES round key into xmm `dst` from lane `shuf` of aeskeygenassist(`src`, rcon) and store it to
/// `[rsp + off]` (clobbers xmm1, xmm2). AES-128 uses dst = src = xmm0 with lane 0xFF.
// local
fn xa_aead_rk_step(acc: Val, dst: Val, src: Val, rcon: Val, shuf: Val, off: Val) -> Val {
    let a1 = xa_aead_aeskeygen(acc, 1, src, rcon);
    let a2 = xa_asm(a1, pshufd_xxi(1, 1, shuf), movdqa_xx(2, dst));
    let a3 = xa_aead_pslldq(a2, 2, 4);
    let a4 = xa_asm(a3, pxor_xx(dst, 2));
    let a5 = xa_aead_pslldq(a4, 2, 4);
    let a6 = xa_asm(a5, pxor_xx(dst, 2));
    let a7 = xa_aead_pslldq(a6, 2, 4);
    xa_asm(a7, pxor_xx(dst, 2), pxor_xx(dst, 1), movdqu_mx(4, off, dst))
}

/// Expand AES-128 round keys 1..10 from `xmm0` (key) into `[rsp + 16..175]`.
// local
fn xa_aead_aes128_expand_loop(acc: Val, rcons: Val, off: Val) -> Val {
    if rcons.is_none() {
        acc
    } else {
        xa_aead_aes128_expand_loop(xa_aead_rk_step(acc, 0, 0, head(rcons), 255, off), tail(rcons), (off + 16))
    }
}

/// Emit AES-128 key expansion from `[rdi]` (key_ptr) into `[rsp + 0..175]`.
// local
fn xa_aead_aes128_expand_onto(acc: Val) -> Val {
    xa_aead_aes128_expand_loop(xa_asm(acc, movdqu_xm(0, 7, 0), movdqu_mx(4, 0, 0)), vec![1, 2, 4, 8, 16, 32, 64, 128, 27, 54], 16)
}

/// Expand AES-256 round-key pairs into `[rsp + off]`: even keys take SubWord(RotWord) + rcon of xmm3's last word,
/// odd keys take SubWord of xmm0's last word (FIPS 197 section 5.2, Nk = 8).
// local
fn xa_aead_aes256_expand_loop(acc: Val, rcons: Val, off: Val) -> Val {
    let a1 = xa_aead_rk_step(acc, 0, 3, head(rcons), 255, off);
    if tail(rcons).is_none() {
        a1
    } else {
        xa_aead_aes256_expand_loop(xa_aead_rk_step(a1, 3, 0, 0, 170, (off + 16)), tail(rcons), (off + 32))
    }
}

/// Emit AES-256 key expansion from `[rdi]` (32-byte key_ptr) into `[rsp + 0..239]`.
// local
fn xa_aead_aes256_expand_onto(acc: Val) -> Val {
    xa_aead_aes256_expand_loop(xa_asm(acc, movdqu_xm(0, 7, 0), movdqu_xm(3, 7, 16), movdqu_mx(4, 0, 0), movdqu_mx(4, 16, 3)), vec![1, 2, 4, 8, 16, 32, 64], 32)
}

/// Emit the AES-128 (`nr` = 10) or AES-256 (`nr` = 14) key schedule from `[rdi]` into `[rsp + 0 .. 16 * nr + 15]`.
// local
fn xa_aead_expand_onto(acc: Val, nr: Val) -> Val {
    if (nr == 14) {
        xa_aead_aes256_expand_onto(acc)
    } else {
        xa_aead_aes128_expand_onto(acc)
    }
}

/// Apply the remaining AES rounds to `xmm_blk` using round keys at `[rsp + rk-off .. last]` (clobbers xmm15).
// local
fn xa_aead_enc1_loop(acc: Val, blk: Val, rk_off: Val, last: Val) -> Val {
    if (rk_off == last) {
        xa_aead_aesenclast(xa_asm(acc, movdqu_xm(15, 4, last)), blk, 15)
    } else {
        xa_aead_enc1_loop(xa_aead_aesenc(xa_asm(acc, movdqu_xm(15, 4, rk_off)), blk, 15), blk, (rk_off + 16), last)
    }
}

/// Encrypt 1 block in `xmm_blk` with `nr` rounds using round keys at `[rsp + 0..]`.
// local
fn xa_aead_enc1(acc: Val, blk: Val, nr: Val) -> Val {
    xa_aead_enc1_loop(xa_asm(acc, movdqu_xm(15, 4, 0), pxor_xx(blk, 15)), blk, 16, (nr * 16))
}

/// Apply the remaining AES rounds to 4 independent blocks in `xmm0..xmm3` (4 aesenc chains in flight, clobbers xmm15).
// local
fn xa_aead_enc4_loop(acc: Val, rk_off: Val, last: Val) -> Val {
    if (rk_off == last) {
        let a0 = xa_asm(acc, movdqu_xm(15, 4, last));
        let a1 = xa_aead_aesenclast(a0, 0, 15);
        let a2 = xa_aead_aesenclast(a1, 1, 15);
        let a3 = xa_aead_aesenclast(a2, 2, 15);
        xa_aead_aesenclast(a3, 3, 15)
    } else {
        let a0 = xa_asm(acc, movdqu_xm(15, 4, rk_off));
        let a1 = xa_aead_aesenc(a0, 0, 15);
        let a2 = xa_aead_aesenc(a1, 1, 15);
        let a3 = xa_aead_aesenc(a2, 2, 15);
        let a4 = xa_aead_aesenc(a3, 3, 15);
        xa_aead_enc4_loop(a4, (rk_off + 16), last)
    }
}

/// Encrypt 4 blocks in `xmm0..xmm3` with `nr` rounds using round keys at `[rsp + 0..]`.
// local
fn xa_aead_enc4(acc: Val, nr: Val) -> Val {
    xa_aead_enc4_loop(xa_asm(acc, movdqu_xm(15, 4, 0), pxor_xx(0, 15), pxor_xx(1, 15), pxor_xx(2, 15), pxor_xx(3, 15)), 16, (nr * 16))
}

/// Emit `rt_aead_aes128_ecb_hw(rdi=ctx) -> 0`: ctx = {key_ptr, in_ptr, out_ptr}.
// local
fn xa_rt_aead_ecb_onto(acc: Val) -> Val {
    let a0 = xa_asm(acc, label("rt_aead_aes128_ecb_hw"), sub_ri(4, 184), mov_rr(8, 7), mov_rm(7, 8, 0));
    let a1 = xa_aead_aes128_expand_onto(a0);
    let a2 = xa_asm(a1, mov_rm(6, 8, 8), movdqu_xm(3, 6, 0));
    let a3 = xa_aead_enc1(a2, 3, 10);
    xa_asm(
        xa_aead_zero_xmms(xa_aead_wipe16(xa_asm(a3, mov_rm(2, 8, 16), movdqu_mx(2, 0, 3), pxor_xx(1, 1)), 0, 11), 0),
        add_ri(4, 184),
        xor_rr(0, 0),
        ret()
    )
}

/// Reduce the 256-bit product [xmm13 : xmm12] modulo the reflected GCM polynomial (xmm7) into xmm10
/// with two PCLMULQDQ folds (clobbers xmm12, xmm14).
// local
fn xa_aead_ghash_reduce(acc: Val) -> Val {
    let a8 = xa_asm(acc, movdqa_xx(14, 12));
    let a9 = xa_aead_pclmul(a8, 14, 7, 0);
    let a10 = xa_asm(a9, pshufd_xxi(12, 12, 78), pxor_xx(12, 14), movdqa_xx(14, 12));
    let a11 = xa_aead_pclmul(a10, 14, 7, 0);
    xa_asm(a11, pshufd_xxi(12, 12, 78), pxor_xx(12, 14), movdqa_xx(10, 13), pxor_xx(10, 12))
}

/// Fold the accumulated Karatsuba middle (xmm14, before the lo/hi correction) into [xmm13 : xmm12], then reduce
/// into xmm10 (clobbers xmm12..xmm15). Reduction is linear, so 4 accumulated products need only one fold.
// local
fn xa_aead_ghash_fold(acc: Val) -> Val {
    let a4 = xa_asm(acc, pxor_xx(14, 12), pxor_xx(14, 13), movdqa_xx(15, 14));
    let a5 = xa_aead_pslldq(a4, 15, 8);
    let a6 = xa_aead_psrldq(a5, 14, 8);
    xa_aead_ghash_reduce(xa_asm(a6, pxor_xx(12, 15), pxor_xx(13, 14)))
}

/// Emit reflected GF(2^128) multiply-reduce: xmm10 = GHASH_mul(xmm10, xmm8=H1, xmm9=H_mid, xmm7=poly).
/// Clobbers xmm12, xmm13, xmm14, xmm15.
// local
fn xa_aead_ghash_mul(acc: Val) -> Val {
    let a0 = xa_asm(acc, movdqa_xx(12, 10), movdqa_xx(13, 10), pshufd_xxi(14, 10, 78), pxor_xx(14, 10));
    let a1 = xa_aead_pclmul(a0, 12, 8, 0);
    let a2 = xa_aead_pclmul(a1, 13, 8, 17);
    let a3 = xa_aead_pclmul(a2, 14, 9, 0);
    xa_aead_ghash_fold(a3)
}

/// Emit `H1 = (H_ref << 1) mod P_r` from `xmm8 = H_ref`, and `xmm9 = pshufd(H1, 0x4E) ^ H1`.
/// Clobbers xmm12, xmm13, xmm14 and the `[rsp + 256]` scratch.
// local
fn xa_aead_ghash_init_h(acc: Val) -> Val {
    let a0 = xa_asm(acc, pshufd_xxi(12, 8, 255));
    let a1 = xa_aead_psrad(a0, 12, 31);
    let a2 = xa_asm(a1, movdqa_xx(13, 8), movdqa_xx(14, 8));
    let a3 = xa_aead_psllq(a2, 13, 1);
    let a4 = xa_aead_psrlq(a3, 14, 63);
    let a5 = xa_aead_pslldq(a4, 14, 8);
    let a6 = xa_aead_por(a5, 13, 14);
    let a7 = xa_aead_load_xmm128(a6, 14, 0, 256, vec![1, 0, 0, 3254779904]);
    let a8 = xa_aead_pand(a7, 12, 14);
    xa_asm(a8, movdqa_xx(8, 13), pxor_xx(8, 12), pshufd_xxi(9, 8, 78), pxor_xx(9, 8))
}

/// Store xmm10 as H^k' at `[rsp + hoff]` and its Karatsuba middle at `[rsp + hoff + 64]` (clobbers xmm12).
// local
fn xa_aead_store_hpow(acc: Val, hoff: Val) -> Val {
    xa_asm(
        acc,
        movdqu_mx(4, hoff, 10),
        pshufd_xxi(12, 10, 78),
        pxor_xx(12, 10),
        movdqu_mx(4, (hoff + 64), 12)
    )
}

/// Precompute H^1'..H^4' (H^(k+1)' = GHASH_mul(H^k', H)) and their Karatsuba middles into `[rsp + 320..447]`.
// local
fn xa_aead_gcm_hpowers_onto(acc: Val) -> Val {
    let a0 = xa_asm(acc, movdqu_mx(4, 320, 8), movdqu_mx(4, 384, 9), movdqa_xx(10, 8));
    let a1 = xa_aead_store_hpow(xa_aead_ghash_mul(a0), 336);
    let a2 = xa_aead_store_hpow(xa_aead_ghash_mul(a1), 352);
    xa_aead_store_hpow(xa_aead_ghash_mul(a2), 368)
}

/// Emit GHASH feed of a single 16-byte big-endian block in `xmm_blk` into `xmm10` (clobbers xmm_blk, xmm12..15).
// local
fn xa_aead_ghash_block(acc: Val, blk: Val) -> Val {
    xa_aead_ghash_mul(xa_asm(acc, pshufb_xx(blk, 6), pxor_xx(10, blk)))
}

/// Accumulate the Karatsuba partial products of byte-swapped `xmm_blk` times H^k' (`[rsp + hoff]`, middle at
/// `[rsp + moff]`) into lo/hi/mid xmm12/xmm13/xmm14; `first` initializes them (clobbers xmm_blk, xmm4, xmm5, xmm15).
// local
fn xa_aead_ghash_acc(acc: Val, blk: Val, hoff: Val, moff: Val, first: Val) -> Val {
    let a0 = xa_asm(acc, movdqu_xm(15, 4, hoff), movdqa_xx(4, blk), movdqa_xx(5, blk));
    let a1 = xa_aead_pclmul(xa_aead_pclmul(a0, 4, 15, 0), 5, 15, 17);
    let a2 = xa_asm(a1, pshufd_xxi(15, blk, 78), pxor_xx(15, blk), movdqu_xm(blk, 4, moff));
    let a3 = xa_aead_pclmul(a2, 15, blk, 0);
    if al_truthy(&(first)) {
        xa_asm(a3, movdqa_xx(12, 4), movdqa_xx(13, 5), movdqa_xx(14, 15))
    } else {
        xa_asm(a3, pxor_xx(12, 4), pxor_xx(13, 5), pxor_xx(14, 15))
    }
}

/// Emit aggregated 4-block GHASH of big-endian blocks in `xmm0..xmm3`:
/// X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H with a single reduction (clobbers xmm0..xmm5, xmm12..xmm15).
// local
fn xa_aead_ghash4(acc: Val) -> Val {
    let a0 = xa_asm(acc, pshufb_xx(0, 6), pshufb_xx(1, 6), pshufb_xx(2, 6), pshufb_xx(3, 6), pxor_xx(0, 10));
    let a1 = xa_aead_ghash_acc(a0, 0, 368, 432, true);
    let a2 = xa_aead_ghash_acc(a1, 1, 352, 416, None);
    let a3 = xa_aead_ghash_acc(a2, 2, 336, 400, None);
    let a4 = xa_aead_ghash_acc(a3, 3, 320, 384, None);
    xa_aead_ghash_fold(a4)
}

/// Emit a zero-padded partial-block copy (rsi=src, rcx=rem in 1..15) into `[rsp+256..271]`, load to `xmm0`, and GHASH.
// local
fn xa_aead_ghash_partial(acc: Val, lbl_pfx: Val) -> Val {
    xa_aead_ghash_block(xa_asm(
        acc,
        pxor_xx(0, 0),
        movdqu_mx(4, 256, 0),
        xor_rr(2, 2),
        label(concat(lbl_pfx, "_cp")),
        movzx_rm8(0, 6, 0),
        mov_rr(10, 4),
        add_ri(10, 256),
        add_rr(10, 2),
        mov_mr8(10, 0, 0),
        add_ri(6, 1),
        add_ri(2, 1),
        cmp_rr(2, 1),
        jcc("b", concat(lbl_pfx, "_cp")),
        movdqu_xm(0, 4, 256)
    ), 0)
}

/// Emit `vaesenc ymm, ymm, [rsp + off]` (`last` selects vaesenclast).
// local
fn xa_aead_yaes_m(acc: Val, y: Val, off: Val, last: Val) -> Val {
    xa_aead_vxm(acc, 1, 1, 2, y, (if al_truthy(&(last)) { 221 } else { 220 }), y, 4, off, -1)
}

/// Emit `vpclmulqdq ymm_dst, ymm_src, [rsp + off], imm8`.
// local
fn xa_aead_yclmul_m(acc: Val, dst: Val, src: Val, off: Val, imm: Val) -> Val {
    xa_aead_vxm(acc, 1, 1, 3, src, 68, dst, 4, off, imm)
}

/// Emit a VEX.128 `vpxor xmm_dst, xmm_a, xmm_b` (zeroes the upper lane of the destination).
// local
fn xa_aead_xvpxor(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_aead_vx(acc, 0, 1, 1, a, 239, dst, b, -1)
}

/// Apply AES rounds r..nr to ymm0..ymm3 with the broadcast round keys at `[rsp + 448 + 32 r]`.
// local
fn xa_aead_yenc4_loop(acc: Val, r: Val, nr: Val) -> Val {
    let off = (448 + (32 * r));
    let lst = (r == nr);
    let a0 = xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(acc, 0, off, lst), 1, off, lst), 2, off, lst), 3, off, lst);
    if al_truthy(&(lst)) {
        a0
    } else {
        xa_aead_yenc4_loop(a0, (r + 1), nr)
    }
}

/// Encrypt the 8 counter blocks in ymm0..ymm3 with `nr` rounds (round 0 is the key whitening XOR).
// local
fn xa_aead_yenc4(acc: Val, nr: Val) -> Val {
    xa_aead_yenc4_loop(xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(acc, 0, 0, 4, 448), 1, 1, 4, 448), 2, 2, 4, 448), 3, 3, 4, 448), 1, nr)
}

/// Accumulate the 4 carry-less products of block pair ymm `c` by H pair slot `j` into lo ymm12, hi ymm13 and middle
/// ymm14 (`first` initializes them; temporary ymm15, and `c` is consumed).
// local
fn xa_aead_yghash_acc(acc: Val, c: Val, j: Val, first: Val) -> Val {
    let off = (928 + (32 * j));
    if al_truthy(&(first)) {
        xa_asm(
            xa_aead_yclmul_m(xa_aead_yclmul_m(xa_aead_yclmul_m(xa_aead_yclmul_m(acc, 12, c, off, 0), 13, c, off, 17), 14, c, off, 1), 15, c, off, 16),
            vpxor_yyy(14, 14, 15)
        )
    } else {
        let a0 = xa_asm(xa_aead_yclmul_m(acc, 15, c, off, 0), vpxor_yyy(12, 12, 15));
        let a1 = xa_asm(xa_aead_yclmul_m(a0, 15, c, off, 17), vpxor_yyy(13, 13, 15));
        let a2 = xa_asm(xa_aead_yclmul_m(a1, 15, c, off, 1), vpxor_yyy(14, 14, 15));
        xa_asm(xa_aead_yclmul_m(a2, c, c, off, 16), vpxor_yyy(14, 14, c))
    }
}

/// Fold the two 128-bit lanes of ymm `r` into xmm `r` (VEX.128, temporary xmm15).
// local
fn xa_aead_yfold_lanes(acc: Val, r: Val) -> Val {
    xa_aead_xvpxor(xa_aead_vextracti128(acc, 15, r, 1), r, r, 15)
}

/// Emit the aggregated 8-block GHASH of the big-endian block pairs in ymm `c0`..`c3` (memory order) into xmm10:
/// X = (X ^ C0) * H^8 ^ C1 * H^7 ^ ... ^ C7 * H. The block products do not depend on X; X * H^8 is added after the
/// lane fold, so the loop-carried chain is one 128-bit multiply plus the reduction. VEX-encoded throughout.
// local
fn xa_aead_yghash8(acc: Val, c0: Val, c1: Val, c2: Val, c3: Val) -> Val {
    let a0 = xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(acc, c0, c0, 4, 1216), c1, c1, 4, 1216), c2, c2, 4, 1216), c3, c3, 4, 1216);
    let a1 = xa_aead_yghash_acc(xa_aead_yghash_acc(a0, c0, 0, true), c1, 1, None);
    let a2 = xa_aead_yghash_acc(xa_aead_yghash_acc(a1, c2, 2, None), c3, 3, None);
    let a3 = xa_aead_yfold_lanes(xa_aead_yfold_lanes(xa_aead_yfold_lanes(a2, 12), 13), 14);
    let a4 = xa_aead_xvpxor(xa_aead_vxm(a3, 0, 1, 3, 10, 68, 15, 4, 928, 0), 12, 12, 15);
    let a5 = xa_aead_xvpxor(xa_aead_vxm(a4, 0, 1, 3, 10, 68, 15, 4, 928, 17), 13, 13, 15);
    let a6 = xa_aead_xvpxor(xa_aead_vxm(a5, 0, 1, 3, 10, 68, 15, 4, 928, 1), 14, 14, 15);
    let a7 = xa_aead_xvpxor(xa_aead_vxm(a6, 0, 1, 3, 10, 68, 15, 4, 928, 16), 14, 14, 15);
    let a8 = xa_aead_xvpxor(xa_aead_xvpxor(xa_aead_vx(xa_aead_vx(a7, 0, 1, 1, 15, 115, 7, 14, 8), 0, 1, 1, 14, 115, 3, 14, 8), 12, 12, 15), 13, 13, 14);
    let a9 = xa_aead_xvpxor(xa_aead_vx(xa_aead_vx(a8, 0, 1, 3, 12, 68, 14, 7, 0), 0, 1, 1, 0, 112, 12, 12, 78), 12, 12, 14);
    let a10 = xa_aead_xvpxor(xa_aead_vx(xa_aead_vx(a9, 0, 1, 3, 12, 68, 14, 7, 0), 0, 1, 1, 0, 112, 12, 12, 78), 12, 12, 14);
    xa_aead_xvpxor(a10, 10, 13, 12)
}

/// Move up to `k` instructions from the forward list `xs` onto the reverse accumulator `acc`; returns (acc . rest).
// local
fn xa_aead_push_n(acc: Val, xs: Val, k: Val) -> Val {
    if ((k == 0) || xs.is_none()) {
        cons(acc, xs)
    } else {
        xa_aead_push_n(cons(head(xs), acc), tail(xs), (k - 1))
    }
}

/// Emit AES round group `r` (0 = whitening XOR, `nr` = vaesenclast) on ymm0..ymm3.
// local
fn xa_aead_yround(acc: Val, r: Val, nr: Val) -> Val {
    if (r == 0) {
        xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(xa_aead_ypxor_m(acc, 0, 0, 4, 448), 1, 1, 4, 448), 2, 2, 4, 448), 3, 3, 4, 448)
    } else {
        let off = (448 + (32 * r));
        let lst = (r == nr);
        xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(xa_aead_yaes_m(acc, 0, off, lst), 1, off, lst), 2, off, lst), 3, off, lst)
    }
}

/// Emit AES rounds r..nr on ymm0..ymm3, each followed by the next `k` instructions of the forward list `g` (the
/// stitched GHASH), so the AES and carry-less multiply pipes overlap; any leftover instructions follow the last round.
// local
fn xa_aead_ystitch(acc: Val, r: Val, nr: Val, g: Val, k: Val) -> Val {
    let pr = xa_aead_push_n(xa_aead_yround(acc, r, nr), g, k);
    if (r == nr) {
        head(xa_aead_push_n(head(pr), tail(pr), 1000000))
    } else {
        xa_aead_ystitch(head(pr), (r + 1), nr, tail(pr), k)
    }
}

/// Emit 8 AES-CTR blocks with `nr` rounds stitched with the 8-block GHASH of ymm4, ymm5, ymm8, ymm9.
// local
fn xa_aead_yenc_ghash(acc: Val, nr: Val) -> Val {
    let g = reverse(xa_aead_yghash8(None, 4, 5, 8, 9));
    let k = al_div((g.len() + nr), (nr + 1));
    xa_aead_ystitch(acc, 0, nr, g, k)
}

/// Emit the 4 next counter-block pairs into ymm0..ymm3 (byte-swapped to big-endian) and advance ymm11 by 8.
// local
fn xa_aead_yctr(acc: Val) -> Val {
    let a0 = xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(acc, 0, 11, 4, 1056), 1, 11, 4, 1088), 2, 11, 4, 1120), 3, 11, 4, 1152);
    xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypaddd_m(a0, 11, 11, 4, 1184), 0, 0, 4, 1216), 1, 1, 4, 1216), 2, 2, 4, 1216), 3, 3, 4, 1216)
}

/// Emit `ymm(d_i) = ymm_i ^ [rsi + 32 i]; [rdx + 32 i] = ymm(d_i)` for the 4 keystream pairs into registers `ds`.
// local
fn xa_aead_yxor_out(acc: Val, ds: Val, i: Val) -> Val {
    if ds.is_none() {
        acc
    } else {
        xa_aead_yxor_out(xa_aead_yst(xa_aead_vxm(acc, 1, 1, 1, i, 239, head(ds), 6, (32 * i), -1), 2, (32 * i), head(ds)), tail(ds), (i + 1))
    }
}

/// Emit `rsi += 128; rdx += 128; rcx -= 128`.
// local
fn xa_aead_yadvance(acc: Val) -> Val {
    xa_asm(acc, add_ri(6, 128), add_ri(2, 128), sub_ri(1, 128))
}

/// Duplicate the 128-bit value at `[rsp + src]` into both lanes of the 32-byte slot at `[rsp + dst]` (clobbers xmm15).
// local
fn xa_aead_dup_slot(acc: Val, src: Val, dst: Val) -> Val {
    xa_asm(acc, movdqu_xm(15, 4, src), movdqu_mx(4, dst, 15), movdqu_mx(4, (dst + 16), 15))
}

/// Copy round keys rk[r..nr] into their broadcast slots.
// local
fn xa_aead_yrk_loop(acc: Val, r: Val, nr: Val) -> Val {
    if (r > nr) {
        acc
    } else {
        xa_aead_yrk_loop(xa_aead_dup_slot(acc, (16 * r), (448 + (32 * r))), (r + 1), nr)
    }
}

/// Store the H^k' values at `[rsp + lo-src]` and `[rsp + hi-src]` as one 32-byte pair slot at `[rsp + dst]`.
// local
fn xa_aead_hpair(acc: Val, lo_src: Val, hi_src: Val, dst: Val) -> Val {
    xa_asm(
        acc,
        movdqu_xm(15, 4, lo_src),
        movdqu_mx(4, dst, 15),
        movdqu_xm(15, 4, hi_src),
        movdqu_mx(4, (dst + 16), 15)
    )
}

/// With flags bit 3 (r8 = ctx, xmm10 = H^4'), compute H^5'..H^8' and fill the VAES frame: broadcast round keys,
/// H pairs, counter steps and the ymm byte-swap mask (label prefix `p`).
// local
fn xa_aead_vaes_setup(acc: Val, nr: Val, p: Val) -> Val {
    let a0 = xa_asm(acc, mov_rm(0, 8, 72), test_ri(0, 8), jcc("e", concat(p, "_novaes")));
    let a1 = xa_asm(xa_aead_ghash_mul(a0), movdqu_mx(4, 1248, 10));
    let a2 = xa_asm(xa_aead_ghash_mul(a1), movdqu_mx(4, 1264, 10));
    let a3 = xa_asm(xa_aead_ghash_mul(a2), movdqu_mx(4, 1280, 10));
    let a4 = xa_asm(xa_aead_ghash_mul(a3), movdqu_mx(4, 1296, 10));
    let a5 = xa_aead_hpair(xa_aead_hpair(xa_aead_hpair(xa_aead_hpair(a4, 1296, 1280, 928), 1264, 1248, 960), 368, 352, 992), 336, 320, 1024);
    let a6 = xa_aead_store_u32s(xa_aead_store_u32s(xa_aead_yrk_loop(a5, 0, nr), 0, 1056, vec![1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0, 4, 0, 0, 0]), 0, 1120, vec![5, 0, 0, 0, 6, 0, 0, 0, 7, 0, 0, 0, 8, 0, 0, 0]);
    let a7 = xa_aead_store_u32s(a6, 0, 1184, vec![8, 0, 0, 0, 8, 0, 0, 0]);
    xa_asm(
        xa_aead_store_u32s(a7, 0, 1216, vec![202182159, 134810123, 67438087, 66051, 202182159, 134810123, 67438087, 66051]),
        label(concat(p, "_novaes"))
    )
}

/// Emit the VAES CTR loops (128 bytes per iteration), entered with rsi = in, rdx = out, rcx = remaining,
/// r9 = is_decrypt, r8 = ctx; both fall through to the 4-block loop with fewer than 128 bytes left. Seal hashes the
/// previous iteration's ciphertext (kept in ymm4, ymm5, ymm8, ymm9) while encrypting the next 8 blocks; open hashes the
/// 8 ciphertext blocks it is decrypting.
// local
fn xa_aead_vaes_ctr(acc: Val, nr: Val, p: Val) -> Val {
    let a0 = xa_asm(
        xa_aead_vinserti128(xa_asm(
            acc,
            mov_rm(0, 8, 72),
            test_ri(0, 8),
            jcc("e", concat(p, "_bulk4")),
            cmp_ri(1, 128),
            jcc("b", concat(p, "_bulk4")),
            vzeroupper()
        ), 11, 11, 11, 1),
        cmp_ri(9, 0),
        jcc("ne", concat(p, "_v8o"))
    );
    let a1 = xa_aead_yadvance(xa_aead_yxor_out(xa_aead_yenc4(xa_aead_yctr(a0), nr), vec![4, 5, 8, 9], 0));
    let a2 = xa_asm(a1, label(concat(p, "_v8s")), cmp_ri(1, 128), jcc("b", concat(p, "_v8s_end")));
    let a3 = xa_aead_yadvance(xa_aead_yxor_out(xa_aead_yenc_ghash(xa_aead_yctr(a2), nr), vec![4, 5, 8, 9], 0));
    let a4 = xa_aead_yghash8(xa_asm(a3, jmp(concat(p, "_v8s")), label(concat(p, "_v8s_end"))), 4, 5, 8, 9);
    let a5 = xa_asm(
        a4,
        jmp(concat(p, "_v8_end")),
        label(concat(p, "_v8o")),
        cmp_ri(1, 128),
        jcc("b", concat(p, "_v8_end"))
    );
    let a6 = xa_aead_yctr(xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a5, 4, 6, 0), 5, 6, 32), 8, 6, 64), 9, 6, 96));
    let a7 = xa_aead_yadvance(xa_aead_yxor_out(xa_aead_yenc_ghash(a6, nr), vec![0, 1, 2, 3], 0));
    xa_asm(
        a7,
        jmp(concat(p, "_v8o")),
        label(concat(p, "_v8_end")),
        vzeroupper(),
        movdqu_xm(8, 4, 320),
        movdqu_xm(9, 4, 384)
    )
}

/// Emit the 4-block (64 B per iteration) AES-CTR + aggregated GHASH bulk loop with `nr` rounds and label prefix `p`.
/// On entry: rsi=in_ptr, rdx=out_ptr, rcx=rem_len, r9=is_decrypt.
// local
fn xa_aead_gcm_bulk4_onto(acc: Val, nr: Val, p: Val) -> Val {
    let a0 = xa_asm(
        acc,
        label(concat(p, "_bulk4")),
        cmp_ri(1, 64),
        jcc("b", concat(p, "_bulk1")),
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
    );
    let a1 = xa_aead_enc4(a0, nr);
    let a2 = xa_asm(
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
        jcc("e", concat(p, "_bulk4_h")),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48),
        label(concat(p, "_bulk4_h"))
    );
    let a3 = xa_aead_ghash4(a2);
    xa_asm(a3, add_ri(6, 64), add_ri(2, 64), sub_ri(1, 64), jmp(concat(p, "_bulk4")))
}

/// Emit the 1-block + partial-tail AES-CTR + GHASH epilogue with `nr` rounds and label prefix `p` (seal hashes the
/// ciphertext it writes, open the ciphertext it reads).
// local
fn xa_aead_gcm_tail_onto(acc: Val, nr: Val, p: Val) -> Val {
    let a0 = xa_asm(
        acc,
        label(concat(p, "_bulk1")),
        cmp_ri(1, 16),
        jcc("b", concat(p, "_rem")),
        movdqu_xm(12, 4, 304),
        paddd_xx(11, 12),
        movdqa_xx(0, 11),
        pshufb_xx(0, 6)
    );
    let a1 = xa_aead_enc1(a0, 0, nr);
    let a2 = xa_asm(
        a1,
        movdqu_xm(4, 6, 0),
        pxor_xx(0, 4),
        movdqu_mx(2, 0, 0),
        cmp_ri(9, 0),
        jcc("e", concat(p, "_bulk1_h")),
        movdqa_xx(0, 4),
        label(concat(p, "_bulk1_h"))
    );
    let a3 = xa_aead_ghash_block(a2, 0);
    let a4 = xa_asm(
        a3,
        add_ri(6, 16),
        add_ri(2, 16),
        sub_ri(1, 16),
        jmp(concat(p, "_bulk1")),
        label(concat(p, "_rem")),
        cmp_ri(1, 0),
        jcc("e", concat(p, "_payload_done")),
        movdqu_xm(12, 4, 304),
        paddd_xx(11, 12),
        movdqa_xx(0, 11),
        pshufb_xx(0, 6)
    );
    let a5 = xa_aead_enc1(a4, 0, nr);
    let a6 = xa_asm(
        a5,
        movdqu_mx(4, 256, 0),
        pxor_xx(1, 1),
        movdqu_mx(4, 288, 1),
        xor_rr(10, 10),
        label(concat(p, "_rem_lp")),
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
        jcc("b", concat(p, "_rem_lp")),
        movdqu_xm(0, 4, 288)
    );
    xa_aead_ghash_block(a6, 0)
}

/// Emit GCM setup for `nr` rounds: key schedule, constants, H^1..H^4, J0 and E(K, J0), zero X, then GHASH the AAD.
/// Leaves r8 = ctx.
// local
fn xa_aead_gcm_setup_onto(acc: Val, nr: Val, p: Val) -> Val {
    let a1 = xa_aead_expand_onto(acc, nr);
    let a1b = xa_aead_store_u32s(a1, 0, 304, vec![1, 0, 0, 0]);
    let a1c = xa_aead_load_xmm128(a1b, 6, 0, 256, vec![202182159, 134810123, 67438087, 66051]);
    let a1d = xa_aead_load_xmm128(a1c, 7, 0, 256, vec![0, 3254779904, 0, 0]);
    let a3 = xa_aead_enc1(xa_asm(a1d, pxor_xx(8, 8)), 8, nr);
    let a4 = xa_aead_gcm_hpowers_onto(xa_aead_ghash_init_h(xa_asm(a3, pshufb_xx(8, 6))));
    let a5 = xa_asm(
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
    );
    let a6 = xa_aead_enc1(a5, 0, nr);
    let a7 = xa_asm(
        xa_aead_vaes_setup(a6, nr, p),
        movdqu_mx(4, 240, 0),
        pshufb_xx(11, 6),
        pxor_xx(10, 10),
        mov_rm(6, 8, 16),
        mov_rm(1, 8, 24),
        label(concat(p, "_aad_lp")),
        cmp_ri(1, 16),
        jcc("b", concat(p, "_aad_rem")),
        movdqu_xm(0, 6, 0)
    );
    let a8 = xa_aead_ghash_block(a7, 0);
    let a9 = xa_asm(
        a8,
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp(concat(p, "_aad_lp")),
        label(concat(p, "_aad_rem")),
        cmp_ri(1, 0),
        jcc("e", concat(p, "_aad_done"))
    );
    xa_asm(
        xa_aead_ghash_partial(a9, concat(p, "_aad")),
        label(concat(p, "_aad_done")),
        mov_rm(8, 4, 272)
    )
}

/// Zero the 1312-byte GCM frame (round keys, H powers, keystream and tag scratch) and xmm0..xmm15 before return
/// (legacy SSE only, so the AES-NI path never needs AVX; the VAES loop already ran vzeroupper).
// local
fn xa_aead_gcm_wipe(acc: Val) -> Val {
    xa_aead_zero_xmms(xa_aead_wipe16(xa_asm(acc, pxor_xx(1, 1)), 0, 82), 0)
}

/// Emit AES-NI/PCLMULQDQ GCM `name` with `nr` rounds and local label prefix `p`, one pass over the payload. Seal
/// writes the tag; open hashes the ciphertext while decrypting, compares the tag in constant time and wipes the output
/// on mismatch. Return 1 on success, 0 on tag mismatch.
// local
fn xa_rt_aead_gcm_onto(acc: Val, nr: Val, name: Val, p: Val) -> Val {
    let a0 = xa_asm(acc, label(name), sub_ri(4, 1312), mov_mr(4, 272, 7), mov_rm(7, 7, 0));
    let a11 = xa_asm(
        xa_aead_gcm_setup_onto(a0, nr, p),
        mov_rm(8, 4, 272),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        mov_rm(2, 8, 48),
        mov_rm(9, 8, 64)
    );
    let a13 = xa_aead_gcm_tail_onto(xa_aead_gcm_bulk4_onto(xa_aead_vaes_ctr(a11, nr, p), nr, p), nr, p);
    let a14 = xa_asm(
        a13,
        label(concat(p, "_payload_done")),
        mov_rm(8, 4, 272),
        mov_rm(0, 8, 40),
        shl_ri(0, 3),
        mov_mr(4, 256, 0),
        mov_rm(0, 8, 24),
        shl_ri(0, 3),
        mov_mr(4, 264, 0),
        movdqu_xm(0, 4, 256),
        pxor_xx(10, 0)
    );
    let a15 = xa_aead_ghash_mul(a14);
    xa_asm(
        a15,
        pshufb_xx(10, 6),
        movdqu_xm(0, 4, 240),
        pxor_xx(10, 0),
        mov_rm(2, 8, 56),
        cmp_ri(9, 0),
        jcc("e", concat(p, "_store_tag")),
        movdqu_xm(0, 2, 0),
        pxor_xx(10, 0),
        movdqu_mx(4, 256, 10),
        mov_rm(0, 4, 256),
        mov_rm(2, 4, 264),
        or_rr(0, 2),
        jcc("e", concat(p, "_success")),
        mov_rm(1, 8, 40),
        mov_rm(7, 8, 48),
        xor_rr(0, 0),
        ascii(xa_aead_bytes_loop(vec![243, 170], None)),
        xor_rr(0, 0),
        jmp(concat(p, "_exit")),
        label(concat(p, "_store_tag")),
        movdqu_mx(2, 0, 10),
        label(concat(p, "_success")),
        mov_ri(0, 1),
        label(concat(p, "_exit")),
        xa_aead_gcm_wipe,
        add_ri(4, 1312),
        ret()
    )
}

/// Emit the AES-128-GCM leaf `rt_aead_aes128_gcm_hw` (10 rounds).
// local
fn xa_rt_aead_gcm128_onto(acc: Val) -> Val {
    xa_rt_aead_gcm_onto(acc, 10, "rt_aead_aes128_gcm_hw", ".Lgcm")
}

/// Emit the AES-256-GCM leaf `rt_aead_aes256_gcm_hw` (14 rounds).
// local
fn xa_rt_aead_gcm256_onto(acc: Val) -> Val {
    xa_rt_aead_gcm_onto(acc, 14, "rt_aead_aes256_gcm_hw", ".Lg256")
}

/// Emit the Poly1305 multiply head for `h + m + 2^128` (m = 16 bytes at `[base + disp]`): with `bmi2` via mulx,
/// else via mul. Leaves d0 = r8:r14 = h0*r0 + h1*s1 and r10:r9 = h0*r1 + h1*r0 (clobbers rax, rdx).
// local
fn xa_aead_poly_head(acc: Val, base: Val, disp: Val, bmi2: Val) -> Val {
    let a0 = xa_aead_adc_ri8(xa_aead_adcq_m(xa_aead_addq_m(acc, 14, base, disp), 3, base, (disp + 8)), 5, 1);
    if al_truthy(&(bmi2)) {
        let a1 = xa_aead_mulx_m(xa_aead_mulx(xa_asm(a0, mov_rr(2, 14)), 8, 14, 11), 10, 9, 4, 920);
        let a2 = xa_aead_mulx_m(xa_asm(a1, mov_rr(2, 3)), 3, 0, 4, 928);
        xa_asm(xa_aead_mulx(xa_asm(a2, add_rr(14, 0), adc_rr(8, 3)), 3, 0, 11), add_rr(9, 0), adc_rr(10, 3))
    } else {
        let a1 = xa_asm(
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
        );
        xa_asm(xa_aead_ldq(a1, 0, 4, 928), mul_r(3), add_rr(14, 0), adc_rr(8, 2))
    }
}

/// Emit one Poly1305 block `h = (h + m + 2^128) * r mod 2^130 - 5` (partially reduced, h2 <= 4) for the 16 bytes at
/// `[base + disp]` (clobbers rax, rdx, r8..r10).
// local
fn xa_aead_poly_blk(acc: Val, base: Val, disp: Val, bmi2: Val) -> Val {
    let a0 = xa_aead_adc_ri8(xa_asm(
        xa_aead_imulq_m(xa_asm(xa_aead_poly_head(acc, base, disp, bmi2), mov_rr(3, 5)), 3, 4, 928),
        add_rr(9, 3),
        mov_rr(3, 8)
    ), 10, 0);
    xa_aead_adc_ri8(xa_aead_adc_ri8(xa_asm(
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
}

/// Emit a padded Poly1305 pass over `rsi` bytes at `rcx` (16-byte blocks, then a zero-padded final block built at
/// `[rsp + 896]`); label prefix `p` (advances rcx, clobbers rsi, rdi, rax, rdx, r8..r10).
// local
fn xa_aead_poly_buf(acc: Val, p: Val) -> Val {
    let a0 = xa_asm(acc, label(concat(p, "_16")), cmp_ri(6, 16), jcc("b", concat(p, "_rem")));
    let a1 = xa_asm(
        xa_aead_poly_blk(a0, 1, 0, None),
        add_ri(1, 16),
        sub_ri(6, 16),
        jmp(concat(p, "_16")),
        label(concat(p, "_rem")),
        cmp_ri(6, 0),
        jcc("e", concat(p, "_done")),
        xor_rr(0, 0)
    );
    let a2 = xa_asm(
        xa_aead_stq(xa_aead_stq(a1, 4, 896, 0), 4, 904, 0),
        mov_rr(7, 4),
        add_ri(7, 896),
        label(concat(p, "_cp")),
        movzx_rm8(0, 1, 0),
        mov_mr8(7, 0, 0),
        add_ri(1, 1),
        add_ri(7, 1),
        sub_ri(6, 1),
        jcc("ne", concat(p, "_cp"))
    );
    xa_asm(xa_aead_poly_blk(a2, 4, 896, None), label(concat(p, "_done")))
}

/// Emit `ymm_b <<<= n` within 32-bit lanes: one AVX-512VL vprold when `v512`, else shifts through `tmp`.
// local
fn xa_aead_yrot(acc: Val, b: Val, tmp: Val, n: Val, v512: Val) -> Val {
    if al_truthy(&(v512)) {
        xa_aead_vprold(acc, b, b, n)
    } else {
        xa_aead_vpor(xa_aead_vpslld(xa_aead_vpsrld(acc, tmp, b, (32 - n)), b, b, n), b, b, tmp)
    }
}

/// Emit `a += b; d ^= a; d <<<= (16 or 8)` for all 4 groups: vprold when `v512`, else the vpshufb byte-rotate mask
/// at `[rsp + moff]` (224 for 16, 256 for 8).
// local
fn xa_aead_cc8_ad(acc: Val, moff: Val, v512: Val) -> Val {
    let a0 = xa_asm(
        acc,
        vpaddd_yyy(0, 0, 1),
        vpaddd_yyy(4, 4, 5),
        vpaddd_yyy(8, 8, 9),
        vpaddd_yyy(12, 12, 13),
        vpxor_yyy(3, 3, 0),
        vpxor_yyy(7, 7, 4),
        vpxor_yyy(11, 11, 8),
        vpxor_yyy(15, 15, 12)
    );
    let n = (if (moff == 224) { 16 } else { 8 });
    if al_truthy(&(v512)) {
        xa_aead_vprold(xa_aead_vprold(xa_aead_vprold(xa_aead_vprold(a0, 3, 3, n), 7, 7, n), 11, 11, n), 15, 15, n)
    } else {
        xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(xa_aead_ypshufb_m(a0, 3, 3, 4, moff), 7, 7, 4, moff), 11, 11, 4, moff), 15, 15, 4, moff)
    }
}

/// Emit `c += d; b ^= c; b <<<= n` for all 4 groups; without `v512`, ymm11/ymm15 are spilled and borrowed as
/// rotate temporaries.
// local
fn xa_aead_cc8_cb(acc: Val, n: Val, v512: Val) -> Val {
    let a0 = xa_asm(
        acc,
        vpaddd_yyy(2, 2, 3),
        vpaddd_yyy(6, 6, 7),
        vpaddd_yyy(10, 10, 11),
        vpaddd_yyy(14, 14, 15),
        vpxor_yyy(1, 1, 2),
        vpxor_yyy(5, 5, 6),
        vpxor_yyy(9, 9, 10),
        vpxor_yyy(13, 13, 14)
    );
    if al_truthy(&(v512)) {
        xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(a0, 1, 0, n, true), 5, 0, n, true), 9, 0, n, true), 13, 0, n, true)
    } else {
        let a1 = xa_aead_yst(xa_aead_yst(a0, 4, 320, 11), 4, 352, 15);
        let a2 = xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(xa_aead_yrot(a1, 1, 11, n, None), 5, 15, n, None), 9, 11, n, None), 13, 15, n, None);
        xa_aead_yld(xa_aead_yld(a2, 11, 4, 320), 15, 4, 352)
    }
}

/// Emit `vpshufd` lane rotations `ib`, `ic`, `id` of rows b, c, d in all 4 groups (diagonalize / undiagonalize).
// local
fn xa_aead_cc8_shuf(acc: Val, ib: Val, ic: Val, id: Val) -> Val {
    let a0 = xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(acc, 1, 1, ib), 5, 5, ib), 9, 9, ib), 13, 13, ib);
    let a1 = xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(a0, 2, 2, ic), 6, 6, ic), 10, 10, ic), 14, 14, ic);
    xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(xa_aead_vpshufd(a1, 3, 3, id), 7, 7, id), 11, 11, id), 15, 15, id)
}

/// Emit one Poly1305 block at `[rcx + disp]` when `poly` is true (interleaved with the vector rounds; mulx with
/// `fast`).
// local
fn xa_aead_cc8_maybe_poly(acc: Val, poly: Val, disp: Val, fast: Val) -> Val {
    if al_truthy(&(poly)) {
        xa_aead_poly_blk(acc, 1, disp, fast)
    } else {
        acc
    }
}

/// Emit one ChaCha20 double round on all 8 blocks; with `poly`, also hash 3 ciphertext blocks at `[rcx + 0..47]`.
/// `fast` selects the AVX-512VL rotates and the BMI2 multiplies.
// local
fn xa_aead_cc8_dround(acc: Val, poly: Val, fast: Val) -> Val {
    let a0 = xa_aead_cc8_maybe_poly(xa_aead_cc8_cb(xa_aead_cc8_ad(acc, 224, fast), 12, fast), poly, 0, fast);
    let a1 = xa_aead_cc8_maybe_poly(xa_aead_cc8_cb(xa_aead_cc8_ad(a0, 256, fast), 7, fast), poly, 16, fast);
    let a2 = xa_aead_cc8_cb(xa_aead_cc8_ad(xa_aead_cc8_shuf(a1, 57, 78, 147), 224, fast), 12, fast);
    let a3 = xa_aead_cc8_cb(xa_aead_cc8_ad(xa_aead_cc8_maybe_poly(a2, poly, 32, fast), 256, fast), 7, fast);
    xa_aead_cc8_shuf(a3, 147, 78, 57)
}

/// Emit the feed-forward and output of group `g` using the temporary `t`: XOR with `[rsi]` into `[rdi]` (`ks` nil)
/// or store the raw keystream to `[rsp + 384]` (`ks` true). Block 2g lands at offset 128g, block 2g + 1 at 128g + 64.
// local
fn xa_aead_cc8_out(acc: Val, g: Val, t: Val, ks: Val) -> Val {
    let a = (4 * g);
    let b = (a + 1);
    let c = (a + 2);
    let d = (a + 3);
    let off = (128 * g);
    let a0 = xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(xa_aead_ypaddd_m(acc, a, a, 4, 0), b, b, 4, 32), c, c, 4, 64), d, d, 4, (96 + (32 * g)));
    let a1 = xa_aead_vperm2i128(xa_aead_vperm2i128(xa_aead_vperm2i128(xa_aead_vperm2i128(a0, t, a, b, 32), a, a, b, 49), b, c, d, 32), c, c, d, 49);
    if al_truthy(&(ks)) {
        xa_aead_yst(xa_aead_yst(xa_aead_yst(xa_aead_yst(a1, 4, (384 + off), t), 4, (416 + off), b), 4, (448 + off), a), 4, (480 + off), c)
    } else {
        let x0 = xa_aead_yst(xa_aead_ypxor_m(a1, t, t, 6, off), 7, off, t);
        let x1 = xa_aead_yst(xa_aead_ypxor_m(x0, b, b, 6, (off + 32)), 7, (off + 32), b);
        let x2 = xa_aead_yst(xa_aead_ypxor_m(x1, a, a, 6, (off + 64)), 7, (off + 64), a);
        xa_aead_yst(xa_aead_ypxor_m(x2, c, c, 6, (off + 96)), 7, (off + 96), c)
    }
}

/// Emit `[rsp + off] += 8 blocks` for the 4 row-3 counter words at `[rsp + 96..223]` (clobbers ymm0).
// local
fn xa_aead_cc8_step_ctrs(acc: Val, off: Val) -> Val {
    if (off > 192) {
        acc
    } else {
        xa_aead_cc8_step_ctrs(xa_aead_yst(xa_aead_ypaddd_m(xa_aead_yld(acc, 0, 4, off), 0, 0, 4, 288), 4, off, 0), (off + 32))
    }
}

/// Emit one 512-byte ChaCha20 batch with label prefix `p`: 10 double rounds (hashing the 32 ciphertext blocks at
/// `[rcx]` when `poly`, advancing rcx by 512), output per `ks`, and the 4 row-3 counters advanced by 8 blocks.
// local
fn xa_aead_cc8_batch(acc: Val, p: Val, poly: Val, ks: Val, fast: Val) -> Val {
    let a0 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(acc, 0, 4, 0), 1, 4, 32), 2, 4, 64), 3, 4, 96);
    let a1 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a0, 4, 4, 0), 5, 4, 32), 6, 4, 64), 7, 4, 128);
    let a2 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a1, 8, 4, 0), 9, 4, 32), 10, 4, 64), 11, 4, 160);
    let a3 = xa_aead_yld(xa_aead_yld(xa_aead_yld(xa_aead_yld(a2, 12, 4, 0), 13, 4, 32), 14, 4, 64), 15, 4, 192);
    let a4 = xa_aead_cc8_dround(xa_asm(xa_aead_stq(xa_asm(a3, mov_ri(0, 10)), 4, 960, 0), label(concat(p, "_rnd"))), poly, fast);
    let a5 = xa_aead_stq(xa_asm(
        xa_aead_ldq((if al_truthy(&(poly)) { xa_asm(a4, add_ri(1, 48)) } else { a4 }), 0, 4, 960),
        sub_ri(0, 1)
    ), 4, 960, 0);
    let a6 = xa_asm(a5, jcc("ne", concat(p, "_rnd")));
    let a7 = if al_truthy(&(poly)) {
        xa_asm(xa_aead_poly_blk(xa_aead_poly_blk(a6, 1, 0, fast), 1, 16, fast), add_ri(1, 32))
    } else {
        a6
    };
    let a8 = xa_aead_cc8_out(xa_aead_cc8_out(xa_aead_cc8_out(xa_aead_yst(a7, 4, 320, 15), 0, 15, ks), 1, 15, ks), 2, 15, ks);
    let a9 = xa_aead_cc8_out(xa_aead_yld(a8, 15, 4, 320), 3, 0, ks);
    xa_aead_cc8_step_ctrs(a9, 96)
}

/// Emit the Poly1305 key setup from otk (`[ctx + 72]`, ctx in rdi): clamped r0 in r11, r1 and s1 at `[rsp + 920/928]`,
/// pad s at `[rsp + 936..951]`, and h = 0.
// local
fn xa_aead_cc8_poly_key(acc: Val) -> Val {
    let a0 = xa_aead_ldq(xa_aead_ldq(acc, 0, 7, 72), 11, 0, 0);
    let a1 = xa_aead_ldq(xa_asm(a0, mov_ri(8, 1152921487695413247), and_rr(11, 8)), 9, 0, 8);
    let a2 = xa_aead_stq(xa_asm(a1, mov_ri(8, 1152921487695413244), and_rr(9, 8)), 4, 920, 9);
    let a3 = xa_aead_stq(xa_asm(a2, mov_rr(10, 9), shr_ri(10, 2), add_rr(10, 9)), 4, 928, 10);
    let a4 = xa_aead_stq(xa_aead_ldq(xa_aead_stq(xa_aead_ldq(a3, 8, 0, 16), 4, 936, 8), 8, 0, 24), 4, 944, 8);
    xa_asm(a4, xor_rr(14, 14), xor_rr(3, 3), xor_rr(5, 5))
}

/// Emit the leaf prologue: callee-saved pushes, frame, ChaCha20 rows, counters and masks, Poly1305 key and zero h.
// local
fn xa_aead_cc8_setup(acc: Val) -> Val {
    let a0 = xa_aead_stq(xa_asm(acc, label("rt_aead_chacha20_avx2"), push(3), push(5), push(14), sub_ri(4, 992)), 4, 912, 7);
    let a1 = xa_aead_store_u32s(a0, 0, 0, vec![1634760805, 857760878, 2036477234, 1797285236, 1634760805, 857760878, 2036477234, 1797285236]);
    let a2 = xa_aead_ybcast_m(xa_aead_ldq(a1, 0, 7, 0), 0, 0, 0);
    let a3 = xa_aead_yst(xa_aead_ybcast_m(xa_aead_yst(a2, 4, 32, 0), 0, 0, 16), 4, 64, 0);
    let a4 = xa_asm(
        xa_aead_ldq(a3, 6, 7, 8),
        mov_ri(0, 1),
        mov_mr32(4, 896, 0),
        mov_rm32(0, 6, 0),
        mov_mr32(4, 900, 0),
        mov_rm32(0, 6, 4),
        mov_mr32(4, 904, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 908, 0)
    );
    let a5 = xa_aead_ypaddd_m(xa_aead_store_u32s(xa_aead_ybcast_m(a4, 0, 4, 896), 0, 320, vec![0, 0, 0, 0, 1, 0, 0, 0]), 0, 0, 4, 320);
    let a6 = xa_aead_store_u32s(xa_aead_yst(a5, 4, 96, 0), 0, 320, vec![2, 0, 0, 0, 2, 0, 0, 0]);
    let a7 = xa_aead_yst(xa_aead_ypaddd_m(xa_aead_yst(xa_aead_ypaddd_m(a6, 0, 0, 4, 320), 4, 128, 0), 0, 0, 4, 320), 4, 160, 0);
    let a8 = xa_aead_yst(xa_aead_ypaddd_m(a7, 0, 0, 4, 320), 4, 192, 0);
    let a9 = xa_aead_store_u32s(a8, 0, 224, vec![16777986, 84150022, 151522058, 218894094, 16777986, 84150022, 151522058, 218894094]);
    let a10 = xa_aead_store_u32s(a9, 0, 256, vec![33619971, 100992007, 168364043, 235736079, 33619971, 100992007, 168364043, 235736079]);
    xa_aead_cc8_poly_key(xa_aead_store_u32s(a10, 0, 288, vec![8, 0, 0, 0, 8, 0, 0, 0]))
}

/// Emit the AAD pass and the CTR state: rsi = in, rdi = out, rcx = ciphertext base (in for open, out for seal),
/// remaining length at `[rsp + 952]`, ciphertext base at `[rsp + 968]`.
// local
fn xa_aead_cc8_aad(acc: Val) -> Val {
    let a0 = xa_aead_ldq(xa_aead_ldq(acc, 1, 7, 16), 6, 7, 24);
    let a1 = xa_aead_ldq(xa_aead_poly_buf(a0, ".Lcc_aad"), 0, 4, 912);
    let a2 = xa_aead_ldq(xa_aead_ldq(xa_aead_ldq(a1, 6, 0, 32), 7, 0, 48), 8, 0, 40);
    let a3 = xa_aead_ldq(xa_asm(xa_aead_stq(a2, 4, 952, 8), mov_rr(1, 7)), 8, 0, 64);
    xa_aead_stq(xa_asm(a3, test_rr(8, 8), cmovcc("ne", 1, 6)), 4, 968, 1)
}

/// Emit `rsi += 512; rdi += 512; [rsp + 952] -= 512`.
// local
fn xa_aead_cc8_advance(acc: Val) -> Val {
    xa_aead_stq(xa_asm(xa_aead_ldq(xa_asm(acc, add_ri(6, 512), add_ri(7, 512)), 0, 4, 952), sub_ri(0, 512)), 4, 952, 0)
}

/// Emit a batch loop with label prefix `p` (`fast` = AVX-512VL + BMI2): a first batch without hashing, then batches
/// that hash the previous batch's ciphertext; exits to `.Lcc_tail` with fewer than 512 bytes left.
// local
fn xa_aead_cc8_bulk(acc: Val, p: Val, fast: Val) -> Val {
    let a0 = xa_asm(xa_aead_ldq(acc, 0, 4, 952), cmp_ri(0, 512), jcc("b", ".Lcc_tail"));
    let a1 = xa_aead_cc8_advance(xa_aead_cc8_batch(a0, concat(p, "_b0"), None, None, fast));
    let a2 = xa_asm(
        xa_aead_ldq(xa_asm(a1, label(concat(p, "_loop"))), 0, 4, 952),
        cmp_ri(0, 512),
        jcc("b", ".Lcc_tail")
    );
    xa_asm(
        xa_aead_cc8_advance(xa_aead_cc8_batch(a2, concat(p, "_b1"), true, None, fast)),
        jmp(concat(p, "_loop"))
    )
}

/// Emit the 1..511-byte tail (one keystream batch into `[rsp + 384]`, XOR 8 then 1 bytes at a time), the remaining
/// ciphertext hash from rcx to the end, and the length block.
// local
fn xa_aead_cc8_tail(acc: Val) -> Val {
    let a0 = xa_asm(
        xa_aead_ldq(xa_asm(acc, label(".Lcc_tail")), 0, 4, 952),
        cmp_ri(0, 0),
        jcc("e", ".Lcc_hrest")
    );
    let a1 = xa_asm(
        xa_aead_ldq(xa_aead_cc8_batch(a0, ".Lcc_bt", None, true, None), 0, 4, 952),
        mov_rr(9, 4),
        add_ri(9, 384),
        label(".Lcc_t8"),
        cmp_ri(0, 8),
        jcc("b", ".Lcc_t1"),
        mov_rm(10, 6, 0)
    );
    let a2 = xa_asm(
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
    );
    let a3 = xa_aead_ldq(xa_aead_addq_m(xa_aead_ldq(xa_aead_ldq(a2, 0, 4, 912), 6, 0, 40), 6, 4, 968), 0, 4, 912);
    let a4 = xa_aead_poly_buf(xa_asm(a3, sub_rr(6, 1)), ".Lcc_ct");
    let a5 = xa_aead_ldq(xa_aead_stq(xa_aead_ldq(xa_aead_ldq(a4, 0, 4, 912), 8, 0, 24), 4, 896, 8), 8, 0, 40);
    xa_aead_poly_blk(xa_aead_stq(a5, 4, 904, 8), 4, 896, None)
}

/// Emit the final reduction, tag store (seal) or constant-time compare with output wipe on mismatch (open), frame
/// wipe, `vzeroall`, scratch GPR clears and the epilogue.
// local
fn xa_aead_cc8_final(acc: Val) -> Val {
    let a0 = xa_aead_adc_ri8(xa_asm(acc, mov_rr(8, 14), add_ri(8, 5), mov_rr(9, 3)), 9, 0);
    let a1 = xa_asm(xa_aead_adc_ri8(a0, 5, 0), shr_ri(5, 2), cmovcc("ne", 14, 8), cmovcc("ne", 3, 9));
    let a2 = xa_aead_adcq_m(xa_aead_addq_m(a1, 14, 4, 936), 3, 4, 944);
    let a3 = xa_aead_ldq(xa_aead_ldq(xa_aead_ldq(a2, 0, 4, 912), 2, 0, 56), 8, 0, 64);
    let a4 = xa_asm(
        xa_aead_stq(xa_aead_stq(xa_asm(a3, test_rr(8, 8), jcc("ne", ".Lcc_chk")), 2, 0, 14), 2, 8, 3),
        mov_ri(8, 1),
        jmp(".Lcc_exit"),
        label(".Lcc_chk")
    );
    let a5 = xa_asm(
        xa_aead_xorq_m(xa_aead_xorq_m(a4, 14, 2, 0), 3, 2, 8),
        mov_ri(8, 1),
        or_rr(14, 3),
        jcc("e", ".Lcc_exit")
    );
    let a6 = xa_asm(xa_aead_ldq(xa_aead_ldq(a5, 1, 0, 40), 7, 0, 48), xor_rr(0, 0));
    let a7 = xa_aead_wipe_frame(xa_asm(xa_aead_emit_bytes(a6, vec![243, 170]), xor_rr(8, 8), label(".Lcc_exit"), vpxor_yyy(0, 0, 0)), 0, 31);
    xa_asm(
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
}

/// Emit the fused ChaCha20-Poly1305 leaf `rt_aead_chacha20_avx2(rdi = ctx) -> rax = 1 ok / 0 tag mismatch`.
// local
fn xa_rt_aead_chacha20_onto(acc: Val) -> Val {
    let a0 = xa_aead_ldq(xa_aead_cc8_aad(xa_aead_cc8_setup(acc)), 0, 4, 912);
    xa_aead_cc8_final(xa_aead_cc8_tail(xa_aead_cc8_bulk(xa_asm(
        xa_aead_cc8_bulk(xa_asm(xa_aead_ldq(a0, 0, 0, 80), test_ri(0, 16), jcc("e", ".Lcc_avx2")), ".Lcz", true),
        label(".Lcc_avx2")
    ), ".Lcc", None)))
}

/// Emit BMI2 `rorx dst, src, imm8` (64-bit rotate right without flags).
// local
fn xa_aead_rorx(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_emit_bytes(acc, vec![
        196,
        ((if (dst >= 8) { 0 } else { 128 }) + 64 + (if (src >= 8) { 0 } else { 32 }) + 3),
        251,
        240,
        xa_aead_modrm(dst, src),
        imm
    ])
}

/// Emit BMI1 `andn dst, a, b` (dst = ~a & b).
// local
fn xa_aead_andn(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_aead_emit_bytes(acc, vec![
        196,
        ((if (dst >= 8) { 0 } else { 128 }) + 64 + (if (b >= 8) { 0 } else { 32 }) + 2),
        (128 + ((15 - a) * 8)),
        242,
        xa_aead_modrm(dst, b)
    ])
}

/// Emit VEX.128 `vpsrlq` (`ext` 2) or `vpsllq` (`ext` 6) `xmm_dst, xmm_src, imm8`.
// local
fn xa_aead_xshq(acc: Val, ext: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_aead_vx(acc, 0, 1, 1, dst, 115, ext, src, imm)
}

/// Emit VEX.128 `vpaddq xmm_dst, xmm_a, xmm_b`.
// local
fn xa_aead_xpaddq(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_aead_vx(acc, 0, 1, 1, a, 212, dst, b, -1)
}

/// Emit `t ^= rotr(x, r)` on both 64-bit lanes of xmm `x` (temporary `u`).
// local
fn xa_aead_xrotr_acc(acc: Val, t: Val, u: Val, x: Val, r: Val) -> Val {
    xa_aead_xvpxor(xa_aead_xvpxor(xa_aead_xshq(xa_aead_xshq(acc, 2, u, x, r), 6, 12, x, (64 - r)), t, t, u), t, t, 12)
}

/// Emit `t = rotr(x, r1) ^ rotr(x, r2) ^ (x >> s)` on both lanes of xmm `x` (temporaries `u`, xmm12): s0 or s1.
// local
fn xa_aead_xsigma(acc: Val, t: Val, u: Val, x: Val, r1: Val, r2: Val, s: Val) -> Val {
    xa_aead_xrotr_acc(xa_aead_xrotr_acc(xa_aead_xshq(acc, 2, t, x, s), t, u, x, r1), t, u, x, r2)
}

/// Emit schedule step `s` (0..31) for words 2s + 16 and 2s + 17 into the ring register xmm(s mod 8), then store
/// W + K for them at [rsp + 128 + 16 s] (K from its frame copy at [rsp + 704]).
// local
fn xa_aead_sha512_xsched(acc: Val, s: Val) -> Val {
    let j = al_mod(s, 8);
    let x0 = j;
    let x1 = al_mod((j + 1), 8);
    let x4 = al_mod((j + 4), 8);
    let x5 = al_mod((j + 5), 8);
    let x7 = al_mod((j + 7), 8);
    let a0 = xa_aead_vx(xa_aead_vx(acc, 0, 1, 3, x1, 15, 8, x0, 8), 0, 1, 3, x5, 15, 9, x4, 8);
    let a1 = xa_aead_xsigma(xa_aead_xsigma(a0, 10, 11, 8, 1, 8, 7), 8, 11, x7, 19, 61, 6);
    let a2 = xa_aead_xpaddq(xa_aead_xpaddq(xa_aead_xpaddq(a1, x0, x0, 10), x0, x0, 9), x0, x0, 8);
    xa_aead_vxm(xa_aead_vxm(a2, 0, 1, 1, x0, 212, 9, 4, (832 + (16 * s)), -1), 0, 2, 1, 0, 127, 9, 4, (128 + (16 * s)), -1)
}

/// Emit the 16 big-endian message words of the block at rsi into xmm0..xmm7 and W + K into [rsp + 0..127].
// local
fn xa_aead_sha512_xload(acc: Val, i: Val) -> Val {
    if (i > 7) {
        acc
    } else {
        let a0 = xa_aead_vxm(xa_aead_vxm(acc, 0, 2, 1, 0, 111, i, 6, (16 * i), -1), 0, 1, 2, i, 0, i, 4, 640, -1);
        let a1 = xa_aead_vxm(xa_aead_vxm(a0, 0, 1, 1, i, 212, 9, 4, (704 + (16 * i)), -1), 0, 2, 1, 0, 127, 9, 4, (16 * i), -1);
        xa_aead_sha512_xload(a1, (i + 1))
    }
}

/// Emit round `t` on state registers `sv` = (a b c d e f g h); `bc` holds b ^ c and receives a ^ b for the next round
/// in `ab` (the two alternate), temporaries r10, r11.
// local
fn xa_aead_sha512_round(acc: Val, t: Val, sv: Val, bc: Val, ab: Val) -> Val {
    let a = nth(0, sv);
    let b = nth(1, sv);
    let c = nth(2, sv);
    let d = nth(3, sv);
    let e = nth(4, sv);
    let f = nth(5, sv);
    let g = nth(6, sv);
    let h = nth(7, sv);
    let a0 = xa_aead_addq_m(xa_aead_rorx(xa_aead_rorx(acc, 10, e, 14), 11, e, 18), h, 4, (8 * t));
    let a1 = xa_aead_andn(xa_asm(xa_aead_rorx(xa_asm(a0, xor_rr(10, 11)), 11, e, 41), xor_rr(10, 11)), 11, e, g);
    let a2 = xa_asm(
        a1,
        add_rr(10, 11),
        mov_rr(11, e),
        and_rr(11, f),
        add_rr(10, 11),
        add_rr(h, 10),
        add_rr(d, h)
    );
    let a3 = xa_asm(
        xa_aead_rorx(xa_asm(xa_aead_rorx(xa_aead_rorx(a2, 10, a, 28), 11, a, 34), xor_rr(10, 11)), 11, a, 39),
        xor_rr(10, 11)
    );
    xa_asm(
        a3,
        add_rr(h, 10),
        mov_rr(ab, a),
        xor_rr(ab, b),
        and_rr(bc, ab),
        xor_rr(bc, b),
        add_rr(h, bc)
    )
}

/// Move items alternately from the forward lists `r` (2 at a time) and `v` (1 at a time) onto the reverse
/// accumulator until both are empty.
// local
fn xa_aead_interleave(acc: Val, r: Val, v: Val) -> Val {
    if (r.is_none() && v.is_none()) {
        acc
    } else {
        let pr = xa_aead_push_n(acc, r, 2);
        let pv = xa_aead_push_n(head(pr), v, 1);
        xa_aead_interleave(head(pv), tail(pr), tail(pv))
    }
}

/// State register names after one round: (h a b c d e f g).
// local
fn xa_aead_sha512_rot(sv: Val) -> Val {
    vec![nth(7, sv), nth(0, sv), nth(1, sv), nth(2, sv), nth(3, sv), nth(4, sv), nth(5, sv), nth(6, sv)]
}

/// Emit rounds t..79 two at a time; while t < 64 each pair is interleaved with schedule step t / 2.
// local
fn xa_aead_sha512_rounds(acc: Val, t: Val, sv: Val, bc: Val, ab: Val) -> Val {
    if (t > 79) {
        acc
    } else {
        let r = reverse(xa_aead_sha512_round(xa_aead_sha512_round(None, t, sv, bc, ab), (t + 1), xa_aead_sha512_rot(sv), ab, bc));
        let v = (if (t < 64) { reverse(xa_aead_sha512_xsched(None, al_div(t, 2))) } else { None });
        xa_aead_sha512_rounds(xa_aead_interleave(acc, r, v), (t + 2), xa_aead_sha512_rot(xa_aead_sha512_rot(sv)), bc, ab)
    }
}

/// Emit `[r14 + 8 i] += reg` for the state registers `regs` from word i (r14 = st).
// local
fn xa_aead_sha512_addback(acc: Val, regs: Val, i: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_aead_sha512_addback(xa_aead_gm(acc, vec![1], head(regs), 14, (8 * i), None), tail(regs), (i + 1))
    }
}

/// Emit `reg = [r14 + 8 i]` for the state registers `regs` from word i.
// local
fn xa_aead_sha512_loadst(acc: Val, regs: Val, i: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_aead_sha512_loadst(xa_aead_ldq(acc, head(regs), 14, (8 * i)), tail(regs), (i + 1))
    }
}

/// Copy the 640-byte K table at rcx into [rsp + 704..1343] (16 bytes at a time through xmm8), so the interleaved
/// schedule addresses it from rsp while every other GPR holds round state.
// local
fn xa_aead_sha512_kcopy(acc: Val, i: Val) -> Val {
    if (i > 39) {
        acc
    } else {
        xa_aead_sha512_kcopy(xa_asm(acc, movdqu_xm(8, 1, (16 * i)), movdqu_mx(4, (704 + (16 * i)), 8)), (i + 1))
    }
}

/// Zero the 1344-byte SHA-512 frame (W + K, mask, saved pointers and K copy; xmm1 = 0) and then xmm0..xmm15.
// local
fn xa_aead_sha512_wipe(acc: Val) -> Val {
    xa_aead_zero_xmms(xa_aead_wipe16(acc, 0, 84), 0)
}

/// Emit `rt_sha512_blocks_hw` (state a..h in rax, rbx, rcx, rdx, rsi, rdi, r8, r9; after 80 rounds the names have
/// rotated back to the start, since 80 is a multiple of 8). The frame and every xmm register are zeroed before return.
// local
fn xa_rt_sha512_blocks_onto(acc: Val) -> Val {
    let sv = vec![0, 3, 1, 2, 6, 7, 8, 9];
    let a0 = xa_aead_sha512_kcopy(xa_asm(acc, label("rt_sha512_blocks_hw"), push(3), push(5), push(14), sub_ri(4, 1344)), 0);
    let a1 = xa_aead_stq(xa_aead_stq(xa_aead_stq(xa_aead_stq(a0, 4, 656, 7), 4, 664, 6), 4, 672, 2), 4, 680, 1);
    let a2 = xa_aead_store_u32s(a1, 0, 640, vec![67438087, 66051, 202182159, 134810123]);
    let a3 = xa_asm(a2, label(".Lsha512_blk"), mov_rm(6, 4, 664));
    let a4 = xa_aead_sha512_loadst(xa_asm(xa_aead_sha512_xload(a3, 0), mov_rm(14, 4, 656)), sv, 0);
    let a5 = xa_aead_sha512_rounds(xa_asm(a4, mov_rr(5, 3), xor_rr(5, 1)), 0, sv, 5, 14);
    let a6 = xa_aead_sha512_addback(xa_asm(a5, mov_rm(14, 4, 656)), sv, 0);
    xa_asm(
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
}

/// Emit `rt_sha512_hw_probe(rdi) -> rax`: 3 when AVX is usable, CPUID.7.0:EBX has BMI1 (bit 3) and BMI2 (bit 8) and
/// the environment has no `ALIEN_NO_HW_SHA=1`, else 1 (portable).
// local
fn xa_rt_sha512_probe_onto(acc: Val) -> Val {
    xa_asm(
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
}

/// True when any AEAD runtime entry is present in the shaken runtime routine set `rt-names`.
pub fn xa_rt_aead_needed_p(rt_names: Val) -> Val {
    (
        (!(xa_sb_has_p("rt_b_bytes_aes128_ecb_block", rt_names)).is_none()) ||
        (
            (!(xa_sb_has_p("rt_b_bytes_aes128_gcm_seal", rt_names)).is_none()) ||
            (
                (!(xa_sb_has_p("rt_b_bytes_aes128_gcm_open", rt_names)).is_none()) ||
                (
                    (!(xa_sb_has_p("rt_b_bytes_aes256_gcm_seal", rt_names)).is_none()) ||
                    (
                        (!(xa_sb_has_p("rt_b_bytes_aes256_gcm_open", rt_names)).is_none()) ||
                        (
                            (!(xa_sb_has_p("rt_b_bytes_chacha20_poly1305_seal", rt_names)).is_none()) ||
                            (
                                (!(xa_sb_has_p("rt_b_bytes_chacha20_poly1305_open", rt_names)).is_none()) ||
                                (
                                    (!(xa_sb_has_p("rt_b_bytes_sha512", rt_names)).is_none()) ||
                                    (!(xa_sb_has_p("rt_b_bytes_sha384", rt_names)).is_none())
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Emit all x86-64 hardware AEAD leaves as an xa-asm IR list (constants materialized via instructions).
pub fn xa_rt_aead_x64_ir() -> Val {
    reverse(
        {
            let __th_1 = None;
            let __th_2 = xa_rt_aead_probe_onto(__th_1);
            let __th_3 = xa_rt_aead_ecb_onto(__th_2);
            let __th_4 = xa_rt_aead_gcm128_onto(__th_3);
            let __th_5 = xa_rt_aead_gcm256_onto(__th_4);
            let __th_6 = xa_rt_aead_chacha20_onto(__th_5);
            let __th_7 = xa_rt_sha512_probe_onto(__th_6);
            xa_rt_sha512_blocks_onto(__th_7)
        }
    )
}

