% [Alien pure view (erlang) | 68 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_rt_aead_needed_p/1, xa_rt_aead_x64_ir/0]).

%% Concatenate a list of raw byte integers into a binary string for `(ascii ...)`.
% local
xa_aead_bytes_loop(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xa_aead_bytes_loop(al_cdr(Bs), al_cons(bytes_byte(al_car(Bs)), Acc))
    end.

%% Emit raw x86-64 instruction bytes onto an xa-asm accumulator.
% local
xa_aead_emit_bytes(Acc, Bs) ->
    xa_asm(Acc, ascii(xa_aead_bytes_loop(Bs, nil))).

%% Store a list of 32-bit little-endian words to `[rsp + off]` using scratch GPR `tmp`.
% local
xa_aead_store_u32s(Acc, Tmp, Off, Ws) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            xa_aead_store_u32s(
                xa_asm(Acc, mov_ri(Tmp, al_car(Ws)), mov_mr32(4, Off, Tmp)),
                Tmp,
                (Off + 4),
                al_cdr(Ws)
            )
    end.

%% Materialize a 128-bit constant via instructions into `[rsp + off]` and load into `xmm` (clobbers `tmp`).
% local
xa_aead_load_xmm128(Acc, Xmm, Tmp, Off, Ws) ->
    xa_asm(xa_aead_store_u32s(Acc, Tmp, Off, Ws), movdqu_xm(Xmm, 4, Off)).

%% Materialize a 256-bit constant via instructions into `[rsp + off]` and load into `ymm` (clobbers `tmp`).
% local
xa_aead_load_ymm256(Acc, Ymm, Tmp, Off, Ws) ->
    xa_asm(xa_aead_store_u32s(Acc, Tmp, Off, Ws), vmovdqu_ym(Ymm, 4, Off)).

%% Compute optional REX prefix (0 when unnecessary) for two register indices (reg, rm).
% local
xa_aead_rex(Reg, Rm) ->
    R = case (Reg >= 8) of
        true -> 4;
        false -> 0
    end,
    B = case (Rm >= 8) of
        true -> 1;
        false -> 0
    end,
    case ((R == 0) andalso (B == 0)) of
        true -> 0;
        false -> ((64 + R) + B)
    end.

%% Compute register-to-register ModRM byte (`11 reg[2:0] rm[2:0]`).
% local
xa_aead_modrm(Reg, Rm) ->
    ((192 + (al_mod(Reg, 8) * 8)) + al_mod(Rm, 8)).

%% Emit `66 [REX] 0F opc2 ModRM` (e.g., pand=0xDB, por=0xEB).
% local
xa_aead_sse2(Acc, Opc2, Dst, Src) ->
    Rex = xa_aead_rex(Dst, Src),
    M = xa_aead_modrm(Dst, Src),
    xa_aead_emit_bytes(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, Opc2, M];
            false -> [102, Rex, 15, Opc2, M]
        end
    ).

%% Emit `66 [REX] 0F 38 opc3 ModRM` (aesenc=0xDC, aesenclast=0xDD).
% local
xa_aead_sse38(Acc, Opc3, Dst, Src) ->
    Rex = xa_aead_rex(Dst, Src),
    M = xa_aead_modrm(Dst, Src),
    xa_aead_emit_bytes(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, 56, Opc3, M];
            false -> [102, Rex, 15, 56, Opc3, M]
        end
    ).

%% Emit `66 [REX] 0F 3A opc3 ModRM imm8` (aeskeygenassist=0xDF, pclmulqdq=0x44).
% local
xa_aead_sse3a_imm(Acc, Opc3, Dst, Src, Imm) ->
    Rex = xa_aead_rex(Dst, Src),
    M = xa_aead_modrm(Dst, Src),
    xa_aead_emit_bytes(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, 58, Opc3, M, Imm];
            false -> [102, Rex, 15, 58, Opc3, M, Imm]
        end
    ).

%% Emit `66 [REX.B] 0F opc /ext dst, imm8` (pslldq/psrldq/psllq/psrlq/psrad).
% local
xa_aead_sse_shift(Acc, Opc, Ext, Dst, Imm) ->
    Rex = xa_aead_rex(0, Dst),
    M = xa_aead_modrm(Ext, Dst),
    xa_aead_emit_bytes(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, Opc, M, Imm];
            false -> [102, Rex, 15, Opc, M, Imm]
        end
    ).

%% Emit 3-byte VEX (L=1, pp=66, W=0) instruction with optional trailing imm8 (imm < 0 omits imm8).
% local
xa_aead_vex256(Acc, Mmmmm, Vvvv, Opc, Reg, Rm, Imm) ->
    RInv = case (Reg >= 8) of
        true -> 0;
        false -> 128
    end,
    BInv = case (Rm >= 8) of
        true -> 0;
        false -> 32
    end,
    B1 = (((RInv + 64) + BInv) + Mmmmm),
    B2 = (((15 - Vvvv) * 8) + 5),
    M = xa_aead_modrm(Reg, Rm),
    xa_aead_emit_bytes(
        Acc,
        case (Imm < 0) of
            true -> [196, B1, B2, Opc, M];
            false -> [196, B1, B2, Opc, M, Imm]
        end
    ).

%% Emit `aesenc dst, src`.
% local
xa_aead_aesenc(Acc, Dst, Src) ->
    xa_aead_sse38(Acc, 220, Dst, Src).

%% Emit `aesenclast dst, src`.
% local
xa_aead_aesenclast(Acc, Dst, Src) ->
    xa_aead_sse38(Acc, 221, Dst, Src).

%% Emit `aeskeygenassist dst, src, imm8`.
% local
xa_aead_aeskeygen(Acc, Dst, Src, Imm) ->
    xa_aead_sse3a_imm(Acc, 223, Dst, Src, Imm).

%% Emit `pclmulqdq dst, src, imm8`.
% local
xa_aead_pclmul(Acc, Dst, Src, Imm) ->
    xa_aead_sse3a_imm(Acc, 68, Dst, Src, Imm).

%% Emit `pslldq dst, imm8` (byte shift left).
% local
xa_aead_pslldq(Acc, Dst, Imm) ->
    xa_aead_sse_shift(Acc, 115, 7, Dst, Imm).

%% Emit `psrldq dst, imm8` (byte shift right).
% local
xa_aead_psrldq(Acc, Dst, Imm) ->
    xa_aead_sse_shift(Acc, 115, 3, Dst, Imm).

%% Emit `psllq dst, imm8` (64-bit lane shift left).
% local
xa_aead_psllq(Acc, Dst, Imm) ->
    xa_aead_sse_shift(Acc, 115, 6, Dst, Imm).

%% Emit `psrlq dst, imm8` (64-bit lane shift right).
% local
xa_aead_psrlq(Acc, Dst, Imm) ->
    xa_aead_sse_shift(Acc, 115, 2, Dst, Imm).

%% Emit `psrad dst, imm8` (32-bit lane arithmetic shift right).
% local
xa_aead_psrad(Acc, Dst, Imm) ->
    xa_aead_sse_shift(Acc, 114, 4, Dst, Imm).

%% Emit `pand dst, src`.
% local
xa_aead_pand(Acc, Dst, Src) ->
    xa_aead_sse2(Acc, 219, Dst, Src).

%% Emit `por dst, src`.
% local
xa_aead_por(Acc, Dst, Src) ->
    xa_aead_sse2(Acc, 235, Dst, Src).

%% Emit `vpshufb dst, src1, src2` (256-bit AVX2).
% local
xa_aead_vpshufb(Acc, Dst, Src1, Src2) ->
    xa_aead_vex256(Acc, 2, Src1, 0, Dst, Src2, -1).

%% Emit `vpshufd dst, src, imm8` (256-bit AVX2).
% local
xa_aead_vpshufd(Acc, Dst, Src, Imm) ->
    xa_aead_vex256(Acc, 1, 0, 112, Dst, Src, Imm).

%% Emit `vpslld dst, src, imm8` (256-bit AVX2).
% local
xa_aead_vpslld(Acc, Dst, Src, Imm) ->
    xa_aead_vex256(Acc, 1, Dst, 114, 6, Src, Imm).

%% Emit `vpsrld dst, src, imm8` (256-bit AVX2).
% local
xa_aead_vpsrld(Acc, Dst, Src, Imm) ->
    xa_aead_vex256(Acc, 1, Dst, 114, 2, Src, Imm).

%% Emit `vpor dst, src1, src2` (256-bit AVX2).
% local
xa_aead_vpor(Acc, Dst, Src1, Src2) ->
    xa_aead_vex256(Acc, 1, Src1, 235, Dst, Src2, -1).

%% Emit `vinserti128 dst, src1, xmm_src2, imm8`.
% local
xa_aead_vinserti128(Acc, Dst, Src1, Src2, Imm) ->
    xa_aead_vex256(Acc, 3, Src1, 56, Dst, Src2, Imm).

%% Emit `vextracti128 xmm_dst, ymm_src, imm8`.
% local
xa_aead_vextracti128(Acc, Dst, Src, Imm) ->
    xa_aead_vex256(Acc, 3, 0, 57, Src, Dst, Imm).

%% Emit `rt_aead_hw_probe(rdi=dummy) -> rax=flags` (1=sw, 3=aesni+pclmul, 5=avx2, 7=both).
%% Respects `ALIEN_NO_HW_AEAD=1` so tests can verify HW vs portable bit-exact parity on one host.
% local
xa_rt_aead_probe_onto(Acc) ->
    xa_asm(
        Acc,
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
    ).

%% Expand one AES round key into xmm `dst` from lane `shuf` of aeskeygenassist(`src`, rcon) and store it to
%% `[rsp + off]` (clobbers xmm1, xmm2). AES-128 uses dst = src = xmm0 with lane 0xFF.
% local
xa_aead_rk_step(Acc, Dst, Src, Rcon, Shuf, Off) ->
    A1 = xa_aead_aeskeygen(Acc, 1, Src, Rcon),
    A2 = xa_asm(A1, pshufd_xxi(1, 1, Shuf), movdqa_xx(2, Dst)),
    A3 = xa_aead_pslldq(A2, 2, 4),
    A4 = xa_asm(A3, pxor_xx(Dst, 2)),
    A5 = xa_aead_pslldq(A4, 2, 4),
    A6 = xa_asm(A5, pxor_xx(Dst, 2)),
    A7 = xa_aead_pslldq(A6, 2, 4),
    xa_asm(A7, pxor_xx(Dst, 2), pxor_xx(Dst, 1), movdqu_mx(4, Off, Dst)).

%% Expand AES-128 round keys 1..10 from `xmm0` (key) into `[rsp + 16..175]`.
% local
xa_aead_aes128_expand_loop(Acc, Rcons, Off) ->
    case (Rcons =:= nil orelse Rcons =:= []) of
        true -> Acc;
        false ->
            xa_aead_aes128_expand_loop(
                xa_aead_rk_step(Acc, 0, 0, al_car(Rcons), 255, Off),
                al_cdr(Rcons),
                (Off + 16)
            )
    end.

%% Emit AES-128 key expansion from `[rdi]` (key_ptr) into `[rsp + 0..175]`.
% local
xa_aead_aes128_expand_onto(Acc) ->
    xa_aead_aes128_expand_loop(
        xa_asm(Acc, movdqu_xm(0, 7, 0), movdqu_mx(4, 0, 0)),
        [1, 2, 4, 8, 16, 32, 64, 128, 27, 54],
        16
    ).

%% Expand AES-256 round-key pairs into `[rsp + off]`: even keys take SubWord(RotWord) + rcon of xmm3's last word,
%% odd keys take SubWord of xmm0's last word (FIPS 197 section 5.2, Nk = 8).
% local
xa_aead_aes256_expand_loop(Acc, Rcons, Off) ->
    A1 = xa_aead_rk_step(Acc, 0, 3, al_car(Rcons), 255, Off),
    case al_null(al_cdr(Rcons)) of
        true -> A1;
        false -> xa_aead_aes256_expand_loop(xa_aead_rk_step(A1, 3, 0, 0, 170, (Off + 16)), al_cdr(Rcons), (Off + 32))
    end.

%% Emit AES-256 key expansion from `[rdi]` (32-byte key_ptr) into `[rsp + 0..239]`.
% local
xa_aead_aes256_expand_onto(Acc) ->
    xa_aead_aes256_expand_loop(
        xa_asm(Acc, movdqu_xm(0, 7, 0), movdqu_xm(3, 7, 16), movdqu_mx(4, 0, 0), movdqu_mx(4, 16, 3)),
        [1, 2, 4, 8, 16, 32, 64],
        32
    ).

%% Emit the AES-128 (`nr` = 10) or AES-256 (`nr` = 14) key schedule from `[rdi]` into `[rsp + 0 .. 16 * nr + 15]`.
% local
xa_aead_expand_onto(Acc, Nr) ->
    case (Nr == 14) of
        true -> xa_aead_aes256_expand_onto(Acc);
        false -> xa_aead_aes128_expand_onto(Acc)
    end.

%% Apply the remaining AES rounds to `xmm_blk` using round keys at `[rsp + rk-off .. last]` (clobbers xmm15).
% local
xa_aead_enc1_loop(Acc, Blk, RkOff, Last) ->
    case (RkOff == Last) of
        true -> xa_aead_aesenclast(xa_asm(Acc, movdqu_xm(15, 4, Last)), Blk, 15);
        false ->
            xa_aead_enc1_loop(
                xa_aead_aesenc(xa_asm(Acc, movdqu_xm(15, 4, RkOff)), Blk, 15),
                Blk,
                (RkOff + 16),
                Last
            )
    end.

%% Encrypt 1 block in `xmm_blk` with `nr` rounds using round keys at `[rsp + 0..]`.
% local
xa_aead_enc1(Acc, Blk, Nr) ->
    xa_aead_enc1_loop(xa_asm(Acc, movdqu_xm(15, 4, 0), pxor_xx(Blk, 15)), Blk, 16, (Nr * 16)).

%% Apply the remaining AES rounds to 4 independent blocks in `xmm0..xmm3` (4 aesenc chains in flight, clobbers xmm15).
% local
xa_aead_enc4_loop(Acc, RkOff, Last) ->
    case (RkOff == Last) of
        true ->
            A0 = xa_asm(Acc, movdqu_xm(15, 4, Last)),
            A1 = xa_aead_aesenclast(A0, 0, 15),
            A2 = xa_aead_aesenclast(A1, 1, 15),
            A3 = xa_aead_aesenclast(A2, 2, 15),
            xa_aead_aesenclast(A3, 3, 15);
        false ->
            A0_1 = xa_asm(Acc, movdqu_xm(15, 4, RkOff)),
            A1_1 = xa_aead_aesenc(A0_1, 0, 15),
            A2_1 = xa_aead_aesenc(A1_1, 1, 15),
            A3_1 = xa_aead_aesenc(A2_1, 2, 15),
            A4 = xa_aead_aesenc(A3_1, 3, 15),
            xa_aead_enc4_loop(A4, (RkOff + 16), Last)
    end.

%% Encrypt 4 blocks in `xmm0..xmm3` with `nr` rounds using round keys at `[rsp + 0..]`.
% local
xa_aead_enc4(Acc, Nr) ->
    xa_aead_enc4_loop(
        xa_asm(Acc, movdqu_xm(15, 4, 0), pxor_xx(0, 15), pxor_xx(1, 15), pxor_xx(2, 15), pxor_xx(3, 15)),
        16,
        (Nr * 16)
    ).

%% Emit `rt_aead_aes128_ecb_hw(rdi=ctx) -> 0`: ctx = {key_ptr, in_ptr, out_ptr}.
% local
xa_rt_aead_ecb_onto(Acc) ->
    A0 = xa_asm(Acc, label("rt_aead_aes128_ecb_hw"), sub_ri(4, 184), mov_rr(8, 7), mov_rm(7, 8, 0)),
    A1 = xa_aead_aes128_expand_onto(A0),
    A2 = xa_asm(A1, mov_rm(6, 8, 8), movdqu_xm(3, 6, 0)),
    A3 = xa_aead_enc1(A2, 3, 10),
    xa_asm(A3, mov_rm(2, 8, 16), movdqu_mx(2, 0, 3), add_ri(4, 184), xor_rr(0, 0), ret()).

%% Reduce the 256-bit product [xmm13 : xmm12] modulo the reflected GCM polynomial (xmm7) into xmm10
%% with two PCLMULQDQ folds (clobbers xmm12, xmm14).
% local
xa_aead_ghash_reduce(Acc) ->
    A8 = xa_asm(Acc, movdqa_xx(14, 12)),
    A9 = xa_aead_pclmul(A8, 14, 7, 0),
    A10 = xa_asm(A9, pshufd_xxi(12, 12, 78), pxor_xx(12, 14), movdqa_xx(14, 12)),
    A11 = xa_aead_pclmul(A10, 14, 7, 0),
    xa_asm(A11, pshufd_xxi(12, 12, 78), pxor_xx(12, 14), movdqa_xx(10, 13), pxor_xx(10, 12)).

%% Fold the accumulated Karatsuba middle (xmm14, before the lo/hi correction) into [xmm13 : xmm12], then reduce
%% into xmm10 (clobbers xmm12..xmm15). Reduction is linear, so 4 accumulated products need only one fold.
% local
xa_aead_ghash_fold(Acc) ->
    A4 = xa_asm(Acc, pxor_xx(14, 12), pxor_xx(14, 13), movdqa_xx(15, 14)),
    A5 = xa_aead_pslldq(A4, 15, 8),
    A6 = xa_aead_psrldq(A5, 14, 8),
    xa_aead_ghash_reduce(xa_asm(A6, pxor_xx(12, 15), pxor_xx(13, 14))).

%% Emit reflected GF(2^128) multiply-reduce: xmm10 = GHASH_mul(xmm10, xmm8=H1, xmm9=H_mid, xmm7=poly).
%% Clobbers xmm12, xmm13, xmm14, xmm15.
% local
xa_aead_ghash_mul(Acc) ->
    A0 = xa_asm(Acc, movdqa_xx(12, 10), movdqa_xx(13, 10), pshufd_xxi(14, 10, 78), pxor_xx(14, 10)),
    A1 = xa_aead_pclmul(A0, 12, 8, 0),
    A2 = xa_aead_pclmul(A1, 13, 8, 17),
    A3 = xa_aead_pclmul(A2, 14, 9, 0),
    xa_aead_ghash_fold(A3).

%% Emit `H1 = (H_ref << 1) mod P_r` from `xmm8 = H_ref`, and `xmm9 = pshufd(H1, 0x4E) ^ H1`.
%% Clobbers xmm12, xmm13, xmm14 and the `[rsp + 256]` scratch.
% local
xa_aead_ghash_init_h(Acc) ->
    A0 = xa_asm(Acc, pshufd_xxi(12, 8, 255)),
    A1 = xa_aead_psrad(A0, 12, 31),
    A2 = xa_asm(A1, movdqa_xx(13, 8), movdqa_xx(14, 8)),
    A3 = xa_aead_psllq(A2, 13, 1),
    A4 = xa_aead_psrlq(A3, 14, 63),
    A5 = xa_aead_pslldq(A4, 14, 8),
    A6 = xa_aead_por(A5, 13, 14),
    A7 = xa_aead_load_xmm128(A6, 14, 0, 256, [1, 0, 0, 3254779904]),
    A8 = xa_aead_pand(A7, 12, 14),
    xa_asm(A8, movdqa_xx(8, 13), pxor_xx(8, 12), pshufd_xxi(9, 8, 78), pxor_xx(9, 8)).

%% Store xmm10 as H^k' at `[rsp + hoff]` and its Karatsuba middle at `[rsp + hoff + 64]` (clobbers xmm12).
% local
xa_aead_store_hpow(Acc, Hoff) ->
    xa_asm(
        Acc,
        movdqu_mx(4, Hoff, 10),
        pshufd_xxi(12, 10, 78),
        pxor_xx(12, 10),
        movdqu_mx(4, (Hoff + 64), 12)
    ).

%% Precompute H^1'..H^4' (H^(k+1)' = GHASH_mul(H^k', H)) and their Karatsuba middles into `[rsp + 320..447]`.
% local
xa_aead_gcm_hpowers_onto(Acc) ->
    A0 = xa_asm(Acc, movdqu_mx(4, 320, 8), movdqu_mx(4, 384, 9), movdqa_xx(10, 8)),
    A1 = xa_aead_store_hpow(xa_aead_ghash_mul(A0), 336),
    A2 = xa_aead_store_hpow(xa_aead_ghash_mul(A1), 352),
    xa_aead_store_hpow(xa_aead_ghash_mul(A2), 368).

%% Emit GHASH feed of a single 16-byte big-endian block in `xmm_blk` into `xmm10` (clobbers xmm_blk, xmm12..15).
% local
xa_aead_ghash_block(Acc, Blk) ->
    xa_aead_ghash_mul(xa_asm(Acc, pshufb_xx(Blk, 6), pxor_xx(10, Blk))).

%% Accumulate the Karatsuba partial products of byte-swapped `xmm_blk` times H^k' (`[rsp + hoff]`, middle at
%% `[rsp + moff]`) into lo/hi/mid xmm12/xmm13/xmm14; `first` initializes them (clobbers xmm_blk, xmm4, xmm5, xmm15).
% local
xa_aead_ghash_acc(Acc, Blk, Hoff, Moff, First) ->
    A0 = xa_asm(Acc, movdqu_xm(15, 4, Hoff), movdqa_xx(4, Blk), movdqa_xx(5, Blk)),
    A1 = xa_aead_pclmul(xa_aead_pclmul(A0, 4, 15, 0), 5, 15, 17),
    A2 = xa_asm(A1, pshufd_xxi(15, Blk, 78), pxor_xx(15, Blk), movdqu_xm(Blk, 4, Moff)),
    A3 = xa_aead_pclmul(A2, 15, Blk, 0),
    case al_truthy(First) of
        true -> xa_asm(A3, movdqa_xx(12, 4), movdqa_xx(13, 5), movdqa_xx(14, 15));
        false -> xa_asm(A3, pxor_xx(12, 4), pxor_xx(13, 5), pxor_xx(14, 15))
    end.

%% Emit aggregated 4-block GHASH of big-endian blocks in `xmm0..xmm3`:
%% X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H with a single reduction (clobbers xmm0..xmm5, xmm12..xmm15).
% local
xa_aead_ghash4(Acc) ->
    A0 = xa_asm(Acc, pshufb_xx(0, 6), pshufb_xx(1, 6), pshufb_xx(2, 6), pshufb_xx(3, 6), pxor_xx(0, 10)),
    A1 = xa_aead_ghash_acc(A0, 0, 368, 432, true),
    A2 = xa_aead_ghash_acc(A1, 1, 352, 416, nil),
    A3 = xa_aead_ghash_acc(A2, 2, 336, 400, nil),
    A4 = xa_aead_ghash_acc(A3, 3, 320, 384, nil),
    xa_aead_ghash_fold(A4).

%% Emit a zero-padded partial-block copy (rsi=src, rcx=rem in 1..15) into `[rsp+256..271]`, load to `xmm0`, and GHASH.
% local
xa_aead_ghash_partial(Acc, LblPfx) ->
    xa_aead_ghash_block(
        xa_asm(
            Acc,
            pxor_xx(0, 0),
            movdqu_mx(4, 256, 0),
            xor_rr(2, 2),
            label((LblPfx ++ "_cp")),
            movzx_rm8(0, 6, 0),
            mov_rr(10, 4),
            add_ri(10, 256),
            add_rr(10, 2),
            mov_mr8(10, 0, 0),
            add_ri(6, 1),
            add_ri(2, 1),
            cmp_rr(2, 1),
            jcc("b", (LblPfx ++ "_cp")),
            movdqu_xm(0, 4, 256)
        ),
        0
    ).

%% Emit the 4-block (64 B per iteration) AES-CTR + aggregated GHASH bulk loop with `nr` rounds and label prefix `p`.
%% On entry: rsi=in_ptr, rdx=out_ptr, rcx=rem_len, r9=is_decrypt.
% local
xa_aead_gcm_bulk4_onto(Acc, Nr, P) ->
    A0 = xa_asm(
        Acc,
        label((P ++ "_bulk4")),
        cmp_ri(1, 64),
        jcc("b", (P ++ "_bulk1")),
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
    ),
    A1 = xa_aead_enc4(A0, Nr),
    A2 = xa_asm(
        A1,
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
        jcc("ne", (P ++ "_bulk4_next"))
    ),
    A3 = xa_aead_ghash4(A2),
    xa_asm(
        A3,
        label((P ++ "_bulk4_next")),
        add_ri(6, 64),
        add_ri(2, 64),
        sub_ri(1, 64),
        jmp((P ++ "_bulk4"))
    ).

%% Emit the 1-block + partial-tail AES-CTR + GHASH epilogue with `nr` rounds and label prefix `p`.
% local
xa_aead_gcm_tail_onto(Acc, Nr, P) ->
    A0 = xa_asm(
        Acc,
        label((P ++ "_bulk1")),
        cmp_ri(1, 16),
        jcc("b", (P ++ "_rem")),
        movdqu_xm(12, 4, 304),
        paddd_xx(11, 12),
        movdqa_xx(0, 11),
        pshufb_xx(0, 6)
    ),
    A1 = xa_aead_enc1(A0, 0, Nr),
    A2 = xa_asm(
        A1,
        movdqu_xm(4, 6, 0),
        pxor_xx(0, 4),
        movdqu_mx(2, 0, 0),
        cmp_ri(9, 0),
        jcc("ne", (P ++ "_bulk1_next"))
    ),
    A3 = xa_aead_ghash_block(A2, 0),
    A4 = xa_asm(
        A3,
        label((P ++ "_bulk1_next")),
        add_ri(6, 16),
        add_ri(2, 16),
        sub_ri(1, 16),
        jmp((P ++ "_bulk1")),
        label((P ++ "_rem")),
        cmp_ri(1, 0),
        jcc("e", (P ++ "_payload_done")),
        movdqu_xm(12, 4, 304),
        paddd_xx(11, 12),
        movdqa_xx(0, 11),
        pshufb_xx(0, 6)
    ),
    A5 = xa_aead_enc1(A4, 0, Nr),
    A6 = xa_asm(
        A5,
        movdqu_mx(4, 256, 0),
        pxor_xx(1, 1),
        movdqu_mx(4, 288, 1),
        xor_rr(10, 10),
        label((P ++ "_rem_lp")),
        movzx_rm8(0, 6, 0),
        mov_rr(11, 4),
        add_ri(11, 256),
        add_rr(11, 10),
        movzx_rm8(8, 11, 0),
        xor_rr(8, 0),
        mov_mr8(2, 0, 8),
        cmp_ri(9, 0),
        jcc("ne", (P ++ "_rem_next")),
        mov_rr(11, 4),
        add_ri(11, 288),
        add_rr(11, 10),
        mov_mr8(11, 0, 8),
        label((P ++ "_rem_next")),
        add_ri(6, 1),
        add_ri(2, 1),
        add_ri(10, 1),
        cmp_rr(10, 1),
        jcc("b", (P ++ "_rem_lp")),
        cmp_ri(9, 0),
        jcc("ne", (P ++ "_success")),
        movdqu_xm(0, 4, 288)
    ),
    xa_aead_ghash_block(A6, 0).

%% Hash the ciphertext (4-block aggregated, then 1-block and partial) before entering the AES-CTR loop on open.
%% Seal jumps straight to CTR.
% local
xa_aead_gcm_auth_onto(Acc, P) ->
    A0 = xa_asm(
        Acc,
        mov_rm(9, 8, 64),
        cmp_ri(9, 0),
        jcc("e", (P ++ "_ctr_setup")),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        label((P ++ "_auth4")),
        cmp_ri(1, 64),
        jcc("b", (P ++ "_auth_lp")),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48)
    ),
    A1 = xa_aead_ghash4(A0),
    A2 = xa_asm(
        A1,
        add_ri(6, 64),
        sub_ri(1, 64),
        jmp((P ++ "_auth4")),
        label((P ++ "_auth_lp")),
        cmp_ri(1, 16),
        jcc("b", (P ++ "_auth_rem")),
        movdqu_xm(0, 6, 0)
    ),
    A3 = xa_aead_ghash_block(A2, 0),
    A4 = xa_asm(
        A3,
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp((P ++ "_auth_lp")),
        label((P ++ "_auth_rem")),
        cmp_ri(1, 0),
        jcc("e", (P ++ "_lenblk"))
    ),
    xa_asm(xa_aead_ghash_partial(A4, (P ++ "_auth")), jmp((P ++ "_lenblk"))).

%% Emit GCM setup for `nr` rounds: key schedule, constants, H^1..H^4, J0 and E(K, J0), zero X, then GHASH the AAD.
%% Leaves r8 = ctx.
% local
xa_aead_gcm_setup_onto(Acc, Nr, P) ->
    A1 = xa_aead_expand_onto(Acc, Nr),
    A1b = xa_aead_store_u32s(A1, 0, 304, [1, 0, 0, 0]),
    A1c = xa_aead_load_xmm128(A1b, 6, 0, 256, [202182159, 134810123, 67438087, 66051]),
    A1d = xa_aead_load_xmm128(A1c, 7, 0, 256, [0, 3254779904, 0, 0]),
    A3 = xa_aead_enc1(xa_asm(A1d, pxor_xx(8, 8)), 8, Nr),
    A4 = xa_aead_gcm_hpowers_onto(xa_aead_ghash_init_h(xa_asm(A3, pshufb_xx(8, 6)))),
    A5 = xa_asm(
        A4,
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
    ),
    A6 = xa_aead_enc1(A5, 0, Nr),
    A7 = xa_asm(
        A6,
        movdqu_mx(4, 240, 0),
        pshufb_xx(11, 6),
        pxor_xx(10, 10),
        mov_rm(6, 8, 16),
        mov_rm(1, 8, 24),
        label((P ++ "_aad_lp")),
        cmp_ri(1, 16),
        jcc("b", (P ++ "_aad_rem")),
        movdqu_xm(0, 6, 0)
    ),
    A8 = xa_aead_ghash_block(A7, 0),
    A9 = xa_asm(
        A8,
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp((P ++ "_aad_lp")),
        label((P ++ "_aad_rem")),
        cmp_ri(1, 0),
        jcc("e", (P ++ "_aad_done"))
    ),
    xa_asm(xa_aead_ghash_partial(A9, (P ++ "_aad")), label((P ++ "_aad_done")), mov_rm(8, 4, 272)).

%% Emit AES-NI/PCLMULQDQ GCM `name` with `nr` rounds and local label prefix `p`. Seal writes the tag; open
%% verifies it before CTR. Return 1 on success, 0 on tag mismatch.
% local
xa_rt_aead_gcm_onto(Acc, Nr, Name, P) ->
    A0 = xa_asm(Acc, label(Name), sub_ri(4, 448), mov_mr(4, 272, 7), mov_rm(7, 7, 0)),
    Auth = xa_aead_gcm_auth_onto(xa_aead_gcm_setup_onto(A0, Nr, P), P),
    A11 = xa_asm(
        Auth,
        label((P ++ "_ctr_setup")),
        mov_rm(8, 4, 272),
        mov_rm(6, 8, 32),
        mov_rm(1, 8, 40),
        mov_rm(2, 8, 48),
        mov_rm(9, 8, 64)
    ),
    A13 = xa_aead_gcm_tail_onto(xa_aead_gcm_bulk4_onto(A11, Nr, P), Nr, P),
    A14 = xa_asm(
        A13,
        label((P ++ "_payload_done")),
        cmp_ri(9, 0),
        jcc("ne", (P ++ "_success")),
        label((P ++ "_lenblk")),
        mov_rm(8, 4, 272),
        mov_rm(0, 8, 40),
        shl_ri(0, 3),
        mov_mr(4, 256, 0),
        mov_rm(0, 8, 24),
        shl_ri(0, 3),
        mov_mr(4, 264, 0),
        movdqu_xm(0, 4, 256),
        pxor_xx(10, 0)
    ),
    A15 = xa_aead_ghash_mul(A14),
    xa_asm(
        A15,
        pshufb_xx(10, 6),
        movdqu_xm(0, 4, 240),
        pxor_xx(10, 0),
        mov_rm(2, 8, 56),
        cmp_ri(9, 0),
        jcc("e", (P ++ "_store_tag")),
        movdqu_xm(0, 2, 0),
        pxor_xx(10, 0),
        movdqu_mx(4, 256, 10),
        mov_rm(0, 4, 256),
        mov_rm(2, 4, 264),
        or_rr(0, 2),
        jcc("e", (P ++ "_ctr_setup")),
        xor_rr(0, 0),
        add_ri(4, 448),
        ret(),
        label((P ++ "_store_tag")),
        movdqu_mx(2, 0, 10),
        label((P ++ "_success")),
        mov_ri(0, 1),
        add_ri(4, 448),
        ret()
    ).

%% Emit the AES-128-GCM leaf `rt_aead_aes128_gcm_hw` (10 rounds).
% local
xa_rt_aead_gcm128_onto(Acc) ->
    xa_rt_aead_gcm_onto(Acc, 10, "rt_aead_aes128_gcm_hw", ".Lgcm").

%% Emit the AES-256-GCM leaf `rt_aead_aes256_gcm_hw` (14 rounds).
% local
xa_rt_aead_gcm256_onto(Acc) ->
    xa_rt_aead_gcm_onto(Acc, 14, "rt_aead_aes256_gcm_hw", ".Lg256").

%% Emit one AVX2 ChaCha20 column/diagonal quarter-round pair on (a0..d0) and (a1..d1) interleaved.
% local
xa_aead_cc_qr2(Acc, A0, B0, C0, D0, A1, B1, C1, D1) ->
    S0 = xa_asm(
        Acc,
        vpaddd_yyy(A0, A0, B0),
        vpaddd_yyy(A1, A1, B1),
        vpxor_yyy(D0, D0, A0),
        vpxor_yyy(D1, D1, A1)
    ),
    S1 = xa_aead_vpshufb(xa_aead_vpshufb(S0, D0, D0, 13), D1, D1, 13),
    S2 = xa_asm(
        S1,
        vpaddd_yyy(C0, C0, D0),
        vpaddd_yyy(C1, C1, D1),
        vpxor_yyy(B0, B0, C0),
        vpxor_yyy(B1, B1, C1)
    ),
    S3 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(S2, 15, B0, 12), B0, B0, 20), B0, B0, 15),
    S4 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(S3, 15, B1, 12), B1, B1, 20), B1, B1, 15),
    S5 = xa_asm(
        S4,
        vpaddd_yyy(A0, A0, B0),
        vpaddd_yyy(A1, A1, B1),
        vpxor_yyy(D0, D0, A0),
        vpxor_yyy(D1, D1, A1)
    ),
    S6 = xa_aead_vpshufb(xa_aead_vpshufb(S5, D0, D0, 14), D1, D1, 14),
    S7 = xa_asm(
        S6,
        vpaddd_yyy(C0, C0, D0),
        vpaddd_yyy(C1, C1, D1),
        vpxor_yyy(B0, B0, C0),
        vpxor_yyy(B1, B1, C1)
    ),
    S8 = xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(S7, 15, B0, 7), B0, B0, 25), B0, B0, 15),
    xa_aead_vpor(xa_aead_vpsrld(xa_aead_vpslld(S8, 15, B1, 7), B1, B1, 25), B1, B1, 15).

%% Emit one ChaCha20 double-round on 4 blocks in ymm0..ymm7.
% local
xa_aead_cc_dr4(Acc) ->
    A1 = xa_aead_cc_qr2(Acc, 0, 1, 2, 3, 4, 5, 6, 7),
    A2 = xa_aead_vpshufd(xa_aead_vpshufd(A1, 1, 1, 57), 5, 5, 57),
    A3 = xa_aead_vpshufd(xa_aead_vpshufd(A2, 2, 2, 78), 6, 6, 78),
    A4 = xa_aead_vpshufd(xa_aead_vpshufd(A3, 3, 3, 147), 7, 7, 147),
    A5 = xa_aead_cc_qr2(A4, 0, 1, 2, 3, 4, 5, 6, 7),
    A6 = xa_aead_vpshufd(xa_aead_vpshufd(A5, 1, 1, 147), 5, 5, 147),
    A7 = xa_aead_vpshufd(xa_aead_vpshufd(A6, 2, 2, 78), 6, 6, 78),
    xa_aead_vpshufd(xa_aead_vpshufd(A7, 3, 3, 57), 7, 7, 57).

%% Emit `vpxor xmm15, xmm_src1, [rsi + disp]` (128-bit VEX, disp >= 0).
% local
xa_aead_vpxor_rsi(Acc, Src1, Disp) ->
    B1 = 97,
    B2 = (((15 - Src1) * 8) + 1),
    case (Disp < 128) of
        true -> xa_aead_emit_bytes(Acc, [196, B1, B2, 239, 126, Disp]);
        false ->
            xa_aead_emit_bytes(
                Acc,
                [
                    196,
                    B1,
                    B2,
                    239,
                    190,
                    (Disp band 255),
                    ((Disp bsr 8) band 255),
                    ((Disp bsr 16) band 255),
                    ((Disp bsr 24) band 255)
                ]
            )
    end.

%% Emit `vmovdqu [rdx + disp], xmm15` (128-bit VEX, disp >= 0).
% local
xa_aead_vmovdqu_rdx15(Acc, Disp) ->
    case (Disp < 128) of
        true -> xa_aead_emit_bytes(Acc, [197, 122, 127, 122, Disp]);
        false ->
            xa_aead_emit_bytes(
                Acc,
                [
                    197,
                    122,
                    127,
                    186,
                    (Disp band 255),
                    ((Disp bsr 8) band 255),
                    ((Disp bsr 16) band 255),
                    ((Disp bsr 24) band 255)
                ]
            )
    end.

%% Emit XOR+store of one 64-byte block from low 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
% local
xa_aead_cc_xor_lo(Acc, R0, R1, R2, R3, Off) ->
    A0 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(Acc, R0, Off), Off),
    A1 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(A0, R1, (Off + 16)), (Off + 16)),
    A2 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(A1, R2, (Off + 32)), (Off + 32)),
    xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(A2, R3, (Off + 48)), (Off + 48)).

%% Emit XOR+store of one 64-byte block from high 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
% local
xa_aead_cc_xor_hi(Acc, R0, R1, R2, R3, Off) ->
    A0 = xa_aead_vmovdqu_rdx15(xa_aead_vpxor_rsi(xa_aead_vextracti128(Acc, 15, R0, 1), 15, Off), Off),
    A1 = xa_aead_vmovdqu_rdx15(
        xa_aead_vpxor_rsi(xa_aead_vextracti128(A0, 15, R1, 1), 15, (Off + 16)),
        (Off + 16)
    ),
    A2 = xa_aead_vmovdqu_rdx15(
        xa_aead_vpxor_rsi(xa_aead_vextracti128(A1, 15, R2, 1), 15, (Off + 32)),
        (Off + 32)
    ),
    xa_aead_vmovdqu_rdx15(
        xa_aead_vpxor_rsi(xa_aead_vextracti128(A2, 15, R3, 1), 15, (Off + 48)),
        (Off + 48)
    ).

%% Emit `rt_aead_chacha20_avx2(rdi=ctx) -> rax=bytes_done` (multiple of 256).
%% ctx = {key_ptr, nonce_ptr, ctr_u32, in_ptr, in_len, out_ptr}. Return 0 without
%% writing if the requested stream (including its scalar tail) would wrap the counter.
% local
xa_rt_aead_chacha20_onto(Acc) ->
    A0 = xa_asm(
        Acc,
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
    ),
    A1 = xa_aead_vinserti128(A0, 8, 8, 8, 1),
    A2 = xa_aead_vinserti128(A1, 9, 9, 9, 1),
    A3 = xa_aead_vinserti128(A2, 10, 10, 10, 1),
    A4 = xa_aead_vinserti128(A3, 11, 11, 11, 1),
    A4a = xa_aead_load_ymm256(A4, 15, 0, 16, [0, 0, 0, 0, 1, 0, 0, 0]),
    A4b = xa_aead_load_ymm256(xa_asm(A4a, vpaddd_yyy(11, 11, 15)), 15, 0, 16, [2, 0, 0, 0, 2, 0, 0, 0]),
    A4c = xa_aead_load_ymm256(
        xa_asm(A4b, vpaddd_yyy(12, 11, 15)),
        13,
        0,
        16,
        [16777986, 84150022, 151522058, 218894094, 16777986, 84150022, 151522058, 218894094]
    ),
    A4d = xa_aead_load_ymm256(
        A4c,
        14,
        0,
        16,
        [33619971, 100992007, 168364043, 235736079, 33619971, 100992007, 168364043, 235736079]
    ),
    A4e = xa_aead_store_u32s(A4d, 0, 48, [4, 0, 0, 0, 4, 0, 0, 0]),
    A5 = xa_asm(
        A4e,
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
    ),
    A6 = xa_aead_cc_dr4(A5),
    A7 = xa_asm(
        A6,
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
    ),
    A8 = xa_aead_cc_xor_lo(A7, 0, 1, 2, 3, 0),
    A9 = xa_aead_cc_xor_hi(A8, 0, 1, 2, 3, 64),
    A10 = xa_aead_cc_xor_lo(A9, 4, 5, 6, 7, 128),
    A11 = xa_aead_cc_xor_hi(A10, 4, 5, 6, 7, 192),
    xa_asm(
        A11,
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
    ).

%% True when any AEAD runtime entry is present in the shaken runtime routine set `rt-names`.
xa_rt_aead_needed_p(RtNames) ->
    ((not al_null(xa_sb_has_p("rt_b_bytes_aes128_ecb_block", RtNames))) orelse
        (not al_null(xa_sb_has_p("rt_b_bytes_aes128_gcm_seal", RtNames))) orelse
        (not al_null(xa_sb_has_p("rt_b_bytes_aes128_gcm_open", RtNames))) orelse
        (not al_null(xa_sb_has_p("rt_b_bytes_aes256_gcm_seal", RtNames))) orelse
        (not al_null(xa_sb_has_p("rt_b_bytes_aes256_gcm_open", RtNames))) orelse
        (not al_null(xa_sb_has_p("rt_b_bytes_chacha20_poly1305_seal", RtNames))) orelse
        (not al_null(xa_sb_has_p("rt_b_bytes_chacha20_poly1305_open", RtNames)))).

%% Emit all x86-64 hardware AEAD leaves as an xa-asm IR list (constants materialized via instructions).
xa_rt_aead_x64_ir() ->
    lists:reverse(begin
    _Th1 = nil,
    _Th2 = xa_rt_aead_probe_onto(_Th1),
    _Th3 = xa_rt_aead_ecb_onto(_Th2),
    _Th4 = xa_rt_aead_gcm128_onto(_Th3),
    _Th5 = xa_rt_aead_gcm256_onto(_Th4),
    xa_rt_aead_chacha20_onto(_Th5)
end).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

