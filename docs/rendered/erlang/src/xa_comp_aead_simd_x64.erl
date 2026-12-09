% [Alien pure view (erlang) | 140 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_rt_aead_simd_x64_ir/0]).

% local
xa_simd_bytes_loop(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xa_simd_bytes_loop(al_cdr(Bs), al_cons(bytes_byte(al_car(Bs)), Acc))
    end.

% local
xa_simd_emit(Acc, Bs) ->
    xa_asm(Acc, ascii(xa_simd_bytes_loop(Bs, nil))).

% local
xa_simd_le_loop(V, N, Acc) ->
    case (N == 0) of
        true -> lists:reverse(Acc);
        false -> xa_simd_le_loop((V bsr 8), (N - 1), al_cons((V band 255), Acc))
    end.

% local
xa_simd_le(V, N) ->
    xa_simd_le_loop(V, N, nil).

% local
xa_simd_modrm(Reg, Rm) ->
    ((192 + (al_mod(Reg, 8) * 8)) + al_mod(Rm, 8)).

% local
xa_simd_memopn(Reg, Base, Disp, Sc) ->
    R = al_mod(Reg, 8),
    B = al_mod(Base, 8),
    Sib = case (B == 4) of
        true -> [36];
        false -> nil
    end,
    Sd = al_div(Disp, Sc),
    case ((Disp == 0) andalso (not (B == 5))) of
        true -> al_cons(((R * 8) + B), Sib);
        false -> case (((Sd * Sc) == Disp) andalso (Sd >= -128) andalso (Sd =< 127)) of
            true -> al_cons(((64 + (R * 8)) + B), (Sib ++ [(Sd band 255)]));
            false -> al_cons(((128 + (R * 8)) + B), (Sib ++ xa_simd_le(Disp, 4)))
        end
    end.

% local
xa_simd_memop(Reg, Base, Disp) ->
    xa_simd_memopn(Reg, Base, Disp, 1).

% local
xa_simd_rex(Reg, Rm) ->
    ((64 + case (Reg >= 8) of
    true -> 4;
    false -> 0
end) + case (Rm >= 8) of
    true -> 1;
    false -> 0
end).

% local
xa_simd_gm(Acc, Opcs, Reg, Base, Disp, Tail) ->
    Rx = ((72 + case (Reg >= 8) of
    true -> 4;
    false -> 0
end) + case (Base >= 8) of
    true -> 1;
    false -> 0
end),
    xa_simd_emit(Acc, al_cons(Rx, (Opcs ++ (xa_simd_memop(Reg, Base, Disp) ++ Tail)))).

% local
xa_simd_ldq(Acc, R, Base, Disp) ->
    xa_simd_gm(Acc, [139], R, Base, Disp, nil).

% local
xa_simd_stq(Acc, Base, Disp, R) ->
    xa_simd_gm(Acc, [137], R, Base, Disp, nil).

% local
xa_simd_addq_m(Acc, R, Base, Disp) ->
    xa_simd_gm(Acc, [3], R, Base, Disp, nil).

% local
xa_simd_adcq_m(Acc, R, Base, Disp) ->
    xa_simd_gm(Acc, [19], R, Base, Disp, nil).

% local
xa_simd_xorq_m(Acc, R, Base, Disp) ->
    xa_simd_gm(Acc, [51], R, Base, Disp, nil).

% local
xa_simd_imulq_m(Acc, R, Base, Disp) ->
    xa_simd_gm(Acc, [15, 175], R, Base, Disp, nil).

% local
xa_simd_adc_ri8(Acc, R, Imm) ->
    xa_simd_emit(
        Acc,
        [
            (72 + case (R >= 8) of
                true -> 1;
                false -> 0
            end),
            131,
            (208 + al_mod(R, 8)),
            (Imm band 255)
        ]
    ).

% local
xa_simd_store_u32s(Acc, Tmp, Off, Ws) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            xa_simd_store_u32s(
                xa_asm(Acc, mov_ri(Tmp, al_car(Ws)), mov_mr32(4, Off, Tmp)),
                Tmp,
                (Off + 4),
                al_cdr(Ws)
            )
    end.

%% EVEX prefix bytes (62 P0 P1 P2, unmasked, no broadcast) for vector length `ll` (0 xmm, 1 ymm, 2 zmm).
% local
xa_simd_evp(Ll, Pp, Mm, W, V, Reg, Rm, Mem) ->
    [
        98,
        ((((case ((Reg band 8) == 0) of
            true -> 128;
            false -> 0
        end + case (al_truthy(Mem) orelse (Rm < 16)) of
            true -> 64;
            false -> 0
        end) + case ((Rm band 8) == 0) of
            true -> 32;
            false -> 0
        end) + case (Reg < 16) of
            true -> 16;
            false -> 0
        end) + Mm),
        ((((W * 128) + ((15 - (V band 15)) * 8)) + 4) + Pp),
        ((Ll * 32) + case (V < 16) of
            true -> 8;
            false -> 0
        end)
    ].

% local
xa_simd_ev(Acc, Ll, Pp, Mm, W, V, Opc, Reg, Rm, Imm) ->
    xa_simd_emit(
        Acc,
        (xa_simd_evp(Ll, Pp, Mm, W, V, Reg, Rm, nil) ++ [Opc | al_cons(xa_simd_modrm(Reg, Rm), case (Imm < 0) of
            true -> nil;
            false -> [Imm]
        end)])
    ).

% local
xa_simd_evm(Acc, Ll, Pp, Mm, W, V, Opc, Reg, Base, Disp, N, Imm) ->
    xa_simd_emit(
        Acc,
        (xa_simd_evp(Ll, Pp, Mm, W, V, Reg, Base, true) ++ al_cons(Opc, (xa_simd_memopn(Reg, Base, Disp, N) ++ case (Imm < 0) of
            true -> nil;
            false -> [Imm]
        end)))
    ).

%% ZMM (512-bit) EVEX helpers.
% local
xa_simd_z3(Acc, Mm, W, Opc, Dst, A, B, Imm) ->
    xa_simd_ev(Acc, 2, 1, Mm, W, A, Opc, Dst, B, Imm).

% local
xa_simd_zld(Acc, Z, Base, Disp) ->
    xa_simd_evm(Acc, 2, 2, 1, 1, 0, 111, Z, Base, Disp, 64, -1).

% local
xa_simd_zst(Acc, Base, Disp, Z) ->
    xa_simd_evm(Acc, 2, 2, 1, 1, 0, 127, Z, Base, Disp, 64, -1).

% local
xa_simd_zxor(Acc, Dst, A, B) ->
    xa_simd_z3(Acc, 1, 0, 239, Dst, A, B, -1).

% local
xa_simd_zxorm(Acc, Dst, A, Base, Disp) ->
    xa_simd_evm(Acc, 2, 1, 1, 0, A, 239, Dst, Base, Disp, 64, -1).

% local
xa_simd_zaddd(Acc, Dst, A, B) ->
    xa_simd_z3(Acc, 1, 0, 254, Dst, A, B, -1).

% local
xa_simd_zprold(Acc, Dst, Src, Imm) ->
    xa_simd_ev(Acc, 2, 1, 1, 0, Dst, 114, 1, Src, Imm).

% local
xa_simd_zpshufd(Acc, Dst, Src, Imm) ->
    xa_simd_ev(Acc, 2, 1, 1, 0, 0, 112, Dst, Src, Imm).

% local
xa_simd_zshuf64(Acc, Dst, A, B, Imm) ->
    xa_simd_z3(Acc, 3, 1, 67, Dst, A, B, Imm).

% local
xa_simd_zbcast(Acc, Z, Base, Disp) ->
    xa_simd_evm(Acc, 2, 1, 2, 0, 0, 90, Z, Base, Disp, 16, -1).

% local
xa_simd_zclmul(Acc, Dst, A, B, Imm) ->
    xa_simd_z3(Acc, 3, 0, 68, Dst, A, B, Imm).

% local
xa_simd_ztern(Acc, Dst, A, B, Imm) ->
    xa_simd_z3(Acc, 3, 1, 37, Dst, A, B, Imm).

% local
xa_simd_zslldq(Acc, Dst, Src, Imm) ->
    xa_simd_ev(Acc, 2, 1, 1, 0, Dst, 115, 7, Src, Imm).

% local
xa_simd_zsrldq(Acc, Dst, Src, Imm) ->
    xa_simd_ev(Acc, 2, 1, 1, 0, Dst, 115, 3, Src, Imm).

% local
xa_simd_xxor(Acc, Dst, A, B) ->
    xa_simd_ev(Acc, 0, 1, 1, 0, A, 239, Dst, B, -1).

% local
xa_simd_zaesenc(Acc, Dst, A, B, Last) ->
    xa_simd_z3(
        Acc,
        2,
        0,
        case al_truthy(Last) of
            true -> 221;
            false -> 220
        end,
        Dst,
        A,
        B,
        -1
    ).

% local
xa_simd_p5_unpckl(Acc, Dst, A, B) ->
    xa_simd_ev(Acc, 2, 1, 1, 1, A, 108, Dst, B, -1).

% local
xa_simd_p5_unpckh(Acc, Dst, A, B) ->
    xa_simd_ev(Acc, 2, 1, 1, 1, A, 109, Dst, B, -1).

% local
xa_simd_p5_mulq(Acc, Ll, Dst, A, B) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, A, 244, Dst, B, -1).

% local
xa_simd_p5_addq(Acc, Ll, Dst, A, B) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, A, 212, Dst, B, -1).

% local
xa_simd_p5_andq(Acc, Ll, Dst, A, B) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, A, 219, Dst, B, -1).

% local
xa_simd_p5_orq(Acc, Ll, Dst, A, B) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, A, 235, Dst, B, -1).

% local
xa_simd_p5_srlq(Acc, Ll, Dst, Src, Imm) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, Dst, 115, 2, Src, Imm).

% local
xa_simd_p5_sllq(Acc, Ll, Dst, Src, Imm) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, Dst, 115, 6, Src, Imm).

% local
xa_simd_xld64(Acc, X, Base, Disp) ->
    xa_simd_evm(Acc, 0, 2, 1, 1, 0, 111, X, Base, Disp, 16, -1).

% local
xa_simd_xst64(Acc, Base, Disp, X) ->
    xa_simd_evm(Acc, 0, 2, 1, 1, 0, 127, X, Base, Disp, 16, -1).

%% YMM/XMM EVEX helpers (for 4-word AVX-512VL SHA-512).
% local
xa_simd_yld64(Acc, Y, Base, Disp) ->
    xa_simd_evm(Acc, 1, 2, 1, 1, 0, 111, Y, Base, Disp, 32, -1).

% local
xa_simd_yst64(Acc, Base, Disp, Y) ->
    xa_simd_evm(Acc, 1, 2, 1, 1, 0, 127, Y, Base, Disp, 32, -1).

% local
xa_simd_ypshufb(Acc, Dst, A, B) ->
    xa_simd_ev(Acc, 1, 1, 2, 0, A, 0, Dst, B, -1).

% local
xa_simd_ypaddq(Acc, Dst, A, B) ->
    xa_simd_ev(Acc, 1, 1, 1, 1, A, 212, Dst, B, -1).

% local
xa_simd_ypaddqm(Acc, Dst, A, Base, Disp) ->
    xa_simd_evm(Acc, 1, 1, 1, 1, A, 212, Dst, Base, Disp, 32, -1).

% local
xa_simd_xpaddq(Acc, Dst, A, B) ->
    xa_simd_ev(Acc, 0, 1, 1, 1, A, 212, Dst, B, -1).

% local
xa_simd_yprorq(Acc, Ll, Dst, Src, Imm) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, Dst, 114, 0, Src, Imm).

% local
xa_simd_ysrlq(Acc, Ll, Dst, Src, Imm) ->
    xa_simd_ev(Acc, Ll, 1, 1, 1, Dst, 115, 2, Src, Imm).

% local
xa_simd_ytern(Acc, Ll, Dst, A, B, Imm) ->
    xa_simd_ev(Acc, Ll, 1, 3, 1, A, 37, Dst, B, Imm).

% local
xa_simd_yalignq(Acc, Dst, A, B, Imm) ->
    xa_simd_ev(Acc, 1, 1, 3, 1, A, 3, Dst, B, Imm).

% local
xa_simd_yext128(Acc, Dst, Src, Imm) ->
    xa_simd_ev(Acc, 1, 1, 3, 1, 0, 57, Src, Dst, Imm).

% local
xa_simd_yins128(Acc, Dst, A, B, Imm) ->
    xa_simd_ev(Acc, 1, 1, 3, 1, A, 56, Dst, B, Imm).

%% Legacy SSE AES-NI / PCLMULQDQ / BMI1 / BMI2 helpers.
% local
xa_simd_sse2(Acc, Opc2, Dst, Src) ->
    Rx = xa_simd_rex(Dst, Src),
    xa_simd_emit(
        Acc,
        (case (Rx == 64) of
            true -> [102, 15];
            false -> [102, Rx, 15]
        end ++ [Opc2, xa_simd_modrm(Dst, Src)])
    ).

% local
xa_simd_sse38(Acc, Opc3, Dst, Src) ->
    Rx = xa_simd_rex(Dst, Src),
    xa_simd_emit(
        Acc,
        (case (Rx == 64) of
            true -> [102, 15, 56];
            false -> [102, Rx, 15, 56]
        end ++ [Opc3, xa_simd_modrm(Dst, Src)])
    ).

% local
xa_simd_sse3a(Acc, Opc3, Dst, Src, Imm) ->
    Rx = xa_simd_rex(Dst, Src),
    xa_simd_emit(
        Acc,
        (case (Rx == 64) of
            true -> [102, 15, 58];
            false -> [102, Rx, 15, 58]
        end ++ [Opc3, xa_simd_modrm(Dst, Src), Imm])
    ).

% local
xa_simd_aesenc(Acc, Dst, Src) ->
    xa_simd_sse38(Acc, 220, Dst, Src).

% local
xa_simd_aesenclast(Acc, Dst, Src) ->
    xa_simd_sse38(Acc, 221, Dst, Src).

% local
xa_simd_aeskeygen(Acc, Dst, Src, Imm) ->
    xa_simd_sse3a(Acc, 223, Dst, Src, Imm).

% local
xa_simd_pclmul(Acc, Dst, Src, Imm) ->
    xa_simd_sse3a(Acc, 68, Dst, Src, Imm).

% local
xa_simd_pslldq(Acc, Dst, Imm) ->
    Rx = xa_simd_rex(0, Dst),
    xa_simd_emit(
        Acc,
        (case (Rx == 64) of
            true -> [102, 15];
            false -> [102, Rx, 15]
        end ++ [115, xa_simd_modrm(7, Dst), Imm])
    ).

% local
xa_simd_pand(Acc, Dst, Src) ->
    xa_simd_sse2(Acc, 219, Dst, Src).

% local
xa_simd_por(Acc, Dst, Src) ->
    xa_simd_sse2(Acc, 235, Dst, Src).

% local
xa_simd_punpcklqdq(Acc, Dst, Src) ->
    xa_simd_sse2(Acc, 108, Dst, Src).

% local
xa_simd_paddd(Acc, Dst, Src) ->
    xa_simd_sse2(Acc, 254, Dst, Src).

% local
xa_simd_rorx(Acc, Dst, Src, Imm) ->
    xa_simd_emit(
        Acc,
        [
            196,
            (((case (Dst >= 8) of
                true -> 0;
                false -> 128
            end + 64) + case (Src >= 8) of
                true -> 0;
                false -> 32
            end) + 3),
            251,
            240,
            xa_simd_modrm(Dst, Src),
            Imm
        ]
    ).

% local
xa_simd_andn(Acc, Dst, A, B) ->
    xa_simd_emit(
        Acc,
        [
            196,
            (((case (Dst >= 8) of
                true -> 0;
                false -> 128
            end + 64) + case (B >= 8) of
                true -> 0;
                false -> 32
            end) + 2),
            (128 + ((15 - A) * 8)),
            242,
            xa_simd_modrm(Dst, B)
        ]
    ).

% local
xa_simd_mulx(Acc, Hi, Lo, Src) ->
    xa_simd_emit(
        Acc,
        [
            196,
            (((case (Hi >= 8) of
                true -> 0;
                false -> 128
            end + 64) + case (Src >= 8) of
                true -> 0;
                false -> 32
            end) + 2),
            ((128 + ((15 - Lo) * 8)) + 3),
            246,
            xa_simd_modrm(Hi, Src)
        ]
    ).

% local
xa_simd_mulx_m(Acc, Hi, Lo, Base, Disp) ->
    xa_simd_emit(
        Acc,
        [196 | [(((case (Hi >= 8) of
            true -> 0;
            false -> 128
        end + 64) + case (Base >= 8) of
            true -> 0;
            false -> 32
        end) + 2) | [((128 + ((15 - Lo) * 8)) + 3) | al_cons(246, xa_simd_memop(Hi, Base, Disp))]]]
    ).

% local
xa_simd_vzeroall(Acc) ->
    xa_simd_emit(Acc, [197, 252, 119]).

% local
xa_simd_vzeroupper(Acc) ->
    xa_simd_emit(Acc, [197, 248, 119]).

% local
xa_simd_zero_hi_zmms(Acc, I, End) ->
    case (I > End) of
        true -> Acc;
        false -> xa_simd_zero_hi_zmms(xa_simd_zxor(Acc, I, I, I), (I + 1), End)
    end.

% local
xa_simd_wipe64(Acc, Off, N) ->
    case (N == 0) of
        true -> Acc;
        false -> xa_simd_wipe64(xa_simd_zst(Acc, 4, Off, 0), (Off + 64), (N - 1))
    end.

% local
xa_simd_wipe16(Acc, Off, N) ->
    case (N == 0) of
        true -> Acc;
        false -> xa_simd_wipe16(xa_asm(Acc, movdqu_mx(4, Off, 1)), (Off + 16), (N - 1))
    end.

% local
xa_simd_zero_xmms(Acc, I) ->
    case (I > 15) of
        true -> Acc;
        false -> xa_simd_zero_xmms(xa_asm(Acc, pxor_xx(I, I)), (I + 1))
    end.

%% Accumulate 5-term Poly1305 dot product into `dst` (clobbers 29).
% local
xa_simd_p5_dot(Acc, Ll, Dst, B0, B1, B2, B3, B4) ->
    A0 = xa_simd_p5_mulq(Acc, Ll, Dst, 0, B0),
    A1 = xa_simd_p5_addq(xa_simd_p5_mulq(A0, Ll, 29, 1, B1), Ll, Dst, Dst, 29),
    A2 = xa_simd_p5_addq(xa_simd_p5_mulq(A1, Ll, 29, 2, B2), Ll, Dst, Dst, 29),
    A3 = xa_simd_p5_addq(xa_simd_p5_mulq(A2, Ll, 29, 3, B3), Ll, Dst, Dst, 29),
    xa_simd_p5_addq(xa_simd_p5_mulq(A3, Ll, 29, 4, B4), Ll, Dst, Dst, 29).

%% Multiply 5-limb radix-2^26 H (regs 0..4) by R (regs 5..9) and S=5*R[1..4] (regs 10..13), mask 0x3FFFFFF in 14.
%% Works identically at ll=0 (scalar XMM r^k setup) and ll=2 (8-way ZMM bulk). Clobbers 24..29.
% local
xa_simd_p5_mul(Acc, Ll) ->
    A0 = xa_simd_p5_dot(Acc, Ll, 24, 5, 13, 12, 11, 10),
    A1 = xa_simd_p5_dot(A0, Ll, 25, 6, 5, 13, 12, 11),
    A2 = xa_simd_p5_dot(A1, Ll, 26, 7, 6, 5, 13, 12),
    A3 = xa_simd_p5_dot(A2, Ll, 27, 8, 7, 6, 5, 13),
    A4 = xa_simd_p5_dot(A3, Ll, 28, 9, 8, 7, 6, 5),
    A5 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A4, Ll, 29, 24, 26), Ll, 0, 24, 14), Ll, 25, 25, 29),
    A6 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A5, Ll, 29, 25, 26), Ll, 1, 25, 14), Ll, 26, 26, 29),
    A7 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A6, Ll, 29, 26, 26), Ll, 2, 26, 14), Ll, 27, 27, 29),
    A8 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A7, Ll, 29, 27, 26), Ll, 3, 27, 14), Ll, 28, 28, 29),
    A9 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A8, Ll, 29, 28, 26), Ll, 4, 28, 14), Ll, 0, 0, 29),
    A10 = xa_simd_p5_addq(xa_simd_p5_sllq(A9, Ll, 29, 29, 2), Ll, 0, 0, 29),
    xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A10, Ll, 29, 0, 26), Ll, 0, 0, 14), Ll, 1, 1, 29).

%% Unpack 8 x 16-byte ciphertext blocks at [rcx + 0..127] (advancing rcx += 128) in lane order (0,4,1,5,2,6,3,7)
%% and add them (+2^128 pad bit in zmm15) into ZMM limbs 0..4 (clobbers 24, 25, 29, 30).
% local
xa_simd_p5_addchunk(Acc) ->
    A0 = xa_simd_p5_unpckh(
        xa_simd_p5_unpckl(xa_simd_zld(xa_simd_zld(Acc, 24, 1, 0), 25, 1, 64), 29, 24, 25),
        30,
        24,
        25
    ),
    A1 = xa_simd_p5_addq(xa_simd_p5_andq(A0, 2, 24, 29, 14), 2, 0, 0, 24),
    A2 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A1, 2, 24, 29, 26), 2, 24, 24, 14), 2, 1, 1, 24),
    A3 = xa_simd_p5_addq(
        xa_simd_p5_andq(
            xa_simd_p5_orq(xa_simd_p5_sllq(xa_simd_p5_srlq(A2, 2, 24, 29, 52), 2, 25, 30, 12), 2, 24, 24, 25),
            2,
            24,
            24,
            14
        ),
        2,
        2,
        2,
        24
    ),
    A4 = xa_simd_p5_addq(xa_simd_p5_andq(xa_simd_p5_srlq(A3, 2, 24, 30, 14), 2, 24, 24, 14), 2, 3, 3, 24),
    A5 = xa_simd_p5_addq(xa_simd_p5_orq(xa_simd_p5_srlq(A4, 2, 24, 30, 40), 2, 24, 24, 15), 2, 4, 4, 24),
    xa_asm(A5, add_ri(1, 128)).

%% Store low 64 bits of xmm(li) (li=0..4) into lane `ln` of R_comb ([rsp+1536+64*li+8*ln]) and 5x into S_comb (li>=1).
% local
xa_simd_p5_stlane(Acc, Li, Ln) ->
    case (Li > 4) of
        true -> Acc;
        false ->
            A0 = xa_asm(
                xa_simd_xst64(Acc, 4, 2720, Li),
                mov_rm(0, 4, 2720),
                mov_mr(4, ((1536 + (64 * Li)) + (8 * Ln)), 0)
            ),
            A1 = case (Li > 0) of
                true ->
                    xa_asm(
                        A0,
                        mov_rr(8, 0),
                        shl_ri(8, 2),
                        add_rr(8, 0),
                        mov_mr(4, ((1856 + (64 * (Li - 1))) + (8 * Ln)), 8)
                    );
                false -> A0
            end,
            xa_simd_p5_stlane(A1, (Li + 1), Ln)
    end.

%% Precompute r^1..r^8 into R_comb/S_comb (lanes 7,5,3,1,6,4,2,0 for k=1..8) and broadcast r^8 into R8/S8.
% local
xa_simd_p5_pows(Acc, Lanes) ->
    Ln = al_car(Lanes),
    A0 = xa_simd_p5_stlane(Acc, 0, Ln),
    case al_null(al_cdr(Lanes)) of
        true ->
            B0 = xa_simd_p5_bcast_r8(A0, 0),
            B1 = xa_simd_p5_bcast_s8(B0, 1),
            B1;
        false -> xa_simd_p5_pows(xa_simd_p5_mul(A0, 0), al_cdr(Lanes))
    end.

% local
xa_simd_p5_bcast_r8(Acc, Li) ->
    case (Li > 4) of
        true -> Acc;
        false ->
            A0 = xa_asm(xa_simd_xst64(Acc, 4, 2720, Li), mov_rm(0, 4, 2720), mov_mr(4, 2728, 0)),
            A1 = xa_simd_zst(xa_simd_zbcast(A0, 24, 4, 2720), 4, (2112 + (64 * Li)), 24),
            xa_simd_p5_bcast_r8(A1, (Li + 1))
    end.

% local
xa_simd_p5_bcast_s8(Acc, Li) ->
    case (Li > 4) of
        true -> Acc;
        false ->
            A0 = xa_asm(
                xa_simd_xst64(Acc, 4, 2720, Li),
                mov_rm(0, 4, 2720),
                mov_rr(8, 0),
                shl_ri(8, 2),
                add_rr(8, 0),
                mov_mr(4, 2720, 8),
                mov_mr(4, 2728, 8)
            ),
            A1 = xa_simd_zst(xa_simd_zbcast(A0, 24, 4, 2720), 4, (2432 + (64 * (Li - 1))), 24),
            xa_simd_p5_bcast_s8(A1, (Li + 1))
    end.

%% Initialize 8-way Poly1305 tables (R_comb, S_comb, R8, S8) + constants M26/PAD24, unpack scalar h_aad into H lane 0.
% local
xa_simd_p5_init(Acc) ->
    A0 = xa_simd_xld64(
        xa_asm(
            Acc,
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
        ),
        14,
        4,
        2688
    ),
    A1 = xa_simd_p5_ld_r1(A0, 0),
    A2 = xa_simd_p5_pows(A1, [7, 5, 3, 1, 6, 4, 2, 0]),
    A3 = xa_simd_wipe64(xa_simd_zxor(A2, 0, 0, 0), 1216, 5),
    A4 = xa_asm(
        A3,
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
    ),
    A4.

% local
xa_simd_p5_ld_r1(Acc, Li) ->
    case (Li > 4) of
        true -> Acc;
        false ->
            A0 = xa_simd_xld64(
                xa_simd_xld64(
                    xa_asm(Acc, mov_rm(0, 4, (1168 + (8 * Li))), mov_mr(4, 2720, 0), xor_rr(8, 8), mov_mr(4, 2728, 8)),
                    Li,
                    4,
                    2720
                ),
                (Li + 5),
                4,
                2720
            ),
            A1 = case (Li > 0) of
                true -> xa_simd_p5_addq(xa_simd_p5_sllq(A0, 0, (Li + 9), Li, 2), 0, (Li + 9), (Li + 9), Li);
                false -> A0
            end,
            xa_simd_p5_ld_r1(A1, (Li + 1))
    end.

%% Load ZMM Poly1305 state (H in 0..4, R in 5..9, S in 10..13, M26 in 14, PAD24 in 15) from stack offsets `roff`/`soff`.
% local
xa_simd_p5_load_state(Acc, Roff, Soff) ->
    A0 = xa_simd_zld(
        xa_simd_zld(
            xa_simd_zld(xa_simd_zld(xa_simd_zld(Acc, 0, 4, 1216), 1, 4, 1280), 2, 4, 1344),
            3,
            4,
            1408
        ),
        4,
        4,
        1472
    ),
    A1 = xa_simd_zld(
        xa_simd_zld(
            xa_simd_zld(xa_simd_zld(xa_simd_zld(A0, 5, 4, Roff), 6, 4, (Roff + 64)), 7, 4, (Roff + 128)),
            8,
            4,
            (Roff + 192)
        ),
        9,
        4,
        (Roff + 256)
    ),
    A2 = xa_simd_zld(
        xa_simd_zld(xa_simd_zld(xa_simd_zld(A1, 10, 4, Soff), 11, 4, (Soff + 64)), 12, 4, (Soff + 128)),
        13,
        4,
        (Soff + 192)
    ),
    xa_simd_zbcast(xa_simd_zbcast(A2, 14, 4, 2688), 15, 4, 2704).

% local
xa_simd_p5_store_h(Acc) ->
    xa_simd_zst(
        xa_simd_zst(
            xa_simd_zst(xa_simd_zst(xa_simd_zst(Acc, 4, 1216, 0), 4, 1280, 1), 4, 1344, 2),
            4,
            1408,
            3
        ),
        4,
        1472,
        4
    ).

%% Run `cnt` iterations of `H = mul5(H, R8) + chunk` (each chunk = 128 B).
% local
xa_simd_p5_steps(Acc, Cnt) ->
    case (Cnt == 0) of
        true -> Acc;
        false -> xa_simd_p5_steps(xa_simd_p5_addchunk(xa_simd_p5_mul(Acc, 2)), (Cnt - 1))
    end.

%% Horizontally sum all 8 qwords of zmm(li) (li=0..4) and store low 64 bits to [rsp + 1168 + 8*li] (uses 24).
% local
xa_simd_p5_hsum(Acc, Li) ->
    case (Li > 4) of
        true -> Acc;
        false ->
            A0 = xa_simd_p5_addq(xa_simd_zshuf64(Acc, 24, Li, Li, 238), 2, Li, Li, 24),
            A1 = xa_simd_p5_addq(xa_simd_zshuf64(A0, 24, Li, Li, 85), 2, Li, Li, 24),
            A2 = xa_simd_p5_addq(xa_simd_zpshufd(A1, 24, Li, 78), 2, Li, Li, 24),
            A3 = xa_asm(xa_simd_xst64(A2, 4, 2720, Li), mov_rm(0, 4, 2720), mov_mr(4, (1168 + (8 * Li)), 0)),
            xa_simd_p5_hsum(A3, (Li + 1))
    end.

%% Finalize 8-way ZMM Poly1305: multiply H by R_comb, horizontal sum, carry-propagate 5 limbs -> scalar (r14, rbx=3, rbp=5).
% local
xa_simd_p5_finish(Acc) ->
    A0 = xa_simd_p5_hsum(xa_simd_p5_mul(xa_simd_p5_load_state(Acc, 1536, 1856), 2), 0),
    xa_asm(
        A0,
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
    ).

% local
xa_simd_poly_blk(Acc, Base, Disp) ->
    A0 = xa_simd_adc_ri8(xa_simd_adcq_m(xa_simd_addq_m(Acc, 14, Base, Disp), 3, Base, (Disp + 8)), 5, 1),
    A1 = xa_simd_mulx_m(xa_simd_mulx(xa_asm(A0, mov_rr(2, 14)), 8, 14, 11), 10, 9, 4, 1064),
    A2 = xa_simd_mulx_m(xa_asm(A1, mov_rr(2, 3)), 3, 0, 4, 1072),
    A3 = xa_asm(xa_simd_mulx(xa_asm(A2, add_rr(14, 0), adc_rr(8, 3)), 3, 0, 11), add_rr(9, 0), adc_rr(10, 3)),
    A4 = xa_simd_adc_ri8(
        xa_asm(xa_simd_imulq_m(xa_asm(A3, mov_rr(3, 5)), 3, 4, 1072), add_rr(9, 3), mov_rr(3, 8)),
        10,
        0
    ),
    xa_simd_adc_ri8(
        xa_simd_adc_ri8(
            xa_asm(
                A4,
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
            ),
            3,
            0
        ),
        5,
        0
    ).

% local
xa_simd_poly_buf(Acc, P) ->
    A0 = xa_asm(Acc, label((P ++ "_16")), cmp_ri(6, 16), jcc("b", (P ++ "_rem"))),
    A1 = xa_asm(
        xa_simd_poly_blk(A0, 1, 0),
        add_ri(1, 16),
        sub_ri(6, 16),
        jmp((P ++ "_16")),
        label((P ++ "_rem")),
        cmp_ri(6, 0),
        jcc("e", (P ++ "_done")),
        xor_rr(0, 0)
    ),
    A2 = xa_asm(
        xa_simd_stq(xa_simd_stq(A1, 4, 1024, 0), 4, 1032, 0),
        xor_rr(7, 7),
        label((P ++ "_cp")),
        movzx_rm8(0, 1, 0),
        mov_rr(8, 4),
        add_ri(8, 1024),
        add_rr(8, 7),
        mov_mr8(8, 0, 0),
        add_ri(1, 1),
        add_ri(7, 1),
        cmp_rr(7, 6),
        jcc("b", (P ++ "_cp"))
    ),
    xa_asm(xa_simd_poly_blk(A2, 4, 1024), label((P ++ "_done"))).

% local
xa_simd_cc16_ad(Acc, Rot) ->
    A0 = xa_simd_zaddd(
        xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(Acc, 0, 0, 1), 4, 4, 5), 8, 8, 9),
        12,
        12,
        13
    ),
    A1 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(A0, 3, 3, 0), 7, 7, 4), 11, 11, 8), 15, 15, 12),
    xa_simd_zprold(
        xa_simd_zprold(xa_simd_zprold(xa_simd_zprold(A1, 3, 3, Rot), 7, 7, Rot), 11, 11, Rot),
        15,
        15,
        Rot
    ).

% local
xa_simd_cc16_cb(Acc, Rot) ->
    A0 = xa_simd_zaddd(
        xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(Acc, 2, 2, 3), 6, 6, 7), 10, 10, 11),
        14,
        14,
        15
    ),
    A1 = xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(A0, 1, 1, 2), 5, 5, 6), 9, 9, 10), 13, 13, 14),
    xa_simd_zprold(
        xa_simd_zprold(xa_simd_zprold(xa_simd_zprold(A1, 1, 1, Rot), 5, 5, Rot), 9, 9, Rot),
        13,
        13,
        Rot
    ).

% local
xa_simd_cc16_shuf(Acc, Ib, Ic, Id) ->
    A0 = xa_simd_zpshufd(
        xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(Acc, 1, 1, Ib), 5, 5, Ib), 9, 9, Ib),
        13,
        13,
        Ib
    ),
    A1 = xa_simd_zpshufd(
        xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(A0, 2, 2, Ic), 6, 6, Ic), 10, 10, Ic),
        14,
        14,
        Ic
    ),
    xa_simd_zpshufd(
        xa_simd_zpshufd(xa_simd_zpshufd(xa_simd_zpshufd(A1, 3, 3, Id), 7, 7, Id), 11, 11, Id),
        15,
        15,
        Id
    ).

%% Pure 16-block ZMM ChaCha20 double round (full 4-IPC vector speed, zero scalar stalls).
% local
xa_simd_cc16_dround(Acc) ->
    A0 = xa_simd_cc16_cb(xa_simd_cc16_ad(Acc, 16), 12),
    A1 = xa_simd_cc16_cb(xa_simd_cc16_ad(A0, 8), 7),
    A2 = xa_simd_cc16_cb(xa_simd_cc16_ad(xa_simd_cc16_shuf(A1, 57, 78, 147), 16), 12),
    A3 = xa_simd_cc16_cb(xa_simd_cc16_ad(A2, 8), 7),
    xa_simd_cc16_shuf(A3, 147, 78, 57).

%% Feed-forward + 4x4 128-bit transpose of group `g` (4 blocks = 256 B) using zmm24..27; XOR into [rdi] or store tail.
% local
xa_simd_cc16_out(Acc, G, Ks) ->
    A = (4 * G),
    B = (A + 1),
    C = (A + 2),
    D = (A + 3),
    Off = (256 * G),
    A0 = xa_simd_zaddd(
        xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(Acc, A, A, 16), B, B, 17), C, C, 18),
        D,
        D,
        (19 + G)
    ),
    A1 = xa_simd_zshuf64(
        xa_simd_zshuf64(xa_simd_zshuf64(xa_simd_zshuf64(A0, 24, A, B, 68), 25, A, B, 238), 26, C, D, 68),
        27,
        C,
        D,
        238
    ),
    A2 = xa_simd_zshuf64(
        xa_simd_zshuf64(
            xa_simd_zshuf64(xa_simd_zshuf64(A1, A, 24, 26, 136), B, 24, 26, 221),
            C,
            25,
            27,
            136
        ),
        D,
        25,
        27,
        221
    ),
    case al_truthy(Ks) of
        true ->
            xa_simd_zst(
                xa_simd_zst(xa_simd_zst(xa_simd_zst(A2, 4, Off, A), 4, (Off + 64), B), 4, (Off + 128), C),
                4,
                (Off + 192),
                D
            );
        false ->
            X0 = xa_simd_zst(xa_simd_zxorm(A2, A, A, 6, Off), 7, Off, A),
            X1 = xa_simd_zst(xa_simd_zxorm(X0, B, B, 6, (Off + 64)), 7, (Off + 64), B),
            X2 = xa_simd_zst(xa_simd_zxorm(X1, C, C, 6, (Off + 128)), 7, (Off + 128), C),
            xa_simd_zst(xa_simd_zxorm(X2, D, D, 6, (Off + 192)), 7, (Off + 192), D)
    end.

%% Load 16 blocks from zmm16..22, run 10 double rounds, output, step zmm19..22 += zmm23.
% local
xa_simd_cc16_batch(Acc, P, Ks) ->
    A0 = xa_simd_zxor(
        xa_simd_zxor(
            xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(Acc, 27, 27, 27), 0, 16, 27), 1, 17, 27),
            2,
            18,
            27
        ),
        3,
        19,
        27
    ),
    A1 = xa_simd_zxor(
        xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(A0, 4, 16, 27), 5, 17, 27), 6, 18, 27),
        7,
        20,
        27
    ),
    A2 = xa_simd_zxor(
        xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(A1, 8, 16, 27), 9, 17, 27), 10, 18, 27),
        11,
        21,
        27
    ),
    A3 = xa_simd_zxor(
        xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(A2, 12, 16, 27), 13, 17, 27), 14, 18, 27),
        15,
        22,
        27
    ),
    A4 = xa_simd_cc16_dround(xa_asm(xa_simd_stq(xa_asm(A3, mov_ri(0, 10)), 4, 1088, 0), label((P ++ "_r")))),
    A5 = xa_simd_stq(xa_asm(xa_simd_ldq(A4, 0, 4, 1088), sub_ri(0, 1)), 4, 1088, 0),
    A6 = xa_asm(A5, jcc("ne", (P ++ "_r"))),
    A8 = xa_simd_cc16_out(
        xa_simd_cc16_out(xa_simd_cc16_out(xa_simd_cc16_out(A6, 0, Ks), 1, Ks), 2, Ks),
        3,
        Ks
    ),
    xa_simd_zaddd(
        xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(A8, 19, 19, 23), 20, 20, 23), 21, 21, 23),
        22,
        22,
        23
    ).

% local
xa_simd_cc16_setup(Acc) ->
    A0 = xa_simd_stq(
        xa_asm(Acc, label("rt_aead_chacha20_avx512"), push(3), push(5), push(14), sub_ri(4, 2752)),
        4,
        1056,
        7
    ),
    A1 = xa_simd_zbcast(
        xa_simd_store_u32s(A0, 0, 1104, [1634760805, 857760878, 2036477234, 1797285236]),
        16,
        4,
        1104
    ),
    A2 = xa_simd_zbcast(xa_simd_zbcast(xa_simd_ldq(A1, 0, 7, 0), 17, 0, 0), 18, 0, 16),
    A3 = xa_asm(
        xa_simd_ldq(A2, 6, 7, 8),
        mov_ri(0, 1),
        mov_mr32(4, 1024, 0),
        mov_rm32(0, 6, 0),
        mov_mr32(4, 1028, 0),
        mov_rm32(0, 6, 4),
        mov_mr32(4, 1032, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 1036, 0)
    ),
    A4 = xa_simd_zld(
        xa_simd_store_u32s(
            xa_simd_zbcast(A3, 19, 4, 1024),
            0,
            1104,
            [0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0]
        ),
        24,
        4,
        1104
    ),
    A5 = xa_simd_zbcast(
        xa_simd_store_u32s(xa_simd_zaddd(A4, 19, 19, 24), 0, 1104, [4, 0, 0, 0]),
        24,
        4,
        1104
    ),
    A6 = xa_simd_zaddd(xa_simd_zaddd(xa_simd_zaddd(A5, 20, 19, 24), 21, 20, 24), 22, 21, 24),
    A7 = xa_simd_zxor(
        xa_simd_zbcast(xa_simd_store_u32s(A6, 0, 1104, [16, 0, 0, 0]), 23, 4, 1104),
        27,
        27,
        27
    ),
    A8 = xa_simd_ldq(xa_simd_ldq(A7, 0, 7, 72), 11, 0, 0),
    A9 = xa_simd_ldq(xa_asm(A8, mov_ri(8, 1152921487695413247), and_rr(11, 8)), 9, 0, 8),
    A10 = xa_simd_stq(xa_asm(A9, mov_ri(8, 1152921487695413244), and_rr(9, 8)), 4, 1064, 9),
    A11 = xa_simd_stq(xa_asm(A10, mov_rr(10, 9), shr_ri(10, 2), add_rr(10, 9)), 4, 1072, 10),
    A12 = xa_simd_stq(xa_simd_ldq(xa_simd_stq(xa_simd_ldq(A11, 8, 0, 16), 4, 1040, 8), 8, 0, 24), 4, 1048, 8),
    xa_asm(A12, xor_rr(14, 14), xor_rr(3, 3), xor_rr(5, 5)).

% local
xa_simd_cc16_adv(Acc) ->
    xa_simd_stq(
        xa_asm(xa_simd_ldq(xa_asm(Acc, add_ri(6, 1024), add_ri(7, 1024)), 0, 4, 1080), sub_ri(0, 1024)),
        4,
        1080,
        0
    ).

% local
xa_simd_cc16_body(Acc) ->
    A0 = xa_simd_ldq(xa_simd_ldq(Acc, 1, 7, 16), 6, 7, 24),
    A1 = xa_simd_ldq(xa_simd_poly_buf(A0, ".Lcz16_aad"), 0, 4, 1056),
    A2 = xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A1, 6, 0, 32), 7, 0, 48), 8, 0, 40),
    A3 = xa_simd_stq(
        xa_asm(
            xa_simd_ldq(xa_asm(xa_simd_stq(A2, 4, 1080, 8), mov_rr(1, 7)), 8, 0, 64),
            test_rr(8, 8),
            cmovcc("ne", 1, 6)
        ),
        4,
        1096,
        1
    ),
    A4 = xa_asm(xa_simd_ldq(A3, 0, 4, 1080), cmp_ri(0, 1024), jcc("b", ".Lcz16_tail")),
    A5 = xa_simd_p5_store_h(
        xa_simd_p5_steps(
            xa_simd_p5_addchunk(
                xa_simd_p5_load_state(
                    xa_simd_p5_init(xa_simd_cc16_adv(xa_simd_cc16_batch(A4, ".Lcz16_b0", nil))),
                    2112,
                    2432
                )
            ),
            7
        )
    ),
    A6 = xa_asm(
        xa_simd_ldq(xa_asm(A5, label(".Lcz16_lp")), 0, 4, 1080),
        cmp_ri(0, 1024),
        jcc("b", ".Lcz16_pfin")
    ),
    A7 = xa_asm(
        xa_simd_p5_store_h(
            xa_simd_p5_steps(
                xa_simd_p5_load_state(xa_simd_cc16_adv(xa_simd_cc16_batch(A6, ".Lcz16_b1", nil)), 2112, 2432),
                8
            )
        ),
        jmp(".Lcz16_lp")
    ),
    A7b = xa_simd_p5_finish(xa_asm(A7, label(".Lcz16_pfin"))),
    A8 = xa_asm(
        xa_simd_ldq(xa_asm(A7b, label(".Lcz16_tail")), 0, 4, 1080),
        cmp_ri(0, 0),
        jcc("e", ".Lcz16_hr")
    ),
    A9 = xa_asm(
        xa_simd_ldq(xa_simd_cc16_batch(A8, ".Lcz16_bt", true), 0, 4, 1080),
        mov_rr(9, 4),
        label(".Lcz16_t8"),
        cmp_ri(0, 8),
        jcc("b", ".Lcz16_t1"),
        mov_rm(10, 6, 0)
    ),
    A10 = xa_asm(
        xa_simd_xorq_m(A9, 10, 9, 0),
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
    ),
    A11 = xa_simd_ldq(
        xa_simd_addq_m(xa_simd_ldq(xa_simd_ldq(A10, 0, 4, 1056), 6, 0, 40), 6, 4, 1096),
        0,
        4,
        1056
    ),
    A12 = xa_simd_poly_buf(xa_asm(A11, sub_rr(6, 1)), ".Lcz16_ct"),
    A13 = xa_simd_ldq(xa_simd_stq(xa_simd_ldq(xa_simd_ldq(A12, 0, 4, 1056), 8, 0, 24), 4, 1024, 8), 8, 0, 40),
    xa_simd_poly_blk(xa_simd_stq(A13, 4, 1032, 8), 4, 1024).

% local
xa_rt_aead_chacha20_avx512_onto(Acc) ->
    A0 = xa_simd_cc16_body(xa_simd_cc16_setup(Acc)),
    A1 = xa_simd_adc_ri8(xa_asm(A0, mov_rr(8, 14), add_ri(8, 5), mov_rr(9, 3)), 9, 0),
    A2 = xa_asm(xa_simd_adc_ri8(A1, 5, 0), shr_ri(5, 2), cmovcc("ne", 14, 8), cmovcc("ne", 3, 9)),
    A3 = xa_simd_adcq_m(xa_simd_addq_m(A2, 14, 4, 1040), 3, 4, 1048),
    A4 = xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A3, 0, 4, 1056), 2, 0, 56), 8, 0, 64),
    A5 = xa_asm(
        xa_simd_stq(xa_simd_stq(xa_asm(A4, test_rr(8, 8), jcc("ne", ".Lcz16_chk")), 2, 0, 14), 2, 8, 3),
        mov_ri(8, 1),
        jmp(".Lcz16_ex"),
        label(".Lcz16_chk")
    ),
    A6 = xa_asm(
        xa_simd_xorq_m(xa_simd_xorq_m(A5, 14, 2, 0), 3, 2, 8),
        mov_ri(8, 1),
        or_rr(14, 3),
        jcc("e", ".Lcz16_ex")
    ),
    A7 = xa_asm(xa_simd_ldq(xa_simd_ldq(A6, 1, 0, 40), 7, 0, 48), xor_rr(0, 0)),
    A8 = xa_simd_wipe64(
        xa_simd_zxor(xa_asm(xa_simd_emit(A7, [243, 170]), xor_rr(8, 8), label(".Lcz16_ex")), 0, 0, 0),
        0,
        43
    ),
    A9 = xa_simd_zero_hi_zmms(xa_simd_vzeroall(A8), 16, 30),
    xa_asm(
        A9,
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
    ).

% local
xa_simd_sha512_load(Acc, I) ->
    case (I > 3) of
        true -> Acc;
        false ->
            Off = (32 * I),
            A0 = xa_simd_ypshufb(xa_simd_yld64(Acc, I, 6, Off), I, I, 15),
            A1 = xa_simd_yst64(xa_simd_ypaddqm(A0, 4, I, 15, Off), 4, Off, 4),
            xa_simd_sha512_load(A1, (I + 1))
    end.

%% Emit 4-word schedule step `s` (0..15) for words 4s+16..4s+19 into ring ymm(s mod 4), storing W+K at [rsp+128+32s].
% local
xa_simd_sha512_sched4(Acc, S) ->
    Y0 = al_mod(S, 4),
    Y1 = al_mod((S + 1), 4),
    Y2 = al_mod((S + 2), 4),
    Y3 = al_mod((S + 3), 4),
    Off = (128 + (32 * S)),
    A0 = xa_simd_yalignq(xa_simd_yalignq(Acc, 4, Y1, Y0, 1), 5, Y3, Y2, 1),
    A1 = xa_simd_ytern(
        xa_simd_ysrlq(xa_simd_yprorq(xa_simd_yprorq(A0, 1, 6, 4, 1), 1, 7, 4, 8), 1, 8, 4, 7),
        1,
        6,
        7,
        8,
        150
    ),
    A2 = xa_simd_ypaddq(xa_simd_ypaddq(A1, Y0, Y0, 5), Y0, Y0, 6),
    A3 = xa_simd_yext128(A2, 4, Y3, 1),
    A4 = xa_simd_xpaddq(
        xa_simd_ytern(
            xa_simd_ysrlq(xa_simd_yprorq(xa_simd_yprorq(A3, 0, 6, 4, 19), 0, 7, 4, 61), 0, 8, 4, 6),
            0,
            6,
            7,
            8,
            150
        ),
        6,
        6,
        Y0
    ),
    A5 = xa_simd_yext128(
        xa_simd_ytern(
            xa_simd_ysrlq(xa_simd_yprorq(xa_simd_yprorq(A4, 0, 7, 6, 19), 0, 8, 6, 61), 0, 9, 6, 6),
            0,
            7,
            8,
            9,
            150
        ),
        5,
        Y0,
        1
    ),
    A6 = xa_simd_yins128(xa_simd_xpaddq(A5, 7, 7, 5), Y0, 6, 7, 1),
    xa_simd_yst64(xa_simd_ypaddqm(A6, 4, Y0, 15, Off), 4, Off, 4).

%% Critical-path-minimal SHA-512 round: Ch(e,f,g) = ((f^g)&e)^g and T2 = Sigma0(a) + Maj(a,b,c) run in parallel
%% with Sigma1(e) so both e->new_e and a->new_a take only 5 cycles instead of 8.
% local
xa_simd_sha512_rnd(Acc, T, Sv, Bc, Ab) ->
    A = al_nth(0, Sv),
    B = al_nth(1, Sv),
    C = al_nth(2, Sv),
    D = al_nth(3, Sv),
    E = al_nth(4, Sv),
    F = al_nth(5, Sv),
    G = al_nth(6, Sv),
    H = al_nth(7, Sv),
    A0 = xa_asm(xa_simd_addq_m(Acc, H, 4, (8 * T)), mov_rr(Ab, F), xor_rr(Ab, G)),
    A1 = xa_simd_rorx(xa_simd_rorx(A0, 10, E, 14), 11, E, 18),
    A2 = xa_asm(A1, and_rr(Ab, E), xor_rr(10, 11)),
    A3 = xa_asm(
        xa_simd_rorx(A2, 11, E, 41),
        xor_rr(Ab, G),
        xor_rr(10, 11),
        add_rr(H, Ab),
        add_rr(H, 10),
        add_rr(D, H)
    ),
    A4 = xa_simd_rorx(xa_simd_rorx(A3, 10, A, 28), 11, A, 34),
    A5 = xa_asm(A4, mov_rr(Ab, A), xor_rr(Ab, B), xor_rr(10, 11)),
    A6 = xa_asm(
        xa_simd_rorx(A5, 11, A, 39),
        and_rr(Bc, Ab),
        xor_rr(10, 11),
        xor_rr(Bc, B),
        add_rr(10, Bc),
        add_rr(H, 10)
    ),
    A6.

% local
xa_simd_sha512_rot(Sv) ->
    [
        al_nth(7, Sv),
        al_nth(0, Sv),
        al_nth(1, Sv),
        al_nth(2, Sv),
        al_nth(3, Sv),
        al_nth(4, Sv),
        al_nth(5, Sv),
        al_nth(6, Sv)
    ].

% local
xa_simd_push_n(Acc, Xs, N) ->
    case ((N == 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> al_cons(Acc, Xs);
        false -> xa_simd_push_n(al_cons(al_car(Xs), Acc), al_cdr(Xs), (N - 1))
    end.

% local
xa_simd_interleave(Acc, R, V) ->
    case ((R =:= nil orelse R =:= []) andalso (V =:= nil orelse V =:= [])) of
        true -> Acc;
        false ->
            Pr = xa_simd_push_n(Acc, R, 3),
            Pv = xa_simd_push_n(al_car(Pr), V, 1),
            xa_simd_interleave(al_car(Pv), al_cdr(Pr), al_cdr(Pv))
    end.

% local
xa_simd_sha512_rounds(Acc, T, Sv, Bc, Ab) ->
    case (T > 79) of
        true -> Acc;
        false ->
            Sv1 = xa_simd_sha512_rot(Sv),
            Sv2 = xa_simd_sha512_rot(Sv1),
            Sv3 = xa_simd_sha512_rot(Sv2),
            Sv4 = xa_simd_sha512_rot(Sv3),
            R = lists:reverse(xa_simd_sha512_rnd(
    xa_simd_sha512_rnd(
        xa_simd_sha512_rnd(xa_simd_sha512_rnd(nil, T, Sv, Bc, Ab), (T + 1), Sv1, Ab, Bc),
        (T + 2),
        Sv2,
        Bc,
        Ab
    ),
    (T + 3),
    Sv3,
    Ab,
    Bc
)),
            V = case (T < 64) of
                true -> lists:reverse(xa_simd_sha512_sched4(nil, al_div(T, 4)));
                false -> nil
            end,
            xa_simd_sha512_rounds(xa_simd_interleave(Acc, R, V), (T + 4), Sv4, Bc, Ab)
    end.

% local
xa_simd_sha512_loadst(Acc, Regs, I) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false -> xa_simd_sha512_loadst(xa_simd_ldq(Acc, al_car(Regs), 14, (8 * I)), al_cdr(Regs), (I + 1))
    end.

% local
xa_simd_sha512_addback(Acc, Regs, I) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false -> xa_simd_sha512_addback(xa_simd_gm(Acc, [1], al_car(Regs), 14, (8 * I), nil), al_cdr(Regs), (I + 1))
    end.

% local
xa_simd_wipe32(Acc, Off, N) ->
    case (N == 0) of
        true -> Acc;
        false -> xa_simd_wipe32(xa_simd_yst64(Acc, 4, Off, 0), (Off + 32), (N - 1))
    end.

% local
xa_rt_sha512_avx512_onto(Acc) ->
    Sv = [0, 3, 1, 2, 6, 7, 8, 9],
    A0 = xa_asm(
        Acc,
        label("rt_sha512_blocks_avx512"),
        push(3),
        push(5),
        push(14),
        push(15),
        sub_ri(4, 712),
        mov_rr(15, 1)
    ),
    A1 = xa_simd_stq(xa_simd_stq(xa_simd_stq(A0, 4, 672, 7), 4, 680, 6), 4, 688, 2),
    A2 = xa_simd_yld64(
        xa_simd_store_u32s(
            A1,
            0,
            640,
            [67438087, 66051, 202182159, 134810123, 67438087, 66051, 202182159, 134810123]
        ),
        15,
        4,
        640
    ),
    A3 = xa_asm(A2, label(".Lsha512z_blk"), mov_rm(6, 4, 680)),
    A4 = xa_simd_sha512_loadst(xa_asm(xa_simd_sha512_load(A3, 0), mov_rm(14, 4, 672)), Sv, 0),
    A5 = xa_simd_sha512_rounds(xa_asm(A4, mov_rr(5, 3), xor_rr(5, 1)), 0, Sv, 5, 14),
    A6 = xa_simd_sha512_addback(xa_asm(A5, mov_rm(14, 4, 672)), Sv, 0),
    A7 = xa_asm(
        A6,
        mov_rm(0, 4, 680),
        add_ri(0, 128),
        mov_mr(4, 680, 0),
        mov_rm(0, 4, 688),
        sub_ri(0, 1),
        mov_mr(4, 688, 0),
        jcc("ne", ".Lsha512z_blk"),
        vpxor_yyy(0, 0, 0)
    ),
    xa_asm(
        xa_simd_vzeroall(xa_simd_wipe32(A7, 0, 22)),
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
    ).

% local
xa_simd_rk_step(Acc, Dst, Src, Rcon, Shuf, Off) ->
    A1 = xa_simd_aeskeygen(Acc, 1, Src, Rcon),
    A2 = xa_asm(A1, pshufd_xxi(1, 1, Shuf), movdqa_xx(2, Dst)),
    A3 = xa_asm(xa_simd_pslldq(A2, 2, 4), pxor_xx(Dst, 2)),
    A4 = xa_asm(xa_simd_pslldq(A3, 2, 4), pxor_xx(Dst, 2)),
    xa_asm(xa_simd_pslldq(A4, 2, 4), pxor_xx(Dst, 2), pxor_xx(Dst, 1), movdqu_mx(4, Off, Dst)).

% local
xa_simd_aes256_exp_lp(Acc, Rcons, Off) ->
    A1 = xa_simd_rk_step(Acc, 0, 3, al_car(Rcons), 255, Off),
    case al_null(al_cdr(Rcons)) of
        true -> A1;
        false -> xa_simd_aes256_exp_lp(xa_simd_rk_step(A1, 3, 0, 0, 170, (Off + 16)), al_cdr(Rcons), (Off + 32))
    end.

%% Expand AES-256 key at `[base + disp]` into `[rsp + 0..239]`.
% local
xa_simd_aes256_expand(Acc, Base, Disp) ->
    xa_simd_aes256_exp_lp(
        xa_asm(
            Acc,
            movdqu_xm(0, Base, Disp),
            movdqu_xm(3, Base, (Disp + 16)),
            movdqu_mx(4, 0, 0),
            movdqu_mx(4, 16, 3)
        ),
        [1, 2, 4, 8, 16, 32, 64],
        32
    ).

% local
xa_simd_enc1_lp(Acc, Blk, Off) ->
    case (Off == 224) of
        true -> xa_simd_aesenclast(xa_asm(Acc, movdqu_xm(15, 4, 224)), Blk, 15);
        false -> xa_simd_enc1_lp(xa_simd_aesenc(xa_asm(Acc, movdqu_xm(15, 4, Off)), Blk, 15), Blk, (Off + 16))
    end.

% local
xa_simd_enc1(Acc, Blk) ->
    xa_simd_enc1_lp(xa_asm(Acc, movdqu_xm(15, 4, 0), pxor_xx(Blk, 15)), Blk, 16).

% local
xa_simd_enc4_lp(Acc, Off) ->
    case (Off == 224) of
        true ->
            A0 = xa_asm(Acc, movdqu_xm(15, 4, 224)),
            A1 = xa_simd_aesenclast(xa_simd_aesenclast(A0, 0, 15), 1, 15),
            xa_simd_aesenclast(xa_simd_aesenclast(A1, 2, 15), 3, 15);
        false ->
            A0_1 = xa_asm(Acc, movdqu_xm(15, 4, Off)),
            A1_1 = xa_simd_aesenc(xa_simd_aesenc(A0_1, 0, 15), 1, 15),
            xa_simd_enc4_lp(xa_simd_aesenc(xa_simd_aesenc(A1_1, 2, 15), 3, 15), (Off + 16))
    end.

% local
xa_simd_enc4(Acc) ->
    xa_simd_enc4_lp(
        xa_asm(Acc, movdqu_xm(15, 4, 0), pxor_xx(0, 15), pxor_xx(1, 15), pxor_xx(2, 15), pxor_xx(3, 15)),
        16
    ).

%% Two-step Montgomery POLYVAL reduction: dst = mont_red(lo, hi) with POLY at xmm7 (`low64 = 0xC200000000000000`).
%% Clobbers lo, hi, t.
% local
xa_simd_pv_red(Acc, Dst, Lo, Hi, T) ->
    A0 = xa_simd_pclmul(xa_asm(Acc, movdqa_xx(T, Lo)), T, 7, 0),
    A1 = xa_asm(A0, pshufd_xxi(Lo, Lo, 78), pxor_xx(Lo, T)),
    A2 = xa_simd_pclmul(xa_asm(A1, movdqa_xx(T, Lo)), T, 7, 0),
    xa_asm(A2, pshufd_xxi(Lo, Lo, 78), pxor_xx(Hi, Lo), pxor_xx(Hi, T), movdqa_xx(Dst, Hi)).

%% Single-block POLYVAL multiply: dst = polyval_mul(a, b) (xmm7 = POLY, clobbers xmm0..xmm4).
% local
xa_simd_pv_mul(Acc, Dst, A, B) ->
    A0 = xa_simd_pclmul(xa_asm(Acc, movdqa_xx(0, A)), 0, B, 0),
    A1 = xa_simd_pclmul(xa_asm(A0, movdqa_xx(1, A)), 1, B, 17),
    A2 = xa_simd_pclmul(
        xa_asm(A1, pshufd_xxi(2, A, 78), pxor_xx(2, A), pshufd_xxi(3, B, 78), pxor_xx(3, B)),
        2,
        3,
        0
    ),
    A3 = xa_asm(A2, pxor_xx(2, 0), pxor_xx(2, 1), movdqa_xx(3, 2)),
    A4 = xa_asm(xa_simd_pslldq(A3, 3, 8), pxor_xx(0, 3)),
    A5 = xa_asm(xa_simd_emit(A4, [102, 15, 115, 218, 8]), pxor_xx(1, 2)),
    xa_simd_pv_red(A5, Dst, 0, 1, 4).

%% Accumulate one Karatsuba term `(blk * [rsp+hoff])` into lo=xmm12, hi=xmm13, mid=xmm14 (`first` initializes).
% local
xa_simd_pv_acc(Acc, Blk, Hoff, Moff, First) ->
    A0 = xa_simd_pclmul(xa_asm(Acc, movdqu_xm(4, 4, Hoff), movdqa_xx(5, Blk)), 5, 4, 0),
    A1 = xa_simd_pclmul(xa_asm(A0, movdqa_xx(6, Blk)), 6, 4, 17),
    A2 = xa_simd_pclmul(
        xa_asm(A1, movdqu_xm(4, 4, Moff), pshufd_xxi(15, Blk, 78), pxor_xx(15, Blk)),
        15,
        4,
        0
    ),
    case al_truthy(First) of
        true -> xa_asm(A2, movdqa_xx(12, 5), movdqa_xx(13, 6), movdqa_xx(14, 15));
        false -> xa_asm(A2, pxor_xx(12, 5), pxor_xx(13, 6), pxor_xx(14, 15))
    end.

%% Finish Karatsuba fold of xmm12/13/14 and 2-step Montgomery reduction into xmm10.
% local
xa_simd_pv_fold4(Acc) ->
    A0 = xa_asm(Acc, pxor_xx(14, 12), pxor_xx(14, 13), movdqa_xx(4, 14)),
    A1 = xa_asm(xa_simd_pslldq(A0, 4, 8), pxor_xx(12, 4)),
    A2 = xa_asm(xa_simd_emit(A1, [102, 65, 15, 115, 222, 8]), pxor_xx(13, 14)),
    xa_simd_pv_red(A2, 10, 12, 13, 4).

%% 4-lane ZMM POLYVAL multiply-accumulate of `src` by H-quad `qreg` into lo=zmm8, hi=zmm9, mid=zmm14 (`first` initializes).
% local
xa_simd_zpv_acc(Acc, Src, Qreg, First) ->
    case al_truthy(First) of
        true ->
            A0 = xa_simd_zclmul(xa_simd_zclmul(Acc, 8, Src, Qreg, 0), 9, Src, Qreg, 17),
            A1 = xa_simd_zclmul(xa_simd_zclmul(A0, 14, Src, Qreg, 1), 12, Src, Qreg, 16),
            xa_simd_zxor(A1, 14, 14, 12);
        false ->
            A0_1 = xa_simd_zclmul(xa_simd_zclmul(Acc, 11, Src, Qreg, 0), 12, Src, Qreg, 17),
            A1_1 = xa_simd_zxor(xa_simd_zxor(A0_1, 8, 8, 11), 9, 9, 12),
            A2 = xa_simd_zclmul(xa_simd_zclmul(A1_1, 11, Src, Qreg, 1), 12, Src, Qreg, 16),
            xa_simd_ztern(A2, 14, 11, 12, 150)
    end.

%% Fold zmm14 into zmm8/zmm9, 2-step ZMM Montgomery reduce by zmm26 (POLY), horizontal XOR 4 lanes into xmm10.
% local
xa_simd_zpv_fold(Acc) ->
    A0 = xa_simd_zsrldq(xa_simd_zslldq(Acc, 12, 14, 8), 14, 14, 8),
    A1 = xa_simd_zxor(xa_simd_zxor(A0, 8, 8, 12), 9, 9, 14),
    A2 = xa_simd_zxor(xa_simd_zpshufd(xa_simd_zclmul(A1, 12, 8, 26, 0), 8, 8, 78), 8, 8, 12),
    A3 = xa_simd_ztern(xa_simd_zpshufd(xa_simd_zclmul(A2, 12, 8, 26, 0), 8, 8, 78), 9, 8, 12, 150),
    A4 = xa_simd_zxor(xa_simd_zshuf64(A3, 12, 9, 9, 238), 9, 9, 12),
    A5 = xa_simd_zxor(xa_simd_zshuf64(A4, 12, 9, 9, 85), 9, 9, 12),
    A6 = xa_simd_zxor(A5, 14, 14, 14),
    xa_simd_xxor(A6, 10, 9, 14).

%% ZMM lane-wise `dst = a * h` (dst != a, h; h in all lanes, POLY in zmm26; clobbers zmm11, zmm12, zmm14).
% local
xa_simd_zpv_mul(Acc, Dst, A, H) ->
    A0 = xa_simd_zclmul(xa_simd_zclmul(Acc, 11, A, H, 0), Dst, A, H, 17),
    A1 = xa_simd_zxor(xa_simd_zclmul(xa_simd_zclmul(A0, 14, A, H, 1), 12, A, H, 16), 14, 14, 12),
    A2 = xa_simd_zxor(
        xa_simd_zxor(xa_simd_zsrldq(xa_simd_zslldq(A1, 12, 14, 8), 14, 14, 8), 11, 11, 12),
        Dst,
        Dst,
        14
    ),
    A3 = xa_simd_zxor(xa_simd_zpshufd(xa_simd_zclmul(A2, 12, 11, 26, 0), 11, 11, 78), 11, 11, 12),
    xa_simd_ztern(xa_simd_zpshufd(xa_simd_zclmul(A3, 12, 11, 26, 0), 11, 11, 78), Dst, 11, 12, 150).

%% Emit POLYVAL pass over `rcx` bytes at `rsi` into `xmm10`: 16-block ZMM VPCLMULQDQ when flags&64 and len>=256,
%% then 4-block XMM PCLMULQDQ, 1-block XMM, and 1..15 zero-padded tail.
% local
xa_simd_pv_buf(Acc, P) ->
    Z0 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(Acc, 0, 4, 464), 0, 0, 72),
        test_ri(0, 64),
        jcc("e", (P ++ "_64")),
        cmp_ri(1, 256),
        jcc("b", (P ++ "_64")),
        movdqu_xm(0, 4, 368),
        movdqu_mx(4, 736, 0),
        movdqu_xm(0, 4, 352),
        movdqu_mx(4, 752, 0),
        movdqu_xm(0, 4, 336),
        movdqu_mx(4, 768, 0),
        movdqu_xm(0, 4, 320),
        movdqu_mx(4, 784, 0)
    ),
    Z1 = xa_simd_zld(xa_simd_zbcast(xa_simd_zbcast(Z0, 26, 4, 304), 25, 4, 368), 30, 4, 736),
    Z2 = xa_simd_zpv_mul(xa_simd_zpv_mul(xa_simd_zpv_mul(Z1, 29, 30, 25), 28, 29, 25), 27, 28, 25),
    Z3 = xa_simd_xxor(xa_simd_zxor(Z2, 14, 14, 14), 10, 10, 14),
    Z4 = xa_asm(Z3, label((P ++ "_z256")), cmp_ri(1, 256), jcc("b", (P ++ "_zdn"))),
    Z5 = xa_simd_zld(
        xa_simd_zld(xa_simd_zld(xa_simd_zxor(xa_simd_zld(Z4, 0, 6, 0), 0, 0, 10), 1, 6, 64), 2, 6, 128),
        3,
        6,
        192
    ),
    Z6 = xa_simd_zpv_fold(
        xa_simd_zpv_acc(
            xa_simd_zpv_acc(xa_simd_zpv_acc(xa_simd_zpv_acc(Z5, 0, 27, true), 1, 28, nil), 2, 29, nil),
            3,
            30,
            nil
        )
    ),
    Z7 = xa_asm(
        xa_simd_vzeroupper(
            xa_simd_zero_hi_zmms(
                xa_asm(Z6, add_ri(6, 256), sub_ri(1, 256), jmp((P ++ "_z256")), label((P ++ "_zdn"))),
                25,
                30
            )
        ),
        movdqu_xm(7, 4, 304),
        movdqu_xm(8, 4, 240)
    ),
    A0 = xa_asm(
        Z7,
        label((P ++ "_64")),
        cmp_ri(1, 64),
        jcc("b", (P ++ "_16")),
        movdqu_xm(0, 6, 0),
        pxor_xx(0, 10),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48)
    ),
    A1 = xa_simd_pv_acc(
        xa_simd_pv_acc(
            xa_simd_pv_acc(xa_simd_pv_acc(A0, 0, 368, 432, true), 1, 352, 416, nil),
            2,
            336,
            400,
            nil
        ),
        3,
        320,
        384,
        nil
    ),
    A2 = xa_asm(
        xa_simd_pv_fold4(A1),
        add_ri(6, 64),
        sub_ri(1, 64),
        jmp((P ++ "_64")),
        label((P ++ "_16")),
        cmp_ri(1, 16),
        jcc("b", (P ++ "_rem")),
        movdqu_xm(0, 6, 0),
        pxor_xx(10, 0)
    ),
    A3 = xa_asm(
        xa_simd_pv_mul(A2, 10, 10, 8),
        add_ri(6, 16),
        sub_ri(1, 16),
        jmp((P ++ "_16")),
        label((P ++ "_rem")),
        cmp_ri(1, 0),
        jcc("e", (P ++ "_done")),
        xor_rr(0, 0)
    ),
    A4 = xa_asm(
        xa_simd_stq(xa_simd_stq(A3, 4, 288, 0), 4, 296, 0),
        xor_rr(9, 9),
        label((P ++ "_cp")),
        movzx_rm8(0, 6, 0),
        mov_rr(10, 4),
        add_ri(10, 288),
        add_rr(10, 9),
        mov_mr8(10, 0, 0),
        add_ri(6, 1),
        add_ri(9, 1),
        cmp_rr(9, 1),
        jcc("b", (P ++ "_cp")),
        movdqu_xm(0, 4, 288),
        pxor_xx(10, 0)
    ),
    xa_asm(xa_simd_pv_mul(A4, 10, 10, 8), label((P ++ "_done"))).

%% Broadcast AES-256 round keys [rsp + 0..239] into zmm16..zmm30 (15 round keys).
% local
xa_simd_z_load_rks(Acc, R) ->
    case (R > 14) of
        true -> Acc;
        false -> xa_simd_z_load_rks(xa_simd_zbcast(Acc, (16 + R), 4, (16 * R)), (R + 1))
    end.

%% Emit 14 AES-256 rounds on zmm0..zmm3 using zmm16..zmm30.
% local
xa_simd_z_enc16_lp(Acc, R) ->
    case (R == 14) of
        true ->
            xa_simd_zaesenc(
                xa_simd_zaesenc(
                    xa_simd_zaesenc(xa_simd_zaesenc(Acc, 0, 0, 30, true), 1, 1, 30, true),
                    2,
                    2,
                    30,
                    true
                ),
                3,
                3,
                30,
                true
            );
        false ->
            xa_simd_z_enc16_lp(
                xa_simd_zaesenc(
                    xa_simd_zaesenc(
                        xa_simd_zaesenc(xa_simd_zaesenc(Acc, 0, 0, (16 + R), nil), 1, 1, (16 + R), nil),
                        2,
                        2,
                        (16 + R),
                        nil
                    ),
                    3,
                    3,
                    (16 + R),
                    nil
                ),
                (R + 1)
            )
    end.

% local
xa_simd_z_enc16(Acc) ->
    xa_simd_z_enc16_lp(
        xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(xa_simd_zxor(Acc, 0, 0, 16), 1, 1, 16), 2, 2, 16), 3, 3, 16),
        1
    ).

%% Emit CTR-LE pass over `rcx` bytes from `rsi` -> `rdi` using counter in `xmm11` (ZMM 16-block when flags&64, else 4-block AES-NI).
% local
xa_simd_siv_ctr(Acc, P) ->
    A0 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(Acc, 0, 4, 464), 0, 0, 72),
        test_ri(0, 64),
        jcc("e", (P ++ "_a4")),
        cmp_ri(1, 256),
        jcc("b", (P ++ "_a4")),
        movdqu_mx(4, 288, 11)
    ),
    A1 = xa_simd_z_load_rks(A0, 0),
    A2 = xa_simd_zld(
        xa_simd_store_u32s(
            xa_simd_zbcast(A1, 13, 4, 288),
            0,
            480,
            [0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0]
        ),
        14,
        4,
        480
    ),
    A3 = xa_simd_zbcast(xa_simd_store_u32s(xa_simd_zaddd(A2, 13, 13, 14), 0, 480, [4, 0, 0, 0]), 15, 4, 480),
    A4 = xa_asm(A3, label((P ++ "_z16")), cmp_ri(1, 256), jcc("b", (P ++ "_zdn"))),
    A5 = xa_simd_zaddd(
        xa_simd_zaddd(
            xa_simd_zaddd(
                xa_simd_zaddd(xa_simd_zxor(xa_simd_zxor(A4, 14, 14, 14), 0, 13, 14), 1, 0, 15),
                2,
                1,
                15
            ),
            3,
            2,
            15
        ),
        13,
        3,
        15
    ),
    A6 = xa_simd_z_enc16(A5),
    A7 = xa_simd_zst(
        xa_simd_zxorm(
            xa_simd_zst(
                xa_simd_zxorm(
                    xa_simd_zst(
                        xa_simd_zxorm(xa_simd_zst(xa_simd_zxorm(A6, 0, 0, 6, 0), 7, 0, 0), 1, 1, 6, 64),
                        7,
                        64,
                        1
                    ),
                    2,
                    2,
                    6,
                    128
                ),
                7,
                128,
                2
            ),
            3,
            3,
            6,
            192
        ),
        7,
        192,
        3
    ),
    A8 = xa_asm(
        xa_simd_vzeroupper(
            xa_simd_zero_hi_zmms(
                xa_asm(A7, add_ri(6, 256), add_ri(7, 256), sub_ri(1, 256), jmp((P ++ "_z16")), label((P ++ "_zdn"))),
                16,
                30
            )
        ),
        movdqa_xx(11, 13)
    ),
    A9 = xa_asm(
        A8,
        label((P ++ "_a4")),
        movdqu_xm(5, 4, 448),
        label((P ++ "_64")),
        cmp_ri(1, 64),
        jcc("b", (P ++ "_16")),
        movdqa_xx(0, 11)
    ),
    A10 = xa_simd_paddd(
        xa_asm(
            xa_simd_paddd(
                xa_asm(xa_simd_paddd(xa_asm(xa_simd_paddd(A9, 11, 5), movdqa_xx(1, 11)), 11, 5), movdqa_xx(2, 11)),
                11,
                5
            ),
            movdqa_xx(3, 11)
        ),
        11,
        5
    ),
    A11 = xa_asm(
        xa_simd_enc4(A10),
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
        jmp((P ++ "_64")),
        label((P ++ "_16")),
        cmp_ri(1, 16),
        jcc("b", (P ++ "_rem")),
        movdqa_xx(0, 11)
    ),
    A12 = xa_asm(
        xa_simd_enc1(xa_simd_paddd(A11, 11, 5), 0),
        movdqu_xm(4, 6, 0),
        pxor_xx(0, 4),
        movdqu_mx(7, 0, 0),
        add_ri(6, 16),
        add_ri(7, 16),
        sub_ri(1, 16),
        jmp((P ++ "_16")),
        label((P ++ "_rem")),
        cmp_ri(1, 0),
        jcc("e", (P ++ "_done")),
        movdqa_xx(0, 11)
    ),
    A13 = xa_asm(
        xa_simd_enc1(A12, 0),
        movdqu_mx(4, 288, 0),
        xor_rr(9, 9),
        label((P ++ "_cp")),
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
        jcc("b", (P ++ "_cp")),
        label((P ++ "_done"))
    ),
    A13.

%% Derive auth_key ([rsp+240], xmm8) and enc_key ([rsp+256..287]) from key_gen_key + nonce, then expand enc_key and H^1..H^4.
% local
xa_simd_siv_setup(Acc) ->
    A0 = xa_simd_stq(
        xa_asm(Acc, label("rt_aead_aes256_gcm_siv_hw"), push(3), push(5), push(14), sub_ri(4, 1120)),
        4,
        464,
        7
    ),
    A1 = xa_simd_aes256_expand(xa_simd_ldq(A0, 7, 7, 0), 7, 0),
    A2 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(A1, 0, 4, 464), 6, 0, 8),
        xor_rr(0, 0),
        mov_mr32(4, 288, 0),
        mov_rm32(0, 6, 0),
        mov_mr32(4, 292, 0),
        mov_rm32(0, 6, 4),
        mov_mr32(4, 296, 0),
        mov_rm32(0, 6, 8),
        mov_mr32(4, 300, 0)
    ),
    A3 = xa_asm(
        xa_simd_store_u32s(A2, 0, 448, [1, 0, 0, 0]),
        movdqu_xm(5, 4, 448),
        movdqu_xm(0, 4, 288),
        movdqa_xx(1, 0)
    ),
    A4 = xa_simd_paddd(
        xa_asm(xa_simd_paddd(xa_asm(xa_simd_paddd(A3, 1, 5), movdqa_xx(2, 1)), 2, 5), movdqa_xx(3, 2)),
        3,
        5
    ),
    A5 = xa_simd_paddd(xa_asm(xa_simd_paddd(xa_asm(A4, movdqa_xx(8, 3)), 8, 5), movdqa_xx(9, 8)), 9, 5),
    A6 = xa_simd_enc1(xa_simd_enc1(xa_simd_enc4(A5), 8), 9),
    A7 = xa_asm(
        xa_simd_punpcklqdq(xa_simd_punpcklqdq(xa_simd_punpcklqdq(A6, 0, 1), 2, 3), 8, 9),
        movdqu_mx(4, 240, 0),
        movdqu_mx(4, 256, 2),
        movdqu_mx(4, 272, 8)
    ),
    A8 = xa_simd_aes256_expand(A7, 4, 256),
    A9 = xa_asm(
        xa_simd_store_u32s(A8, 0, 304, [0, -1040187392, 0, 0]),
        movdqu_xm(7, 4, 304),
        movdqu_xm(8, 4, 240),
        movdqu_mx(4, 320, 8),
        pshufd_xxi(0, 8, 78),
        pxor_xx(0, 8),
        movdqu_mx(4, 384, 0)
    ),
    A10 = xa_asm(
        xa_simd_pv_mul(A9, 9, 8, 8),
        movdqu_mx(4, 336, 9),
        pshufd_xxi(0, 9, 78),
        pxor_xx(0, 9),
        movdqu_mx(4, 400, 0)
    ),
    A11 = xa_asm(
        xa_simd_pv_mul(A10, 9, 9, 8),
        movdqu_mx(4, 352, 9),
        pshufd_xxi(0, 9, 78),
        pxor_xx(0, 9),
        movdqu_mx(4, 416, 0)
    ),
    A12 = xa_asm(
        xa_simd_pv_mul(A11, 9, 9, 8),
        movdqu_mx(4, 368, 9),
        pshufd_xxi(0, 9, 78),
        pxor_xx(0, 9),
        movdqu_mx(4, 432, 0)
    ),
    xa_asm(A12, pxor_xx(10, 10)).

%% Finalize POLYVAL length block, XOR nonce, mask bit 127, and encrypt under rk_enc into xmm10.
% local
xa_simd_siv_tag(Acc) ->
    A0 = xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(Acc, 0, 4, 464), 8, 0, 24), 9, 0, 40),
    A1 = xa_asm(A0, shl_ri(8, 3), shl_ri(9, 3)),
    A2 = xa_asm(xa_simd_stq(xa_simd_stq(A1, 4, 288, 8), 4, 296, 9), movdqu_xm(0, 4, 288), pxor_xx(10, 0)),
    A3 = xa_simd_pv_mul(A2, 10, 10, 8),
    A4 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(A3, 0, 4, 464), 6, 0, 8),
        mov_rm(8, 6, 0),
        mov_mr(4, 288, 8),
        mov_rm32(8, 6, 8),
        mov_mr(4, 296, 8),
        movdqu_xm(0, 4, 288),
        pxor_xx(10, 0)
    ),
    A5 = xa_simd_pand(
        xa_asm(xa_simd_store_u32s(A4, 0, 288, [-1, -1, -1, 2147483647]), movdqu_xm(0, 4, 288)),
        10,
        0
    ),
    xa_simd_enc1(A5, 10).

%% Emit `rt_aead_aes256_gcm_siv_hw(rdi = ctx) -> rax = 1 ok / 0 tag mismatch`.
% local
xa_rt_aead_siv_onto(Acc) ->
    A0 = xa_simd_siv_setup(Acc),
    A1 = xa_asm(xa_simd_ldq(xa_simd_ldq(A0, 0, 4, 464), 8, 0, 64), test_rr(8, 8), jcc("ne", ".Lsiv_open")),
    A2 = xa_simd_pv_buf(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A1, 0, 4, 464), 6, 0, 16), 1, 0, 24), ".Lsiv_sa"),
    A3 = xa_simd_pv_buf(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A2, 0, 4, 464), 6, 0, 32), 1, 0, 40), ".Lsiv_sp"),
    A4 = xa_asm(xa_simd_siv_tag(A3), mov_rm(0, 4, 464), mov_rm(2, 0, 56), movdqu_mx(2, 0, 10)),
    A5 = xa_simd_por(
        xa_asm(
            xa_simd_store_u32s(A4, 0, 288, [0, 0, 0, -2147483648]),
            movdqa_xx(11, 10),
            movdqu_xm(0, 4, 288)
        ),
        11,
        0
    ),
    A6 = xa_simd_siv_ctr(
        xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A5, 0, 4, 464), 6, 0, 32), 1, 0, 40), 7, 0, 48),
        ".Lsiv_sc"
    ),
    A7 = xa_asm(A6, mov_ri(8, 1), jmp(".Lsiv_exit")),
    A8 = xa_asm(
        xa_simd_ldq(xa_simd_ldq(xa_asm(A7, label(".Lsiv_open")), 0, 4, 464), 2, 0, 56),
        movdqu_xm(11, 2, 0)
    ),
    A9 = xa_simd_por(
        xa_asm(xa_simd_store_u32s(A8, 0, 288, [0, 0, 0, -2147483648]), movdqu_xm(0, 4, 288)),
        11,
        0
    ),
    A10 = xa_simd_siv_ctr(
        xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A9, 0, 4, 464), 6, 0, 32), 1, 0, 40), 7, 0, 48),
        ".Lsiv_oc"
    ),
    A11 = xa_simd_pv_buf(
        xa_asm(xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A10, 0, 4, 464), 6, 0, 16), 1, 0, 24), pxor_xx(10, 10)),
        ".Lsiv_oa"
    ),
    A12 = xa_simd_pv_buf(
        xa_simd_ldq(xa_simd_ldq(xa_simd_ldq(A11, 0, 4, 464), 6, 0, 48), 1, 0, 40),
        ".Lsiv_op"
    ),
    A13 = xa_asm(
        xa_simd_siv_tag(A12),
        movdqu_mx(4, 288, 10),
        mov_rm(0, 4, 464),
        mov_rm(2, 0, 56),
        mov_rm(14, 4, 288),
        mov_rm(3, 4, 296)
    ),
    A14 = xa_asm(
        xa_simd_xorq_m(xa_simd_xorq_m(A13, 14, 2, 0), 3, 2, 8),
        mov_ri(8, 1),
        or_rr(14, 3),
        jcc("e", ".Lsiv_exit")
    ),
    A15 = xa_asm(xa_simd_ldq(xa_simd_ldq(A14, 1, 0, 40), 7, 0, 48), xor_rr(0, 0)),
    A16 = xa_asm(xa_simd_emit(A15, [243, 170]), xor_rr(8, 8), label(".Lsiv_exit")),
    A17 = xa_simd_zero_xmms(xa_simd_wipe16(xa_asm(A16, pxor_xx(1, 1)), 0, 70), 0),
    xa_asm(
        A17,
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
    ).

xa_rt_aead_simd_x64_ir() ->
    lists:reverse(begin
    _Th1 = nil,
    _Th2 = xa_rt_aead_chacha20_avx512_onto(_Th1),
    _Th3 = xa_rt_sha512_avx512_onto(_Th2),
    xa_rt_aead_siv_onto(_Th3)
end).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

