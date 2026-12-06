// [Alien pure view (rust) | 68 fns, 0 structs | 0 effectful]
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

/// Emit `rt_aead_hw_probe(rdi=dummy) -> rax=flags` (1=sw, 3=aesni+pclmul, 5=avx2, 7=both).
/// Respects `ALIEN_NO_HW_AEAD=1` so tests can verify HW vs portable bit-exact parity on one host.
// local
fn xa_rt_aead_probe_onto(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_aead_hw_probe"),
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
        movzx_rm8(0, 9, 0),
        cmp_ri(0, 49),
        jcc("ne", ".Laead_env_lp"),
        movzx_rm8(0, 9, 1),
        cmp_ri(0, 0),
        jcc("ne", ".Laead_env_lp"),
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
        label(".Laead_probe_done"),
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
    xa_asm(a3, mov_rm(2, 8, 16), movdqu_mx(2, 0, 3), add_ri(4, 184), xor_rr(0, 0), ret())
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
        jcc("ne", concat(p, "_bulk4_next"))
    );
    let a3 = xa_aead_ghash4(a2);
    xa_asm(
        a3,
        label(concat(p, "_bulk4_next")),
        add_ri(6, 64),
        add_ri(2, 64),
        sub_ri(1, 64),
        jmp(concat(p, "_bulk4"))
    )
}

/// Emit the 1-block + partial-tail AES-CTR + GHASH epilogue with `nr` rounds and label prefix `p`.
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
        jcc("ne", concat(p, "_bulk1_next"))
    );
    let a3 = xa_aead_ghash_block(a2, 0);
    let a4 = xa_asm(
        a3,
        label(concat(p, "_bulk1_next")),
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
        jcc("ne", concat(p, "_rem_next")),
        mov_rr(11, 4),
        add_ri(11, 288),
        add_rr(11, 10),
        mov_mr8(11, 0, 8),
        label(concat(p, "_rem_next")),
        add_ri(6, 1),
        add_ri(2, 1),
        add_ri(10, 1),
        cmp_rr(10, 1),
        jcc("b", concat(p, "_rem_lp")),
        cmp_ri(9, 0),
        jcc("ne", concat(p, "_success")),
        movdqu_xm(0, 4, 288)
    );
    xa_aead_ghash_block(a6, 0)
}

/// Hash the ciphertext (4-block aggregated, then 1-block and partial) before entering the AES-CTR loop on open.
/// Seal jumps straight to CTR.
// local
fn xa_aead_gcm_auth_onto(acc: Val, p: Val) -> Val {
    let a0 = xa_asm(
        acc,
        mov_rm(9, 8, 64),
        cmp_ri(9, 0),
        jcc("e", concat(p, "_ctr_setup")),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        label(concat(p, "_auth4")),
        cmp_ri(1, 64),
        jcc("b", concat(p, "_auth_lp")),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48)
    );
    let a1 = xa_aead_ghash4(a0);
    let a2 = xa_asm(
        a1,
        add_ri(6, 64),
        sub_ri(1, 64),
        jmp(concat(p, "_auth4")),
        label(concat(p, "_auth_lp")),
        cmp_ri(1, 16),
        jcc("b", concat(p, "_auth_rem")),
        movdqu_xm(0, 6, 0)
    );
    let a3 = xa_aead_ghash_block(a2, 0);
    let a4 = xa_asm(
        a3,
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp(concat(p, "_auth_lp")),
        label(concat(p, "_auth_rem")),
        cmp_ri(1, 0),
        jcc("e", concat(p, "_lenblk"))
    );
    xa_asm(xa_aead_ghash_partial(a4, concat(p, "_auth")), jmp(concat(p, "_lenblk")))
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
        a6,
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

/// Emit AES-NI/PCLMULQDQ GCM `name` with `nr` rounds and local label prefix `p`. Seal writes the tag; open
/// verifies it before CTR. Return 1 on success, 0 on tag mismatch.
// local
fn xa_rt_aead_gcm_onto(acc: Val, nr: Val, name: Val, p: Val) -> Val {
    let a0 = xa_asm(acc, label(name), sub_ri(4, 448), mov_mr(4, 272, 7), mov_rm(7, 7, 0));
    let auth = xa_aead_gcm_auth_onto(xa_aead_gcm_setup_onto(a0, nr, p), p);
    let a11 = xa_asm(
        auth,
        label(concat(p, "_ctr_setup")),
        mov_rm(8, 4, 272),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        mov_rm(2, 8, 48),
        mov_rm(9, 8, 64)
    );
    let a13 = xa_aead_gcm_tail_onto(xa_aead_gcm_bulk4_onto(a11, nr, p), nr, p);
    let a14 = xa_asm(
        a13,
        label(concat(p, "_payload_done")),
        cmp_ri(9, 0),
        jcc("ne", concat(p, "_success")),
        label(concat(p, "_lenblk")),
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
        jcc("e", concat(p, "_ctr_setup")),
        xor_rr(0, 0),
        add_ri(4, 448),
        ret(),
        label(concat(p, "_store_tag")),
        movdqu_mx(2, 0, 10),
        label(concat(p, "_success")),
        mov_ri(0, 1),
        add_ri(4, 448),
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

/// Emit one AVX2 ChaCha20 column/diagonal quarter-round pair on (a0..d0) and (a1..d1) interleaved.
// local
fn xa_aead_cc_qr2(acc: Val, a0: Val, b0: Val, c0: Val, d0: Val, a1: Val, b1: Val, c1: Val, d1: Val) -> Val {
    let s0 = xa_asm(
        acc,
        vpaddd_yyy(a0, a0, b0),
        vpaddd_yyy(a1, a1, b1),
        vpxor_yyy(d0, d0, a0),
        vpxor_yyy(d1, d1, a1)
    );
    let s1 = xa_aead_vpshufb(xa_aead_vpshufb(s0, d0, d0, 13), d1, d1, 13);
    let s2 = xa_asm(
        s1,
        vpaddd_yyy(c0, c0, d0),
        vpaddd_yyy(c1, c1, d1),
        vpxor_yyy(b0, b0, c0),
        vpxor_yyy(b1, b1, c1)
    );
    let s3 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s2, 15, b0, 12), b0, b0, 20), b0, b0, 15);
    let s4 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s3, 15, b1, 12), b1, b1, 20), b1, b1, 15);
    let s5 = xa_asm(
        s4,
        vpaddd_yyy(a0, a0, b0),
        vpaddd_yyy(a1, a1, b1),
        vpxor_yyy(d0, d0, a0),
        vpxor_yyy(d1, d1, a1)
    );
    let s6 = xa_aead_vpshufb(xa_aead_vpshufb(s5, d0, d0, 14), d1, d1, 14);
    let s7 = xa_asm(
        s6,
        vpaddd_yyy(c0, c0, d0),
        vpaddd_yyy(c1, c1, d1),
        vpxor_yyy(b0, b0, c0),
        vpxor_yyy(b1, b1, c1)
    );
    let s8 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s7, 15, b0, 7), b0, b0, 25), b0, b0, 15);
    xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s8, 15, b1, 7), b1, b1, 25), b1, b1, 15)
}

/// Emit one ChaCha20 double-round on 4 blocks in ymm0..ymm7.
// local
fn xa_aead_cc_dr4(acc: Val) -> Val {
    let a1 = xa_aead_cc_qr2(acc, 0, 1, 2, 3, 4, 5, 6, 7);
    let a2 = xa_aead_vpshufd(xa_aead_vpshufd(a1, 1, 1, 57), 5, 5, 57);
    let a3 = xa_aead_vpshufd(xa_aead_vpshufd(a2, 2, 2, 78), 6, 6, 78);
    let a4 = xa_aead_vpshufd(xa_aead_vpshufd(a3, 3, 3, 147), 7, 7, 147);
    let a5 = xa_aead_cc_qr2(a4, 0, 1, 2, 3, 4, 5, 6, 7);
    let a6 = xa_aead_vpshufd(xa_aead_vpshufd(a5, 1, 1, 147), 5, 5, 147);
    let a7 = xa_aead_vpshufd(xa_aead_vpshufd(a6, 2, 2, 78), 6, 6, 78);
    xa_aead_vpshufd(xa_aead_vpshufd(a7, 3, 3, 57), 7, 7, 57)
}

/// Emit `vpxor xmm15, xmm_src1, [rsi + disp]` (128-bit VEX, disp >= 0).
// local
fn xa_aead_vpxor_rsi(acc: Val, src1: Val, disp: Val) -> Val {
    let b1 = 97;
    let b2 = (((15 - src1) * 8) + 1);
    if (disp < 128) {
        xa_aead_emit_bytes(acc, vec![196, b1, b2, 239, 126, disp])
    } else {
        xa_aead_emit_bytes(acc, vec![
            196,
            b1,
            b2,
            239,
            190,
            (disp & 255),
            ((disp >> 8) & 255),
            ((disp >> 16) & 255),
            ((disp >> 24) & 255)
        ])
    }
}

/// Emit `vmovdqu [rdx + disp], xmm15` (128-bit VEX, disp >= 0).
// local
fn xa_aead_vmovdqu_rdx15(acc: Val, disp: Val) -> Val {
    if (disp < 128) {
        xa_aead_emit_bytes(acc, vec![197, 122, 127, 122, disp])
    } else {
        xa_aead_emit_bytes(acc, vec![
            197,
            122,
            127,
            186,
            (disp & 255),
            ((disp >> 8) & 255),
            ((disp >> 16) & 255),
            ((disp >> 24) & 255)
        ])
    }
}

/// Emit XOR+store of one 64-byte block from low 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
// local
fn xa_aead_cc_xor_lo(acc: Val, r0: Val, r1: Val, r2: Val, r3: Val, off: Val) -> Val {
    let a0 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(acc, r0, off), off);
    let a1 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(a0, r1, (off + 16)), (off + 16));
    let a2 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(a1, r2, (off + 32)), (off + 32));
    xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(a2, r3, (off + 48)), (off + 48))
}

/// Emit XOR+store of one 64-byte block from high 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
// local
fn xa_aead_cc_xor_hi(acc: Val, r0: Val, r1: Val, r2: Val, r3: Val, off: Val) -> Val {
    let a0 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(acc, 15, r0, 1), 15, off), off);
    let a1 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(a0, 15, r1, 1), 15, (off + 16)), (off + 16));
    let a2 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(a1, 15, r2, 1), 15, (off + 32)), (off + 32));
    xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(a2, 15, r3, 1), 15, (off + 48)), (off + 48))
}

/// Emit `rt_aead_chacha20_avx2(rdi=ctx) -> rax=bytes_done` (multiple of 256).
/// ctx = {key_ptr, nonce_ptr, ctr_u32, in_ptr, in_len, out_ptr}. Return 0 without
/// writing if the requested stream (including its scalar tail) would wrap the counter.
// local
fn xa_rt_aead_chacha20_onto(acc: Val) -> Val {
    let a0 = xa_asm(
        acc,
        label("rt_aead_chacha20_avx2"),
        mov_rm(1, 7, 32),
        cmp_ri(1, 256),
        jcc("b", ".Lcc_zero"),
        mov_rm(9, 7, 16),
        mov_ri(8, 4294967296),
        cmp_rr(9, 8),
        jcc("ae", ".Lcc_zero"),
        sub_rr(8, 9),
        shl_ri(8, 6),
        cmp_rr(1, 8),
        jcc("a", ".Lcc_zero"),
        sub_ri(4, 88),
        mov_ri(0, 1634760805),
        mov_mr32(4, 16, 0),
        mov_ri(0, 857760878),
        mov_mr32(4, 20, 0),
        mov_ri(0, 2036477234),
        mov_mr32(4, 24, 0),
        mov_ri(0, 1797285236),
        mov_mr32(4, 28, 0),
        movdqu_xm(8, 4, 16),
        mov_rm(6, 7, 0),
        movdqu_xm(9, 6, 0),
        movdqu_xm(10, 6, 16),
        mov_rm(6, 7, 8),
        mov_rm32(0, 7, 16),
        mov_mr32(4, 0, 0),
        mov_rm32(0, 6, 0),
        mov_mr32(4, 4, 0),
        mov_rm32(0, 6, 4),
        mov_mr32(4, 8, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 12, 0),
        movdqu_xm(11, 4, 0)
    );
    let a1 = xa_aead_vinserti128(a0, 8, 8, 8, 1);
    let a2 = xa_aead_vinserti128(a1, 9, 9, 9, 1);
    let a3 = xa_aead_vinserti128(a2, 10, 10, 10, 1);
    let a4 = xa_aead_vinserti128(a3, 11, 11, 11, 1);
    let a4a = xa_aead_load_ymm256(a4, 15, 0, 16, vec![0, 0, 0, 0, 1, 0, 0, 0]);
    let a4b = xa_aead_load_ymm256(xa_asm(a4a, vpaddd_yyy(11, 11, 15)), 15, 0, 16, vec![2, 0, 0, 0, 2, 0, 0, 0]);
    let a4c = xa_aead_load_ymm256(xa_asm(a4b, vpaddd_yyy(12, 11, 15)), 13, 0, 16, vec![16777986, 84150022, 151522058, 218894094, 16777986, 84150022, 151522058, 218894094]);
    let a4d = xa_aead_load_ymm256(a4c, 14, 0, 16, vec![33619971, 100992007, 168364043, 235736079, 33619971, 100992007, 168364043, 235736079]);
    let a4e = xa_aead_store_u32s(a4d, 0, 48, vec![4, 0, 0, 0, 4, 0, 0, 0]);
    let a5 = xa_asm(
        a4e,
        mov_rm(6, 7, 24),
        mov_rm(2, 7, 40),
        xor_rr(9, 9),
        label(".Lcc_lp"),
        cmp_ri(1, 256),
        jcc("b", ".Lcc_done"),
        vpxor_yyy(15, 15, 15),
        vpaddd_yyy(0, 8, 15),
        vpaddd_yyy(1, 9, 15),
        vpaddd_yyy(2, 10, 15),
        vpaddd_yyy(3, 11, 15),
        vpaddd_yyy(4, 8, 15),
        vpaddd_yyy(5, 9, 15),
        vpaddd_yyy(6, 10, 15),
        vpaddd_yyy(7, 12, 15),
        mov_ri(10, 10),
        label(".Lcc_rnd")
    );
    let a6 = xa_aead_cc_dr4(a5);
    let a7 = xa_asm(
        a6,
        sub_ri(10, 1),
        jcc("ne", ".Lcc_rnd"),
        vpaddd_yyy(0, 0, 8),
        vpaddd_yyy(1, 1, 9),
        vpaddd_yyy(2, 2, 10),
        vpaddd_yyy(3, 3, 11),
        vpaddd_yyy(4, 4, 8),
        vpaddd_yyy(5, 5, 9),
        vpaddd_yyy(6, 6, 10),
        vpaddd_yyy(7, 7, 12)
    );
    let a8 = xa_aead_cc_xor_lo(a7, 0, 1, 2, 3, 0);
    let a9 = xa_aead_cc_xor_hi(a8, 0, 1, 2, 3, 64);
    let a10 = xa_aead_cc_xor_lo(a9, 4, 5, 6, 7, 128);
    let a11 = xa_aead_cc_xor_hi(a10, 4, 5, 6, 7, 192);
    xa_asm(
        a11,
        vmovdqu_ym(15, 4, 48),
        vpaddd_yyy(11, 11, 15),
        vpaddd_yyy(12, 12, 15),
        add_ri(6, 256),
        add_ri(2, 256),
        add_ri(9, 256),
        sub_ri(1, 256),
        jmp(".Lcc_lp"),
        label(".Lcc_done"),
        vzeroupper(),
        add_ri(4, 88),
        mov_rr(0, 9),
        ret(),
        label(".Lcc_zero"),
        xor_rr(0, 0),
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
                            (!(xa_sb_has_p("rt_b_bytes_chacha20_poly1305_open", rt_names)).is_none())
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
            xa_rt_aead_chacha20_onto(__th_5)
        }
    )
}

