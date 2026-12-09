// [Alien pure view (rust) | 140 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

// local
fn xa_simd_bytes_loop(bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xa_simd_bytes_loop(tail(bs), cons(bytes_byte(head(bs)), acc))
    }
}

// local
fn xa_simd_emit(acc: Val, bs: Val) -> Val {
    xa_asm(acc, ascii(xa_simd_bytes_loop(bs, None)))
}

// local
fn xa_simd_le_loop(v: Val, n: Val, acc: Val) -> Val {
    if (n == 0) {
        reverse(acc)
    } else {
        xa_simd_le_loop((v >> 8), (n - 1), cons((v & 255), acc))
    }
}

// local
fn xa_simd_le(v: Val, n: Val) -> Val {
    xa_simd_le_loop(v, n, None)
}

// local
fn xa_simd_modrm(reg: Val, rm: Val) -> Val {
    (192 + (al_mod(reg, 8) * 8) + al_mod(rm, 8))
}

// local
fn xa_simd_memopn(reg: Val, base: Val, disp: Val, sc: Val) -> Val {
    let r = al_mod(reg, 8);
    let b = al_mod(base, 8);
    let sib = (if (b == 4) { vec![36] } else { None });
    let sd = al_div(disp, sc);
    if ((disp == 0) && (!(b == 5))) {
        cons(((r * 8) + b), sib)
    } else if (((sd * sc) == disp) && (sd >= -128) && (sd <= 127)) {
        cons((64 + (r * 8) + b), append(sib, vec![(sd & 255)]))
    } else {
        cons((128 + (r * 8) + b), append(sib, xa_simd_le(disp, 4)))
    }
}

// local
fn xa_simd_memop(reg: Val, base: Val, disp: Val) -> Val {
    xa_simd_memopn(reg, base, disp, 1)
}

// local
fn xa_simd_rex(reg: Val, rm: Val) -> Val {
    (64 + (if (reg >= 8) { 4 } else { 0 }) + (if (rm >= 8) { 1 } else { 0 }))
}

// local
fn xa_simd_gm(acc: Val, opcs: Val, reg: Val, base: Val, disp: Val, tail_2: Val) -> Val {
    let rx = (72 + (if (reg >= 8) { 4 } else { 0 }) + (if (base >= 8) { 1 } else { 0 }));
    xa_simd_emit(acc, cons(rx, append(opcs, append(xa_simd_memop(reg, base, disp), tail_2))))
}

// local
fn xa_simd_ldq(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_simd_gm(acc, vec![139], r, base, disp, None)
}

// local
fn xa_simd_stq(acc: Val, base: Val, disp: Val, r: Val) -> Val {
    xa_simd_gm(acc, vec![137], r, base, disp, None)
}

// local
fn xa_simd_addq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_simd_gm(acc, vec![3], r, base, disp, None)
}

// local
fn xa_simd_adcq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_simd_gm(acc, vec![19], r, base, disp, None)
}

// local
fn xa_simd_xorq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_simd_gm(acc, vec![51], r, base, disp, None)
}

// local
fn xa_simd_imulq_m(acc: Val, r: Val, base: Val, disp: Val) -> Val {
    xa_simd_gm(acc, vec![15, 175], r, base, disp, None)
}

// local
fn xa_simd_adc_ri8(acc: Val, r: Val, imm: Val) -> Val {
    xa_simd_emit(acc, vec![(72 + (if (r >= 8) { 1 } else { 0 })), 131, (208 + al_mod(r, 8)), (imm & 255)])
}

// local
fn xa_simd_store_u32s(acc: Val, tmp: Val, off: Val, ws: Val) -> Val {
    if ws.is_none() {
        acc
    } else {
        xa_simd_store_u32s(xa_asm(acc, mov_ri(tmp, head(ws)), mov_mr32(4, off, tmp)), tmp, (off + 4), tail(ws))
    }
}

/// EVEX prefix bytes (62 P0 P1 P2, unmasked, no broadcast) for vector length `ll` (0 xmm, 1 ymm, 2 zmm).
// local
fn xa_simd_evp(ll: Val, pp: Val, mm: Val, w: Val, v: Val, reg: Val, rm: Val, mem: Val) -> Val {
    vec![
        98,
        ((if ((reg & 8) == 0) { 128 } else { 0 }) + (if (al_truthy(&(mem)) || (rm < 16)) { 64 } else { 0 }) + (if ((rm & 8) == 0) { 32 } else { 0 }) + (if (reg < 16) { 16 } else { 0 }) + mm),
        ((w * 128) + ((15 - (v & 15)) * 8) + 4 + pp),
        ((ll * 32) + (if (v < 16) { 8 } else { 0 }))
    ]
}

// local
fn xa_simd_ev(acc: Val, ll: Val, pp: Val, mm: Val, w: Val, v: Val, opc: Val, reg: Val, rm: Val, imm: Val) -> Val {
    xa_simd_emit(acc, append(
        xa_simd_evp(ll, pp, mm, w, v, reg, rm, None),
        cons(opc, cons(xa_simd_modrm(reg, rm), (if (imm < 0) { None } else { vec![imm] })))
    ))
}

// local
fn xa_simd_evm(acc: Val, ll: Val, pp: Val, mm: Val, w: Val, v: Val, opc: Val, reg: Val, base: Val, disp: Val, n: Val, imm: Val) -> Val {
    xa_simd_emit(acc, append(
        xa_simd_evp(ll, pp, mm, w, v, reg, base, true),
        cons(opc, append(xa_simd_memopn(reg, base, disp, n), (if (imm < 0) { None } else { vec![imm] })))
    ))
}

/// ZMM (512-bit) EVEX helpers.
// local
fn xa_simd_z3(acc: Val, mm: Val, w: Val, opc: Val, dst: Val, a: Val, b: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 2, 1, mm, w, a, opc, dst, b, imm)
}

// local
fn xa_simd_zld(acc: Val, z: Val, base: Val, disp: Val) -> Val {
    xa_simd_evm(acc, 2, 2, 1, 1, 0, 111, z, base, disp, 64, -1)
}

// local
fn xa_simd_zst(acc: Val, base: Val, disp: Val, z: Val) -> Val {
    xa_simd_evm(acc, 2, 2, 1, 1, 0, 127, z, base, disp, 64, -1)
}

// local
fn xa_simd_zxor(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_z3(acc, 1, 0, 239, dst, a, b, -1)
}

// local
fn xa_simd_zxorm(acc: Val, dst: Val, a: Val, base: Val, disp: Val) -> Val {
    xa_simd_evm(acc, 2, 1, 1, 0, a, 239, dst, base, disp, 64, -1)
}

// local
fn xa_simd_zaddd(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_z3(acc, 1, 0, 254, dst, a, b, -1)
}

// local
fn xa_simd_zprold(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 2, 1, 1, 0, dst, 114, 1, src, imm)
}

// local
fn xa_simd_zpshufd(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 2, 1, 1, 0, 0, 112, dst, src, imm)
}

// local
fn xa_simd_zshuf64(acc: Val, dst: Val, a: Val, b: Val, imm: Val) -> Val {
    xa_simd_z3(acc, 3, 1, 67, dst, a, b, imm)
}

// local
fn xa_simd_zbcast(acc: Val, z: Val, base: Val, disp: Val) -> Val {
    xa_simd_evm(acc, 2, 1, 2, 0, 0, 90, z, base, disp, 16, -1)
}

// local
fn xa_simd_zclmul(acc: Val, dst: Val, a: Val, b: Val, imm: Val) -> Val {
    xa_simd_z3(acc, 3, 0, 68, dst, a, b, imm)
}

// local
fn xa_simd_ztern(acc: Val, dst: Val, a: Val, b: Val, imm: Val) -> Val {
    xa_simd_z3(acc, 3, 1, 37, dst, a, b, imm)
}

// local
fn xa_simd_zslldq(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 2, 1, 1, 0, dst, 115, 7, src, imm)
}

// local
fn xa_simd_zsrldq(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 2, 1, 1, 0, dst, 115, 3, src, imm)
}

// local
fn xa_simd_xxor(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, 0, 1, 1, 0, a, 239, dst, b, -1)
}

// local
fn xa_simd_zaesenc(acc: Val, dst: Val, a: Val, b: Val, last: Val) -> Val {
    xa_simd_z3(acc, 2, 0, (if al_truthy(&(last)) { 221 } else { 220 }), dst, a, b, -1)
}

// local
fn xa_simd_p5_unpckl(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, 2, 1, 1, 1, a, 108, dst, b, -1)
}

// local
fn xa_simd_p5_unpckh(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, 2, 1, 1, 1, a, 109, dst, b, -1)
}

// local
fn xa_simd_p5_mulq(acc: Val, ll: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, a, 244, dst, b, -1)
}

// local
fn xa_simd_p5_addq(acc: Val, ll: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, a, 212, dst, b, -1)
}

// local
fn xa_simd_p5_andq(acc: Val, ll: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, a, 219, dst, b, -1)
}

// local
fn xa_simd_p5_orq(acc: Val, ll: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, a, 235, dst, b, -1)
}

// local
fn xa_simd_p5_srlq(acc: Val, ll: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, dst, 115, 2, src, imm)
}

// local
fn xa_simd_p5_sllq(acc: Val, ll: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, dst, 115, 6, src, imm)
}

// local
fn xa_simd_xld64(acc: Val, x: Val, base: Val, disp: Val) -> Val {
    xa_simd_evm(acc, 0, 2, 1, 1, 0, 111, x, base, disp, 16, -1)
}

// local
fn xa_simd_xst64(acc: Val, base: Val, disp: Val, x: Val) -> Val {
    xa_simd_evm(acc, 0, 2, 1, 1, 0, 127, x, base, disp, 16, -1)
}

/// YMM/XMM EVEX helpers (for 4-word AVX-512VL SHA-512).
// local
fn xa_simd_yld64(acc: Val, y: Val, base: Val, disp: Val) -> Val {
    xa_simd_evm(acc, 1, 2, 1, 1, 0, 111, y, base, disp, 32, -1)
}

// local
fn xa_simd_yst64(acc: Val, base: Val, disp: Val, y: Val) -> Val {
    xa_simd_evm(acc, 1, 2, 1, 1, 0, 127, y, base, disp, 32, -1)
}

// local
fn xa_simd_ypshufb(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, 1, 1, 2, 0, a, 0, dst, b, -1)
}

// local
fn xa_simd_ypaddq(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, 1, 1, 1, 1, a, 212, dst, b, -1)
}

// local
fn xa_simd_ypaddqm(acc: Val, dst: Val, a: Val, base: Val, disp: Val) -> Val {
    xa_simd_evm(acc, 1, 1, 1, 1, a, 212, dst, base, disp, 32, -1)
}

// local
fn xa_simd_xpaddq(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_ev(acc, 0, 1, 1, 1, a, 212, dst, b, -1)
}

// local
fn xa_simd_yprorq(acc: Val, ll: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, dst, 114, 0, src, imm)
}

// local
fn xa_simd_ysrlq(acc: Val, ll: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 1, 1, dst, 115, 2, src, imm)
}

// local
fn xa_simd_ytern(acc: Val, ll: Val, dst: Val, a: Val, b: Val, imm: Val) -> Val {
    xa_simd_ev(acc, ll, 1, 3, 1, a, 37, dst, b, imm)
}

// local
fn xa_simd_yalignq(acc: Val, dst: Val, a: Val, b: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 1, 1, 3, 1, a, 3, dst, b, imm)
}

// local
fn xa_simd_yext128(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 1, 1, 3, 1, 0, 57, src, dst, imm)
}

// local
fn xa_simd_yins128(acc: Val, dst: Val, a: Val, b: Val, imm: Val) -> Val {
    xa_simd_ev(acc, 1, 1, 3, 1, a, 56, dst, b, imm)
}

/// Legacy SSE AES-NI / PCLMULQDQ / BMI1 / BMI2 helpers.
// local
fn xa_simd_sse2(acc: Val, opc2: Val, dst: Val, src: Val) -> Val {
    let rx = xa_simd_rex(dst, src);
    xa_simd_emit(acc, append(
        (if (rx == 64) { vec![102, 15] } else { vec![102, rx, 15] }),
        vec![opc2, xa_simd_modrm(dst, src)]
    ))
}

// local
fn xa_simd_sse38(acc: Val, opc3: Val, dst: Val, src: Val) -> Val {
    let rx = xa_simd_rex(dst, src);
    xa_simd_emit(acc, append(
        (if (rx == 64) { vec![102, 15, 56] } else { vec![102, rx, 15, 56] }),
        vec![opc3, xa_simd_modrm(dst, src)]
    ))
}

// local
fn xa_simd_sse3a(acc: Val, opc3: Val, dst: Val, src: Val, imm: Val) -> Val {
    let rx = xa_simd_rex(dst, src);
    xa_simd_emit(acc, append(
        (if (rx == 64) { vec![102, 15, 58] } else { vec![102, rx, 15, 58] }),
        vec![opc3, xa_simd_modrm(dst, src), imm]
    ))
}

// local
fn xa_simd_aesenc(acc: Val, dst: Val, src: Val) -> Val {
    xa_simd_sse38(acc, 220, dst, src)
}

// local
fn xa_simd_aesenclast(acc: Val, dst: Val, src: Val) -> Val {
    xa_simd_sse38(acc, 221, dst, src)
}

// local
fn xa_simd_aeskeygen(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_sse3a(acc, 223, dst, src, imm)
}

// local
fn xa_simd_pclmul(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_sse3a(acc, 68, dst, src, imm)
}

// local
fn xa_simd_pslldq(acc: Val, dst: Val, imm: Val) -> Val {
    let rx = xa_simd_rex(0, dst);
    xa_simd_emit(acc, append(
        (if (rx == 64) { vec![102, 15] } else { vec![102, rx, 15] }),
        vec![115, xa_simd_modrm(7, dst), imm]
    ))
}

// local
fn xa_simd_pand(acc: Val, dst: Val, src: Val) -> Val {
    xa_simd_sse2(acc, 219, dst, src)
}

// local
fn xa_simd_por(acc: Val, dst: Val, src: Val) -> Val {
    xa_simd_sse2(acc, 235, dst, src)
}

// local
fn xa_simd_punpcklqdq(acc: Val, dst: Val, src: Val) -> Val {
    xa_simd_sse2(acc, 108, dst, src)
}

// local
fn xa_simd_paddd(acc: Val, dst: Val, src: Val) -> Val {
    xa_simd_sse2(acc, 254, dst, src)
}

// local
fn xa_simd_rorx(acc: Val, dst: Val, src: Val, imm: Val) -> Val {
    xa_simd_emit(acc, vec![
        196,
        ((if (dst >= 8) { 0 } else { 128 }) + 64 + (if (src >= 8) { 0 } else { 32 }) + 3),
        251,
        240,
        xa_simd_modrm(dst, src),
        imm
    ])
}

// local
fn xa_simd_andn(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    xa_simd_emit(acc, vec![
        196,
        ((if (dst >= 8) { 0 } else { 128 }) + 64 + (if (b >= 8) { 0 } else { 32 }) + 2),
        (128 + ((15 - a) * 8)),
        242,
        xa_simd_modrm(dst, b)
    ])
}

// local
fn xa_simd_mulx(acc: Val, hi: Val, lo: Val, src: Val) -> Val {
    xa_simd_emit(acc, vec![
        196,
        ((if (hi >= 8) { 0 } else { 128 }) + 64 + (if (src >= 8) { 0 } else { 32 }) + 2),
        (128 + ((15 - lo) * 8) + 3),
        246,
        xa_simd_modrm(hi, src)
    ])
}

// local
fn xa_simd_mulx_m(acc: Val, hi: Val, lo: Val, base: Val, disp: Val) -> Val {
    xa_simd_emit(acc, cons(
        196,
        cons(
            ((if (hi >= 8) { 0 } else { 128 }) + 64 + (if (base >= 8) { 0 } else { 32 }) + 2),
            cons((128 + ((15 - lo) * 8) + 3), cons(246, xa_simd_memop(hi, base, disp)))
        )
    ))
}

// local
fn xa_simd_vzeroall(acc: Val) -> Val {
    xa_simd_emit(acc, vec![197, 252, 119])
}

// local
fn xa_simd_vzeroupper(acc: Val) -> Val {
    xa_simd_emit(acc, vec![197, 248, 119])
}

// local
fn xa_simd_zero_hi_zmms(acc: Val, i: Val, end: Val) -> Val {
    if (i > end) {
        acc
    } else {
        xa_simd_zero_hi_zmms(xa_simd_zxor(acc, i, i, i), (i + 1), end)
    }
}

// local
fn xa_simd_wipe64(acc: Val, off: Val, n: Val) -> Val {
    if (n == 0) {
        acc
    } else {
        xa_simd_wipe64(xa_simd_zst(acc, 4, off, 0), (off + 64), (n - 1))
    }
}

// local
fn xa_simd_wipe16(acc: Val, off: Val, n: Val) -> Val {
    if (n == 0) {
        acc
    } else {
        xa_simd_wipe16(xa_asm(acc, movdqu_mx(4, off, 1)), (off + 16), (n - 1))
    }
}

// local
fn xa_simd_zero_xmms(acc: Val, i: Val) -> Val {
    if (i > 15) {
        acc
    } else {
        xa_simd_zero_xmms(xa_asm(acc, pxor_xx(i, i)), (i + 1))
    }
}

/// Accumulate 5-term Poly1305 dot product into `dst` (clobbers 29).
// local
fn xa_simd_p5_dot(acc: Val, ll: Val, dst: Val, b0: Val, b1: Val, b2: Val, b3: Val, b4: Val) -> Val {
    let a0 = xa_simd_p5_mulq(acc, ll, dst, 0, b0);
    let a1 = xa_simd_p5_addq(xa_simd_p5_mulq(a0, ll, 29, 1, b1), ll, dst, dst, 29);
    let a2 = xa_simd_p5_addq(xa_simd_p5_mulq(a1, ll, 29, 2, b2), ll, dst, dst, 29);
    let a3 = xa_simd_p5_addq(xa_simd_p5_mulq(a2, ll, 29, 3, b3), ll, dst, dst, 29);
    xa_simd_p5_addq(xa_simd_p5_mulq(a3, ll, 29, 4, b4), ll, dst, dst, 29)
}

/// Multiply 5-limb radix-2^26 H (regs 0..4) by R (regs 5..9) and S=5*R[1..4] (regs 10..13), mask 0x3FFFFFF in 14.
/// Works identically at ll=0 (scalar XMM r^k setup) and ll=2 (8-way ZMM bulk). Clobbers 24..29.
// local
fn xa_simd_p5_mul(acc: Val, ll: Val) -> Val {
    let a0 = xa_simd_p5_dot(acc, ll, 24, 5, 13, 12, 11, 10);
    let a1 = xa_simd_p5_dot(a0, ll, 25, 6, 5, 13, 12, 11);
    let a2 = xa_simd_p5_dot(a1, ll, 26, 7, 6, 5, 13, 12);
    let a3 = xa_simd_p5_dot(a2, ll, 27, 8, 7, 6, 5, 13);
    let a4 = xa_simd_p5_dot(a3, ll, 28, 9, 8, 7, 6, 5);
    let a5 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a4, ll, 29, 24, 26), ll, 0, 24, 14), ll, 25, 25, 29);
    let a6 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a5, ll, 29, 25, 26), ll, 1, 25, 14), ll, 26, 26, 29);
    let a7 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a6, ll, 29, 26, 26), ll, 2, 26, 14), ll, 27, 27, 29);
    let a8 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a7, ll, 29, 27, 26), ll, 3, 27, 14), ll, 28, 28, 29);
    let a9 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a8, ll, 29, 28, 26), ll, 4, 28, 14), ll, 0, 0, 29);
    let a10 = xa_simd_p5_addq(xa_simd_p5_sllq(a9, ll, 29, 29, 2), ll, 0, 0, 29);
    xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a10, ll, 29, 0, 26), ll, 0, 0, 14), ll, 1, 1, 29)
}

/// Unpack 8 x 16-byte ciphertext blocks at [rcx + 0..127] (advancing rcx += 128) in lane order (0,4,1,5,2,6,3,7)
/// and add them (+2^128 pad bit in zmm15) into ZMM limbs 0..4 (clobbers 24, 25, 29, 30).
// local
fn xa_simd_p5_addchunk(acc: Val) -> Val {
    let a0 = xa_simd_p5_unpckh(xa_simd_p5_unpckl(xa_simd_zld(xa_simd_zld(acc, 24, 1, 0), 25, 1, 64), 29, 24, 25), 30, 24, 25);
    let a1 = xa_simd_p5_addq(xa_simd_p5_andq(a0, 2, 24, 29, 14), 2, 0, 0, 24);
    let a2 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a1, 2, 24, 29, 26), 2, 24, 24, 14), 2, 1, 1, 24);
    let a3 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_orq(xa_simd_p5_sllq(xa_simd_p5_srlq(a2, 2, 24, 29, 52), 2, 25, 30, 12), 2, 24, 24, 25), 2, 24, 24, 14), 2, 2, 2, 24);
    let a4 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(a3, 2, 24, 30, 14), 2, 24, 24, 14), 2, 3, 3, 24);
    let a5 = xa_simd_p5_addq(xa_simd_p5_orq(xa_simd_p5_srlq(a4, 2, 24, 30, 40), 2, 24, 24, 15), 2, 4, 4, 24);
    xa_asm(a5, add_ri(1, 128))
}

/// Store low 64 bits of xmm(li) (li=0..4) into lane `ln` of R_comb ([rsp+1536+64*li+8*ln]) and 5x into S_comb (li>=1).
// local
fn xa_simd_p5_stlane(acc: Val, li: Val, ln: Val) -> Val {
    if (li > 4) {
        acc
    } else {
        let a0 = xa_asm(
            xa_simd_xst64(acc, 4, 2720, li),
            mov_rm(0, 4, 2720),
            mov_mr(4, (1536 + (64 * li) + (8 * ln)), 0)
        );
        let a1 = if (li > 0) {
            xa_asm(
                a0,
                mov_rr(8, 0),
                shl_ri(8, 2),
                add_rr(8, 0),
                mov_mr(4, (1856 + (64 * (li - 1)) + (8 * ln)), 8)
            )
        } else {
            a0
        };
        xa_simd_p5_stlane(a1, (li + 1), ln)
    }
}

/// Precompute r^1..r^8 into R_comb/S_comb (lanes 7,5,3,1,6,4,2,0 for k=1..8) and broadcast r^8 into R8/S8.
// local
fn xa_simd_p5_pows(acc: Val, lanes: Val) -> Val {
    let ln = head(lanes);
    let a0 = xa_simd_p5_stlane(acc, 0, ln);
    if tail(lanes).is_none() {
        let b0 = xa_simd_p5_bcast_r8(a0, 0);
        let b1 = xa_simd_p5_bcast_s8(b0, 1);
        b1
    } else {
        xa_simd_p5_pows(xa_simd_p5_mul(a0, 0), tail(lanes))
    }
}

// local
fn xa_simd_p5_bcast_r8(acc: Val, li: Val) -> Val {
    if (li > 4) {
        acc
    } else {
        let a0 = xa_asm(xa_simd_xst64(acc, 4, 2720, li), mov_rm(0, 4, 2720), mov_mr(4, 2728, 0));
        let a1 = xa_simd_zst(xa_simd_zbcast(a0, 24, 4, 2720), 4, (2112 + (64 * li)), 24);
        xa_simd_p5_bcast_r8(a1, (li + 1))
    }
}

// local
fn xa_simd_p5_bcast_s8(acc: Val, li: Val) -> Val {
    if (li > 4) {
        acc
    } else {
        let a0 = xa_asm(
            xa_simd_xst64(acc, 4, 2720, li),
            mov_rm(0, 4, 2720),
            mov_rr(8, 0),
            shl_ri(8, 2),
            add_rr(8, 0),
            mov_mr(4, 2720, 8),
            mov_mr(4, 2728, 8)
        );
        let a1 = xa_simd_zst(xa_simd_zbcast(a0, 24, 4, 2720), 4, (2432 + (64 * (li - 1))), 24);
        xa_simd_p5_bcast_s8(a1, (li + 1))
    }
}

/// Initialize 8-way Poly1305 tables (R_comb, S_comb, R8, S8) + constants M26/PAD24, unpack scalar h_aad into H lane 0.
// local
fn xa_simd_p5_init(acc: Val) -> Val {
    let a0 = xa_simd_xld64(xa_asm(
        acc,
        mov_ri(10, 67108863),
        mov_rr(0, 11),
        and_rr(0, 10),
        mov_mr(4, 1168, 0),
        mov_rr(0, 11),
        shr_ri(0, 26),
        and_rr(0, 10),
        mov_mr(4, 1176, 0),
        mov_rm(8, 4, 1064),
        mov_rr(0, 11),
        shr_ri(0, 52),
        mov_rr(9, 8),
        shl_ri(9, 12),
        or_rr(0, 9),
        and_rr(0, 10),
        mov_mr(4, 1184, 0),
        mov_rr(0, 8),
        shr_ri(0, 14),
        and_rr(0, 10),
        mov_mr(4, 1192, 0),
        mov_rr(0, 8),
        shr_ri(0, 40),
        mov_mr(4, 1200, 0),
        mov_mr(4, 2688, 10),
        mov_mr(4, 2696, 10),
        mov_ri(0, 16777216),
        mov_mr(4, 2704, 0),
        mov_mr(4, 2712, 0)
    ), 14, 4, 2688);
    let a1 = xa_simd_p5_ld_r1(a0, 0);
    let a2 = xa_simd_p5_pows(a1, vec![7, 5, 3, 1, 6, 4, 2, 0]);
    let a3 = xa_simd_wipe64(xa_simd_zxor(a2, 0, 0, 0), 1216, 5);
    let a4 = xa_asm(
        a3,
        mov_ri(10, 67108863),
        mov_rr(0, 14),
        and_rr(0, 10),
        mov_mr(4, 1216, 0),
        mov_rr(0, 14),
        shr_ri(0, 26),
        and_rr(0, 10),
        mov_mr(4, 1280, 0),
        mov_rr(0, 14),
        shr_ri(0, 52),
        mov_rr(9, 3),
        shl_ri(9, 12),
        or_rr(0, 9),
        and_rr(0, 10),
        mov_mr(4, 1344, 0),
        mov_rr(0, 3),
        shr_ri(0, 14),
        and_rr(0, 10),
        mov_mr(4, 1408, 0),
        mov_rr(0, 3),
        shr_ri(0, 40),
        mov_rr(9, 5),
        shl_ri(9, 24),
        or_rr(0, 9),
        mov_mr(4, 1472, 0)
    );
    a4
}

// local
fn xa_simd_p5_ld_r1(acc: Val, li: Val) -> Val {
    if (li > 4) {
        acc
    } else {
        let a0 = xa_simd_xld64(xa_simd_xld64(xa_asm(acc, mov_rm(0, 4, (1168 + (8 * li))), mov_mr(4, 2720, 0), xor_rr(8, 8), mov_mr(4, 2728, 8)), li, 4, 2720), (li + 5), 4, 2720);
        let a1 = if (li > 0) {
            xa_simd_p5_addq(xa_simd_p5_sllq(a0, 0, (li + 9), li, 2), 0, (li + 9), (li + 9), li)
        } else {
            a0
        };
        xa_simd_p5_ld_r1(a1, (li + 1))
    }
}

/// Load ZMM Poly1305 state (H in 0..4, R in 5..9, S in 10..13, M26 in 14, PAD24 in 15) from stack offsets `roff`/`soff`.
// local
fn xa_simd_p5_load_state(acc: Val, roff: Val, soff: Val) -> Val {
    let a0 = xa_simd_zld(xa_simd_zld(xa_simd_zld(xa_simd_zld(xa_simd_zld(acc, 0, 4, 1216), 1, 4, 1280), 2, 4, 1344), 3, 4, 1408), 4, 4, 1472);
    let a1 = xa_simd_zld(xa_simd_zld(xa_simd_zld(xa_simd_zld(xa_simd_zld(a0, 5, 4, roff), 6, 4, (roff + 64)), 7, 4, (roff + 128)), 8, 4, (roff + 192)), 9, 4, (roff + 256));
    let a2 = xa_simd_zld(xa_simd_zld(xa_simd_zld(xa_simd_zld(a1, 10, 4, soff), 11, 4, (soff + 64)), 12, 4, (soff + 128)), 13, 4, (soff + 192));
    xa_simd_zbcast(xa_simd_zbcast(a2, 14, 4, 2688), 15, 4, 2704)
}

// local
fn xa_simd_p5_store_h(acc: Val) -> Val {
    xa_simd_zst(xa_simd_zst(xa_simd_zst(xa_simd_zst(xa_simd_zst(acc, 4, 1216, 0), 4, 1280, 1), 4, 1344, 2), 4, 1408, 3), 4, 1472, 4)
}

/// Run `cnt` iterations of `H = mul5(H, R8) + chunk` (each chunk = 128 B).
// local
fn xa_simd_p5_steps(acc: Val, cnt: Val) -> Val {
    if (cnt == 0) {
        acc
    } else {
        xa_simd_p5_steps(xa_simd_p5_addchunk(xa_simd_p5_mul(acc, 2)), (cnt - 1))
    }
}

/// Horizontally sum all 8 qwords of zmm(li) (li=0..4) and store low 64 bits to [rsp + 1168 + 8*li] (uses 24).
// local
fn xa_simd_p5_hsum(acc: Val, li: Val) -> Val {
    if (li > 4) {
        acc
    } else {
        let a0 = xa_simd_p5_addq(xa_simd_zshuf64(acc, 24, li, li, 238), 2, li, li, 24);
        let a1 = xa_simd_p5_addq(xa_simd_zshuf64(a0, 24, li, li, 85), 2, li, li, 24);
        let a2 = xa_simd_p5_addq(xa_simd_zpshufd(a1, 24, li, 78), 2, li, li, 24);
        let a3 = xa_asm(xa_simd_xst64(a2, 4, 2720, li), mov_rm(0, 4, 2720), mov_mr(4, (1168 + (8 * li)), 0));
        xa_simd_p5_hsum(a3, (li + 1))
    }
}

/// Finalize 8-way ZMM Poly1305: multiply H by R_comb, horizontal sum, carry-propagate 5 limbs -> scalar (r14, rbx=3, rbp=5).
// local
fn xa_simd_p5_finish(acc: Val) -> Val {
    let a0 = xa_simd_p5_hsum(xa_simd_p5_mul(xa_simd_p5_load_state(acc, 1536, 1856), 2), 0);
    xa_asm(
        a0,
        mov_rm(8, 4, 1168),
        mov_rm(9, 4, 1176),
        mov_rm(10, 4, 1184),
        mov_rm(2, 4, 1192),
        mov_rm(0, 4, 1200),
        mov_ri(14, 67108863),
        mov_rr(3, 8),
        shr_ri(3, 26),
        and_rr(8, 14),
        add_rr(9, 3),
        mov_rr(3, 9),
        shr_ri(3, 26),
        and_rr(9, 14),
        add_rr(10, 3),
        mov_rr(3, 10),
        shr_ri(3, 26),
        and_rr(10, 14),
        add_rr(2, 3),
        mov_rr(3, 2),
        shr_ri(3, 26),
        and_rr(2, 14),
        add_rr(0, 3),
        mov_rr(3, 0),
        shr_ri(3, 26),
        and_rr(0, 14),
        add_rr(8, 3),
        shl_ri(3, 2),
        add_rr(8, 3),
        mov_rr(3, 8),
        shr_ri(3, 26),
        and_rr(8, 14),
        add_rr(9, 3),
        mov_rr(3, 9),
        shr_ri(3, 26),
        and_rr(9, 14),
        add_rr(10, 3),
        mov_rr(3, 10),
        shr_ri(3, 26),
        and_rr(10, 14),
        add_rr(2, 3),
        mov_rr(3, 2),
        shr_ri(3, 26),
        and_rr(2, 14),
        add_rr(0, 3),
        mov_rr(14, 9),
        shl_ri(14, 26),
        or_rr(14, 8),
        mov_rr(3, 10),
        shl_ri(3, 52),
        or_rr(14, 3),
        mov_rr(3, 10),
        shr_ri(3, 12),
        shl_ri(2, 14),
        or_rr(3, 2),
        mov_rr(5, 0),
        shl_ri(5, 40),
        or_rr(3, 5),
        mov_rr(5, 0),
        shr_ri(5, 24)
    )
}

// local
fn xa_simd_poly_blk(acc: Val, base: Val, disp: Val) -> Val {
    let a0 = xa_simd_adc_ri8(xa_simd_adcq_m(xa_simd_addq_m(acc, 14, base, disp), 3, base, (disp + 8)), 5, 1);
    let a1 = xa_simd_mulx_m(xa_simd_mulx(xa_asm(a0, mov_rr(2, 14)), 8, 14, 11), 10, 9, 4, 1064);
    let a2 = xa_simd_mulx_m(xa_asm(a1, mov_rr(2, 3)), 3, 0, 4, 1072);
    let a3 = xa_asm(xa_simd_mulx(xa_asm(a2, add_rr(14, 0), adc_rr(8, 3)), 3, 0, 11), add_rr(9, 0), adc_rr(10, 3));
    let a4 = xa_simd_adc_ri8(xa_asm(xa_simd_imulq_m(xa_asm(a3, mov_rr(3, 5)), 3, 4, 1072), add_rr(9, 3), mov_rr(3, 8)), 10, 0);
    xa_simd_adc_ri8(xa_simd_adc_ri8(xa_asm(
        a4,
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

// local
fn xa_simd_poly_buf(acc: Val, p: Val) -> Val {
    let a0 = xa_asm(acc, label(concat(p, "_16")), cmp_ri(6, 16), jcc("b", concat(p, "_rem")));
    let a1 = xa_asm(
        xa_simd_poly_blk(a0, 1, 0),
        add_ri(1, 16),
        sub_ri(6, 16),
        jmp(concat(p, "_16")),
        label(concat(p, "_rem")),
        cmp_ri(6, 0),
        jcc("e", concat(p, "_done")),
        xor_rr(0, 0)
    );
    let a2 = xa_asm(
        xa_simd_stq(xa_simd_stq(a1, 4, 1024, 0), 4, 1032, 0),
        xor_rr(7, 7),
        label(concat(p, "_cp")),
        movzx_rm8(0, 1, 0),
        mov_rr(8, 4),
        add_ri(8, 1024),
        add_rr(8, 7),
        mov_mr8(8, 0, 0),
        add_ri(1, 1),
        add_ri(7, 1),
        cmp_rr(7, 6),
        jcc("b", concat(p, "_cp"))
    );
    xa_asm(xa_simd_poly_blk(a2, 4, 1024), label(concat(p, "_done")))
}

// local
fn xa_simd_cc16_ad(acc: Val, rot: Val) -> Val {
    let a0 = xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(acc, 0, 0, 1), 4, 4, 5), 8, 8, 9), 12, 12, 13);
    let a1 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(a0, 3, 3, 0), 7, 7, 4), 11, 11, 8), 15, 15, 12);
    xa_simd_zprold(xa_simd_zprold(xa_simd_zprold(xa_simd_zprold(a1, 3, 3, rot), 7, 7, rot), 11, 11, rot), 15, 15, rot)
}

// local
fn xa_simd_cc16_cb(acc: Val, rot: Val) -> Val {
    let a0 = xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(acc, 2, 2, 3), 6, 6, 7), 10, 10, 11), 14, 14, 15);
    let a1 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(a0, 1, 1, 2), 5, 5, 6), 9, 9, 10), 13, 13, 14);
    xa_simd_zprold(xa_simd_zprold(xa_simd_zprold(xa_simd_zprold(a1, 1, 1, rot), 5, 5, rot), 9, 9, rot), 13, 13, rot)
}

// local
fn xa_simd_cc16_shuf(acc: Val, ib: Val, ic: Val, id: Val) -> Val {
    let a0 = xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(acc, 1, 1, ib), 5, 5, ib), 9, 9, ib), 13, 13, ib);
    let a1 = xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(a0, 2, 2, ic), 6, 6, ic), 10, 10, ic), 14, 14, ic);
    xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(a1, 3, 3, id), 7, 7, id), 11, 11, id), 15, 15, id)
}

/// Pure 16-block ZMM ChaCha20 double round (full 4-IPC vector speed, zero scalar stalls).
// local
fn xa_simd_cc16_dround(acc: Val) -> Val {
    let a0 = xa_simd_cc16_cb(xa_simd_cc16_ad(acc, 16), 12);
    let a1 = xa_simd_cc16_cb(xa_simd_cc16_ad(a0, 8), 7);
    let a2 = xa_simd_cc16_cb(xa_simd_cc16_ad(xa_simd_cc16_shuf(a1, 57, 78, 147), 16), 12);
    let a3 = xa_simd_cc16_cb(xa_simd_cc16_ad(a2, 8), 7);
    xa_simd_cc16_shuf(a3, 147, 78, 57)
}

/// Feed-forward + 4x4 128-bit transpose of group `g` (4 blocks = 256 B) using zmm24..27; XOR into [rdi] or store tail.
// local
fn xa_simd_cc16_out(acc: Val, g: Val, ks: Val) -> Val {
    let a = (4 * g);
    let b = (a + 1);
    let c = (a + 2);
    let d = (a + 3);
    let off = (256 * g);
    let a0 = xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(acc, a, a, 16), b, b, 17), c, c, 18), d, d, (19 + g));
    let a1 = xa_simd_zshuf64(xa_simd_zshuf64(xa_simd_zshuf64(xa_simd_zshuf64(a0, 24, a, b, 68), 25, a, b, 238), 26, c, d, 68), 27, c, d, 238);
    let a2 = xa_simd_zshuf64(xa_simd_zshuf64(xa_simd_zshuf64(xa_simd_zshuf64(a1, a, 24, 26, 136), b, 24, 26, 221), c, 25, 27, 136), d, 25, 27, 221);
    if al_truthy(&(ks)) {
        xa_simd_zst(xa_simd_zst(xa_simd_zst(xa_simd_zst(a2, 4, off, a), 4, (off + 64), b), 4, (off + 128), c), 4, (off + 192), d)
    } else {
        let x0 = xa_simd_zst(xa_simd_zxorm(a2, a, a, 6, off), 7, off, a);
        let x1 = xa_simd_zst(xa_simd_zxorm(x0, b, b, 6, (off + 64)), 7, (off + 64), b);
        let x2 = xa_simd_zst(xa_simd_zxorm(x1, c, c, 6, (off + 128)), 7, (off + 128), c);
        xa_simd_zst(xa_simd_zxorm(x2, d, d, 6, (off + 192)), 7, (off + 192), d)
    }
}

/// Load 16 blocks from zmm16..22, run 10 double rounds, output, step zmm19..22 += zmm23.
// local
fn xa_simd_cc16_batch(acc: Val, p: Val, ks: Val) -> Val {
    let a0 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(acc, 27, 27, 27), 0, 16, 27), 1, 17, 27), 2, 18, 27), 3, 19, 27);
    let a1 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(a0, 4, 16, 27), 5, 17, 27), 6, 18, 27), 7, 20, 27);
    let a2 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(a1, 8, 16, 27), 9, 17, 27), 10, 18, 27), 11, 21, 27);
    let a3 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(a2, 12, 16, 27), 13, 17, 27), 14, 18, 27), 15, 22, 27);
    let a4 = xa_simd_cc16_dround(xa_asm(xa_simd_stq(xa_asm(a3, mov_ri(0, 10)), 4, 1088, 0), label(concat(p, "_r"))));
    let a5 = xa_simd_stq(xa_asm(xa_simd_ldq(a4, 0, 4, 1088), sub_ri(0, 1)), 4, 1088, 0);
    let a6 = xa_asm(a5, jcc("ne", concat(p, "_r")));
    let a8 = xa_simd_cc16_out(xa_simd_cc16_out(xa_simd_cc16_out(xa_simd_cc16_out(a6, 0, ks), 1, ks), 2, ks), 3, ks);
    xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(a8, 19, 19, 23), 20, 20, 23), 21, 21, 23), 22, 22, 23)
}

// local
fn xa_simd_cc16_setup(acc: Val) -> Val {
    let a0 = xa_simd_stq(xa_asm(acc, label("rt_aead_chacha20_avx512"), push(3), push(5), push(14), sub_ri(4, 2752)), 4, 1056, 7);
    let a1 = xa_simd_zbcast(xa_simd_store_u32s(a0, 0, 1104, vec![1634760805, 857760878, 2036477234, 1797285236]), 16, 4, 1104);
    let a2 = xa_simd_zbcast(xa_simd_zbcast(xa_simd_ldq(a1, 0, 7, 0), 17, 0, 0), 18, 0, 16);
    let a3 = xa_asm(
        xa_simd_ldq(a2, 6, 7, 8),
        mov_ri(0, 1),
        mov_mr32(4, 1024, 0),
        mov_rm32(0, 6, 0),
        mov_mr32(4, 1028, 0),
        mov_rm32(0, 6, 4),
        mov_mr32(4, 1032, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 1036, 0)
    );
    let a4 = xa_simd_zld(xa_simd_store_u32s(xa_simd_zbcast(a3, 19, 4, 1024), 0, 1104, vec![0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0]), 24, 4, 1104);
    let a5 = xa_simd_zbcast(xa_simd_store_u32s(xa_simd_zaddd(a4, 19, 19, 24), 0, 1104, vec![4, 0, 0, 0]), 24, 4, 1104);
    let a6 = xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(a5, 20, 19, 24), 21, 20, 24), 22, 21, 24);
    let a7 = xa_simd_zxor(xa_simd_zbcast(xa_simd_store_u32s(a6, 0, 1104, vec![16, 0, 0, 0]), 23, 4, 1104), 27, 27, 27);
    let a8 = xa_simd_ldq(xa_simd_ldq(a7, 0, 7, 72), 11, 0, 0);
    let a9 = xa_simd_ldq(xa_asm(a8, mov_ri(8, 1152921487695413247), and_rr(11, 8)), 9, 0, 8);
    let a10 = xa_simd_stq(xa_asm(a9, mov_ri(8, 1152921487695413244), and_rr(9, 8)), 4, 1064, 9);
    let a11 = xa_simd_stq(xa_asm(a10, mov_rr(10, 9), shr_ri(10, 2), add_rr(10, 9)), 4, 1072, 10);
    let a12 = xa_simd_stq(xa_simd_ldq(xa_simd_stq(xa_simd_ldq(a11, 8, 0, 16), 4, 1040, 8), 8, 0, 24), 4, 1048, 8);
    xa_asm(a12, xor_rr(14, 14), xor_rr(3, 3), xor_rr(5, 5))
}

// local
fn xa_simd_cc16_adv(acc: Val) -> Val {
    xa_simd_stq(xa_asm(xa_simd_ldq(xa_asm(acc, add_ri(6, 1024), add_ri(7, 1024)), 0, 4, 1080), sub_ri(0, 1024)), 4, 1080, 0)
}

// local
fn xa_simd_cc16_body(acc: Val) -> Val {
    let a0 = xa_simd_ldq(xa_simd_ldq(acc, 1, 7, 16), 6, 7, 24);
    let a1 = xa_simd_ldq(xa_simd_poly_buf(a0, ".Lcz16_aad"), 0, 4, 1056);
    let a2 = xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a1, 6, 0, 32), 7, 0, 48), 8, 0, 40);
    let a3 = xa_simd_stq(xa_asm(
        xa_simd_ldq(xa_asm(xa_simd_stq(a2, 4, 1080, 8), mov_rr(1, 7)), 8, 0, 64),
        test_rr(8, 8),
        cmovcc("ne", 1, 6)
    ), 4, 1096, 1);
    let a4 = xa_asm(xa_simd_ldq(a3, 0, 4, 1080), cmp_ri(0, 1024), jcc("b", ".Lcz16_tail"));
    let a5 = xa_simd_p5_store_h(xa_simd_p5_steps(xa_simd_p5_addchunk(xa_simd_p5_load_state(xa_simd_p5_init(xa_simd_cc16_adv(xa_simd_cc16_batch(a4, ".Lcz16_b0", None))), 2112, 2432)), 7));
    let a6 = xa_asm(
        xa_simd_ldq(xa_asm(a5, label(".Lcz16_lp")), 0, 4, 1080),
        cmp_ri(0, 1024),
        jcc("b", ".Lcz16_pfin")
    );
    let a7 = xa_asm(
        xa_simd_p5_store_h(xa_simd_p5_steps(xa_simd_p5_load_state(xa_simd_cc16_adv(xa_simd_cc16_batch(a6, ".Lcz16_b1", None)), 2112, 2432), 8)),
        jmp(".Lcz16_lp")
    );
    let a7b = xa_simd_p5_finish(xa_asm(a7, label(".Lcz16_pfin")));
    let a8 = xa_asm(
        xa_simd_ldq(xa_asm(a7b, label(".Lcz16_tail")), 0, 4, 1080),
        cmp_ri(0, 0),
        jcc("e", ".Lcz16_hr")
    );
    let a9 = xa_asm(
        xa_simd_ldq(xa_simd_cc16_batch(a8, ".Lcz16_bt", true), 0, 4, 1080),
        mov_rr(9, 4),
        label(".Lcz16_t8"),
        cmp_ri(0, 8),
        jcc("b", ".Lcz16_t1"),
        mov_rm(10, 6, 0)
    );
    let a10 = xa_asm(
        xa_simd_xorq_m(a9, 10, 9, 0),
        mov_mr(7, 0, 10),
        add_ri(6, 8),
        add_ri(7, 8),
        add_ri(9, 8),
        sub_ri(0, 8),
        jmp(".Lcz16_t8"),
        label(".Lcz16_t1"),
        cmp_ri(0, 0),
        jcc("e", ".Lcz16_hr"),
        label(".Lcz16_t1l"),
        movzx_rm8(10, 6, 0),
        movzx_rm8(2, 9, 0),
        xor_rr(10, 2),
        mov_mr8(7, 0, 10),
        add_ri(6, 1),
        add_ri(7, 1),
        add_ri(9, 1),
        sub_ri(0, 1),
        jcc("ne", ".Lcz16_t1l"),
        label(".Lcz16_hr")
    );
    let a11 = xa_simd_ldq(xa_simd_addq_m(xa_simd_ldq(xa_simd_ldq(a10, 0, 4, 1056), 6, 0, 40), 6, 4, 1096), 0, 4, 1056);
    let a12 = xa_simd_poly_buf(xa_asm(a11, sub_rr(6, 1)), ".Lcz16_ct");
    let a13 = xa_simd_ldq(xa_simd_stq(xa_simd_ldq(xa_simd_ldq(a12, 0, 4, 1056), 8, 0, 24), 4, 1024, 8), 8, 0, 40);
    xa_simd_poly_blk(xa_simd_stq(a13, 4, 1032, 8), 4, 1024)
}

// local
fn xa_rt_aead_chacha20_avx512_onto(acc: Val) -> Val {
    let a0 = xa_simd_cc16_body(xa_simd_cc16_setup(acc));
    let a1 = xa_simd_adc_ri8(xa_asm(a0, mov_rr(8, 14), add_ri(8, 5), mov_rr(9, 3)), 9, 0);
    let a2 = xa_asm(xa_simd_adc_ri8(a1, 5, 0), shr_ri(5, 2), cmovcc("ne", 14, 8), cmovcc("ne", 3, 9));
    let a3 = xa_simd_adcq_m(xa_simd_addq_m(a2, 14, 4, 1040), 3, 4, 1048);
    let a4 = xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a3, 0, 4, 1056), 2, 0, 56), 8, 0, 64);
    let a5 = xa_asm(
        xa_simd_stq(xa_simd_stq(xa_asm(a4, test_rr(8, 8), jcc("ne", ".Lcz16_chk")), 2, 0, 14), 2, 8, 3),
        mov_ri(8, 1),
        jmp(".Lcz16_ex"),
        label(".Lcz16_chk")
    );
    let a6 = xa_asm(
        xa_simd_xorq_m(xa_simd_xorq_m(a5, 14, 2, 0), 3, 2, 8),
        mov_ri(8, 1),
        or_rr(14, 3),
        jcc("e", ".Lcz16_ex")
    );
    let a7 = xa_asm(xa_simd_ldq(xa_simd_ldq(a6, 1, 0, 40), 7, 0, 48), xor_rr(0, 0));
    let a8 = xa_simd_wipe64(xa_simd_zxor(xa_asm(xa_simd_emit(a7, vec![243, 170]), xor_rr(8, 8), label(".Lcz16_ex")), 0, 0, 0), 0, 43);
    let a9 = xa_simd_zero_hi_zmms(xa_simd_vzeroall(a8), 16, 30);
    xa_asm(
        a9,
        mov_rr(0, 8),
        xor_rr(11, 11),
        xor_rr(10, 10),
        xor_rr(9, 9),
        xor_rr(8, 8),
        xor_rr(2, 2),
        xor_rr(1, 1),
        xor_rr(6, 6),
        xor_rr(7, 7),
        add_ri(4, 2752),
        pop(14),
        pop(5),
        pop(3),
        ret()
    )
}

// local
fn xa_simd_sha512_load(acc: Val, i: Val) -> Val {
    if (i > 3) {
        acc
    } else {
        let off = (32 * i);
        let a0 = xa_simd_ypshufb(xa_simd_yld64(acc, i, 6, off), i, i, 15);
        let a1 = xa_simd_yst64(xa_simd_ypaddqm(a0, 4, i, 15, off), 4, off, 4);
        xa_simd_sha512_load(a1, (i + 1))
    }
}

/// Emit 4-word schedule step `s` (0..15) for words 4s+16..4s+19 into ring ymm(s mod 4), storing W+K at [rsp+128+32s].
// local
fn xa_simd_sha512_sched4(acc: Val, s: Val) -> Val {
    let y0 = al_mod(s, 4);
    let y1 = al_mod((s + 1), 4);
    let y2 = al_mod((s + 2), 4);
    let y3 = al_mod((s + 3), 4);
    let off = (128 + (32 * s));
    let a0 = xa_simd_yalignq(xa_simd_yalignq(acc, 4, y1, y0, 1), 5, y3, y2, 1);
    let a1 = xa_simd_ytern(xa_simd_ysrlq(xa_simd_yprorq(xa_simd_yprorq(a0, 1, 6, 4, 1), 1, 7, 4, 8), 1, 8, 4, 7), 1, 6, 7, 8, 150);
    let a2 = xa_simd_ypaddq(xa_simd_ypaddq(a1, y0, y0, 5), y0, y0, 6);
    let a3 = xa_simd_yext128(a2, 4, y3, 1);
    let a4 = xa_simd_xpaddq(xa_simd_ytern(xa_simd_ysrlq(xa_simd_yprorq(xa_simd_yprorq(a3, 0, 6, 4, 19), 0, 7, 4, 61), 0, 8, 4, 6), 0, 6, 7, 8, 150), 6, 6, y0);
    let a5 = xa_simd_yext128(xa_simd_ytern(xa_simd_ysrlq(xa_simd_yprorq(xa_simd_yprorq(a4, 0, 7, 6, 19), 0, 8, 6, 61), 0, 9, 6, 6), 0, 7, 8, 9, 150), 5, y0, 1);
    let a6 = xa_simd_yins128(xa_simd_xpaddq(a5, 7, 7, 5), y0, 6, 7, 1);
    xa_simd_yst64(xa_simd_ypaddqm(a6, 4, y0, 15, off), 4, off, 4)
}

/// Critical-path-minimal SHA-512 round: Ch(e,f,g) = ((f^g)&e)^g and T2 = Sigma0(a) + Maj(a,b,c) run in parallel
/// with Sigma1(e) so both e->new_e and a->new_a take only 5 cycles instead of 8.
// local
fn xa_simd_sha512_rnd(acc: Val, t: Val, sv: Val, bc: Val, ab: Val) -> Val {
    let a = nth(0, sv);
    let b = nth(1, sv);
    let c = nth(2, sv);
    let d = nth(3, sv);
    let e = nth(4, sv);
    let f = nth(5, sv);
    let g = nth(6, sv);
    let h = nth(7, sv);
    let a0 = xa_asm(xa_simd_addq_m(acc, h, 4, (8 * t)), mov_rr(ab, f), xor_rr(ab, g));
    let a1 = xa_simd_rorx(xa_simd_rorx(a0, 10, e, 14), 11, e, 18);
    let a2 = xa_asm(a1, and_rr(ab, e), xor_rr(10, 11));
    let a3 = xa_asm(
        xa_simd_rorx(a2, 11, e, 41),
        xor_rr(ab, g),
        xor_rr(10, 11),
        add_rr(h, ab),
        add_rr(h, 10),
        add_rr(d, h)
    );
    let a4 = xa_simd_rorx(xa_simd_rorx(a3, 10, a, 28), 11, a, 34);
    let a5 = xa_asm(a4, mov_rr(ab, a), xor_rr(ab, b), xor_rr(10, 11));
    let a6 = xa_asm(
        xa_simd_rorx(a5, 11, a, 39),
        and_rr(bc, ab),
        xor_rr(10, 11),
        xor_rr(bc, b),
        add_rr(10, bc),
        add_rr(h, 10)
    );
    a6
}

// local
fn xa_simd_sha512_rot(sv: Val) -> Val {
    vec![nth(7, sv), nth(0, sv), nth(1, sv), nth(2, sv), nth(3, sv), nth(4, sv), nth(5, sv), nth(6, sv)]
}

// local
fn xa_simd_push_n(acc: Val, xs: Val, n: Val) -> Val {
    if ((n == 0) || xs.is_none()) {
        cons(acc, xs)
    } else {
        xa_simd_push_n(cons(head(xs), acc), tail(xs), (n - 1))
    }
}

// local
fn xa_simd_interleave(acc: Val, r: Val, v: Val) -> Val {
    if (r.is_none() && v.is_none()) {
        acc
    } else {
        let pr = xa_simd_push_n(acc, r, 3);
        let pv = xa_simd_push_n(head(pr), v, 1);
        xa_simd_interleave(head(pv), tail(pr), tail(pv))
    }
}

// local
fn xa_simd_sha512_rounds(acc: Val, t: Val, sv: Val, bc: Val, ab: Val) -> Val {
    if (t > 79) {
        acc
    } else {
        let sv1 = xa_simd_sha512_rot(sv);
        let sv2 = xa_simd_sha512_rot(sv1);
        let sv3 = xa_simd_sha512_rot(sv2);
        let sv4 = xa_simd_sha512_rot(sv3);
        let r = reverse(xa_simd_sha512_rnd(xa_simd_sha512_rnd(xa_simd_sha512_rnd(xa_simd_sha512_rnd(None, t, sv, bc, ab), (t + 1), sv1, ab, bc), (t + 2), sv2, bc, ab), (t + 3), sv3, ab, bc));
        let v = (if (t < 64) { reverse(xa_simd_sha512_sched4(None, al_div(t, 4))) } else { None });
        xa_simd_sha512_rounds(xa_simd_interleave(acc, r, v), (t + 4), sv4, bc, ab)
    }
}

// local
fn xa_simd_sha512_loadst(acc: Val, regs: Val, i: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_simd_sha512_loadst(xa_simd_ldq(acc, head(regs), 14, (8 * i)), tail(regs), (i + 1))
    }
}

// local
fn xa_simd_sha512_addback(acc: Val, regs: Val, i: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_simd_sha512_addback(xa_simd_gm(acc, vec![1], head(regs), 14, (8 * i), None), tail(regs), (i + 1))
    }
}

// local
fn xa_simd_wipe32(acc: Val, off: Val, n: Val) -> Val {
    if (n == 0) {
        acc
    } else {
        xa_simd_wipe32(xa_simd_yst64(acc, 4, off, 0), (off + 32), (n - 1))
    }
}

// local
fn xa_rt_sha512_avx512_onto(acc: Val) -> Val {
    let sv = vec![0, 3, 1, 2, 6, 7, 8, 9];
    let a0 = xa_asm(
        acc,
        label("rt_sha512_blocks_avx512"),
        push(3),
        push(5),
        push(14),
        push(15),
        sub_ri(4, 712),
        mov_rr(15, 1)
    );
    let a1 = xa_simd_stq(xa_simd_stq(xa_simd_stq(a0, 4, 672, 7), 4, 680, 6), 4, 688, 2);
    let a2 = xa_simd_yld64(xa_simd_store_u32s(a1, 0, 640, vec![67438087, 66051, 202182159, 134810123, 67438087, 66051, 202182159, 134810123]), 15, 4, 640);
    let a3 = xa_asm(a2, label(".Lsha512z_blk"), mov_rm(6, 4, 680));
    let a4 = xa_simd_sha512_loadst(xa_asm(xa_simd_sha512_load(a3, 0), mov_rm(14, 4, 672)), sv, 0);
    let a5 = xa_simd_sha512_rounds(xa_asm(a4, mov_rr(5, 3), xor_rr(5, 1)), 0, sv, 5, 14);
    let a6 = xa_simd_sha512_addback(xa_asm(a5, mov_rm(14, 4, 672)), sv, 0);
    let a7 = xa_asm(
        a6,
        mov_rm(0, 4, 680),
        add_ri(0, 128),
        mov_mr(4, 680, 0),
        mov_rm(0, 4, 688),
        sub_ri(0, 1),
        mov_mr(4, 688, 0),
        jcc("ne", ".Lsha512z_blk"),
        vpxor_yyy(0, 0, 0)
    );
    xa_asm(
        xa_simd_vzeroall(xa_simd_wipe32(a7, 0, 22)),
        xor_rr(10, 10),
        xor_rr(11, 11),
        xor_rr(9, 9),
        xor_rr(8, 8),
        xor_rr(7, 7),
        xor_rr(6, 6),
        xor_rr(2, 2),
        xor_rr(1, 1),
        mov_ri(0, 1),
        add_ri(4, 712),
        pop(15),
        pop(14),
        pop(5),
        pop(3),
        ret()
    )
}

// local
fn xa_simd_rk_step(acc: Val, dst: Val, src: Val, rcon: Val, shuf: Val, off: Val) -> Val {
    let a1 = xa_simd_aeskeygen(acc, 1, src, rcon);
    let a2 = xa_asm(a1, pshufd_xxi(1, 1, shuf), movdqa_xx(2, dst));
    let a3 = xa_asm(xa_simd_pslldq(a2, 2, 4), pxor_xx(dst, 2));
    let a4 = xa_asm(xa_simd_pslldq(a3, 2, 4), pxor_xx(dst, 2));
    xa_asm(xa_simd_pslldq(a4, 2, 4), pxor_xx(dst, 2), pxor_xx(dst, 1), movdqu_mx(4, off, dst))
}

// local
fn xa_simd_aes256_exp_lp(acc: Val, rcons: Val, off: Val) -> Val {
    let a1 = xa_simd_rk_step(acc, 0, 3, head(rcons), 255, off);
    if tail(rcons).is_none() {
        a1
    } else {
        xa_simd_aes256_exp_lp(xa_simd_rk_step(a1, 3, 0, 0, 170, (off + 16)), tail(rcons), (off + 32))
    }
}

/// Expand AES-256 key at `[base + disp]` into `[rsp + 0..239]`.
// local
fn xa_simd_aes256_expand(acc: Val, base: Val, disp: Val) -> Val {
    xa_simd_aes256_exp_lp(xa_asm(
        acc,
        movdqu_xm(0, base, disp),
        movdqu_xm(3, base, (disp + 16)),
        movdqu_mx(4, 0, 0),
        movdqu_mx(4, 16, 3)
    ), vec![1, 2, 4, 8, 16, 32, 64], 32)
}

// local
fn xa_simd_enc1_lp(acc: Val, blk: Val, off: Val) -> Val {
    if (off == 224) {
        xa_simd_aesenclast(xa_asm(acc, movdqu_xm(15, 4, 224)), blk, 15)
    } else {
        xa_simd_enc1_lp(xa_simd_aesenc(xa_asm(acc, movdqu_xm(15, 4, off)), blk, 15), blk, (off + 16))
    }
}

// local
fn xa_simd_enc1(acc: Val, blk: Val) -> Val {
    xa_simd_enc1_lp(xa_asm(acc, movdqu_xm(15, 4, 0), pxor_xx(blk, 15)), blk, 16)
}

// local
fn xa_simd_enc4_lp(acc: Val, off: Val) -> Val {
    if (off == 224) {
        let a0 = xa_asm(acc, movdqu_xm(15, 4, 224));
        let a1 = xa_simd_aesenclast(xa_simd_aesenclast(a0, 0, 15), 1, 15);
        xa_simd_aesenclast(xa_simd_aesenclast(a1, 2, 15), 3, 15)
    } else {
        let a0 = xa_asm(acc, movdqu_xm(15, 4, off));
        let a1 = xa_simd_aesenc(xa_simd_aesenc(a0, 0, 15), 1, 15);
        xa_simd_enc4_lp(xa_simd_aesenc(xa_simd_aesenc(a1, 2, 15), 3, 15), (off + 16))
    }
}

// local
fn xa_simd_enc4(acc: Val) -> Val {
    xa_simd_enc4_lp(xa_asm(acc, movdqu_xm(15, 4, 0), pxor_xx(0, 15), pxor_xx(1, 15), pxor_xx(2, 15), pxor_xx(3, 15)), 16)
}

/// Two-step Montgomery POLYVAL reduction: dst = mont_red(lo, hi) with POLY at xmm7 (`low64 = 0xC200000000000000`).
/// Clobbers lo, hi, t.
// local
fn xa_simd_pv_red(acc: Val, dst: Val, lo: Val, hi: Val, t: Val) -> Val {
    let a0 = xa_simd_pclmul(xa_asm(acc, movdqa_xx(t, lo)), t, 7, 0);
    let a1 = xa_asm(a0, pshufd_xxi(lo, lo, 78), pxor_xx(lo, t));
    let a2 = xa_simd_pclmul(xa_asm(a1, movdqa_xx(t, lo)), t, 7, 0);
    xa_asm(a2, pshufd_xxi(lo, lo, 78), pxor_xx(hi, lo), pxor_xx(hi, t), movdqa_xx(dst, hi))
}

/// Single-block POLYVAL multiply: dst = polyval_mul(a, b) (xmm7 = POLY, clobbers xmm0..xmm4).
// local
fn xa_simd_pv_mul(acc: Val, dst: Val, a: Val, b: Val) -> Val {
    let a0 = xa_simd_pclmul(xa_asm(acc, movdqa_xx(0, a)), 0, b, 0);
    let a1 = xa_simd_pclmul(xa_asm(a0, movdqa_xx(1, a)), 1, b, 17);
    let a2 = xa_simd_pclmul(xa_asm(a1, pshufd_xxi(2, a, 78), pxor_xx(2, a), pshufd_xxi(3, b, 78), pxor_xx(3, b)), 2, 3, 0);
    let a3 = xa_asm(a2, pxor_xx(2, 0), pxor_xx(2, 1), movdqa_xx(3, 2));
    let a4 = xa_asm(xa_simd_pslldq(a3, 3, 8), pxor_xx(0, 3));
    let a5 = xa_asm(xa_simd_emit(a4, vec![102, 15, 115, 218, 8]), pxor_xx(1, 2));
    xa_simd_pv_red(a5, dst, 0, 1, 4)
}

/// Accumulate one Karatsuba term `(blk * [rsp+hoff])` into lo=xmm12, hi=xmm13, mid=xmm14 (`first` initializes).
// local
fn xa_simd_pv_acc(acc: Val, blk: Val, hoff: Val, moff: Val, first: Val) -> Val {
    let a0 = xa_simd_pclmul(xa_asm(acc, movdqu_xm(4, 4, hoff), movdqa_xx(5, blk)), 5, 4, 0);
    let a1 = xa_simd_pclmul(xa_asm(a0, movdqa_xx(6, blk)), 6, 4, 17);
    let a2 = xa_simd_pclmul(xa_asm(a1, movdqu_xm(4, 4, moff), pshufd_xxi(15, blk, 78), pxor_xx(15, blk)), 15, 4, 0);
    if al_truthy(&(first)) {
        xa_asm(a2, movdqa_xx(12, 5), movdqa_xx(13, 6), movdqa_xx(14, 15))
    } else {
        xa_asm(a2, pxor_xx(12, 5), pxor_xx(13, 6), pxor_xx(14, 15))
    }
}

/// Finish Karatsuba fold of xmm12/13/14 and 2-step Montgomery reduction into xmm10.
// local
fn xa_simd_pv_fold4(acc: Val) -> Val {
    let a0 = xa_asm(acc, pxor_xx(14, 12), pxor_xx(14, 13), movdqa_xx(4, 14));
    let a1 = xa_asm(xa_simd_pslldq(a0, 4, 8), pxor_xx(12, 4));
    let a2 = xa_asm(xa_simd_emit(a1, vec![102, 65, 15, 115, 222, 8]), pxor_xx(13, 14));
    xa_simd_pv_red(a2, 10, 12, 13, 4)
}

/// 4-lane ZMM POLYVAL multiply-accumulate of `src` by H-quad `qreg` into lo=zmm8, hi=zmm9, mid=zmm14 (`first` initializes).
// local
fn xa_simd_zpv_acc(acc: Val, src: Val, qreg: Val, first: Val) -> Val {
    if al_truthy(&(first)) {
        let a0 = xa_simd_zclmul(xa_simd_zclmul(acc, 8, src, qreg, 0), 9, src, qreg, 17);
        let a1 = xa_simd_zclmul(xa_simd_zclmul(a0, 14, src, qreg, 1), 12, src, qreg, 16);
        xa_simd_zxor(a1, 14, 14, 12)
    } else {
        let a0 = xa_simd_zclmul(xa_simd_zclmul(acc, 11, src, qreg, 0), 12, src, qreg, 17);
        let a1 = xa_simd_zxor(xa_simd_zxor(a0, 8, 8, 11), 9, 9, 12);
        let a2 = xa_simd_zclmul(xa_simd_zclmul(a1, 11, src, qreg, 1), 12, src, qreg, 16);
        xa_simd_ztern(a2, 14, 11, 12, 150)
    }
}

/// Fold zmm14 into zmm8/zmm9, 2-step ZMM Montgomery reduce by zmm26 (POLY), horizontal XOR 4 lanes into xmm10.
// local
fn xa_simd_zpv_fold(acc: Val) -> Val {
    let a0 = xa_simd_zsrldq(xa_simd_zslldq(acc, 12, 14, 8), 14, 14, 8);
    let a1 = xa_simd_zxor(xa_simd_zxor(a0, 8, 8, 12), 9, 9, 14);
    let a2 = xa_simd_zxor(xa_simd_zpshufd(xa_simd_zclmul(a1, 12, 8, 26, 0), 8, 8, 78), 8, 8, 12);
    let a3 = xa_simd_ztern(xa_simd_zpshufd(xa_simd_zclmul(a2, 12, 8, 26, 0), 8, 8, 78), 9, 8, 12, 150);
    let a4 = xa_simd_zxor(xa_simd_zshuf64(a3, 12, 9, 9, 238), 9, 9, 12);
    let a5 = xa_simd_zxor(xa_simd_zshuf64(a4, 12, 9, 9, 85), 9, 9, 12);
    let a6 = xa_simd_zxor(a5, 14, 14, 14);
    xa_simd_xxor(a6, 10, 9, 14)
}

/// ZMM lane-wise `dst = a * h` (dst != a, h; h in all lanes, POLY in zmm26; clobbers zmm11, zmm12, zmm14).
// local
fn xa_simd_zpv_mul(acc: Val, dst: Val, a: Val, h: Val) -> Val {
    let a0 = xa_simd_zclmul(xa_simd_zclmul(acc, 11, a, h, 0), dst, a, h, 17);
    let a1 = xa_simd_zxor(xa_simd_zclmul(xa_simd_zclmul(a0, 14, a, h, 1), 12, a, h, 16), 14, 14, 12);
    let a2 = xa_simd_zxor(xa_simd_zxor(xa_simd_zsrldq(xa_simd_zslldq(a1, 12, 14, 8), 14, 14, 8), 11, 11, 12), dst, dst, 14);
    let a3 = xa_simd_zxor(xa_simd_zpshufd(xa_simd_zclmul(a2, 12, 11, 26, 0), 11, 11, 78), 11, 11, 12);
    xa_simd_ztern(xa_simd_zpshufd(xa_simd_zclmul(a3, 12, 11, 26, 0), 11, 11, 78), dst, 11, 12, 150)
}

/// Emit POLYVAL pass over `rcx` bytes at `rsi` into `xmm10`: 16-block ZMM VPCLMULQDQ when flags&64 and len>=256,
/// then 4-block XMM PCLMULQDQ, 1-block XMM, and 1..15 zero-padded tail.
// local
fn xa_simd_pv_buf(acc: Val, p: Val) -> Val {
    let z0 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(acc, 0, 4, 464), 0, 0, 72),
        test_ri(0, 64),
        jcc("e", concat(p, "_64")),
        cmp_ri(1, 256),
        jcc("b", concat(p, "_64")),
        movdqu_xm(0, 4, 368),
        movdqu_mx(4, 736, 0),
        movdqu_xm(0, 4, 352),
        movdqu_mx(4, 752, 0),
        movdqu_xm(0, 4, 336),
        movdqu_mx(4, 768, 0),
        movdqu_xm(0, 4, 320),
        movdqu_mx(4, 784, 0)
    );
    let z1 = xa_simd_zld(xa_simd_zbcast(xa_simd_zbcast(z0, 26, 4, 304), 25, 4, 368), 30, 4, 736);
    let z2 = xa_simd_zpv_mul(xa_simd_zpv_mul(xa_simd_zpv_mul(z1, 29, 30, 25), 28, 29, 25), 27, 28, 25);
    let z3 = xa_simd_xxor(xa_simd_zxor(z2, 14, 14, 14), 10, 10, 14);
    let z4 = xa_asm(z3, label(concat(p, "_z256")), cmp_ri(1, 256), jcc("b", concat(p, "_zdn")));
    let z5 = xa_simd_zld(xa_simd_zld(xa_simd_zld(xa_simd_zxor(xa_simd_zld(z4, 0, 6, 0), 0, 0, 10), 1, 6, 64), 2, 6, 128), 3, 6, 192);
    let z6 = xa_simd_zpv_fold(xa_simd_zpv_acc(xa_simd_zpv_acc(xa_simd_zpv_acc(xa_simd_zpv_acc(z5, 0, 27, true), 1, 28, None), 2, 29, None), 3, 30, None));
    let z7 = xa_asm(
        xa_simd_vzeroupper(xa_simd_zero_hi_zmms(xa_asm(z6, add_ri(6, 256), sub_ri(1, 256), jmp(concat(p, "_z256")), label(concat(p, "_zdn"))), 25, 30)),
        movdqu_xm(7, 4, 304),
        movdqu_xm(8, 4, 240)
    );
    let a0 = xa_asm(
        z7,
        label(concat(p, "_64")),
        cmp_ri(1, 64),
        jcc("b", concat(p, "_16")),
        movdqu_xm(0, 6, 0),
        pxor_xx(0, 10),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48)
    );
    let a1 = xa_simd_pv_acc(xa_simd_pv_acc(xa_simd_pv_acc(xa_simd_pv_acc(a0, 0, 368, 432, true), 1, 352, 416, None), 2, 336, 400, None), 3, 320, 384, None);
    let a2 = xa_asm(
        xa_simd_pv_fold4(a1),
        add_ri(6, 64),
        sub_ri(1, 64),
        jmp(concat(p, "_64")),
        label(concat(p, "_16")),
        cmp_ri(1, 16),
        jcc("b", concat(p, "_rem")),
        movdqu_xm(0, 6, 0),
        pxor_xx(10, 0)
    );
    let a3 = xa_asm(
        xa_simd_pv_mul(a2, 10, 10, 8),
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp(concat(p, "_16")),
        label(concat(p, "_rem")),
        cmp_ri(1, 0),
        jcc("e", concat(p, "_done")),
        xor_rr(0, 0)
    );
    let a4 = xa_asm(
        xa_simd_stq(xa_simd_stq(a3, 4, 288, 0), 4, 296, 0),
        xor_rr(9, 9),
        label(concat(p, "_cp")),
        movzx_rm8(0, 6, 0),
        mov_rr(10, 4),
        add_ri(10, 288),
        add_rr(10, 9),
        mov_mr8(10, 0, 0),
        add_ri(6, 1),
        add_ri(9, 1),
        cmp_rr(9, 1),
        jcc("b", concat(p, "_cp")),
        movdqu_xm(0, 4, 288),
        pxor_xx(10, 0)
    );
    xa_asm(xa_simd_pv_mul(a4, 10, 10, 8), label(concat(p, "_done")))
}

/// Broadcast AES-256 round keys [rsp + 0..239] into zmm16..zmm30 (15 round keys).
// local
fn xa_simd_z_load_rks(acc: Val, r: Val) -> Val {
    if (r > 14) {
        acc
    } else {
        xa_simd_z_load_rks(xa_simd_zbcast(acc, (16 + r), 4, (16 * r)), (r + 1))
    }
}

/// Emit 14 AES-256 rounds on zmm0..zmm3 using zmm16..zmm30.
// local
fn xa_simd_z_enc16_lp(acc: Val, r: Val) -> Val {
    if (r == 14) {
        xa_simd_zaesenc(xa_simd_zaesenc(xa_simd_zaesenc(xa_simd_zaesenc(acc, 0, 0, 30, true), 1, 1, 30, true), 2, 2, 30, true), 3, 3, 30, true)
    } else {
        xa_simd_z_enc16_lp(xa_simd_zaesenc(xa_simd_zaesenc(xa_simd_zaesenc(xa_simd_zaesenc(acc, 0, 0, (16 + r), None), 1, 1, (16 + r), None), 2, 2, (16 + r), None), 3, 3, (16 + r), None), (r + 1))
    }
}

// local
fn xa_simd_z_enc16(acc: Val) -> Val {
    xa_simd_z_enc16_lp(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(acc, 0, 0, 16), 1, 1, 16), 2, 2, 16), 3, 3, 16), 1)
}

/// Emit CTR-LE pass over `rcx` bytes from `rsi` -> `rdi` using counter in `xmm11` (ZMM 16-block when flags&64, else 4-block AES-NI).
// local
fn xa_simd_siv_ctr(acc: Val, p: Val) -> Val {
    let a0 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(acc, 0, 4, 464), 0, 0, 72),
        test_ri(0, 64),
        jcc("e", concat(p, "_a4")),
        cmp_ri(1, 256),
        jcc("b", concat(p, "_a4")),
        movdqu_mx(4, 288, 11)
    );
    let a1 = xa_simd_z_load_rks(a0, 0);
    let a2 = xa_simd_zld(xa_simd_store_u32s(xa_simd_zbcast(a1, 13, 4, 288), 0, 480, vec![0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0]), 14, 4, 480);
    let a3 = xa_simd_zbcast(xa_simd_store_u32s(xa_simd_zaddd(a2, 13, 13, 14), 0, 480, vec![4, 0, 0, 0]), 15, 4, 480);
    let a4 = xa_asm(a3, label(concat(p, "_z16")), cmp_ri(1, 256), jcc("b", concat(p, "_zdn")));
    let a5 = xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(xa_simd_zxor(xa_simd_zxor(a4, 14, 14, 14), 0, 13, 14), 1, 0, 15), 2, 1, 15), 3, 2, 15), 13, 3, 15);
    let a6 = xa_simd_z_enc16(a5);
    let a7 = xa_simd_zst(xa_simd_zxorm(xa_simd_zst(xa_simd_zxorm(xa_simd_zst(xa_simd_zxorm(xa_simd_zst(xa_simd_zxorm(a6, 0, 0, 6, 0), 7, 0, 0), 1, 1, 6, 64), 7, 64, 1), 2, 2, 6, 128), 7, 128, 2), 3, 3, 6, 192), 7, 192, 3);
    let a8 = xa_asm(
        xa_simd_vzeroupper(xa_simd_zero_hi_zmms(xa_asm(
            a7,
            add_ri(6, 256),
            add_ri(7, 256),
            sub_ri(1, 256),
            jmp(concat(p, "_z16")),
            label(concat(p, "_zdn"))
        ), 16, 30)),
        movdqa_xx(11, 13)
    );
    let a9 = xa_asm(
        a8,
        label(concat(p, "_a4")),
        movdqu_xm(5, 4, 448),
        label(concat(p, "_64")),
        cmp_ri(1, 64),
        jcc("b", concat(p, "_16")),
        movdqa_xx(0, 11)
    );
    let a10 = xa_simd_paddd(xa_asm(
        xa_simd_paddd(xa_asm(xa_simd_paddd(xa_asm(xa_simd_paddd(a9, 11, 5), movdqa_xx(1, 11)), 11, 5), movdqa_xx(2, 11)), 11, 5),
        movdqa_xx(3, 11)
    ), 11, 5);
    let a11 = xa_asm(
        xa_simd_enc4(a10),
        movdqu_xm(4, 6, 0),
        pxor_xx(0, 4),
        movdqu_mx(7, 0, 0),
        movdqu_xm(4, 6, 16),
        pxor_xx(1, 4),
        movdqu_mx(7, 16, 1),
        movdqu_xm(4, 6, 32),
        pxor_xx(2, 4),
        movdqu_mx(7, 32, 2),
        movdqu_xm(4, 6, 48),
        pxor_xx(3, 4),
        movdqu_mx(7, 48, 3),
        add_ri(6, 64),
        add_ri(7, 64),
        sub_ri(1, 64),
        jmp(concat(p, "_64")),
        label(concat(p, "_16")),
        cmp_ri(1, 16),
        jcc("b", concat(p, "_rem")),
        movdqa_xx(0, 11)
    );
    let a12 = xa_asm(
        xa_simd_enc1(xa_simd_paddd(a11, 11, 5), 0),
        movdqu_xm(4, 6, 0),
        pxor_xx(0, 4),
        movdqu_mx(7, 0, 0),
        add_ri(6, 16),
        add_ri(7, 16),
        sub_ri(1, 16),
        jmp(concat(p, "_16")),
        label(concat(p, "_rem")),
        cmp_ri(1, 0),
        jcc("e", concat(p, "_done")),
        movdqa_xx(0, 11)
    );
    let a13 = xa_asm(
        xa_simd_enc1(a12, 0),
        movdqu_mx(4, 288, 0),
        xor_rr(9, 9),
        label(concat(p, "_cp")),
        movzx_rm8(0, 6, 0),
        mov_rr(10, 4),
        add_ri(10, 288),
        add_rr(10, 9),
        movzx_rm8(2, 10, 0),
        xor_rr(0, 2),
        mov_mr8(7, 0, 0),
        add_ri(6, 1),
        add_ri(7, 1),
        add_ri(9, 1),
        cmp_rr(9, 1),
        jcc("b", concat(p, "_cp")),
        label(concat(p, "_done"))
    );
    a13
}

/// Derive auth_key ([rsp+240], xmm8) and enc_key ([rsp+256..287]) from key_gen_key + nonce, then expand enc_key and H^1..H^4.
// local
fn xa_simd_siv_setup(acc: Val) -> Val {
    let a0 = xa_simd_stq(xa_asm(acc, label("rt_aead_aes256_gcm_siv_hw"), push(3), push(5), push(14), sub_ri(4, 1120)), 4, 464, 7);
    let a1 = xa_simd_aes256_expand(xa_simd_ldq(a0, 7, 7, 0), 7, 0);
    let a2 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(a1, 0, 4, 464), 6, 0, 8),
        xor_rr(0, 0),
        mov_mr32(4, 288, 0),
        mov_rm32(0, 6, 0),
        mov_mr32(4, 292, 0),
        mov_rm32(0, 6, 4),
        mov_mr32(4, 296, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 300, 0)
    );
    let a3 = xa_asm(
        xa_simd_store_u32s(a2, 0, 448, vec![1, 0, 0, 0]),
        movdqu_xm(5, 4, 448),
        movdqu_xm(0, 4, 288),
        movdqa_xx(1, 0)
    );
    let a4 = xa_simd_paddd(xa_asm(xa_simd_paddd(xa_asm(xa_simd_paddd(a3, 1, 5), movdqa_xx(2, 1)), 2, 5), movdqa_xx(3, 2)), 3, 5);
    let a5 = xa_simd_paddd(xa_asm(xa_simd_paddd(xa_asm(a4, movdqa_xx(8, 3)), 8, 5), movdqa_xx(9, 8)), 9, 5);
    let a6 = xa_simd_enc1(xa_simd_enc1(xa_simd_enc4(a5), 8), 9);
    let a7 = xa_asm(
        xa_simd_punpcklqdq(xa_simd_punpcklqdq(xa_simd_punpcklqdq(a6, 0, 1), 2, 3), 8, 9),
        movdqu_mx(4, 240, 0),
        movdqu_mx(4, 256, 2),
        movdqu_mx(4, 272, 8)
    );
    let a8 = xa_simd_aes256_expand(a7, 4, 256);
    let a9 = xa_asm(
        xa_simd_store_u32s(a8, 0, 304, vec![0, -1040187392, 0, 0]),
        movdqu_xm(7, 4, 304),
        movdqu_xm(8, 4, 240),
        movdqu_mx(4, 320, 8),
        pshufd_xxi(0, 8, 78),
        pxor_xx(0, 8),
        movdqu_mx(4, 384, 0)
    );
    let a10 = xa_asm(
        xa_simd_pv_mul(a9, 9, 8, 8),
        movdqu_mx(4, 336, 9),
        pshufd_xxi(0, 9, 78),
        pxor_xx(0, 9),
        movdqu_mx(4, 400, 0)
    );
    let a11 = xa_asm(
        xa_simd_pv_mul(a10, 9, 9, 8),
        movdqu_mx(4, 352, 9),
        pshufd_xxi(0, 9, 78),
        pxor_xx(0, 9),
        movdqu_mx(4, 416, 0)
    );
    let a12 = xa_asm(
        xa_simd_pv_mul(a11, 9, 9, 8),
        movdqu_mx(4, 368, 9),
        pshufd_xxi(0, 9, 78),
        pxor_xx(0, 9),
        movdqu_mx(4, 432, 0)
    );
    xa_asm(a12, pxor_xx(10, 10))
}

/// Finalize POLYVAL length block, XOR nonce, mask bit 127, and encrypt under rk_enc into xmm10.
// local
fn xa_simd_siv_tag(acc: Val) -> Val {
    let a0 = xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(acc, 0, 4, 464), 8, 0, 24), 9, 0, 40);
    let a1 = xa_asm(a0, shl_ri(8, 3), shl_ri(9, 3));
    let a2 = xa_asm(xa_simd_stq(xa_simd_stq(a1, 4, 288, 8), 4, 296, 9), movdqu_xm(0, 4, 288), pxor_xx(10, 0));
    let a3 = xa_simd_pv_mul(a2, 10, 10, 8);
    let a4 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(a3, 0, 4, 464), 6, 0, 8),
        mov_rm(8, 6, 0),
        mov_mr(4, 288, 8),
        mov_rm32(8, 6, 8),
        mov_mr(4, 296, 8),
        movdqu_xm(0, 4, 288),
        pxor_xx(10, 0)
    );
    let a5 = xa_simd_pand(xa_asm(xa_simd_store_u32s(a4, 0, 288, vec![-1, -1, -1, 2147483647]), movdqu_xm(0, 4, 288)), 10, 0);
    xa_simd_enc1(a5, 10)
}

/// Emit `rt_aead_aes256_gcm_siv_hw(rdi = ctx) -> rax = 1 ok / 0 tag mismatch`.
// local
fn xa_rt_aead_siv_onto(acc: Val) -> Val {
    let a0 = xa_simd_siv_setup(acc);
    let a1 = xa_asm(xa_simd_ldq(xa_simd_ldq(a0, 0, 4, 464), 8, 0, 64), test_rr(8, 8), jcc("ne", ".Lsiv_open"));
    let a2 = xa_simd_pv_buf(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a1, 0, 4, 464), 6, 0, 16), 1, 0, 24), ".Lsiv_sa");
    let a3 = xa_simd_pv_buf(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a2, 0, 4, 464), 6, 0, 32), 1, 0, 40), ".Lsiv_sp");
    let a4 = xa_asm(xa_simd_siv_tag(a3), mov_rm(0, 4, 464), mov_rm(2, 0, 56), movdqu_mx(2, 0, 10));
    let a5 = xa_simd_por(xa_asm(
        xa_simd_store_u32s(a4, 0, 288, vec![0, 0, 0, -2147483648]),
        movdqa_xx(11, 10),
        movdqu_xm(0, 4, 288)
    ), 11, 0);
    let a6 = xa_simd_siv_ctr(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a5, 0, 4, 464), 6, 0, 32), 1, 0, 40), 7, 0, 48), ".Lsiv_sc");
    let a7 = xa_asm(a6, mov_ri(8, 1), jmp(".Lsiv_exit"));
    let a8 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(xa_asm(a7, label(".Lsiv_open")), 0, 4, 464), 2, 0, 56),
        movdqu_xm(11, 2, 0)
    );
    let a9 = xa_simd_por(xa_asm(xa_simd_store_u32s(a8, 0, 288, vec![0, 0, 0, -2147483648]), movdqu_xm(0, 4, 288)), 11, 0);
    let a10 = xa_simd_siv_ctr(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a9, 0, 4, 464), 6, 0, 32), 1, 0, 40), 7, 0, 48), ".Lsiv_oc");
    let a11 = xa_simd_pv_buf(xa_asm(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a10, 0, 4, 464), 6, 0, 16), 1, 0, 24), pxor_xx(10, 10)), ".Lsiv_oa");
    let a12 = xa_simd_pv_buf(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(a11, 0, 4, 464), 6, 0, 48), 1, 0, 40), ".Lsiv_op");
    let a13 = xa_asm(
        xa_simd_siv_tag(a12),
        movdqu_mx(4, 288, 10),
        mov_rm(0, 4, 464),
        mov_rm(2, 0, 56),
        mov_rm(14, 4, 288),
        mov_rm(3, 4, 296)
    );
    let a14 = xa_asm(
        xa_simd_xorq_m(xa_simd_xorq_m(a13, 14, 2, 0), 3, 2, 8),
        mov_ri(8, 1),
        or_rr(14, 3),
        jcc("e", ".Lsiv_exit")
    );
    let a15 = xa_asm(xa_simd_ldq(xa_simd_ldq(a14, 1, 0, 40), 7, 0, 48), xor_rr(0, 0));
    let a16 = xa_asm(xa_simd_emit(a15, vec![243, 170]), xor_rr(8, 8), label(".Lsiv_exit"));
    let a17 = xa_simd_zero_xmms(xa_simd_wipe16(xa_asm(a16, pxor_xx(1, 1)), 0, 70), 0);
    xa_asm(
        a17,
        mov_rr(0, 8),
        xor_rr(11, 11),
        xor_rr(10, 10),
        xor_rr(9, 9),
        xor_rr(8, 8),
        xor_rr(2, 2),
        xor_rr(1, 1),
        xor_rr(6, 6),
        xor_rr(7, 7),
        add_ri(4, 1120),
        pop(14),
        pop(5),
        pop(3),
        ret()
    )
}

pub fn xa_rt_aead_simd_x64_ir() -> Val {
    reverse(
        {
            let __th_1 = None;
            let __th_2 = xa_rt_aead_chacha20_avx512_onto(__th_1);
            let __th_3 = xa_rt_sha512_avx512_onto(__th_2);
            xa_rt_aead_siv_onto(__th_3)
        }
    )
}

