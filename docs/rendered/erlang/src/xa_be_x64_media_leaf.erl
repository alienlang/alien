% [Alien pure view (erlang) | 47 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_x64_r4_media_leaf_ir/1, xa_rt_crc32c_fast_onto/1, xa_x64_crc32_ieee_ir/0]).

%% Pack a list of byte integers into a raw byte string.
% local
xa_r4x_bytes(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xa_r4x_bytes(al_cdr(Bs), al_cons(bytes_byte(al_car(Bs)), Acc))
    end.

%% Emit raw x86-64 machine-code bytes onto an `xa-asm` accumulator.
% local
xa_r4x_raw(Acc, Bs) ->
    xa_asm(Acc, ascii(xa_r4x_bytes(Bs, nil))).

%% Store a list of 32-bit words to `[rsp + off]` using scratch GPR `tmp`.
% local
xa_r4x_st32s(Acc, Tmp, Off, Ws) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            xa_r4x_st32s(
                xa_asm(Acc, mov_ri(Tmp, al_car(Ws)), mov_mr32(4, Off, Tmp)),
                Tmp,
                (Off + 4),
                al_cdr(Ws)
            )
    end.

%% Materialize a 128-bit constant on `[rsp + off]` and load into `xmm` (legacy SSE movdqu).
% local
xa_r4x_ld128(Acc, Xmm, Tmp, Off, Ws) ->
    xa_asm(xa_r4x_st32s(Acc, Tmp, Off, Ws), movdqu_xm(Xmm, 4, Off)).

%% Compute optional REX prefix (0 if unneeded) for (reg, rm).
% local
xa_r4x_rex(Reg, Rm) ->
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

%% Compute reg-reg ModRM byte.
% local
xa_r4x_mrm(Reg, Rm) ->
    ((192 + (al_mod(Reg, 8) * 8)) + al_mod(Rm, 8)).

%% Emit legacy `66 [REX] 0F opc dst, src`.
% local
xa_r4x_sse2(Acc, Opc, Dst, Src) ->
    Rex = xa_r4x_rex(Dst, Src),
    M = xa_r4x_mrm(Dst, Src),
    xa_r4x_raw(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, Opc, M];
            false -> [102, Rex, 15, Opc, M]
        end
    ).

%% Emit legacy `66 [REX] 0F 38 opc dst, src` (e.g. pshufb = 0).
% local
xa_r4x_sse38(Acc, Opc, Dst, Src) ->
    Rex = xa_r4x_rex(Dst, Src),
    M = xa_r4x_mrm(Dst, Src),
    xa_r4x_raw(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, 56, Opc, M];
            false -> [102, Rex, 15, 56, Opc, M]
        end
    ).

%% Emit legacy `66 [REX.B] 0F opc /ext dst, imm8`.
% local
xa_r4x_sse_imm(Acc, Opc, Ext, Dst, Imm) ->
    Rex = xa_r4x_rex(0, Dst),
    M = xa_r4x_mrm(Ext, Dst),
    xa_r4x_raw(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, Opc, M, Imm];
            false -> [102, Rex, 15, Opc, M, Imm]
        end
    ).

%% Emit 3-byte VEX reg-reg instruction (`pp=66` by default; `imm < 0` omits imm8).
% local
xa_r4x_vex(Acc, Mmmmm, W, L, Vvvv, Opc, Reg, Rm, Imm) ->
    RInv = case (Reg >= 8) of
        true -> 0;
        false -> 128
    end,
    BInv = case (Rm >= 8) of
        true -> 0;
        false -> 32
    end,
    B1 = (((RInv + 64) + BInv) + Mmmmm),
    B2 = ((((W * 128) + ((15 - Vvvv) * 8)) + (L * 4)) + 1),
    M = xa_r4x_mrm(Reg, Rm),
    xa_r4x_raw(
        Acc,
        case (Imm < 0) of
            true -> [196, B1, B2, Opc, M];
            false -> [196, B1, B2, Opc, M, Imm]
        end
    ).

%% Emit 3-byte VEX `vmovdqu` load/store for XMM (`L=0, pp=F3(2)`) at `[base + disp8]` (base != rsp/r12).
% local
xa_r4x_vxmm_mem(Acc, StoreP, Xmm, Base, Disp) ->
    RInv = case (Xmm >= 8) of
        true -> 0;
        false -> 128
    end,
    BInv = case (Base >= 8) of
        true -> 0;
        false -> 32
    end,
    B1 = (((RInv + 64) + BInv) + 1),
    B2 = (120 + 2),
    Opc = case al_truthy(StoreP) of
        true -> 127;
        false -> 111
    end,
    D = al_mod((Disp + 256), 256),
    case (al_mod(Base, 8) == 4) of
        true -> xa_r4x_raw(Acc, [196, B1, B2, Opc, ((64 + (al_mod(Xmm, 8) * 8)) + 4), 36, D]);
        false -> xa_r4x_raw(Acc, [196, B1, B2, Opc, ((64 + (al_mod(Xmm, 8) * 8)) + al_mod(Base, 8)), D])
    end.

%% Emit VEX `vmovd xmm, [base]` (0F 6E, pp=66, L=0, W=0, base != rsp/rbp/r12/r13).
% local
xa_r4x_vmovd_xm(Acc, Xmm, Base) ->
    RInv = case (Xmm >= 8) of
        true -> 0;
        false -> 128
    end,
    BInv = case (Base >= 8) of
        true -> 0;
        false -> 32
    end,
    B1 = (((RInv + 64) + BInv) + 1),
    xa_r4x_raw(Acc, [196, B1, 121, 110, ((al_mod(Xmm, 8) * 8) + al_mod(Base, 8))]).

%% Emit VEX `vmovq xmm, [base]` (F3 0F 7E, L=0, W=0, base != rsp/rbp/r12/r13).
% local
xa_r4x_vmovq_xm(Acc, Xmm, Base) ->
    RInv = case (Xmm >= 8) of
        true -> 0;
        false -> 128
    end,
    BInv = case (Base >= 8) of
        true -> 0;
        false -> 32
    end,
    B1 = (((RInv + 64) + BInv) + 1),
    xa_r4x_raw(Acc, [196, B1, 122, 126, ((al_mod(Xmm, 8) * 8) + al_mod(Base, 8))]).

%% Emit VEX `vmovq xmm, r64` (`66 W=1 0F 6E`).
% local
xa_r4x_vmovq_xr(Acc, Xmm, R64) ->
    xa_r4x_vex(Acc, 1, 1, 0, 0, 110, Xmm, R64, -1).

%% Emit VEX `vmovq [base], xmm` (`66 0F D6`, L=0, base != rsp/rbp/r12/r13).
% local
xa_r4x_vmovq_mx(Acc, Base, Xmm) ->
    RInv = case (Xmm >= 8) of
        true -> 0;
        false -> 128
    end,
    BInv = case (Base >= 8) of
        true -> 0;
        false -> 32
    end,
    B1 = (((RInv + 64) + BInv) + 1),
    xa_r4x_raw(Acc, [196, B1, 121, 214, ((al_mod(Xmm, 8) * 8) + al_mod(Base, 8))]).

%% Emit legacy `movq xmm, [base]` (`F3 [REX] 0F 7E`, base != rsp/rbp/r12/r13).
% local
xa_r4x_movq_xm(Acc, Xmm, Base) ->
    Rex = xa_r4x_rex(Xmm, Base),
    M = ((al_mod(Xmm, 8) * 8) + al_mod(Base, 8)),
    xa_r4x_raw(
        Acc,
        case (Rex == 0) of
            true -> [243, 15, 126, M];
            false -> [243, Rex, 15, 126, M]
        end
    ).

%% Emit legacy `movq [base], xmm` (`66 [REX] 0F D6`, base != rsp/rbp/r12/r13).
% local
xa_r4x_movq_mx(Acc, Base, Xmm) ->
    Rex = xa_r4x_rex(Xmm, Base),
    M = ((al_mod(Xmm, 8) * 8) + al_mod(Base, 8)),
    xa_r4x_raw(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, 214, M];
            false -> [102, Rex, 15, 214, M]
        end
    ).

%% Emit one AVX2 byte-op loop (32B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt32 > 0.
% local
xa_r4x_byte_op_avx_arm(Acc, Lbl, Op) ->
    A0 = xa_asm(Acc, label(Lbl), vmovdqu_ym(0, 2, 0), vmovdqu_ym(1, 1, 0)),
    A1 = case (Op == 0) of
        true -> xa_r4x_vex(A0, 1, 0, 1, 0, 252, 0, 1, -1);
        false -> case (Op == 1) of
            true -> xa_r4x_vex(A0, 1, 0, 1, 0, 248, 0, 1, -1);
            false -> case (Op == 2) of
                true -> B0 = xa_r4x_vex(A0, 1, 0, 1, 0, 224, 2, 1, -1),
                B1 = xa_r4x_vex(B0, 1, 0, 1, 0, 239, 0, 1, -1),
                B2 = xa_r4x_vex(B1, 1, 0, 1, 0, 219, 0, 3, -1),
                xa_r4x_vex(B2, 1, 0, 1, 2, 248, 0, 0, -1);
                false -> case (Op == 3) of
                    true -> B0_1 = xa_r4x_vex(A0, 1, 0, 1, 0, 216, 2, 1, -1),
                    B1_1 = xa_r4x_vex(B0_1, 1, 0, 1, 1, 216, 1, 0, -1),
                    xa_r4x_vex(B1_1, 1, 0, 1, 2, 235, 0, 1, -1);
                    false -> case (Op == 4) of
                        true -> xa_r4x_vex(A0, 1, 0, 1, 0, 218, 0, 1, -1);
                        false -> xa_r4x_vex(A0, 1, 0, 1, 0, 222, 0, 1, -1)
                    end
                end
            end
        end
    end,
    xa_asm(
        A1,
        vmovdqu_my(6, 0, 0),
        add_ri(6, 32),
        add_ri(2, 32),
        add_ri(1, 32),
        sub_ri(8, 32),
        jcc("ne", Lbl),
        vzeroupper(),
        jmp(29)
    ).

%% Emit one SSE2 byte-op loop (16B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt16 > 0.
% local
xa_r4x_byte_op_sse_arm(Acc, Lbl, Op) ->
    A0 = xa_asm(Acc, label(Lbl), movdqu_xm(0, 2, 0), movdqu_xm(1, 1, 0)),
    A1 = case (Op == 0) of
        true -> xa_r4x_sse2(A0, 252, 0, 1);
        false -> case (Op == 1) of
            true -> xa_r4x_sse2(A0, 248, 0, 1);
            false -> case (Op == 2) of
                true -> B0 = xa_asm(A0, movdqa_xx(2, 0)),
                B1 = xa_r4x_sse2(B0, 224, 2, 1),
                B2 = xa_r4x_sse2(xa_r4x_sse2(B1, 239, 0, 1), 219, 0, 3),
                xa_asm(xa_r4x_sse2(B2, 248, 2, 0), movdqa_xx(0, 2));
                false -> case (Op == 3) of
                    true -> B0_1 = xa_asm(A0, movdqa_xx(2, 0)),
                    B1_1 = xa_r4x_sse2(B0_1, 216, 2, 1),
                    B2_1 = xa_r4x_sse2(B1_1, 216, 1, 0),
                    xa_asm(xa_r4x_sse2(B2_1, 235, 2, 1), movdqa_xx(0, 2));
                    false -> case (Op == 4) of
                        true -> xa_r4x_sse2(A0, 218, 0, 1);
                        false -> xa_r4x_sse2(A0, 222, 0, 1)
                    end
                end
            end
        end
    end,
    xa_asm(
        A1,
        movdqu_mx(6, 0, 0),
        add_ri(6, 16),
        add_ri(2, 16),
        add_ri(1, 16),
        sub_ri(8, 16),
        jcc("ne", Lbl),
        jmp(29)
    ).

%% Emit `rt_r4_byte_op_hw(rdi=op, rsi=dst, rdx=a, rcx=b, r8=cnt, r9=mode) -> rax=0`.
% local
xa_r4x_byte_op_ir() ->
    A0 = xa_asm(
        nil,
        label("rt_r4_byte_op_hw"),
        sub_ri(4, 24),
        cmp_ri(9, 2),
        jcc("ne", 10),
        mov_ri(0, 16843009)
    ),
    A1 = xa_r4x_vex(xa_r4x_vmovq_xr(A0, 3, 0), 2, 0, 1, 0, 88, 3, 3, -1),
    A2 = xa_asm(
        A1,
        cmp_ri(7, 0),
        jcc("e", 1),
        cmp_ri(7, 1),
        jcc("e", 2),
        cmp_ri(7, 2),
        jcc("e", 3),
        cmp_ri(7, 3),
        jcc("e", 4),
        cmp_ri(7, 4),
        jcc("e", 5),
        jmp(6)
    ),
    A3 = xa_r4x_byte_op_avx_arm(
        xa_r4x_byte_op_avx_arm(
            xa_r4x_byte_op_avx_arm(
                xa_r4x_byte_op_avx_arm(xa_r4x_byte_op_avx_arm(xa_r4x_byte_op_avx_arm(A2, 1, 0), 2, 1), 3, 2),
                4,
                3
            ),
            5,
            4
        ),
        6,
        5
    ),
    A4 = xa_r4x_ld128(xa_asm(A3, label(10)), 3, 0, 0, [16843009, 16843009, 16843009, 16843009]),
    A5 = xa_asm(
        A4,
        cmp_ri(7, 0),
        jcc("e", 11),
        cmp_ri(7, 1),
        jcc("e", 12),
        cmp_ri(7, 2),
        jcc("e", 13),
        cmp_ri(7, 3),
        jcc("e", 14),
        cmp_ri(7, 4),
        jcc("e", 15),
        jmp(16)
    ),
    A6 = xa_r4x_byte_op_sse_arm(
        xa_r4x_byte_op_sse_arm(
            xa_r4x_byte_op_sse_arm(
                xa_r4x_byte_op_sse_arm(xa_r4x_byte_op_sse_arm(xa_r4x_byte_op_sse_arm(A5, 11, 0), 12, 1), 13, 2),
                14,
                3
            ),
            15,
            4
        ),
        16,
        5
    ),
    lists:reverse(xa_asm(A6, label(29), xor_rr(0, 0), add_ri(4, 24), ret())).

%% Emit `rt_r4_swizzle4_hw(rdi=dst, rsi=src, rdx=perm, rcx=cnt_px, r8=mode) -> rax=0`.
%% Builds 16B shuffle + OR-0xff masks on `[rsp..rsp+31]`, then runs AVX2 8px/iter or SSSE3 4px/iter.
% local
xa_r4x_swizzle4_ir() ->
    A0 = xa_asm(
        nil,
        label("rt_r4_swizzle4_hw"),
        sub_ri(4, 56),
        xor_rr(9, 9),
        label(1),
        mov_rr(10, 9),
        and_ri(10, 3),
        mov_rr(11, 10),
        add_rr(11, 11),
        add_rr(11, 10),
        mov_rr(0, 2),
        mov_rr(1, 1),
        mov_mr(4, 32, 1),
        mov_rr(1, 11),
        shr_rcl(0),
        and_ri(0, 7),
        mov_rm(1, 4, 32),
        mov_rr(10, 9),
        and_ri(10, -4),
        cmp_ri(0, 4),
        jcc("ge", 2),
        add_rr(0, 10),
        mov_mr8(4, 0, 0),
        xor_rr(0, 0),
        mov_mr8(4, 16, 0),
        jmp(3),
        label(2),
        mov_ri(10, 128),
        mov_mr8(4, 0, 10),
        cmp_ri(0, 5),
        mov_ri(10, 0),
        mov_ri(11, 255),
        cmovcc("e", 10, 11),
        mov_mr8(4, 16, 10),
        label(3),
        add_ri(4, 1),
        add_ri(9, 1),
        cmp_ri(9, 16),
        jcc("b", 1),
        sub_ri(4, 16),
        cmp_ri(8, 2),
        jcc("ne", 5)
    ),
    A1 = xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(A0, nil, 1, 4, 0), nil, 2, 4, 16),
    A2 = xa_r4x_vex(xa_r4x_vex(A1, 3, 0, 1, 1, 56, 1, 1, 1), 3, 0, 1, 2, 56, 2, 2, 1),
    A3 = xa_asm(A2, label(4), vmovdqu_ym(0, 6, 0)),
    A4 = xa_r4x_vex(xa_r4x_vex(A3, 2, 0, 1, 0, 0, 0, 1, -1), 1, 0, 1, 0, 235, 0, 2, -1),
    A5 = xa_asm(
        A4,
        vmovdqu_my(7, 0, 0),
        add_ri(7, 32),
        add_ri(6, 32),
        sub_ri(1, 8),
        jcc("ne", 4),
        vzeroupper(),
        jmp(9),
        label(5),
        movdqu_xm(1, 4, 0),
        movdqu_xm(2, 4, 16),
        label(6),
        movdqu_xm(0, 6, 0)
    ),
    A6 = xa_r4x_sse2(xa_r4x_sse38(A5, 0, 0, 1), 235, 0, 2),
    lists:reverse(xa_asm(
    A6,
    movdqu_mx(7, 0, 0),
    add_ri(7, 16),
    add_ri(6, 16),
    sub_ri(1, 4),
    jcc("ne", 6),
    label(9),
    xor_rr(0, 0),
    add_ri(4, 56),
    ret()
)).

%% Emit `rt_r4_deinterleave_hw(rdi=dst, rsi=dstr, rdx=src, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
%% SSSE3 16 pixels/iter for ch in {2, 3, 4} (dst planes at rdi + c*rsi).
% local
xa_r4x_deinterleave_ir() ->
    A0 = xa_asm(
        nil,
        label("rt_r4_deinterleave_hw"),
        sub_ri(4, 104),
        mov_rr(10, 7),
        add_rr(10, 6),
        mov_rr(11, 10),
        add_rr(11, 6),
        mov_rr(9, 11),
        add_rr(9, 6),
        cmp_ri(1, 2),
        jcc("e", 1),
        cmp_ri(1, 4),
        jcc("e", 4),
        jmp(7)
    ),
    A1 = xa_r4x_ld128(xa_asm(A0, label(1)), 5, 0, 0, [100925952, 235670024, 117768961, 252513033]),
    A2 = xa_asm(A1, label(2), movdqu_xm(0, 2, 0), movdqu_xm(1, 2, 16)),
    A3 = xa_r4x_sse38(xa_r4x_sse38(A2, 0, 0, 5), 0, 1, 5),
    A4 = xa_r4x_sse2(xa_r4x_sse2(xa_asm(A3, movdqa_xx(2, 0)), 108, 0, 1), 109, 2, 1),
    A5 = xa_asm(
        A4,
        movdqu_mx(7, 0, 0),
        movdqu_mx(10, 0, 2),
        add_ri(7, 16),
        add_ri(10, 16),
        add_ri(2, 32),
        sub_ri(8, 16),
        jcc("ne", 2),
        jmp(9)
    ),
    A6 = xa_r4x_ld128(xa_asm(A5, label(4)), 5, 0, 0, [201851904, 218694913, 235537922, 252380931]),
    A7 = xa_asm(
        A6,
        label(5),
        movdqu_xm(0, 2, 0),
        movdqu_xm(1, 2, 16),
        movdqu_xm(2, 2, 32),
        movdqu_xm(3, 2, 48)
    ),
    A8 = xa_r4x_sse38(xa_r4x_sse38(xa_r4x_sse38(xa_r4x_sse38(A7, 0, 0, 5), 0, 1, 5), 0, 2, 5), 0, 3, 5),
    A9 = xa_r4x_sse2(xa_r4x_sse2(xa_asm(A8, movdqa_xx(4, 0), movdqa_xx(6, 2)), 98, 0, 1), 106, 4, 1),
    Aa = xa_r4x_sse2(xa_r4x_sse2(A9, 98, 2, 3), 106, 6, 3),
    Ab = xa_r4x_sse2(xa_r4x_sse2(xa_asm(Aa, movdqa_xx(1, 0), movdqa_xx(3, 4)), 108, 0, 2), 109, 1, 2),
    Ac = xa_r4x_sse2(xa_r4x_sse2(Ab, 108, 4, 6), 109, 3, 6),
    Ad = xa_asm(
        Ac,
        movdqu_mx(7, 0, 0),
        movdqu_mx(10, 0, 1),
        movdqu_mx(11, 0, 4),
        movdqu_mx(9, 0, 3),
        add_ri(7, 16),
        add_ri(10, 16),
        add_ri(11, 16),
        add_ri(9, 16),
        add_ri(2, 64),
        sub_ri(8, 16),
        jcc("ne", 5),
        jmp(9)
    ),
    Am = xa_asm(
        Ad,
        label(7),
        label(8),
        xor_rr(0, 0),
        label(6),
        movzx_rm8(1, 2, 0),
        mov_mr8(7, 0, 1),
        movzx_rm8(1, 2, 1),
        mov_mr8(10, 0, 1),
        movzx_rm8(1, 2, 2),
        mov_mr8(11, 0, 1),
        add_ri(2, 3),
        add_ri(7, 1),
        add_ri(10, 1),
        add_ri(11, 1),
        add_ri(0, 1),
        cmp_ri(0, 16),
        jcc("b", 6),
        sub_ri(8, 16),
        jcc("ne", 8)
    ),
    lists:reverse(xa_asm(Am, label(9), xor_rr(0, 0), add_ri(4, 104), ret())).

%% Emit `rt_r4_interleave_hw(rdi=dst, rsi=src, rdx=sstr, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
%% SSSE3 16 pixels/iter for ch in {2, 3, 4} (src planes at rsi + c*rdx).
% local
xa_r4x_interleave_ir() ->
    A0 = xa_asm(
        nil,
        label("rt_r4_interleave_hw"),
        mov_rr(10, 6),
        add_rr(10, 2),
        mov_rr(11, 10),
        add_rr(11, 2),
        mov_rr(9, 11),
        add_rr(9, 2),
        cmp_ri(1, 2),
        jcc("e", 1),
        cmp_ri(1, 4),
        jcc("e", 4),
        jmp(7)
    ),
    A1 = xa_asm(A0, label(1), movdqu_xm(0, 6, 0), movdqu_xm(1, 10, 0), movdqa_xx(2, 0)),
    A2 = xa_r4x_sse2(xa_r4x_sse2(A1, 96, 0, 1), 104, 2, 1),
    A3 = xa_asm(
        A2,
        movdqu_mx(7, 0, 0),
        movdqu_mx(7, 16, 2),
        add_ri(7, 32),
        add_ri(6, 16),
        add_ri(10, 16),
        sub_ri(8, 16),
        jcc("ne", 1),
        jmp(9)
    ),
    A4 = xa_asm(
        A3,
        label(4),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 10, 0),
        movdqu_xm(2, 11, 0),
        movdqu_xm(3, 9, 0),
        movdqa_xx(4, 0),
        movdqa_xx(5, 2)
    ),
    A5 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(A4, 96, 0, 1), 104, 4, 1), 96, 2, 3), 104, 5, 3),
    A6 = xa_r4x_sse2(xa_r4x_sse2(xa_asm(A5, movdqa_xx(1, 0), movdqa_xx(3, 4)), 97, 0, 2), 105, 1, 2),
    A7 = xa_r4x_sse2(xa_r4x_sse2(A6, 97, 4, 5), 105, 3, 5),
    A8 = xa_asm(
        A7,
        movdqu_mx(7, 0, 0),
        movdqu_mx(7, 16, 1),
        movdqu_mx(7, 32, 4),
        movdqu_mx(7, 48, 3),
        add_ri(7, 64),
        add_ri(6, 16),
        add_ri(10, 16),
        add_ri(11, 16),
        add_ri(9, 16),
        sub_ri(8, 16),
        jcc("ne", 4),
        jmp(9)
    ),
    A9 = xa_asm(
        A8,
        label(7),
        xor_rr(0, 0),
        label(6),
        movzx_rm8(1, 6, 0),
        mov_mr8(7, 0, 1),
        movzx_rm8(1, 10, 0),
        mov_mr8(7, 1, 1),
        movzx_rm8(1, 11, 0),
        mov_mr8(7, 2, 1),
        add_ri(7, 3),
        add_ri(6, 1),
        add_ri(10, 1),
        add_ri(11, 1),
        add_ri(0, 1),
        cmp_ri(0, 16),
        jcc("b", 6),
        sub_ri(8, 16),
        jcc("ne", 7)
    ),
    lists:reverse(xa_asm(A9, label(9), xor_rr(0, 0), ret())).

%% Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
%% using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4) and clobbering `rax, xmm3, xmm4, xmm5`.
% local
xa_r4x_macc_load_avx(Acc) ->
    A0 = xa_asm(
        Acc,
        cmp_ri(10, 1),
        jcc("e", 11),
        cmp_ri(10, -4),
        jcc("e", 12),
        cmp_ri(10, -2),
        jcc("e", 13),
        cmp_ri(10, 0),
        jcc("e", 14),
        cmp_ri(10, 2),
        jcc("e", 15),
        cmp_ri(10, 4),
        jcc("e", 16),
        jmp(17)
    ),
    A1 = xa_asm(xa_r4x_vxmm_mem(xa_asm(A0, label(11)), nil, 2, 11, 0), add_ri(11, 16), jmp(18)),
    A2 = xa_asm(
        xa_r4x_vex(xa_r4x_vxmm_mem(xa_asm(A1, label(12)), nil, 2, 11, 0), 2, 0, 0, 2, 0, 2, 7, -1),
        add_ri(11, 16),
        jmp(18)
    ),
    A3 = xa_asm(
        xa_r4x_vex(xa_r4x_vmovq_xm(xa_asm(A2, label(13)), 2, 11), 1, 0, 0, 2, 96, 2, 2, -1),
        add_ri(11, 8),
        jmp(18)
    ),
    A4 = xa_asm(
        xa_r4x_vex(
            xa_r4x_vmovq_xr(xa_asm(A3, label(14), movzx_rm8(0, 11, 0)), 2, 0),
            2,
            0,
            0,
            0,
            120,
            2,
            2,
            -1
        ),
        jmp(18)
    ),
    A5 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(A4, label(15)), nil, 2, 11, 0), nil, 3, 11, 16),
            2,
            0,
            0,
            2,
            0,
            2,
            6,
            -1
        ),
        2,
        0,
        0,
        3,
        0,
        3,
        6,
        -1
    ),
    A6 = xa_asm(xa_r4x_vex(A5, 1, 0, 0, 2, 108, 2, 3, -1), add_ri(11, 32), jmp(18)),
    A7 = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(
            xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(A6, label(16)), nil, 2, 11, 0), nil, 3, 11, 16),
            nil,
            4,
            11,
            32
        ),
        nil,
        5,
        11,
        48
    ),
    A8 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(A7, 2, 0, 0, 2, 0, 2, 8, -1), 2, 0, 0, 3, 0, 3, 8, -1),
            2,
            0,
            0,
            4,
            0,
            4,
            8,
            -1
        ),
        2,
        0,
        0,
        5,
        0,
        5,
        8,
        -1
    ),
    A9 = xa_asm(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(A8, 1, 0, 0, 2, 98, 2, 3, -1), 1, 0, 0, 4, 98, 4, 5, -1),
            1,
            0,
            0,
            2,
            108,
            2,
            4,
            -1
        ),
        add_ri(11, 64),
        jmp(18)
    ),
    Aa = xa_asm(
        A9,
        label(17),
        xor_rr(0, 0),
        label(19),
        movzx_rm8(3, 11, 0),
        mov_mr8(4, 64, 3),
        add_ri(4, 1),
        add_ri(11, 3),
        add_ri(0, 1),
        cmp_ri(0, 16),
        jcc("b", 19),
        sub_ri(4, 16)
    ),
    xa_asm(xa_r4x_vxmm_mem(Aa, nil, 2, 4, 64), label(18)).

%% Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm).
% local
xa_r4x_macc_st1_lane(Acc, Preg, Cymm) ->
    A0 = xa_asm(xa_r4x_vxmm_mem(Acc, nil, 2, Preg, 0), add_ri(Preg, 16)),
    A1 = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(A0, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, Cymm, -1),
        1,
        0,
        1,
        0,
        254,
        0,
        3,
        -1
    ),
    xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(A1, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
            2,
            0,
            1,
            4,
            64,
            4,
            Cymm,
            -1
        ),
        1,
        0,
        1,
        1,
        254,
        1,
        4,
        -1
    ).

%% Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop).
%% Guards ptrs[2..3]/spec[32..40] loads behind nl>=3 and nl==4 so callers need only provide active lane slots.
% local
xa_r4x_macc_avx_st1(Acc) ->
    A0 = xa_asm(
        Acc,
        mov_rm(3, 2, 0),
        cmp_ri(3, 2),
        jcc("b", 34),
        cmp_ri(3, 4),
        jcc("a", 34),
        mov_rm(0, 2, 48),
        cmp_ri(0, 1),
        jcc("ne", 34),
        mov_rm(0, 2, 56),
        cmp_ri(0, 1),
        jcc("ne", 34),
        cmp_ri(3, 3),
        jcc("b", 35),
        mov_rm(0, 2, 64),
        cmp_ri(0, 1),
        jcc("ne", 34),
        cmp_ri(3, 4),
        jcc("b", 35),
        mov_rm(0, 2, 72),
        cmp_ri(0, 1),
        jcc("ne", 34),
        label(35),
        mov_rm(8, 6, 0),
        mov_rm(9, 6, 8)
    ),
    A1 = xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(A0, mov_rm(0, 2, 16)), 11, 0), 2, 0, 1, 0, 88, 11, 11, -1),
    A2 = xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(A1, mov_rm(0, 2, 24)), 12, 0), 2, 0, 1, 0, 88, 12, 12, -1),
    A3 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_asm(A2, cmp_ri(3, 3), jcc("b", 31), mov_rm(10, 6, 16), mov_rm(0, 2, 32)), 13, 0),
        2,
        0,
        1,
        0,
        88,
        13,
        13,
        -1
    ),
    A4 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_asm(A3, cmp_ri(3, 4), jcc("b", 31), mov_rm(11, 6, 24), mov_rm(0, 2, 40)), 14, 0),
        2,
        0,
        1,
        0,
        88,
        14,
        14,
        -1
    ),
    A5 = xa_r4x_vex(xa_r4x_vex(xa_asm(A4, label(31)), 1, 0, 1, 0, 111, 0, 9, -1), 1, 0, 1, 0, 111, 1, 9, -1),
    A6 = xa_r4x_macc_st1_lane(xa_r4x_macc_st1_lane(A5, 8, 11), 9, 12),
    A7 = xa_r4x_macc_st1_lane(xa_asm(A6, cmp_ri(3, 2), jcc("e", 33)), 10, 13),
    A8 = xa_r4x_macc_st1_lane(xa_asm(A7, cmp_ri(3, 3), jcc("e", 33)), 11, 14),
    A9 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_r4x_vex(
                    xa_r4x_vex(
                        xa_r4x_vex(xa_asm(A8, label(33)), 1, 0, 1, 0, 226, 0, 10, -1),
                        1,
                        0,
                        1,
                        1,
                        226,
                        1,
                        10,
                        -1
                    ),
                    1,
                    0,
                    1,
                    0,
                    107,
                    0,
                    1,
                    -1
                ),
                3,
                1,
                1,
                0,
                0,
                0,
                0,
                216
            ),
            1,
            0,
            1,
            0,
            103,
            0,
            0,
            -1
        ),
        3,
        1,
        1,
        0,
        0,
        0,
        0,
        216
    ),
    xa_asm(
        xa_r4x_vxmm_mem(A9, true, 0, 7, 0),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 31),
        vzeroupper(),
        jmp(29),
        label(34)
    ).

%% Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
%% AVX2 (mode==2): unified 32-bit `vpmulld` handling all |c_k| <= 65535 at 16 B/iter (plus stride-1 fast path).
%% SSSE3 (mode==1): narrow |c_k| <= 32767 via 16-bit `pmaddwd` at 8 B/iter (looped 2x = 16 B/iter).
% local
xa_r4x_macc_avx_body(Acc) ->
    A3 = xa_r4x_vmovq_xr(
        xa_asm(
            xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(Acc, mov_rm(0, 2, 80)), 9, 0), 2, 0, 1, 0, 88, 9, 9, -1),
            mov_rm(0, 2, 88)
        ),
        10,
        0
    ),
    As = xa_r4x_macc_avx_st1(A3),
    A0 = xa_r4x_st32s(
        xa_r4x_st32s(
            xa_r4x_st32s(As, 0, 0, [100925952, 235670024, -2139062144, -2139062144]),
            0,
            16,
            [33685504, 101057540, 168429576, 235801612]
        ),
        0,
        32,
        [201851904, -2139062144, -2139062144, -2139062144]
    ),
    A1 = xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(A0, nil, 6, 4, 0), nil, 7, 4, 16), nil, 8, 4, 32),
    A4 = xa_asm(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_asm(
                    A1,
                    mov_rm(0, 6, 0),
                    mov_mr(4, 80, 0),
                    mov_rm(0, 6, 8),
                    mov_mr(4, 88, 0),
                    mov_rm(0, 6, 16),
                    mov_mr(4, 96, 0),
                    mov_rm(0, 6, 24),
                    mov_mr(4, 104, 0),
                    label(1)
                ),
                1,
                0,
                1,
                0,
                111,
                0,
                9,
                -1
            ),
            1,
            0,
            1,
            0,
            111,
            1,
            9,
            -1
        ),
        xor_rr(9, 9),
        label(2),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_rm(11, 0, 80),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(10, 0, 48)
    ),
    A5 = xa_r4x_macc_load_avx(A4),
    A6 = xa_asm(
        A5,
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_mr(0, 80, 11),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(0, 0, 16)
    ),
    A7 = xa_r4x_vex(xa_r4x_vmovq_xr(A6, 5, 0), 2, 0, 1, 0, 88, 5, 5, -1),
    A8 = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(A7, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, 5, -1),
        1,
        0,
        1,
        0,
        254,
        0,
        3,
        -1
    ),
    A9 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(A8, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
            2,
            0,
            1,
            4,
            64,
            4,
            5,
            -1
        ),
        1,
        0,
        1,
        1,
        254,
        1,
        4,
        -1
    ),
    Aa = xa_asm(A9, add_ri(9, 1), mov_rm(0, 2, 0), cmp_rr(9, 0), jcc("b", 2)),
    Ab = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_r4x_vex(
                    xa_r4x_vex(xa_r4x_vex(Aa, 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
                    1,
                    0,
                    1,
                    0,
                    107,
                    0,
                    1,
                    -1
                ),
                3,
                1,
                1,
                0,
                0,
                0,
                0,
                216
            ),
            1,
            0,
            1,
            0,
            103,
            0,
            0,
            -1
        ),
        3,
        1,
        1,
        0,
        0,
        0,
        0,
        216
    ),
    xa_asm(
        xa_r4x_vxmm_mem(Ab, true, 0, 7, 0),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 1),
        vzeroupper(),
        jmp(29)
    ).

%% Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter via 2x8B pmaddwd).
% local
xa_r4x_macc_sse_body(Acc) ->
    A0 = xa_asm(
        Acc,
        label(20),
        mov_rm(0, 6, 0),
        mov_mr(4, 80, 0),
        mov_rm(0, 6, 8),
        mov_mr(4, 88, 0),
        mov_rm(0, 6, 16),
        mov_mr(4, 96, 0),
        mov_rm(0, 6, 24),
        mov_mr(4, 104, 0),
        mov_rm(0, 2, 80),
        movq_xr(9, 0),
        pshufd_xxi(9, 9, 0),
        mov_rm(0, 2, 88),
        movq_xr(10, 0),
        pxor_xx(11, 11),
        label(21),
        movdqa_xx(0, 9),
        movdqa_xx(1, 9),
        xor_rr(9, 9),
        label(22),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_rm(11, 0, 80),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(10, 0, 48),
        xor_rr(0, 0),
        label(23),
        cmp_ri(10, 0),
        jcc("e", 24),
        cmp_ri(10, 0),
        jcc("g", 25),
        mov_rr(3, 0),
        shr_ri(3, 1),
        cmp_ri(10, -4),
        jcc("ne", 26),
        add_rr(3, 3),
        jmp(26),
        label(24),
        xor_rr(3, 3),
        jmp(26),
        label(25),
        mov_rr(3, 0),
        imul_rr(3, 10),
        label(26),
        add_rr(3, 11),
        movzx_rm8(3, 3, 0),
        mov_mr8(4, 64, 3),
        add_ri(4, 1),
        add_ri(0, 1),
        cmp_ri(0, 8),
        jcc("b", 23),
        sub_ri(4, 8),
        cmp_ri(10, 0),
        jcc("e", 27),
        cmp_ri(10, 0),
        jcc("g", 28),
        mov_ri(3, 4),
        cmp_ri(10, -4),
        jcc("ne", 30),
        mov_ri(3, 8),
        label(30),
        add_rr(11, 3),
        jmp(27),
        label(28),
        mov_rr(3, 10),
        shl_ri(3, 3),
        add_rr(11, 3),
        label(27),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_mr(0, 80, 11),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(0, 0, 16),
        and_ri(0, 65535),
        movq_xr(5, 0),
        pshufd_xxi(5, 5, 0)
    ),
    A2 = xa_r4x_sse2(xa_asm(A0, movdqu_xm(2, 4, 64)), 96, 2, 11),
    A3 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(xa_asm(A2, movdqa_xx(3, 2)), 97, 3, 11), 245, 3, 5), 254, 0, 3),
    A4 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(A3, 105, 2, 11), 245, 2, 5), 254, 1, 2),
    A5 = xa_asm(A4, add_ri(9, 1), mov_rm(0, 2, 0), cmp_rr(9, 0), jcc("b", 22)),
    A6 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(A5, 226, 0, 10), 226, 1, 10), 107, 0, 1), 103, 0, 0),
    xa_asm(xa_r4x_movq_mx(A6, 7, 0), add_ri(7, 8), sub_ri(1, 8), jcc("ne", 21)).

%% Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
% local
xa_r4x_macc_u8_ir() ->
    A0 = xa_asm(nil, label("rt_r4_macc_u8_hw"), push(3), sub_ri(4, 120), cmp_ri(8, 2), jcc("ne", 20)),
    A1 = xa_r4x_macc_sse_body(xa_r4x_macc_avx_body(A0)),
    lists:reverse(xa_asm(A1, label(29), xor_rr(0, 0), add_ri(4, 120), pop(3), ret())).

%% Emit `rt_r4_resample_h_hw(rdi=dst16, rsi=src, rdx=tidx, rcx=tw, r8=toff, r9=params) -> rax=0`.
%% AVX2 ch==4 horizontal resampler with exact 64-bit `vpmuldq`/`vpaddq` accumulators + deterministic clamp_i32.
% local
xa_r4x_resample_h_ir() ->
    A0 = xa_asm(
        nil,
        label("rt_r4_resample_h_hw"),
        push(3),
        push(12),
        push(13),
        push(14),
        push(15),
        sub_ri(4, 40),
        mov_rr(12, 7),
        mov_rr(13, 6),
        mov_rr(14, 2),
        mov_rr(15, 1),
        mov_rr(3, 9),
        xor_rr(10, 10),
        label(1),
        mov_rm(0, 3, 0),
        cmp_rr(10, 0),
        jcc("ae", 9),
        mov_rr(0, 10),
        shl_ri(0, 3),
        add_rr(0, 8),
        mov_rm(11, 0, 0),
        mov_rm(9, 0, 8)
    ),
    A1 = xa_asm(
        xa_r4x_vex(A0, 1, 0, 1, 0, 239, 0, 0, -1),
        label(2),
        cmp_rr(11, 9),
        jcc("ae", 3),
        mov_rr(0, 11),
        shl_ri(0, 3),
        add_rr(0, 14),
        mov_rm(0, 0, 0),
        shl_ri(0, 2),
        add_rr(0, 13)
    ),
    A2 = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vmovd_xm(A1, 1, 0), 2, 0, 0, 0, 49, 1, 1, -1),
        2,
        0,
        1,
        0,
        37,
        1,
        1,
        -1
    ),
    A3 = xa_asm(A2, mov_rr(0, 11), shl_ri(0, 3), add_rr(0, 15), mov_rm(0, 0, 0)),
    A4 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vmovq_xr(A3, 2, 0), 2, 0, 1, 0, 89, 2, 2, -1),
            2,
            0,
            1,
            1,
            40,
            1,
            2,
            -1
        ),
        1,
        0,
        1,
        0,
        212,
        0,
        1,
        -1
    ),
    A5 = xa_asm(
        A4,
        add_ri(11, 1),
        jmp(2),
        label(3),
        vmovdqu_my(4, 0, 0),
        xor_rr(11, 11),
        label(4),
        mov_rr(0, 11),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_rm(0, 0, 0),
        mov_rm(1, 3, 16),
        cmp_ri(1, 0),
        jcc("ne", 5),
        mov_rm(1, 3, 24),
        add_rr(0, 1),
        mov_rm(1, 3, 32),
        sar_rcl(0),
        jmp(6),
        label(5),
        shl_ri(0, 8),
        mov_rm(1, 3, 24),
        add_rr(0, 1),
        xor_rr(2, 2),
        mov_rm(1, 3, 32),
        div_r(1),
        label(6),
        mov_ri(1, -2147483648),
        cmp_rr(0, 1),
        cmovcc("l", 0, 1),
        mov_ri(1, 2147483647),
        cmp_rr(0, 1),
        cmovcc("g", 0, 1),
        mov_rr(1, 10),
        shl_ri(1, 2),
        add_rr(1, 11),
        shl_ri(1, 2),
        add_rr(1, 12),
        mov_mr32(1, 0, 0),
        add_ri(11, 1),
        cmp_ri(11, 4),
        jcc("b", 4),
        add_ri(10, 1),
        jmp(1)
    ),
    lists:reverse(xa_asm(
    A5,
    label(9),
    vzeroupper(),
    xor_rr(0, 0),
    add_ri(4, 40),
    pop(15),
    pop(14),
    pop(13),
    pop(12),
    pop(3),
    ret()
)).

%% Emit `rt_r4_resample_v16_hw(rdi=dst, rsi=hbuf, rdx=hstr, rcx=tidx, r8=tw, r9=desc) -> rax=0`.
%% AVX2 vertical resampler with exact 64-bit `vpmovsxdq`+`vpmuldq`+`vpaddq` accumulators for all i32 hbuf values.
% local
xa_r4x_resample_v16_ir() ->
    A0 = xa_asm(
        nil,
        label("rt_r4_resample_v16_hw"),
        push(3),
        push(12),
        push(13),
        push(14),
        push(15),
        sub_ri(4, 40),
        mov_rr(12, 7),
        mov_rr(13, 6),
        mov_rr(14, 1),
        mov_rr(15, 8),
        mov_rr(3, 9),
        mov_mr(4, 32, 2),
        xor_rr(10, 10),
        label(1),
        mov_rm(0, 3, 8),
        cmp_rr(10, 0),
        jcc("ae", 9),
        mov_rm(11, 3, 16),
        mov_rm(9, 3, 24)
    ),
    A1 = xa_asm(
        xa_r4x_vex(A0, 1, 0, 1, 0, 239, 0, 0, -1),
        label(2),
        cmp_rr(11, 9),
        jcc("ae", 3),
        mov_rr(0, 11),
        shl_ri(0, 3),
        add_rr(0, 14),
        mov_rm(0, 0, 0),
        mov_rm(1, 3, 32),
        sub_rr(0, 1),
        mov_rm(1, 4, 32),
        imul_rr(0, 1),
        add_rr(0, 10),
        shl_ri(0, 2),
        add_rr(0, 13)
    ),
    A2 = xa_r4x_vex(xa_r4x_vxmm_mem(A1, nil, 1, 0, 0), 2, 0, 1, 0, 37, 1, 1, -1),
    A3 = xa_asm(A2, mov_rr(0, 11), shl_ri(0, 3), add_rr(0, 15), mov_rm(0, 0, 0)),
    A4 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vmovq_xr(A3, 2, 0), 2, 0, 1, 0, 89, 2, 2, -1),
            2,
            0,
            1,
            1,
            40,
            1,
            2,
            -1
        ),
        1,
        0,
        1,
        0,
        212,
        0,
        1,
        -1
    ),
    A5 = xa_asm(
        A4,
        add_ri(11, 1),
        jmp(2),
        label(3),
        vmovdqu_my(4, 0, 0),
        xor_rr(11, 11),
        label(4),
        mov_rr(0, 11),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_rm(0, 0, 0),
        mov_rm(1, 3, 48),
        add_rr(0, 1),
        mov_rm(1, 3, 40),
        cmp_ri(1, 0),
        jcc("ne", 5),
        mov_rm(1, 3, 56),
        sar_rcl(0),
        jmp(7),
        label(5),
        cmp_ri(0, 0),
        jcc("g", 6),
        xor_rr(0, 0),
        jmp(7),
        label(6),
        xor_rr(2, 2),
        mov_rm(1, 3, 56),
        div_r(1),
        label(7),
        xor_rr(1, 1),
        cmp_ri(0, 0),
        cmovcc("l", 0, 1),
        mov_ri(1, 255),
        cmp_ri(0, 255),
        cmovcc("g", 0, 1),
        mov_rr(1, 10),
        add_rr(1, 11),
        add_rr(1, 12),
        mov_mr8(1, 0, 0),
        add_ri(11, 1),
        cmp_ri(11, 4),
        jcc("b", 4),
        add_ri(10, 4),
        jmp(1)
    ),
    lists:reverse(xa_asm(
    A5,
    label(9),
    vzeroupper(),
    xor_rr(0, 0),
    add_ri(4, 40),
    pop(15),
    pop(14),
    pop(13),
    pop(12),
    pop(3),
    ret()
)).

%% Dispatch R4 hand-assembled x86-64 SysV `x64-hw-leaf` routines by name (returns nil if not an R4 leaf).
xa_x64_r4_media_leaf_ir(Fname) ->
    case (Fname =:= "rt_r4_byte_op_hw") of
        true -> xa_r4x_byte_op_ir();
        false -> case (Fname =:= "rt_r4_swizzle4_hw") of
            true -> xa_r4x_swizzle4_ir();
            false -> case (Fname =:= "rt_r4_deinterleave_hw") of
                true -> xa_r4x_deinterleave_ir();
                false -> case (Fname =:= "rt_r4_interleave_hw") of
                    true -> xa_r4x_interleave_ir();
                    false -> case (Fname =:= "rt_r4_macc_u8_hw") of
                        true -> xa_r4x_macc_u8_ir();
                        false -> case (Fname =:= "rt_r4_resample_h_hw") of
                            true -> xa_r4x_resample_h_ir();
                            false -> case (Fname =:= "rt_r4_resample_v16_hw") of
                                true -> xa_r4x_resample_v16_ir();
                                false -> case (Fname =:= "rt_w1x_eq_bytes_avx_val") of
                                    true -> xa_r4x_eq_bytes_avx_val_ir();
                                    false -> xa_x64_r5_media_leaf_ir(Fname)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit legacy `pclmulqdq dst, src, imm8` (`66 [REX] 0F 3A 44 ModRM imm8`).
% local
xa_crcx_pclmul(Acc, Dst, Src, Imm) ->
    Rex = xa_r4x_rex(Dst, Src),
    M = xa_r4x_mrm(Dst, Src),
    xa_r4x_raw(
        Acc,
        case (Rex == 0) of
            true -> [102, 15, 58, 68, M, Imm];
            false -> [102, Rex, 15, 58, 68, M, Imm]
        end
    ).

%% Emit 3-byte VEX `vpclmulqdq dst, src1, src2, imm8` (`l = 0` for XMM, `l = 1` for YMM).
% local
xa_crcx_vpclmul(Acc, L, Dst, Src1, Src2, Imm) ->
    xa_r4x_vex(Acc, 3, 0, L, Src1, 68, Dst, Src2, Imm).

%% Emit 3-byte VEX `vpxor ymm_dst, ymm_src, [base + disp]` (`base` != rsp/rbp/r12/r13, `-128 <= disp <= 127`).
% local
xa_crcx_vpxor_ym(Acc, Dst, Src, Base, Disp) ->
    RInv = case (Dst >= 8) of
        true -> 0;
        false -> 128
    end,
    BInv = case (Base >= 8) of
        true -> 0;
        false -> 32
    end,
    B1 = (((RInv + 64) + BInv) + 1),
    B2 = (((15 - Src) * 8) + 5),
    case (Disp == 0) of
        true -> xa_r4x_raw(Acc, [196, B1, B2, 239, ((al_mod(Dst, 8) * 8) + al_mod(Base, 8))]);
        false ->
            xa_r4x_raw(
                Acc,
                [196, B1, B2, 239, ((64 + (al_mod(Dst, 8) * 8)) + al_mod(Base, 8)), al_mod((Disp + 256), 256)]
            )
    end.

%% Emit 3-byte VEX `vptest ymm_a, ymm_b` (`ZF=1` iff `(ymm_a & ymm_b) == 0`; `mmmmm=0F38(2), W=0, L=1, pp=66(1)`).
% local
xa_r4x_vptest_yy(Acc, A, B) ->
    xa_r4x_vex(Acc, 2, 0, 1, 0, 23, A, B, -1).

%% Emit `rt_w1x_eq_bytes_avx_val(rdi=a, rsi=b, rdx=n >= 64) -> rax=rt_val_t/7` (SysV x86-64 `x64-hw-leaf`).
%% Zero-peel fast entry when `a` is 32B-aligned and `n >= 256` with exact-multiple early exit; otherwise checks head 32B,
%% aligns `a` to 32B, streams 256B/iter memory-fused 8x `vpxor` + `vptest`, then straight-line 128B/64B/32B + final 32B tail.
% local
xa_r4x_eq_bytes_avx_val_ir() ->
    A0 = xa_asm(
        nil,
        align16(),
        label("rt_w1x_eq_bytes_avx_val"),
        test_ri(7, 31),
        jcc("ne", 9),
        cmp_ri(2, 256),
        jcc("b", 9),
        add_ri(7, 128),
        add_ri(6, 128)
    ),
    A1 = xa_asm(al_cons([191], A0), label(1), vmovdqu_ym(1, 7, -128)),
    A2 = xa_asm(xa_crcx_vpxor_ym(A1, 1, 1, 6, -128), vmovdqu_ym(2, 7, -96)),
    A3 = xa_asm(xa_crcx_vpxor_ym(A2, 2, 2, 6, -96), vpor_yyy(1, 1, 2), vmovdqu_ym(2, 7, -64)),
    A4 = xa_asm(xa_crcx_vpxor_ym(A3, 2, 2, 6, -64), vmovdqu_ym(3, 7, -32)),
    A5 = xa_asm(
        xa_crcx_vpxor_ym(A4, 3, 3, 6, -32),
        vpor_yyy(2, 2, 3),
        vpor_yyy(1, 1, 2),
        vmovdqu_ym(2, 7, 0)
    ),
    A6 = xa_asm(xa_crcx_vpxor_ym(A5, 2, 2, 6, 0), vmovdqu_ym(3, 7, 32)),
    A7 = xa_asm(xa_crcx_vpxor_ym(A6, 3, 3, 6, 32), vpor_yyy(2, 2, 3), vmovdqu_ym(3, 7, 64)),
    A8 = xa_asm(xa_crcx_vpxor_ym(A7, 3, 3, 6, 64), vmovdqu_ym(4, 7, 96)),
    A9a = xa_asm(
        xa_r4x_vptest_yy(
            xa_asm(xa_crcx_vpxor_ym(A8, 4, 4, 6, 96), vpor_yyy(3, 3, 4), vpor_yyy(2, 2, 3), vpor_yyy(1, 1, 2)),
            1,
            1
        ),
        jcc("ne", 5),
        add_ri(7, 256),
        add_ri(6, 256),
        sub_ri(2, 256),
        cmp_ri(2, 256),
        jcc("ae", 1),
        test_rr(2, 2),
        jcc("e", 6),
        sub_ri(7, 128),
        sub_ri(6, 128),
        jmp(3),
        label(9),
        vmovdqu_ym(1, 7, 0)
    ),
    A9 = xa_asm(
        xa_r4x_vptest_yy(xa_crcx_vpxor_ym(A9a, 1, 1, 6, 0), 1, 1),
        jcc("ne", 5),
        mov_rr(1, 7),
        and_ri(1, 31),
        mov_ri(10, 32),
        sub_rr(10, 1),
        add_rr(7, 10),
        add_rr(6, 10),
        sub_rr(2, 10),
        cmp_ri(2, 256),
        jcc("b", 3),
        add_ri(7, 128),
        add_ri(6, 128),
        jmp(1),
        label(3),
        mov_rr(8, 7),
        add_rr(8, 2),
        sub_ri(8, 32),
        mov_rr(9, 6),
        add_rr(9, 2),
        sub_ri(9, 32),
        cmp_ri(2, 128),
        jcc("b", 7),
        vmovdqu_ym(1, 7, 0)
    ),
    A10 = xa_asm(xa_crcx_vpxor_ym(A9, 1, 1, 6, 0), vmovdqu_ym(2, 7, 32)),
    A11 = xa_asm(xa_crcx_vpxor_ym(A10, 2, 2, 6, 32), vpor_yyy(1, 1, 2), vmovdqu_ym(2, 7, 64)),
    A12 = xa_asm(xa_crcx_vpxor_ym(A11, 2, 2, 6, 64), vmovdqu_ym(3, 7, 96)),
    A13 = xa_asm(
        xa_r4x_vptest_yy(
            xa_asm(xa_crcx_vpxor_ym(A12, 3, 3, 6, 96), vpor_yyy(2, 2, 3), vpor_yyy(1, 1, 2)),
            1,
            1
        ),
        jcc("ne", 5),
        add_ri(7, 128),
        add_ri(6, 128),
        sub_ri(2, 128),
        label(7),
        cmp_ri(2, 64),
        jcc("b", 8),
        vmovdqu_ym(1, 7, 0)
    ),
    A14 = xa_asm(xa_crcx_vpxor_ym(A13, 1, 1, 6, 0), vmovdqu_ym(2, 7, 32)),
    A15 = xa_asm(
        xa_r4x_vptest_yy(xa_asm(xa_crcx_vpxor_ym(A14, 2, 2, 6, 32), vpor_yyy(1, 1, 2)), 1, 1),
        jcc("ne", 5),
        add_ri(7, 64),
        add_ri(6, 64),
        sub_ri(2, 64),
        label(8),
        cmp_ri(2, 32),
        jcc("b", 4),
        vmovdqu_ym(1, 7, 0)
    ),
    Aa = xa_asm(
        xa_r4x_vptest_yy(xa_crcx_vpxor_ym(A15, 1, 1, 6, 0), 1, 1),
        jcc("ne", 5),
        sub_ri(2, 32),
        label(4),
        test_rr(2, 2),
        jcc("e", 6),
        vmovdqu_ym(1, 8, 0)
    ),
    Ab = xa_asm(
        xa_r4x_vptest_yy(xa_crcx_vpxor_ym(Aa, 1, 1, 9, 0), 1, 1),
        jcc("ne", 5),
        label(6),
        vzeroupper(),
        mov_rrip(0, "rt_val_t"),
        mov_gsi64(224, 0),
        ret(),
        label(5),
        vzeroupper(),
        mov_ri(0, 7),
        mov_gsi64(224, 0),
        ret()
    ),
    lists:reverse(Ab).

%% Load 128-bit `{lo64, hi64}` into legacy `xmm` via pure GPR moves + `punpcklqdq` (zero STLF; clobbers r9, tmp).
% local
xa_crcx_load_xmm_q(Acc, Xmm, Tmp, Lo64, Hi64) ->
    xa_asm(
        Acc,
        mov_ri(9, Lo64),
        movq_xr(Xmm, 9),
        mov_ri(9, Hi64),
        movq_xr(Tmp, 9),
        punpcklqdq_xx(Xmm, Tmp)
    ).

%% Broadcast 128-bit `{lo64, hi64}` into both lanes of `ymm` via VEX `vmovq` + `vpunpcklqdq` + `vinserti128` (clobbers r9, tmp).
% local
xa_crcx_load_ymm_bcast(Acc, Ymm, Tmp, Lo64, Hi64) ->
    A0 = xa_r4x_vmovq_xr(xa_asm(Acc, mov_ri(9, Lo64)), Ymm, 9),
    A1 = xa_r4x_vmovq_xr(xa_asm(A0, mov_ri(9, Hi64)), Tmp, 9),
    A2 = xa_r4x_vex(A1, 1, 0, 0, Ymm, 108, Ymm, Tmp, -1),
    xa_r4x_vex(A2, 3, 0, 1, Ymm, 56, Ymm, Ymm, 1).

%% Fold legacy XMM `reg` by `key` (`[k_lo, k_hi]`) and XOR with `[rsi + off]` (clobbers xmm4, xmm7).
% local
xa_crcx_sse_fold_mem(Acc, Reg, Key, Off) ->
    A0 = xa_asm(Acc, movdqa_xx(4, Reg)),
    A1 = xa_crcx_pclmul(xa_crcx_pclmul(A0, Reg, Key, 0), 4, Key, 17),
    xa_asm(A1, movdqu_xm(7, 6, Off), pxor_xx(Reg, 4), pxor_xx(Reg, 7)).

%% Fold two independent 256-bit YMM accumulators (`r0`, `r1`) by `key` (`ymm5`) and XOR with `[rsi + o0/o1]`.
% local
xa_crcx_vfold2_mem(Acc, R0, R1, O0, O1) ->
    A0 = xa_crcx_vpclmul(xa_crcx_vpclmul(Acc, 1, 4, R0, 5, 0), 1, R0, R0, 5, 17),
    A1 = xa_crcx_vpclmul(xa_crcx_vpclmul(A0, 1, 6, R1, 5, 0), 1, R1, R1, 5, 17),
    A2 = xa_asm(A1, vpxor_yyy(R0, R0, 4), vpxor_yyy(R1, R1, 6)),
    xa_crcx_vpxor_ym(xa_crcx_vpxor_ym(A2, R0, R0, 6, O0), R1, R1, 6, O1).

%% Emit the 256-bit AVX2 + VPCLMULQDQ path (`label 1` entry when `len >= 128`, gated on bit 4 of `rcx`).
%% Runs 128 B/iter 4-YMM fold, 64B->32B->16B tree-fold, 32 B/iter tail, `vzeroupper`, then jumps to `label 3`.
% local
xa_crcx_vpclmul_onto(Acc) ->
    A0 = xa_asm(
        Acc,
        label(1),
        test_ri(1, 16),
        jcc("e", 6),
        vmovdqu_ym(0, 6, 0),
        vmovdqu_ym(1, 6, 32),
        vmovdqu_ym(2, 6, 64),
        vmovdqu_ym(3, 6, 96)
    ),
    A1 = xa_asm(
        xa_r4x_vmovq_xr(A0, 4, 0),
        vpxor_yyy(0, 0, 4),
        add_ri(6, 128),
        sub_ri(2, 128),
        cmp_ri(2, 128),
        jcc("b", 2)
    ),
    A2 = xa_asm(xa_crcx_load_ymm_bcast(A1, 5, 6, 8196649842, 5544863872), label(11)),
    A3 = xa_asm(
        xa_crcx_vfold2_mem(xa_crcx_vfold2_mem(A2, 0, 1, 0, 32), 2, 3, 64, 96),
        add_ri(6, 128),
        sub_ri(2, 128),
        cmp_ri(2, 128),
        jcc("ae", 11),
        label(2)
    ),
    A4 = xa_crcx_load_ymm_bcast(A3, 5, 6, 5708721108, 7631803798),
    A5 = xa_crcx_vpclmul(
        xa_crcx_vpclmul(xa_crcx_vpclmul(xa_crcx_vpclmul(A4, 1, 4, 0, 5, 0), 1, 0, 0, 5, 17), 1, 6, 1, 5, 0),
        1,
        1,
        1,
        5,
        17
    ),
    A6 = xa_asm(A5, vpxor_yyy(2, 2, 4), vpxor_yyy(2, 2, 0), vpxor_yyy(3, 3, 6), vpxor_yyy(3, 3, 1)),
    A7 = xa_crcx_load_ymm_bcast(A6, 5, 6, 4057597354, 5810447206),
    A8 = xa_asm(
        xa_crcx_vpclmul(xa_crcx_vpclmul(A7, 1, 4, 2, 5, 0), 1, 2, 2, 5, 17),
        vpxor_yyy(3, 3, 4),
        vpxor_yyy(3, 3, 2),
        label(12),
        cmp_ri(2, 32),
        jcc("b", 13)
    ),
    A9 = xa_asm(
        xa_crcx_vpxor_ym(
            xa_asm(xa_crcx_vpclmul(xa_crcx_vpclmul(A8, 1, 4, 3, 5, 0), 1, 3, 3, 5, 17), vpxor_yyy(3, 3, 4)),
            3,
            3,
            6,
            0
        ),
        add_ri(6, 32),
        sub_ri(2, 32),
        jmp(12),
        label(13)
    ),
    A10 = xa_r4x_vex(A9, 3, 0, 1, 0, 57, 3, 0, 1),
    A11 = xa_r4x_vex(
        xa_r4x_vmovq_xr(
            xa_asm(xa_r4x_vmovq_xr(xa_asm(A10, mov_ri(9, 6259578832)), 6, 9), mov_ri(9, 3433693342)),
            7,
            9
        ),
        1,
        0,
        0,
        6,
        108,
        6,
        7,
        -1
    ),
    A12 = xa_crcx_vpclmul(xa_crcx_vpclmul(A11, 0, 4, 3, 6, 0), 0, 3, 3, 6, 17),
    xa_asm(
        xa_r4x_vex(xa_r4x_vex(A12, 1, 0, 0, 3, 239, 3, 4, -1), 1, 0, 0, 3, 239, 3, 0, -1),
        vzeroupper(),
        jmp(3)
    ).

%% Emit the 4-way 64B SSE PCLMULQDQ path (`label 6` entry for 64..127 B or non-VPCLMULQDQ CPUs >= 128 B).
%% Uses a 2-step parallel tree-fold (xmm0->xmm2, xmm1->xmm3 by k256; xmm2->xmm3 by k128), then jumps to `label 3`.
% local
xa_crcx_sse64_onto(Acc) ->
    A0 = xa_asm(
        Acc,
        label(6),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48),
        movq_xr(4, 0),
        pxor_xx(0, 4),
        add_ri(6, 64),
        sub_ri(2, 64),
        cmp_ri(2, 64),
        jcc("b", 8)
    ),
    A1 = xa_asm(xa_crcx_load_xmm_q(A0, 5, 6, 5708721108, 7631803798), label(7)),
    A2 = xa_crcx_sse_fold_mem(
        xa_crcx_sse_fold_mem(xa_crcx_sse_fold_mem(xa_crcx_sse_fold_mem(A1, 0, 5, 0), 1, 5, 16), 2, 5, 32),
        3,
        5,
        48
    ),
    A3 = xa_crcx_load_xmm_q(
        xa_asm(A2, add_ri(6, 64), sub_ri(2, 64), cmp_ri(2, 64), jcc("ae", 7), label(8)),
        5,
        7,
        4057597354,
        5810447206
    ),
    A4 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A3, movdqa_xx(4, 0)), 0, 5, 0), 4, 5, 17),
    A5 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A4, movdqa_xx(7, 1)), 1, 5, 0), 7, 5, 17),
    A6 = xa_crcx_load_xmm_q(
        xa_asm(A5, pxor_xx(2, 0), pxor_xx(2, 4), pxor_xx(3, 1), pxor_xx(3, 7)),
        6,
        7,
        6259578832,
        3433693342
    ),
    A7 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A6, movdqa_xx(4, 2)), 2, 6, 0), 4, 6, 17),
    xa_asm(A7, pxor_xx(3, 2), pxor_xx(3, 4), jmp(3)).

%% Emit shared 16B fold loop (`label 3`), zero-memory overlapping pshufb tail (`label 4`), and Barrett (`label 5`).
%% Expects `xmm3` = 128-bit folded state, `xmm6` = k128, `rsi` = remaining ptr, `rdx` = remaining len (`0..63`).
% local
xa_crcx_tail_barrett_onto(Acc) ->
    A0 = xa_asm(
        xa_crcx_sse_fold_mem(xa_asm(Acc, label(3), cmp_ri(2, 16), jcc("b", 4)), 3, 6, 0),
        add_ri(6, 16),
        sub_ri(2, 16),
        jmp(3),
        label(4),
        cmp_ri(2, 0),
        jcc("e", 5),
        mov_rr(9, 6),
        add_rr(9, 2),
        sub_ri(9, 16),
        movdqu_xm(7, 9, 0)
    ),
    A1 = xa_crcx_load_xmm_q(A0, 5, 4, 506097522914230528, 1084818905618843912),
    A2 = xa_asm(
        A1,
        mov_rr(9, 2),
        add_ri(9, 112),
        movq_xr(4, 9),
        pxor_xx(0, 0),
        pshufb_xx(4, 0),
        paddb_xx(5, 4),
        mov_ri(9, 2155905152),
        movq_xr(1, 9),
        pshufd_xxi(1, 1, 0),
        pxor_xx(1, 5),
        movdqa_xx(2, 3),
        pshufb_xx(2, 1),
        pshufb_xx(3, 5),
        pcmpgtb_xx(0, 1),
        pandn_xx(0, 7),
        pxor_xx(3, 0),
        movdqa_xx(4, 2)
    ),
    A3 = xa_asm(
        xa_crcx_pclmul(xa_crcx_pclmul(A2, 2, 6, 0), 4, 6, 17),
        pxor_xx(3, 2),
        pxor_xx(3, 4),
        label(5),
        movdqa_xx(4, 3)
    ),
    A4 = xa_asm(
        xa_crcx_pclmul(xa_r4x_sse_imm(A3, 115, 3, 4, 8), 3, 6, 16),
        pxor_xx(3, 4),
        movq_xr(7, 8),
        mov_ri(9, 5969371428),
        movq_xr(5, 9),
        movdqa_xx(4, 3)
    ),
    A5 = xa_asm(
        xa_crcx_pclmul(xa_r4x_sse2(xa_r4x_sse_imm(A4, 115, 3, 4, 4), 219, 3, 7), 3, 5, 0),
        pxor_xx(3, 4)
    ),
    A6 = xa_crcx_load_xmm_q(A5, 5, 4, 8439010881, 7976584769),
    A7 = xa_crcx_pclmul(
        xa_r4x_sse2(xa_crcx_pclmul(xa_r4x_sse2(xa_asm(A6, movdqa_xx(4, 3)), 219, 3, 7), 3, 5, 0), 219, 3, 7),
        3,
        5,
        16
    ),
    xa_asm(A7, pxor_xx(3, 4), movq_rx(0, 3), shr_ri(0, 32), xor_rr(0, 8), ret()).

%% Emit the parallel 48..63 B 2-way SSE PCLMULQDQ path (`label 9`): folds block0 by k256 and block1 by k128
%% into block2 in one latency step, then jumps straight to `label 4` (`0 <= rem <= 15`).
% local
xa_crcx_sse48_onto(Acc) ->
    A0 = xa_asm(
        Acc,
        label(9),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(3, 6, 32),
        movq_xr(4, 0),
        pxor_xx(0, 4),
        add_ri(6, 48),
        sub_ri(2, 48)
    ),
    A1 = xa_crcx_load_xmm_q(A0, 5, 7, 4057597354, 5810447206),
    A2 = xa_crcx_load_xmm_q(A1, 6, 7, 6259578832, 3433693342),
    A3 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A2, movdqa_xx(4, 0)), 0, 5, 0), 4, 5, 17),
    A4 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A3, movdqa_xx(7, 1)), 1, 6, 0), 7, 6, 17),
    xa_asm(A4, pxor_xx(3, 0), pxor_xx(3, 4), pxor_xx(3, 1), pxor_xx(3, 7), jmp(4)).

%% Emit 256-bit AVX2+VPCLMULQDQ (`len >= 128`, gated on bit 2 of `rt_has_sse42`) and 128-bit SSE4.2+PCLMULQDQ
%% (`len >= 64`, gated on bit 1 of `rt_has_sse42`) Castagnoli CRC32C folding paths for `rt_crc32c_hw`.
%% Expects `rax` = zero-extended `~seed`, `rsi` = ptr, `rdx` = len, `r10` = `rt_has_sse42`; folds into `xmm3` and
%% reduces those 16 bytes via two `crc32q` instructions before falling into `.Lrt_crc32c_hw_1w`.
xa_rt_crc32c_fast_onto(Acc) ->
    A0 = xa_asm(
        Acc,
        cmp_ri(2, 64),
        jcc("b", ".Lrt_crc32c_hw_1w"),
        mov_rrip(10, "rt_has_sse42"),
        cmp_ri(2, 128),
        jcc("b", ".Lrt_crc32c_hw_chk_sse"),
        test_ri(10, 4),
        jcc("e", ".Lrt_crc32c_hw_chk_sse"),
        vmovdqu_ym(0, 6, 0),
        vmovdqu_ym(1, 6, 32),
        vmovdqu_ym(2, 6, 64),
        vmovdqu_ym(3, 6, 96)
    ),
    A1 = xa_asm(
        xa_r4x_vmovq_xr(A0, 4, 0),
        vpxor_yyy(0, 0, 4),
        add_ri(6, 128),
        sub_ri(2, 128),
        cmp_ri(2, 128),
        jcc("b", ".Lrt_crc32c_vp_f64")
    ),
    A2 = xa_asm(xa_crcx_load_ymm_bcast(A1, 5, 6, 1771228834, 221995154), label(".Lrt_crc32c_vp_lp")),
    A3 = xa_asm(
        xa_crcx_vfold2_mem(xa_crcx_vfold2_mem(A2, 0, 1, 0, 32), 2, 3, 64, 96),
        add_ri(6, 128),
        sub_ri(2, 128),
        cmp_ri(2, 128),
        jcc("ae", ".Lrt_crc32c_vp_lp"),
        label(".Lrt_crc32c_vp_f64")
    ),
    A4 = xa_crcx_load_ymm_bcast(A3, 5, 6, 1947135746, 2655706616),
    A5 = xa_crcx_vpclmul(
        xa_crcx_vpclmul(xa_crcx_vpclmul(xa_crcx_vpclmul(A4, 1, 4, 0, 5, 0), 1, 0, 0, 5, 17), 1, 6, 1, 5, 0),
        1,
        1,
        1,
        5,
        17
    ),
    A6 = xa_asm(A5, vpxor_yyy(2, 2, 4), vpxor_yyy(2, 2, 0), vpxor_yyy(3, 3, 6), vpxor_yyy(3, 3, 1)),
    A7 = xa_crcx_load_ymm_bcast(A6, 5, 6, 5239383610, 3125789326),
    A8 = xa_asm(
        xa_crcx_vpclmul(xa_crcx_vpclmul(A7, 1, 4, 2, 5, 0), 1, 2, 2, 5, 17),
        vpxor_yyy(3, 3, 4),
        vpxor_yyy(3, 3, 2),
        label(".Lrt_crc32c_vp_32"),
        cmp_ri(2, 32),
        jcc("b", ".Lrt_crc32c_vp_16")
    ),
    A9 = xa_asm(
        xa_crcx_vpxor_ym(
            xa_asm(xa_crcx_vpclmul(xa_crcx_vpclmul(A8, 1, 4, 3, 5, 0), 1, 3, 3, 5, 17), vpxor_yyy(3, 3, 4)),
            3,
            3,
            6,
            0
        ),
        add_ri(6, 32),
        sub_ri(2, 32),
        jmp(".Lrt_crc32c_vp_32"),
        label(".Lrt_crc32c_vp_16")
    ),
    A10 = xa_r4x_vex(A9, 3, 0, 1, 0, 57, 3, 0, 1),
    A11 = xa_r4x_vex(
        xa_r4x_vmovq_xr(
            xa_asm(xa_r4x_vmovq_xr(xa_asm(A10, mov_ri(9, 4060876286)), 6, 9), mov_ri(9, 5583670230)),
            7,
            9
        ),
        1,
        0,
        0,
        6,
        108,
        6,
        7,
        -1
    ),
    A12 = xa_crcx_vpclmul(xa_crcx_vpclmul(A11, 0, 4, 3, 6, 0), 0, 3, 3, 6, 17),
    A13 = xa_asm(
        xa_r4x_vex(xa_r4x_vex(A12, 1, 0, 0, 3, 239, 3, 4, -1), 1, 0, 0, 3, 239, 3, 0, -1),
        vzeroupper(),
        jmp(".Lrt_crc32c_hw_fin16"),
        label(".Lrt_crc32c_hw_chk_sse"),
        test_ri(10, 2),
        jcc("e", ".Lrt_crc32c_hw_1w"),
        movdqu_xm(0, 6, 0),
        movdqu_xm(1, 6, 16),
        movdqu_xm(2, 6, 32),
        movdqu_xm(3, 6, 48),
        movq_xr(4, 0),
        pxor_xx(0, 4),
        add_ri(6, 64),
        sub_ri(2, 64),
        cmp_ri(2, 64),
        jcc("b", ".Lrt_crc32c_sse_f32")
    ),
    A14 = xa_asm(xa_crcx_load_xmm_q(A13, 5, 6, 1947135746, 2655706616), label(".Lrt_crc32c_sse_lp")),
    A15 = xa_crcx_sse_fold_mem(
        xa_crcx_sse_fold_mem(xa_crcx_sse_fold_mem(xa_crcx_sse_fold_mem(A14, 0, 5, 0), 1, 5, 16), 2, 5, 32),
        3,
        5,
        48
    ),
    A16 = xa_crcx_load_xmm_q(
        xa_asm(
            A15,
            add_ri(6, 64),
            sub_ri(2, 64),
            cmp_ri(2, 64),
            jcc("ae", ".Lrt_crc32c_sse_lp"),
            label(".Lrt_crc32c_sse_f32")
        ),
        5,
        7,
        5239383610,
        3125789326
    ),
    A17 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A16, movdqa_xx(4, 0)), 0, 5, 0), 4, 5, 17),
    A18 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A17, movdqa_xx(7, 1)), 1, 5, 0), 7, 5, 17),
    A19 = xa_crcx_load_xmm_q(
        xa_asm(A18, pxor_xx(2, 0), pxor_xx(2, 4), pxor_xx(3, 1), pxor_xx(3, 7)),
        6,
        7,
        4060876286,
        5583670230
    ),
    A20 = xa_crcx_pclmul(xa_crcx_pclmul(xa_asm(A19, movdqa_xx(4, 2)), 2, 6, 0), 4, 6, 17),
    A21 = xa_asm(A20, pxor_xx(3, 2), pxor_xx(3, 4), label(".Lrt_crc32c_hw_fin16"), movq_rx(10, 3)),
    A22 = xa_asm(xa_r4x_sse_imm(A21, 115, 3, 3, 8), movq_rx(11, 3), xor_rr(0, 0)),
    xa_r4x_raw(A22, [242, 73, 15, 56, 241, 194, 242, 73, 15, 56, 241, 195]).

%% Emit frameless `rt_crc32_ieee_hw(rdi=seed_u32, rsi=ptr, rdx=len, rcx=flags) -> rax=crc_u32` (`len >= 16`).
%% 16..47 B uses 16B PCLMULQDQ + pshufb tail; 48..63 B uses parallel 2-way fold; >= 64 B uses 4-way SSE64;
%% >= 128 B uses 256-bit AVX2 VPCLMULQDQ (128 B/iter + tree-fold + vzeroupper) when bit 4 of `flags` is set.
xa_x64_crc32_ieee_ir() ->
    A0 = xa_asm(
        nil,
        label("rt_crc32_ieee_hw"),
        mov_rr32(0, 7),
        mov_ri(8, 4294967295),
        xor_rr(0, 8),
        cmp_ri(2, 128),
        jcc("ae", 1),
        cmp_ri(2, 64),
        jcc("ae", 6),
        cmp_ri(2, 48),
        jcc("ae", 9),
        movdqu_xm(3, 6, 0),
        movq_xr(4, 0),
        pxor_xx(3, 4),
        add_ri(6, 16),
        sub_ri(2, 16)
    ),
    _Th1 = xa_crcx_load_xmm_q(A0, 6, 7, 6259578832, 3433693342),
    _Th2 = xa_crcx_tail_barrett_onto(_Th1),
    _Th3 = xa_crcx_sse48_onto(_Th2),
    _Th4 = xa_crcx_sse64_onto(_Th3),
    _Th5 = xa_crcx_vpclmul_onto(_Th4),
    lists:reverse(_Th5).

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

