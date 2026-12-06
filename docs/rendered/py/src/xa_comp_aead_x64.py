# [Alien pure view (python) | 68 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)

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

# Emit `rt_aead_hw_probe(rdi=dummy) -> rax=flags` (1=sw, 3=aesni+pclmul, 5=avx2, 7=both).
# Respects `ALIEN_NO_HW_AEAD=1` so tests can verify HW vs portable bit-exact parity on one host.
# local
def xa_rt_aead_probe_onto(acc):
    return xa_asm(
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
    return xa_asm(a3, mov_rm(2, 8, 16), movdqu_mx(2, 0, 3), add_ri(4, 184), xor_rr(0, 0), ret())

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
        jcc("ne", (p + "_bulk4_next"))
    )
    a3 = xa_aead_ghash4(a2)
    return xa_asm(
        a3,
        label((p + "_bulk4_next")),
        add_ri(6, 64),
        add_ri(2, 64),
        sub_ri(1, 64),
        jmp((p + "_bulk4"))
    )

# Emit the 1-block + partial-tail AES-CTR + GHASH epilogue with `nr` rounds and label prefix `p`.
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
        jcc("ne", (p + "_bulk1_next"))
    )
    a3 = xa_aead_ghash_block(a2, 0)
    a4 = xa_asm(
        a3,
        label((p + "_bulk1_next")),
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
        jcc("ne", (p + "_rem_next")),
        mov_rr(11, 4),
        add_ri(11, 288),
        add_rr(11, 10),
        mov_mr8(11, 0, 8),
        label((p + "_rem_next")),
        add_ri(6, 1),
        add_ri(2, 1),
        add_ri(10, 1),
        cmp_rr(10, 1),
        jcc("b", (p + "_rem_lp")),
        cmp_ri(9, 0),
        jcc("ne", (p + "_success")),
        movdqu_xm(0, 4, 288)
    )
    return xa_aead_ghash_block(a6, 0)

# Hash the ciphertext (4-block aggregated, then 1-block and partial) before entering the AES-CTR loop on open.
# Seal jumps straight to CTR.
# local
def xa_aead_gcm_auth_onto(acc, p):
    a0 = xa_asm(
        acc,
        mov_rm(9, 8, 64),
        cmp_ri(9, 0),
        jcc("e", (p + "_ctr_setup")),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        label((p + "_auth4")),
        cmp_ri(1, 64),
        jcc("b", (p + "_auth_lp")),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48)
    )
    a1 = xa_aead_ghash4(a0)
    a2 = xa_asm(
        a1,
        add_ri(6, 64),
        sub_ri(1, 64),
        jmp((p + "_auth4")),
        label((p + "_auth_lp")),
        cmp_ri(1, 16),
        jcc("b", (p + "_auth_rem")),
        movdqu_xm(0, 6, 0)
    )
    a3 = xa_aead_ghash_block(a2, 0)
    a4 = xa_asm(
        a3,
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp((p + "_auth_lp")),
        label((p + "_auth_rem")),
        cmp_ri(1, 0),
        jcc("e", (p + "_lenblk"))
    )
    return xa_asm(xa_aead_ghash_partial(a4, (p + "_auth")), jmp((p + "_lenblk")))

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
        a6,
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

# Emit AES-NI/PCLMULQDQ GCM `name` with `nr` rounds and local label prefix `p`. Seal writes the tag; open
# verifies it before CTR. Return 1 on success, 0 on tag mismatch.
# local
def xa_rt_aead_gcm_onto(acc, nr, name, p):
    a0 = xa_asm(acc, label(name), sub_ri(4, 448), mov_mr(4, 272, 7), mov_rm(7, 7, 0))
    auth = xa_aead_gcm_auth_onto(xa_aead_gcm_setup_onto(a0, nr, p), p)
    a11 = xa_asm(
        auth,
        label((p + "_ctr_setup")),
        mov_rm(8, 4, 272),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        mov_rm(2, 8, 48),
        mov_rm(9, 8, 64)
    )
    a13 = xa_aead_gcm_tail_onto(xa_aead_gcm_bulk4_onto(a11, nr, p), nr, p)
    a14 = xa_asm(
        a13,
        label((p + "_payload_done")),
        cmp_ri(9, 0),
        jcc("ne", (p + "_success")),
        label((p + "_lenblk")),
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
        jcc("e", (p + "_ctr_setup")),
        xor_rr(0, 0),
        add_ri(4, 448),
        ret(),
        label((p + "_store_tag")),
        movdqu_mx(2, 0, 10),
        label((p + "_success")),
        mov_ri(0, 1),
        add_ri(4, 448),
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

# Emit one AVX2 ChaCha20 column/diagonal quarter-round pair on (a0..d0) and (a1..d1) interleaved.
# local
def xa_aead_cc_qr2(acc, a0, b0, c0, d0, a1, b1, c1, d1):
    s0 = xa_asm(
        acc,
        vpaddd_yyy(a0, a0, b0),
        vpaddd_yyy(a1, a1, b1),
        vpxor_yyy(d0, d0, a0),
        vpxor_yyy(d1, d1, a1)
    )
    s1 = xa_aead_vpshufb(xa_aead_vpshufb(s0, d0, d0, 13), d1, d1, 13)
    s2 = xa_asm(
        s1,
        vpaddd_yyy(c0, c0, d0),
        vpaddd_yyy(c1, c1, d1),
        vpxor_yyy(b0, b0, c0),
        vpxor_yyy(b1, b1, c1)
    )
    s3 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s2, 15, b0, 12), b0, b0, 20), b0, b0, 15)
    s4 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s3, 15, b1, 12), b1, b1, 20), b1, b1, 15)
    s5 = xa_asm(
        s4,
        vpaddd_yyy(a0, a0, b0),
        vpaddd_yyy(a1, a1, b1),
        vpxor_yyy(d0, d0, a0),
        vpxor_yyy(d1, d1, a1)
    )
    s6 = xa_aead_vpshufb(xa_aead_vpshufb(s5, d0, d0, 14), d1, d1, 14)
    s7 = xa_asm(
        s6,
        vpaddd_yyy(c0, c0, d0),
        vpaddd_yyy(c1, c1, d1),
        vpxor_yyy(b0, b0, c0),
        vpxor_yyy(b1, b1, c1)
    )
    s8 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s7, 15, b0, 7), b0, b0, 25), b0, b0, 15)
    return xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(s8, 15, b1, 7), b1, b1, 25), b1, b1, 15)

# Emit one ChaCha20 double-round on 4 blocks in ymm0..ymm7.
# local
def xa_aead_cc_dr4(acc):
    a1 = xa_aead_cc_qr2(acc, 0, 1, 2, 3, 4, 5, 6, 7)
    a2 = xa_aead_vpshufd(xa_aead_vpshufd(a1, 1, 1, 57), 5, 5, 57)
    a3 = xa_aead_vpshufd(xa_aead_vpshufd(a2, 2, 2, 78), 6, 6, 78)
    a4 = xa_aead_vpshufd(xa_aead_vpshufd(a3, 3, 3, 147), 7, 7, 147)
    a5 = xa_aead_cc_qr2(a4, 0, 1, 2, 3, 4, 5, 6, 7)
    a6 = xa_aead_vpshufd(xa_aead_vpshufd(a5, 1, 1, 147), 5, 5, 147)
    a7 = xa_aead_vpshufd(xa_aead_vpshufd(a6, 2, 2, 78), 6, 6, 78)
    return xa_aead_vpshufd(xa_aead_vpshufd(a7, 3, 3, 57), 7, 7, 57)

# Emit `vpxor xmm15, xmm_src1, [rsi + disp]` (128-bit VEX, disp >= 0).
# local
def xa_aead_vpxor_rsi(acc, src1, disp):
    b1 = 97
    b2 = (((15 - src1) * 8) + 1)
    if (disp < 128):
        return xa_aead_emit_bytes(acc, [196, b1, b2, 239, 126, disp])
    else:
        return xa_aead_emit_bytes(acc, [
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

# Emit `vmovdqu [rdx + disp], xmm15` (128-bit VEX, disp >= 0).
# local
def xa_aead_vmovdqu_rdx15(acc, disp):
    if (disp < 128):
        return xa_aead_emit_bytes(acc, [197, 122, 127, 122, disp])
    else:
        return xa_aead_emit_bytes(acc, [197, 122, 127, 186, (disp & 255), ((disp >> 8) & 255), ((disp >> 16) & 255), ((disp >> 24) & 255)])

# Emit XOR+store of one 64-byte block from low 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
# local
def xa_aead_cc_xor_lo(acc, r0, r1, r2, r3, off):
    a0 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(acc, r0, off), off)
    a1 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(a0, r1, (off + 16)), (off + 16))
    a2 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(a1, r2, (off + 32)), (off + 32))
    return xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(a2, r3, (off + 48)), (off + 48))

# Emit XOR+store of one 64-byte block from high 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
# local
def xa_aead_cc_xor_hi(acc, r0, r1, r2, r3, off):
    a0 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(acc, 15, r0, 1), 15, off), off)
    a1 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(a0, 15, r1, 1), 15, (off + 16)), (off + 16))
    a2 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(a1, 15, r2, 1), 15, (off + 32)), (off + 32))
    return xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(a2, 15, r3, 1), 15, (off + 48)), (off + 48))

# Emit `rt_aead_chacha20_avx2(rdi=ctx) -> rax=bytes_done` (multiple of 256).
# ctx = {key_ptr, nonce_ptr, ctr_u32, in_ptr, in_len, out_ptr}. Return 0 without
# writing if the requested stream (including its scalar tail) would wrap the counter.
# local
def xa_rt_aead_chacha20_onto(acc):
    a0 = xa_asm(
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
    )
    a1 = xa_aead_vinserti128(a0, 8, 8, 8, 1)
    a2 = xa_aead_vinserti128(a1, 9, 9, 9, 1)
    a3 = xa_aead_vinserti128(a2, 10, 10, 10, 1)
    a4 = xa_aead_vinserti128(a3, 11, 11, 11, 1)
    a4a = xa_aead_load_ymm256(a4, 15, 0, 16, [0, 0, 0, 0, 1, 0, 0, 0])
    a4b = xa_aead_load_ymm256(xa_asm(a4a, vpaddd_yyy(11, 11, 15)), 15, 0, 16, [2, 0, 0, 0, 2, 0, 0, 0])
    a4c = xa_aead_load_ymm256(xa_asm(a4b, vpaddd_yyy(12, 11, 15)), 13, 0, 16, [16777986, 84150022, 151522058, 218894094, 16777986, 84150022, 151522058, 218894094])
    a4d = xa_aead_load_ymm256(a4c, 14, 0, 16, [33619971, 100992007, 168364043, 235736079, 33619971, 100992007, 168364043, 235736079])
    a4e = xa_aead_store_u32s(a4d, 0, 48, [4, 0, 0, 0, 4, 0, 0, 0])
    a5 = xa_asm(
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
    )
    a6 = xa_aead_cc_dr4(a5)
    a7 = xa_asm(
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
    )
    a8 = xa_aead_cc_xor_lo(a7, 0, 1, 2, 3, 0)
    a9 = xa_aead_cc_xor_hi(a8, 0, 1, 2, 3, 64)
    a10 = xa_aead_cc_xor_lo(a9, 4, 5, 6, 7, 128)
    a11 = xa_aead_cc_xor_hi(a10, 4, 5, 6, 7, 192)
    return xa_asm(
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
                            al_bool((not (xa_sb_has_p("rt_b_bytes_chacha20_poly1305_open", rt_names) is None)))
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
                                        (lambda __th_5: xa_rt_aead_chacha20_onto(__th_5))(xa_rt_aead_gcm256_onto(__th_4))
                                )(xa_rt_aead_gcm128_onto(__th_3))
                        )(xa_rt_aead_ecb_onto(__th_2))
                )(xa_rt_aead_probe_onto(__th_1))
        )(None)
    )

