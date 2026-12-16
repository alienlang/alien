% [Alien pure view (erlang) | 89 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_a64_r5_media_leaf_ir/2, xa_r5a_vp8l_port_body/0]).

%% Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
%% Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
% local
xa_r5a_ycc4_half(IsHi, A) ->
    Uop = case al_truthy(IsHi) of
        true -> 1863361536;
        false -> 789619712
    end,
    Nop = case al_truthy(IsHi) of
        true -> 1314998272;
        false -> 241256448
    end,
    _Th1 = A,
    _Th2 = al_cons(xa_r4a_r2(Uop, 16, 3), _Th1),
    _Th3 = al_cons(xa_r4a_r2(Uop, 17, 4), _Th2),
    _Th4 = al_cons(xa_r4a_r2(Uop, 18, 5), _Th3),
    _Th5 = xa_sba_s("v-mov 19 24;p0 19 16 20;p0 19 17 21;p0 19 18 22;r2 1328546816 19 19", _Th4),
    _Th6 = al_cons(xa_r4a_r2(Nop, 28, 19), _Th5),
    _Th7 = xa_sba_s("v-mov 19 25;p0 19 16 26;p0 19 17 27;p0 19 18 24;r2 1328546816 19 19", _Th6),
    _Th8 = al_cons(xa_r4a_r2(Nop, 29, 19), _Th7),
    _Th9 = xa_sba_s("v-mov 19 25;p0 19 16 24;p0 19 17 23;p0 19 18 31;r2 1328546816 19 19", _Th8),
    al_cons(xa_r4a_r2(Nop, 30, 19), _Th9).

%% Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b).
% local
xa_r5a_ycc_row8(IsHi, CrOff, A) ->
    Uop = case al_truthy(IsHi) of
        true -> 1862837248;
        false -> 789095424
    end,
    Qop = case al_truthy(IsHi) of
        true -> 1847666688;
        false -> 773924864
    end,
    _Th1_1 = xa_r5a_ycc4_half(
        true,
        xa_r5a_ycc4_half(
            nil,
            begin
                _Th1 = A,
                _Th2 = al_cons(xa_r4a_r2(Uop, 3, 0), _Th1),
                _Th3 = al_cons(xa_r4a_r2(Uop, 4, 1), _Th2),
                al_cons(xa_r4a_r2(Uop, 5, 2), _Th3)
            end
        )
    ),
    _Th2_1 = al_cons(xa_r4a_r2(Qop, 6, 28), _Th1_1),
    _Th3_1 = al_cons(xa_r4a_r2(Qop, 7, 29), _Th2_1),
    _Th4 = xa_sba_s("q2 3 30", _Th3_1),
    al_cons([
    'str-d',
    3,
    31,
    case al_truthy(IsHi) of
        true -> (CrOff + 8);
        false -> CrOff
    end
], _Th4).

%% Hoist BT.601 RGB->YCbCr constants into v20..v27, v31.
% local
xa_r5a_hoist_rgb_ycc(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_dup_s4_full(20, 19595, _Th1),
    _Th3 = xa_r5a_dup_s4_full(21, 38470, _Th2),
    _Th4 = xa_r5a_dup_s4_full(22, 7471, _Th3),
    _Th5 = xa_r5a_dup_s4_full(23, -27439, _Th4),
    _Th6 = xa_r5a_dup_s4_full(24, 32768, _Th5),
    _Th7 = xa_r5a_dup_s4_full(25, 8421375, _Th6),
    _Th8 = xa_r5a_dup_s4_full(26, -11059, _Th7),
    _Th9 = xa_r5a_dup_s4_full(27, -21709, _Th8),
    xa_r5a_dup_s4_full(31, -5329, _Th9).

%% Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
%% flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
%% Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
% local
xa_r5a_color_row_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "ci 0 9;bc eq .Lq2G;ci 0 11;bc eq .Lq2H;ci 0 10;bc ne .Lq2;ci 5 13;bc eq .Lq2I;ci 5 3;bc eq .Lq2J;ci 5 4;bc ne .Lq11;l .Lq2J;ai 8 4 1;ub 8 8 1 63;ci 8 10;bc lo .Lq2;ci 4 20;bc lo .Lq2;si 6 8 2;ub 6 6 3 63;ub 6 6 60 59;si 7 4 4;ub 7 7 4 63;ub 7 7 60 59;cr 7 6;bc hs .Lq2K;mr 6 7;l .Lq2K;cz 6 .Lq2;ar 9 3 8;ar 10 9 8;ar 11 10 8;ai 2 2 2;mr 12 6;ci 5 3;bc eq .Lq2L;ai 1 1 8;b .Lq2M;l .Lq2L;ai 1 1 6;l .Lq2M",
        _Th1
    ),
    _Th3 = xa_r5a_hoist_jpeg_ycc(_Th2),
    _Th4 = xa_sba_s(
        "mz 14 3 0;q8 26 14;q3 25 14;movn 14 2039 0;q3 27 14;movn 13 0 0;q3 24 13;mz 14 255 0;q8 19 14;l .Lq2N",
        _Th3
    ),
    _Th5 = xa_r5a_fancy_ch(3, 9, 4, 5, true, _Th4),
    _Th6 = xa_r5a_fancy_ch(10, 11, 6, 7, true, _Th5),
    _Th7 = xa_sba_s("q7 0 2;q5 1 0;q1 0 0", _Th6),
    _Th8 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th7),
    _Th9 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", _Th8),
    _Th10 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th9),
    _Th11 = xa_sba_s(
        "q6 16 28;q6 17 29;q6 18 30;ci 5 4;bc eq .Lq2O;ru 1285505072;b .Lq2P;l .Lq2O;ru 1285488688;l .Lq2P;si 12 12 16;nz 12 .Lq2N;mr 0 6;b .Lq9;l .Lq2G;ci 5 3;bc eq .Lq2Q;ci 5 4;bc ne .Lq2;l .Lq2Q;ub 6 4 4 63;ub 6 6 60 59;cz 6 .Lq2;ar 9 3 4;mr 12 6",
        _Th10
    ),
    _Th12 = xa_r5a_hoist_jpeg_ycc(_Th11),
    _Th13 = xa_sba_s(
        "mz 14 128 0;q3 26 14;mz 14 255 0;q8 19 14;l .Lq2R;q7 0 2;q5 1 0;q1 0 0;q7 4 3;q5 5 4;q1 4 4;v-sub h8 4 4 26;v-sub h8 5 5 26;q7 6 9;q5 7 6;q1 6 6;v-sub h8 6 6 26;v-sub h8 7 7 26",
        _Th12
    ),
    _Th14 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th13),
    _Th15 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", _Th14),
    _Th16 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th15),
    xa_sba_s(
        "q6 16 28;q6 17 29;q6 18 30;ci 5 4;bc eq .Lq2S;ru 1285505072;b .Lq2T;l .Lq2S;ru 1285488688;l .Lq2T;si 12 12 16;nz 12 .Lq2R;mr 0 6;b .Lq9",
        _Th16
    ).

%% Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
%% Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
% local
xa_r5a_color_rgb420_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lq2H;ci 5 11;bc ne .Lq2;ub 17 4 4 63;ub 17 17 60 59;cz 17 .Lq2;si 31 31 64;ub 7 15 0 3;ub 8 15 4 27;ar 9 1 8;mul 10 7 8;sr 10 1 10;mul 11 7 8;sr 10 10 11;al 10 10 8 4;ub 11 8 1 63;mul 11 7 11;ar 10 10 11;al 11 10 8 2",
        _Th1
    ),
    _Th3 = xa_r5a_hoist_rgb_ycc(_Th2),
    _Th4 = xa_sba_s("mr 12 17;l .Lq2U;mr 6 2;ru 1279279296", _Th3),
    _Th5 = xa_r5a_ycc_row8(nil, 16, _Th4),
    _Th6 = xa_r5a_ycc_row8(true, 16, _Th5),
    _Th7 = xa_sba_s("sq 6 1 0;sq 7 31 0;mr 6 3;ru 1279279296", _Th6),
    _Th8 = xa_r5a_ycc_row8(nil, 48, _Th7),
    _Th9 = xa_r5a_ycc_row8(true, 48, _Th8),
    xa_sba_s(
        "sq 6 9 0;mz 14 1 0;movk 14 2 1;q9 19 14;lq 0 31 0;lq 1 31 16;lq 3 31 48;r2 1847601152 0 0;r2 1847601152 2 7;r3 1314948096 0 0 2;r3 1314948096 0 0 19;r2 252609536 0 0;str-d 0 10 0;r2 1847601152 1 1;r2 1847601152 3 3;r3 1314948096 1 1 3;r3 1314948096 1 1 19;r2 252609536 1 1;str-d 1 11 0;ai 1 1 16;ai 9 9 16;ai 2 2 48;ai 3 3 48;ai 10 10 8;ai 11 11 8;si 12 12 16;nz 12 .Lq2U;ai 31 31 64;mr 0 17;b .Lq9",
        _Th9
    ).

%% Helper: emit AArch64 block address & table setup for flt=16 modes 0..9 with fast `mode == 0` (4:2:0) branch.
%% Leaves x14=bs, x15=qzz, x10=htab_dc directly in registers (zero per-block [sp+648/656/664/752] spills!).
% local
xa_r5a_jdec_blk_addr(Acc) ->
    _Th1 = Acc,
    xa_sba_s(
        "l .Lq2W;lx 1 31 512;lx 7 31 616;lx 9 31 744;nz 9 .Lq6y;mz 14 8 0;ci 7 4;bc hs .Lq6z;al 6 19 26 4;ub 2 7 0 0;al 6 6 2 3;tbz 7 1 .Lqu;al 6 6 1 3;b .Lqu;l .Lq6z;al 6 19 26 3;al 6 6 1 4;ci 7 4;bc eq .Lq36;al 6 6 1 2;b .Lq36;l .Lq6y;ci 9 4;bc hs .Lq2X;ci 7 4;bc hs .Lq2Y;mz 10 4 0;sr 10 10 9;lv 0 26 10;ar 6 19 0;si 10 10 1;mz 14 1 0;lv 14 14 10;ub 2 7 0 0;lv 2 2 10;ar 6 6 2;ci 7 2;bc lo .Lqu;lv 2 1 10;ar 6 6 2;l .Lqu;sx 6 31 632;sx 1 31 640;sx 31 31 624;add-i12 15 21 4;mr 10 21;b .Lq2Z;l .Lq2X;ci 9 5;bc eq .Lq30;mz 10 3 0;ci 9 7;bc lo .Lq31;mz 10 9 0;sr 10 10 9;l .Lq31;mz 14 1 0;lv 14 14 10;lv 0 26 10;ar 6 19 0;cz 7 .Lqu;lv 2 1 10;ar 6 6 2;ci 7 1;bc eq .Lq32;ar 6 6 1;l .Lq32;ar 1 1 1;ai 7 7 3;b .Lqv;l .Lq30;mz 14 8 0;ci 7 2;bc hs .Lq33;al 6 19 26 4;al 6 6 7 3;b .Lqu;l .Lq33;al 6 19 26 3;al 6 6 1 3;ci 7 2;bc eq .Lq34;al 6 6 1 2;l .Lq34;ub 1 1 1 63;ai 7 7 2;b .Lqv;l .Lq2Y;mz 10 4 0;sr 10 10 9;lv 0 26 10;ar 6 19 0;lv 2 1 10;ar 6 6 2;ci 7 4;bc eq .Lq37;ar 6 6 1;l .Lq37;mz 14 1 0;lv 14 14 10;ar 1 1 1;b .Lqv;l .Lq36;ub 1 1 1 63;l .Lqv;sx 6 31 632;sx 1 31 640;si 7 7 3;sx 7 31 624;add-i12 15 21 4;ai 15 15 256;add-i12 10 21 2;l .Lq2Z",
        _Th1
    ).

%% In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3).
% local
xa_r5a_trn4x4(Acc, A, B, C, D, T0, T1, T2, T3) ->
    _Th1 = Acc,
    _Th2 = al_cons(xa_r4a_r3(1317021696, T0, A, B), _Th1),
    _Th3 = al_cons(xa_r4a_r3(1317038080, T1, A, B), _Th2),
    _Th4 = al_cons(xa_r4a_r3(1317021696, T2, C, D), _Th3),
    _Th5 = al_cons(xa_r4a_r3(1317038080, T3, C, D), _Th4),
    _Th6 = al_cons(xa_r4a_r3(1321216000, A, T0, T2), _Th5),
    _Th7 = al_cons(xa_r4a_r3(1321216000, B, T1, T3), _Th6),
    _Th8 = al_cons(xa_r4a_r3(1321232384, C, T0, T2), _Th7),
    al_cons(xa_r4a_r3(1321232384, D, T1, T3), _Th8).

%% Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96].
% local
xa_r5a_trn_quad(Acc, Src, Dst) ->
    _Th1_1 = xa_r5a_trn4x4(
        begin
            _Th1 = Acc,
            _Th2 = al_cons(['ldr-q', 0, 31, Src], _Th1),
            _Th3 = al_cons(['ldr-q', 1, 31, (Src + 32)], _Th2),
            _Th4 = al_cons(['ldr-q', 2, 31, (Src + 64)], _Th3),
            al_cons(['ldr-q', 3, 31, (Src + 96)], _Th4)
        end,
        0,
        1,
        2,
        3,
        4,
        5,
        6,
        7
    ),
    _Th2_1 = al_cons(['str-q', 0, 31, Dst], _Th1_1),
    _Th3_1 = al_cons(['str-q', 1, 31, (Dst + 32)], _Th2_1),
    _Th4_1 = al_cons(['str-q', 2, 31, (Dst + 64)], _Th3_1),
    al_cons(['str-q', 3, 31, (Dst + 96)], _Th4_1).

%% Encode ARMv8 unaligned 128-bit load `ldur qVt, [xRn, #imm9]` (-256 <= imm9 <= 255).
% local
xa_r5a_ldur_q(Vt, Rn, Imm9, Acc) ->
    al_cons(['raw-u32', (1019215872 bor (al_wrap(((Imm9 band 511) bsl 12)) bor (al_wrap((Rn bsl 5)) bor Vt)))], Acc).

%% Hoist 32-bit SWAR 0xFF constants into x12 (0x01010101) and x13 (0x80808080).
% local
xa_r5a_hoist_swar_ff(Acc) ->
    xa_sba_s("mz 12 257 0;movk 12 257 1;mz 13 32896 0;movk 13 32896 1", Acc).

%% Hoist 64-bit SWAR 0xFF constants into x12 (0x0101010101010101) and x13 (0x8080808080808080) for 48-bit baseline refill.
% local
xa_r5a_hoist_swar_ff64(Acc) ->
    xa_sba_s(
        "mz 12 257 0;movk 12 257 1;movk 12 257 2;movk 12 257 3;mz 13 32896 0;movk 13 32896 1;movk 13 32896 2;movk 13 32896 3",
        Acc
    ).

%% Save or restore callee-saved NEON d8..d15 at [sp+off .. off+56] (`op` = 'str-d or 'ldr-d).
% local
xa_r5a_ldst_d8(Op, Off, K, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false -> xa_r5a_ldst_d8(Op, Off, (K + 1), al_cons([Op, (8 + K), 31, (Off + (K * 8))], Acc))
    end.

%% Hoist all 11 IJG 8x8 FDCT .4s constants into v8..v15, v29..v31 ONCE per call (used by fdct8x8 and jenc).
% local
xa_r5a_idct8_load_k(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_dup_s4(8, 4433, _Th1),
    _Th3 = xa_r5a_dup_s4(9, -10704, _Th2),
    _Th4 = xa_r5a_dup_s4(10, 10703, _Th3),
    _Th5 = xa_r5a_dup_s4(11, -11363, _Th4),
    _Th6 = xa_r5a_dup_s4(12, 9633, _Th5),
    _Th7 = xa_r5a_dup_s4(13, -6436, _Th6),
    _Th8 = xa_r5a_dup_s4(14, 2260, _Th7),
    _Th9 = xa_r5a_dup_s4(15, 2261, _Th8),
    _Th10 = xa_r5a_dup_s4(29, -11362, _Th9),
    _Th11 = xa_r5a_dup_s4(30, 6437, _Th10),
    xa_r5a_dup_s4(31, -2259, _Th11).

%% Pack all 11 signed 16-bit IJG 8x8 IDCT constants into just TWO NEON regs v8.8h and v9.8h (uses [sp+0..31] scratch).
% local
xa_r5a_idct8_load_h8(Acc) ->
    xa_sba_s(
        "mz 14 4433 0;movk 14 54832 1;movk 14 10703 2;movk 14 54173 3;sx 14 31 0;mz 14 9633 0;movk 14 59100 1;movk 14 2260 2;movk 14 2261 3;sx 14 31 8;mz 14 54174 0;movk 14 6437 1;movk 14 63277 2;sx 14 31 16;sx 31 31 24;lq 8 31 0;lq 9 31 16",
        Acc
    ).

%% Encode indexed widening multiply/acc `Vd.4s, Vn.4h/8h, Vm.h[idx]` (vm in 0..15; base = smull/smlal/smlsl lo/hi).
% local
xa_r5a_me(Base, Vd, Vn, Vm, Idx, Acc) ->
    al_cons([
    'raw-u32',
    (Base bor (al_wrap((((Idx bsr 1) band 1) bsl 21)) bor (al_wrap(((Idx band 1) bsl 20)) bor (al_wrap((Vm bsl 16)) bor (al_wrap(((Idx bsr 2) bsl 11)) bor (al_wrap((Vn bsl 5)) bor Vd))))))
], Acc).

%% Emit 8 butterfly + narrow (`rshrn #11` in Pass 1 or `shrn #16` in Pass 2) ops from (v22..v25, v26..v29) -> v10..v17.
% local
xa_r5a_idct8_bf_nar(Nop, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("a 30 22 29", _Th1),
    _Th3 = al_cons(xa_r4a_r2(Nop, 10, 30), _Th2),
    _Th4 = xa_sba_s("s 30 22 29", _Th3),
    _Th5 = al_cons(xa_r4a_r2(Nop, 17, 30), _Th4),
    _Th6 = xa_sba_s("a 30 24 28", _Th5),
    _Th7 = al_cons(xa_r4a_r2(Nop, 11, 30), _Th6),
    _Th8 = xa_sba_s("s 30 24 28", _Th7),
    _Th9 = al_cons(xa_r4a_r2(Nop, 16, 30), _Th8),
    _Th10 = xa_sba_s("a 30 25 27", _Th9),
    _Th11 = al_cons(xa_r4a_r2(Nop, 12, 30), _Th10),
    _Th12 = xa_sba_s("s 30 25 27", _Th11),
    _Th13 = al_cons(xa_r4a_r2(Nop, 15, 30), _Th12),
    _Th14 = xa_sba_s("a 30 23 26", _Th13),
    _Th15 = al_cons(xa_r4a_r2(Nop, 13, 30), _Th14),
    _Th16 = xa_sba_s("s 30 23 26", _Th15),
    al_cons(xa_r4a_r2(Nop, 14, 30), _Th16).

%% Emit one 4-col half (hi? = nil -> lo4, t -> hi4) of full 8x8 `smull/smlal` IDCT from v0..v7 -> v10..v17.
% local
xa_r5a_idct8_full_half(HiP, P2P, Acc) ->
    Mu = case al_truthy(HiP) of
        true -> 1329635328;
        false -> 255893504
    end,
    Ma = case al_truthy(HiP) of
        true -> 1329602560;
        false -> 255860736
    end,
    Ms = case al_truthy(HiP) of
        true -> 1329618944;
        false -> 255877120
    end,
    Sa = case al_truthy(HiP) of
        true -> 1314914304;
        false -> 241172480
    end,
    Ss = case al_truthy(HiP) of
        true -> 1314922496;
        false -> 241180672
    end,
    Nop = case al_truthy(P2P) of
        true ->
            case al_truthy(HiP) of
                true -> 1326482432;
                false -> 252740608
            end;
        false ->
            case al_truthy(HiP) of
                true -> 1326812160;
                false -> 253070336
            end
    end,
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons(xa_r4a_r3(Sa, 18, 0, 4), _Th1),
        _Th3 = xa_sba_s("r2 1328370688 18 18", _Th2),
        _Th4 = al_cons(xa_r4a_r3(Ss, 19, 0, 4), _Th3),
        _Th5 = xa_sba_s("r2 1328370688 19 19", _Th4),
        _Th6 = xa_r5a_me(Mu, 20, 2, 8, 0, _Th5),
        _Th7 = xa_r5a_me(Ma, 20, 6, 8, 1, _Th6),
        _Th8 = xa_r5a_me(Mu, 21, 6, 8, 0, _Th7),
        _Th9 = xa_r5a_me(Ma, 21, 2, 8, 2, _Th8),
        xa_sba_s("a 22 18 21;s 23 18 21;a 24 19 20;s 25 19 20", _Th9)
    end,
    A1 = case al_truthy(P2P) of
        true -> xa_sba_s("a 22 22 31;a 23 23 31;a 24 24 31;a 25 25 31", A0);
        false -> A0
    end,
    _Th1_1 = A1,
    _Th2_1 = xa_r5a_me(Mu, 26, 7, 8, 3, _Th1_1),
    _Th3_1 = xa_r5a_me(Ma, 26, 5, 8, 4, _Th2_1),
    _Th4_1 = xa_r5a_me(Ma, 26, 3, 8, 5, _Th3_1),
    _Th5_1 = xa_r5a_me(Ma, 26, 1, 8, 6, _Th4_1),
    _Th6_1 = xa_r5a_me(Mu, 27, 7, 8, 4, _Th5_1),
    _Th7_1 = xa_r5a_me(Ma, 27, 5, 8, 7, _Th6_1),
    _Th8_1 = xa_r5a_me(Ma, 27, 3, 9, 0, _Th7_1),
    _Th9_1 = xa_r5a_me(Ma, 27, 1, 9, 1, _Th8_1),
    _Th10 = xa_r5a_me(Mu, 28, 7, 8, 5, _Th9_1),
    _Th11 = xa_r5a_me(Ma, 28, 5, 9, 0, _Th10),
    _Th12 = xa_r5a_me(Ma, 28, 3, 9, 2, _Th11),
    _Th13 = xa_r5a_me(Ma, 28, 1, 8, 4, _Th12),
    _Th14 = xa_r5a_me(Mu, 29, 7, 8, 6, _Th13),
    _Th15 = xa_r5a_me(Ma, 29, 5, 9, 1, _Th14),
    _Th16 = xa_r5a_me(Ma, 29, 3, 8, 4, _Th15),
    _Th17 = xa_r5a_me(Ms, 29, 1, 8, 3, _Th16),
    xa_r5a_idct8_bf_nar(Nop, _Th17).

%% Emit one 4-col half of 4x4-sparse (`r4..r7 == 0`) 8x8 `smull/smlal` IDCT from v0..v3 -> v10..v17.
% local
xa_r5a_idct8_sp4_half(HiP, P2P, Acc) ->
    Mu = case al_truthy(HiP) of
        true -> 1329635328;
        false -> 255893504
    end,
    Ma = case al_truthy(HiP) of
        true -> 1329602560;
        false -> 255860736
    end,
    Ms = case al_truthy(HiP) of
        true -> 1329618944;
        false -> 255877120
    end,
    Sx = case al_truthy(HiP) of
        true -> 1326490624;
        false -> 252748800
    end,
    Nop = case al_truthy(P2P) of
        true ->
            case al_truthy(HiP) of
                true -> 1326482432;
                false -> 252740608
            end;
        false ->
            case al_truthy(HiP) of
                true -> 1326812160;
                false -> 253070336
            end
    end,
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons(xa_r4a_r2(Sx, 18, 0), _Th1),
        _Th3 = xa_sba_s("r2 1328370688 18 18", _Th2),
        _Th4 = xa_r5a_me(Mu, 20, 2, 8, 0, _Th3),
        _Th5 = xa_r5a_me(Mu, 21, 2, 8, 2, _Th4),
        xa_sba_s("a 22 18 21;s 23 18 21;a 24 18 20;s 25 18 20", _Th5)
    end,
    A1 = case al_truthy(P2P) of
        true -> xa_sba_s("a 22 22 31;a 23 23 31;a 24 24 31;a 25 25 31", A0);
        false -> A0
    end,
    _Th1_1 = A1,
    _Th2_1 = xa_r5a_me(Mu, 26, 3, 8, 5, _Th1_1),
    _Th3_1 = xa_r5a_me(Ma, 26, 1, 8, 6, _Th2_1),
    _Th4_1 = xa_r5a_me(Mu, 27, 3, 9, 0, _Th3_1),
    _Th5_1 = xa_r5a_me(Ma, 27, 1, 9, 1, _Th4_1),
    _Th6 = xa_r5a_me(Mu, 28, 3, 9, 2, _Th5_1),
    _Th7 = xa_r5a_me(Ma, 28, 1, 8, 4, _Th6),
    _Th8 = xa_r5a_me(Mu, 29, 3, 8, 4, _Th7),
    _Th9 = xa_r5a_me(Ms, 29, 1, 8, 3, _Th8),
    xa_r5a_idct8_bf_nar(Nop, _Th9).

%% Emit in-register 8x4 -> 4x8 i16 transpose (v10..v17 low 4h -> v0..v3 full 8h; 20 ops, zero stack!).
% local
xa_r5a_trn8x4_i16(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "r3 239085568 18 10 11;r3 239101952 19 10 11;r3 239085568 20 12 13;r3 239101952 21 12 13",
        _Th1
    ),
    _Th3 = xa_sba_s(
        "r3 239085568 22 14 15;r3 239101952 23 14 15;r3 239085568 24 16 17;r3 239101952 25 16 17",
        _Th2
    ),
    _Th4 = xa_sba_s(
        "r3 243279872 26 18 20;r3 243279872 27 22 24;r3 243279872 28 19 21;r3 243279872 29 23 25",
        _Th3
    ),
    _Th5 = xa_sba_s(
        "r3 243296256 4 18 20;r3 243296256 5 22 24;r3 243296256 6 19 21;r3 243296256 7 23 25",
        _Th4
    ),
    xa_sba_s(
        "r3 1321216000 0 26 27;r3 1321216000 1 28 29;r3 1321216000 2 4 5;r3 1321216000 3 6 7",
        _Th5
    ).

%% Emit 8 rows of `sqshrun.8b v[r], v[r], #2; str d[r], [x0]` + stride advance `x0 += x1`.
% local
xa_r5a_idct8_st8_rows(R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            A0 = begin
                _Th1 = Acc,
                _Th2 = al_cons(xa_r4a_r2(789480448, R, R), _Th1),
                al_cons(['str-d', R, 0, 0], _Th2)
            end,
            xa_r5a_idct8_st8_rows(
                (R + 1),
                case (R < 7) of
                    true -> xa_sba_s("ar 0 0 1", A0);
                    false -> A0
                end
            )
    end.

%% Emit 8 loads of 16-bit halfwords from `[x2 + step*r]` into lane 0 of `v0..v7` (step = 16 for col0, 2 for row0).
% local
xa_r5a_ldh8_x2(Step, R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5a_ldh8_x2(
                Step,
                (R + 1),
                al_cons(['raw-u32', (2101346368 bor (al_wrap((((R * Step) bsr 1) bsl 10)) bor R))], Acc)
            )
    end.

%% Emit 8 rows of `dup v1.8b, v0.b[r]; str d1, [x0]` (+ `x0 += x1`) for col0-only blocks.
% local
xa_r5a_st8_col0(R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            A0 = begin
                _Th1 = Acc,
                _Th2 = al_cons(['raw-u32', (234882049 bor al_wrap(((al_wrap((R bsl 1)) bor 1) bsl 16)))], _Th1),
                al_cons(['str-d', 1, 0, 0], _Th2)
            end,
            xa_r5a_st8_col0(
                (R + 1),
                case (R < 7) of
                    true -> xa_sba_s("ar 0 0 1", A0);
                    false -> A0
                end
            )
    end.

%% Emit 8 identical row stores `str d0, [x0]` (+ `x0 += x1`) for row0-only blocks.
% local
xa_r5a_st8_row0(R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            A0 = al_cons(['str-d', 0, 0, 0], Acc),
            xa_r5a_st8_row0(
                (R + 1),
                case (R < 7) of
                    true -> xa_sba_s("ar 0 0 1", A0);
                    false -> A0
                end
            )
    end.

%% Pack lane 0 of `v10..v17` into `v0.8h` in 7 NEON transpose instructions.
% local
xa_r5a_pack_l0_h8(Acc) ->
    xa_sba_s(
        "r3 239085568 18 10 11;r3 239085568 19 12 13;r3 239085568 20 14 15;r3 239085568 21 16 17;r3 243279872 18 18 19;r3 243279872 20 20 21;r3 1321216000 0 18 20",
        Acc
    ).

%% Emit zero-stack in-register NEON 8x8 IDCT family: `.Lqw` (full), `.Lqw_t4` (top-4 rows), `.Lqw4` (4x4),
%% `.Lqw_l4` (left-4 cols), `.Lqw_c0` (col 0 only), `.Lqw_r0` (row 0 only), sharing `.Lqw_p2`/`.Lqw4_p2`/`.Lqw_fin`!
% local
xa_r5a_idct8_inreg_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lqw", _Th1),
    _Th3 = xa_r5a_ldq8(0, 2, 0, 0, _Th2),
    _Th4 = xa_r5a_idct8_full_half(nil, nil, _Th3),
    _Th5 = xa_r5a_idct8_full_half(true, nil, _Th4),
    _Th6 = xa_sba_s("l .Lqw_p2", _Th5),
    _Th7 = xa_r5a_trn8x8_i16(10, 0, _Th6),
    _Th8 = xa_sba_s("mz 14 514 1;q9 31 14", _Th7),
    _Th9 = xa_r5a_idct8_full_half(nil, true, _Th8),
    _Th10 = xa_r5a_idct8_full_half(true, true, _Th9),
    _Th11 = xa_sba_s("l .Lqw_fin", _Th10),
    _Th12 = xa_r5a_trn8x8_i16(10, 0, _Th11),
    _Th13 = xa_r5a_idct8_st8_rows(0, _Th12),
    _Th14 = xa_sba_s("ret;l .Lqw_t4;lq 0 2 0;lq 1 2 16;lq 2 2 32;lq 3 2 48", _Th13),
    _Th15 = xa_r5a_idct8_sp4_half(nil, nil, _Th14),
    _Th16 = xa_r5a_idct8_sp4_half(true, nil, _Th15),
    _Th17 = xa_sba_s("b .Lqw_p2;l .Lqw4;ldr-d 0 2 0;ldr-d 1 2 16;ldr-d 2 2 32;ldr-d 3 2 48", _Th16),
    _Th18 = xa_r5a_idct8_sp4_half(nil, nil, _Th17),
    _Th19 = xa_sba_s("l .Lqw4_p2", _Th18),
    _Th20 = xa_r5a_trn8x4_i16(_Th19),
    _Th21 = xa_sba_s("mz 14 514 1;q9 31 14", _Th20),
    _Th22 = xa_r5a_idct8_sp4_half(nil, true, _Th21),
    _Th23 = xa_r5a_idct8_sp4_half(true, true, _Th22),
    _Th24 = xa_sba_s(
        "b .Lqw_fin;l .Lqw_l4;ldr-d 0 2 0;ldr-d 1 2 16;ldr-d 2 2 32;ldr-d 3 2 48;ldr-d 4 2 64;ldr-d 5 2 80;ldr-d 6 2 96;ldr-d 7 2 112",
        _Th23
    ),
    _Th25 = xa_r5a_idct8_full_half(nil, nil, _Th24),
    _Th26 = xa_sba_s("b .Lqw4_p2;l .Lqw_c0", _Th25),
    _Th27 = xa_r5a_ldh8_x2(16, 0, _Th26),
    _Th28 = xa_r5a_idct8_full_half(nil, nil, _Th27),
    _Th29 = xa_r5a_pack_l0_h8(_Th28),
    _Th30 = xa_sba_s(
        "qb 1 0;qc 2 0;r2 253463552 0 1;r2 1327205376 0 2;mz 14 128 0;q3 1 14;v-add h8 0 0 1;q2 0 0",
        _Th29
    ),
    _Th31 = xa_r5a_st8_col0(0, _Th30),
    _Th32 = xa_sba_s("ret;l .Lqw_r0", _Th31),
    _Th33 = xa_r5a_ldh8_x2(2, 0, _Th32),
    _Th34 = xa_sba_s("mz 14 32768 0;movk 14 128 1;q9 31 14", _Th33),
    _Th35 = xa_r5a_idct8_full_half(nil, true, _Th34),
    _Th36 = xa_r5a_pack_l0_h8(_Th35),
    _Th37 = xa_sba_s("q2 0 0", _Th36),
    _Th38 = xa_r5a_st8_row0(0, _Th37),
    xa_sba_s("ret", _Th38).

%% Stage 1 of 8x8 i16 transpose: 4 pairs of trn1/trn2 .8h.
% local
xa_r5a_trn8_s1(S, D, K, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false ->
            xa_r5a_trn8_s1(
                S,
                D,
                (K + 2),
                [xa_r4a_r3(1312843776, ((D + K) + 1), (S + K), ((S + K) + 1)) | al_cons(xa_r4a_r3(1312827392, (D + K), (S + K), ((S + K) + 1)), Acc)]
            )
    end.

%% Stage 2 of 8x8 i16 transpose: 2 quads of trn1/trn2 .4s.
% local
xa_r5a_trn8_s2(S, D, K, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false ->
            xa_r5a_trn8_s2(
                S,
                D,
                (K + 4),
                begin
                    _Th1 = Acc,
                    _Th2 = al_cons(xa_r4a_r3(1317021696, (D + K), (S + K), ((S + K) + 2)), _Th1),
                    _Th3 = al_cons(xa_r4a_r3(1317021696, ((D + K) + 1), ((S + K) + 1), ((S + K) + 3)), _Th2),
                    _Th4 = al_cons(xa_r4a_r3(1317038080, ((D + K) + 2), (S + K), ((S + K) + 2)), _Th3),
                    al_cons(xa_r4a_r3(1317038080, ((D + K) + 3), ((S + K) + 1), ((S + K) + 3)), _Th4)
                end
            )
    end.

%% Stage 3 of 8x8 i16 transpose: 4 pairs of trn1/trn2 .2d.
% local
xa_r5a_trn8_s3(S, D, K, Acc) ->
    case (K >= 4) of
        true -> Acc;
        false ->
            xa_r5a_trn8_s3(
                S,
                D,
                (K + 1),
                [xa_r4a_r3(1321232384, ((D + K) + 4), (S + K), ((S + K) + 4)) | al_cons(xa_r4a_r3(1321216000, (D + K), (S + K), ((S + K) + 4)), Acc)]
            )
    end.

%% Emit in-register 8x8 i16 NEON transpose from v[src..src+7] -> v[dst..dst+7] (24 ops, zero extra regs!).
% local
xa_r5a_trn8x8_i16(Src, Dst, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_trn8_s1(Src, Dst, 0, _Th1),
    _Th3 = xa_r5a_trn8_s2(Dst, Src, 0, _Th2),
    xa_r5a_trn8_s3(Src, Dst, 0, _Th3).

%% Emit shared byte-by-byte slow JPEG bitbuffer refill subroutine `.Lqm` (x2=send_ptr, x22=src, x24=bb, x25=bc).
% local
xa_r5a_jdec_slow_refill_onto(Acc) ->
    xa_sba_s(
        "l .Lqm;ci 25 52;bc hi .Lq06;cr 22 2;bc hs .Lq06;lb 0 22 0;ai 22 22 1;ci 0 255;bc ne .Lq38;cr 22 2;bc hs .Lq07;lb 6 22 0;nz 6 .Lq07;ai 22 22 1;l .Lq38;mz 1 56 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 8;b .Lqm;l .Lq07;si 22 22 1;l .Lq06;ret",
        Acc
    ).

%% Emit one unaligned diagonal pair load + ext for 15-diagonal NEON inverse zigzag.
% local
xa_r5a_izz_pair(Base, Dst, Lo, Hi, Imm, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_ldur_q(0, 31, (Base + Lo), _Th1),
    _Th3 = xa_r5a_ldur_q(1, 31, (Base + Hi), _Th2),
    al_cons(['v-ext', Dst, 0, 1, Imm], _Th3).

%% Cyclic left-rotate transposed rows v[r] by 2*r bytes and store to [sp+out+16*r] (r=1..7).
% local
xa_r5a_izz_rot_st(Out, R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5a_izz_rot_st(
                Out,
                (R + 1),
                [['str-q', R, 31, (Out + (R * 16))] | al_cons(['v-ext', R, R, R, (R * 2)], Acc)]
            )
    end.

%% Emit 15-diagonal in-register NEON 8x8 i16 inverse zigzag from [sp+base..base+127] -> [sp+out..out+127] (preserves v8..v15,v29..v31!).
% local
xa_r5a_izz16_load(Base, Out, Acc) ->
    A1 = begin
        _Th1 = Acc,
        _Th2 = xa_r5a_izz_pair(Base, 16, 70, 0, 2, _Th1),
        _Th3 = xa_r5a_izz_pair(Base, 17, -10, 86, 12, _Th2),
        _Th4 = xa_r5a_izz_pair(Base, 18, 92, 6, 6, _Th3),
        _Th5 = xa_r5a_izz_pair(Base, 19, 4, 108, 8, _Th4),
        _Th6 = xa_r5a_izz_pair(Base, 20, 106, 20, 10, _Th5),
        _Th7 = xa_r5a_izz_pair(Base, 21, 26, 122, 4, _Th6),
        _Th8 = xa_r5a_izz_pair(Base, 22, 112, 42, 14, _Th7),
        _Th9 = xa_r5a_ldur_q(23, 31, (Base + 56), _Th8),
        _Th10 = xa_sba_s(
            "r2 1314916352 16 16;v-ext 16 16 16 8;r2 1314916352 18 18;v-ext 18 18 18 8;r2 1314916352 20 20;v-ext 20 20 20 8;r2 1314916352 22 22;v-ext 22 22 22 8",
            _Th9
        ),
        _Th11 = xa_r5a_trn8x8_i16(16, 0, _Th10),
        al_cons(['str-q', 0, 31, Out], _Th11)
    end,
    xa_r5a_izz_rot_st(Out, 1, A1).

%% Emit 8 consecutive ldr-q instructions loading v[v0..v0+7] from [rn + off + 16*k].
% local
xa_r5a_ldq8(V0, Rn, Off, K, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false -> xa_r5a_ldq8(V0, Rn, Off, (K + 1), al_cons(['ldr-q', (V0 + K), Rn, (Off + (K * 16))], Acc))
    end.

%% Emit 8 consecutive str-q storing v[v0..v0+7] to [rn + off + 16*k].
% local
xa_r5a_stq8(V0, Rn, Off, K, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false -> xa_r5a_stq8(V0, Rn, Off, (K + 1), al_cons(['str-q', (V0 + K), Rn, (Off + (K * 16))], Acc))
    end.

%% Emit save or restore of callee-saved x19..x27 + x30 at [sp+off .. off+72] (`op` = 'str-x or 'ldr-x).
% local
xa_r5a_ldst_x19(Op, Off, K, Acc) ->
    case (K >= 9) of
        true -> al_cons([Op, 30, 31, (Off + 72)], Acc);
        false -> xa_r5a_ldst_x19(Op, Off, (K + 1), al_cons([Op, (19 + K), 31, (Off + (K * 8))], Acc))
    end.

%% Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
% local
xa_r5a_idct_st4(Acc) ->
    B0 = xa_r5a_trn4x4(
        begin
            _Th1 = Acc,
            xa_sba_s("lq 0 31 0;lq 1 31 32;lq 2 31 64;lq 3 31 96", _Th1)
        end,
        0,
        1,
        2,
        3,
        4,
        5,
        6,
        7
    ),
    R4 = fun(A, Vr) -> _Th1_1 = A,
        _Th2 = al_cons(['v-add', s4, Vr, Vr, 27], _Th1_1),
        _Th3 = al_cons(xa_r4a_r2(241256448, 20, Vr), _Th2),
        xa_sba_s("q2 20 20;ru 3170893844;ar 0 0 1", _Th3) end,
    R4(R4(R4(R4(B0, 0), 1), 2), 3).

%% Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
% local
xa_r5a_jenc_ld8x8_neon(Acc) ->
    Half = fun(A, Dst0, Dst4) -> A0 = begin
            _Th1 = A,
            xa_sba_s(
                "ldr-d 0 6 0;ar 6 6 8;ldr-d 1 6 0;ar 6 6 8;ldr-d 2 6 0;ar 6 6 8;ldr-d 3 6 0;ar 6 6 8;q1 0 0;q1 1 1;q1 2 2;q1 3 3;v-sub h8 0 0 26;v-sub h8 1 1 26;v-sub h8 2 2 26;v-sub h8 3 3 26;qc 16 0;qc 17 1;qc 18 2;qc 19 3;qb 0 0;qb 1 1;qb 2 2;qb 3 3",
                _Th1
            )
        end,
        A1 = xa_r5a_trn4x4(A0, 0, 1, 2, 3, 4, 5, 6, 7),
        A2 = xa_r5a_trn4x4(A1, 16, 17, 18, 19, 4, 5, 6, 7),
        _Th1_1 = A2,
        _Th2 = al_cons(['str-q', 0, 31, Dst0], _Th1_1),
        _Th3 = al_cons(['str-q', 1, 31, (Dst0 + 32)], _Th2),
        _Th4 = al_cons(['str-q', 2, 31, (Dst0 + 64)], _Th3),
        _Th5 = al_cons(['str-q', 3, 31, (Dst0 + 96)], _Th4),
        _Th6 = al_cons(['str-q', 16, 31, Dst4], _Th5),
        _Th7 = al_cons(['str-q', 17, 31, (Dst4 + 32)], _Th6),
        _Th8 = al_cons(['str-q', 18, 31, (Dst4 + 64)], _Th7),
        al_cons(['str-q', 19, 31, (Dst4 + 96)], _Th8) end,
    Half(Half(begin
    _Th1_2 = Acc,
    xa_sba_s("mz 10 128 0;q3 26 10", _Th1_2)
end, 256, 384), 272, 400).

%% Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
% local
xa_r5a_jdec_row_onto(Acc) ->
    A0 = xa_r5a_jdec_blk_addr(
        begin
            _Th1 = Acc,
            _Th2 = xa_sba_s(
                "l .Lq1f;si 31 31 832;sx 27 31 672;sx 19 31 680;sx 20 31 688;sx 21 31 696;sx 22 31 704;sx 23 31 712;sx 24 31 720;sx 25 31 728;sx 26 31 736;sx 30 31 760",
                _Th1
            ),
            _Th3 = xa_r5a_ldst_d8('str-d', 768, 0, _Th2),
            _Th4 = xa_sba_s(
                "mr 19 1;mr 20 2;mr 21 3;ub 0 15 0 3;sx 0 31 744;ub 0 15 4 27;sx 0 31 512;ub 0 15 28 51;sx 0 31 520;ar 8 19 4;sx 8 31 528;lx 22 8 0;ar 22 20 22;lx 24 8 8;lx 25 8 16;nz 25 .Lq39;mz 24 0 0;b .Lq3a;l .Lq39;neg-r 1 25;lv 24 24 1;l .Lq3a;lx 0 8 24;sx 0 31 592;lx 0 8 32;sx 0 31 600;lx 0 8 40;sx 0 31 608;lx 0 8 56;ar 0 20 0;sx 0 31 536;si 23 0 8;mz 26 0 0",
                _Th3
            ),
            _Th5 = xa_r5a_hoist_swar_ff64(_Th4),
            _Th6 = xa_r5a_idct8_load_h8(_Th5),
            xa_sba_s(
                "ai 8 31 256;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;l .Lq3b;lx 1 31 520;cr 26 1;bc hs .Lq3c;sx 22 31 544;sx 24 31 552;sx 25 31 560;lx 0 31 592;sx 0 31 568;lx 0 31 600;sx 0 31 576;lx 0 31 608;sx 0 31 584;mz 0 0 0;sx 0 31 616",
                _Th6
            )
        end
    ),
    A1 = xa_r5a_jdec_huff(A0),
    A2 = xa_sba_s(
        "nz 17 .Lq3d;ai 6 16 63;cz 6 .Lq6t;ldr-h 0 8 0;sb 0 0 0 15;sb 6 27 0 15;cr 0 6;bc ne .Lq3d;l .Lq6t;ai 0 27 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lq3e;mz 0 0 0;l .Lq3e;ci 0 255;bc le .Lq3f;mz 0 255 0;l .Lq3f;q8 0 0;lx 6 31 632;lx 1 31 640;mr 7 14;ci 7 1;bc ne .Lq3g;str-b 0 6 0;b .Lqd;l .Lq3g;ci 7 8;bc eq .Lq08;orr-r-lsl 0 0 0 8;ci 7 2;bc ne .Lq3h;str-h 0 6 0;ar 6 6 1;str-h 0 6 0;b .Lqd;l .Lq3h;orr-r-lsl 0 0 0 16;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;b .Lqd;l .Lq08;str-d 0 6 0;ar 6 6 1;si 7 7 1;nz 7 .Lq08;b .Lqd;l .Lq3d;ai 11 27 1024;ci 11 2047;bc hi .Lq1;ci 14 8;bc ne .Lq3i;lx 0 31 632;lx 1 31 640;mr 2 8;tst-bm 17 63 2;bc eq .Lq6u;tst-bm 17 60 2;bc eq .Lq6v;tbnz 17 3 .Lq6w;tbnz 17 6 .Lq6x;bl .Lqw4;v-movi0 0;ru 2902458624;ru 2902524160;b .Lqd;l .Lq6u;bl .Lqw_c0;b .Lq6z0;l .Lq6v;bl .Lqw_r0;v-movi0 0;sq 0 8 0;b .Lqd;l .Lq6x;bl .Lqw_l4;b .Lq6z1;l .Lq6w;tbnz 17 6 .Lq6h;bl .Lqw_t4;v-movi0 0;ru 2902458624;ru 2902524160;b .Lqd;l .Lq6h;bl .Lqw;l .Lq6z1;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;b .Lqd;l .Lq6z0;v-movi0 0;ru 2902458624;ru 2902524160;tbz 17 6 .Lqd;ru 2902589696;ru 2902655232;b .Lqd;l .Lq3i;sx 14 31 752;mz 6 7 0;l .Lq3j;al 11 8 6 4;lq 0 11 0;qb 1 0;qc 2 0;al 11 8 6 5;sq 1 11 0;sq 2 11 16;cz 6 .Lq3k;si 6 6 1;b .Lq3j;l .Lq3k;ci 14 2;bc eq .Lq3l",
        A1
    ),
    A3 = xa_r5a_idct2_pass_onto(
        xa_sba_s("b .Lq3m;l .Lq3l", xa_r5a_idct4_pass_onto(A2, ".Lq5P", 32, 2048, 12)),
        ".Lq5Q",
        32,
        4096,
        13
    ),
    A4 = xa_sba_s(
        "ci 14 2;bc eq .Lq3n",
        xa_r5a_trn_quad(xa_r5a_trn_quad(xa_sba_s("l .Lq3m;lx 14 31 752", A3), 0, 256), 16, 384)
    ),
    A5 = xa_r5a_idct2_pass_onto(
        xa_sba_s("b .Lq3o;l .Lq3n", xa_r5a_idct4_pass_onto(A4, ".Lq5R", 16, 262144, 19)),
        ".Lq5S",
        16,
        524288,
        20
    ),
    _Th1_2 = begin
        _Th1_1 = A5,
        _Th2_1 = xa_sba_s("l .Lq3o", _Th1_1),
        _Th3_1 = xa_r5a_dup_s4(27, 128, _Th2_1),
        xa_sba_s("lx 0 31 632;lx 1 31 640;lx 14 31 752;ci 14 2;bc eq .Lq3p", _Th3_1)
    end,
    _Th2_2 = xa_r5a_idct_st4(_Th1_2),
    _Th3_2 = xa_sba_s(
        "b .Lq6j;l .Lq3p;lq 0 31 0;lq 1 31 32;p4 2 0 1;p5 3 0 1;a 2 2 27;a 3 3 27;r2 241256448 20 2;r2 1314998272 20 3;q2 20 20;str-d 20 31 0;ldr-h 10 31 0;str-h 10 0 0;ar 0 0 1;ldr-h 10 31 4;str-h 10 0 0;l .Lq6j;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;l .Lqd;lx 9 31 744;mz 0 6 0;ci 9 4;bc lo .Lqx;mz 0 3 0;ci 9 5;bc ne .Lq3q;mz 0 4 0;b .Lqx;l .Lq3q;ci 9 6;bc ne .Lqx;mz 0 1 0;l .Lqx;lx 7 31 616;ai 7 7 1;sx 7 31 616;cr 7 0;bc lo .Lq2W;ai 26 26 1;b .Lq3b;l .Lq1;lx 22 31 544;lx 24 31 552;lx 25 31 560;lx 0 31 568;sx 0 31 592;lx 0 31 576;sx 0 31 600;lx 0 31 584;sx 0 31 608;mz 7 1 0;b .Lq3r;l .Lq3c;mz 7 0 0;l .Lq3r;nz 25 .Lq3s;mz 24 0 0;b .Lq3t;l .Lq3s;neg-r 1 25;lsrv 24 24 1;l .Lq3t;lx 8 31 528;sr 22 22 20;sx 22 8 0;sx 24 8 8;sx 25 8 16;lx 0 31 592;sx 0 8 24;lx 0 31 600;sx 0 8 32;lx 0 31 608;sx 0 8 40;sx 26 8 48;sx 7 8 56;lx 27 31 672;lx 19 31 680;lx 20 31 688;lx 21 31 696;lx 22 31 704;lx 23 31 712;lx 24 31 720;lx 25 31 728;lx 26 31 736;lx 30 31 760",
        _Th2_2
    ),
    _Th4_1 = xa_r5a_ldst_d8('ldr-d', 768, 0, _Th3_2),
    xa_sba_s("ai 31 31 832;mz 0 1 0;b .Lqj", _Th4_1).

%% Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
% local
xa_r5a_jenc_rgb16(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_r5a_hoist_rgb_ycc(_Th1),
    _Th3 = xa_sba_s(
        "al 6 26 26 1;al 6 20 6 4;lx 8 31 1032;ai 9 31 640;ai 10 31 896;ai 11 31 960;mz 12 8 0;l .Lq3u;ru 1279279296",
        _Th2
    ),
    _Th4 = xa_r5a_ycc_row8(nil, 16, _Th3),
    _Th5 = xa_r5a_ycc_row8(true, 16, _Th4),
    _Th6 = xa_sba_s("sq 6 9 0;sq 7 31 0;ar 6 6 8;ru 1279279296", _Th5),
    _Th7 = xa_r5a_ycc_row8(nil, 48, _Th6),
    _Th8 = xa_r5a_ycc_row8(true, 48, _Th7),
    xa_sba_s(
        "sq 6 9 16;ar 6 6 8;ai 9 9 32;mz 14 1 0;movk 14 2 1;q9 19 14;lq 0 31 0;lq 1 31 16;lq 3 31 48;r2 1847601152 0 0;r2 1847601152 2 7;r3 1314948096 0 0 2;r3 1314948096 0 0 19;r2 252609536 0 0;str-d 0 10 0;r2 1847601152 1 1;r2 1847601152 3 3;r3 1314948096 1 1 3;r3 1314948096 1 1 19;r2 252609536 1 1;str-d 1 11 0;ai 10 10 8;ai 11 11 8;si 12 12 1;nz 12 .Lq3u;b .Lqy",
        _Th8
    ).

%% Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
% local
xa_r5a_jenc_rgb8(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lq3w", _Th1),
    _Th3 = xa_r5a_hoist_rgb_ycc(_Th2),
    _Th4 = xa_sba_s(
        "al 6 26 26 1;al 6 20 6 3;lx 8 31 1032;ai 9 31 640;ai 10 31 704;ai 11 31 768;mz 12 8 0;l .Lq3x;ru 205537472;q1 3 0;q1 4 1;q1 5 2",
        _Th3
    ),
    _Th5 = xa_r5a_ycc4_half(nil, _Th4),
    _Th6 = xa_r5a_ycc4_half(true, _Th5),
    xa_sba_s(
        "q2 6 28;str-d 6 9 0;q2 7 29;str-d 7 10 0;q2 3 30;str-d 3 11 0;ar 6 6 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 1;nz 12 .Lq3x;b .Lqy",
        _Th6
    ).

%% Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
% local
xa_r5a_jenc_quant_neon(Acc) ->
    _Th1 = Acc,
    xa_sba_s(
        "lx 0 31 1064;mr 10 21;cz 0 .Lq3y;ai 10 10 384;l .Lq3y;ai 8 21 1600;ai 9 31 512;ai 7 31 0;mz 15 1 0;mz 27 0 0;mz 6 0 0;l .Lq3z;lq 0 7 0;al 11 10 6 1;ldr-d 2 11 0;ldr-d 3 11 128;ldr-d 4 11 256;r2 789619712 2 2;r2 789619712 3 3;r2 789619712 4 4;v-sshr s4 5 0 31;e 1 0 5;s 1 1 5;a 1 1 2;u 1 1 1;m 1 1 3;u 1 1 16;m 1 1 4;u 1 1 16;e 1 1 5;s 1 1 5;r2 241248256 1 1;fmov-xd 0 1;cz 0 .Lq3A;mr 11 6;l .Lq3B;ub 1 0 0 15;cz 1 .Lq3C;ldr-rb 12 8 11 0;str-rh 1 9 12 1;lv 14 15 12;or 27 27 14;l .Lq3C;ub 0 0 16 63;ai 11 11 1;nz 0 .Lq3B;l .Lq3A;ai 7 7 16;ai 6 6 4;ci 6 64;bc lo .Lq3z",
        _Th1
    ).

%% Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
% local
xa_r5a_jenc_tok(Acc) ->
    _Th1 = Acc,
    xa_sba_s(
        "l .Lq3D;ai 12 19 64;mz 0 0 0;ub 11 27 0 0;cz 11 .Lq3E;ldr-h 0 31 512;sb 0 0 0 15;l .Lq3E;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 2047;ci 6 4094;bc hi .Lqn;mz 1 0 0;mz 2 0 0;cz 0 .Lq3F;sb 6 0 63 63;eor-r 2 0 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 0 6;lv 2 2 3;lsrv 2 2 3;l .Lq3F;mz 11 0 0;cz 7 .Lq3G;mz 11 256 0;l .Lq3G;ar 11 11 1;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;mz 10 512 0;cz 7 .Lq3H;mz 10 768 0;l .Lq3H;ub 27 27 1 63;mz 13 0 0;cz 27 .Lq3I;l .Lq3J;rbit 8 27;clz 8 8;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;ai 6 14 1023;ci 6 2046;bc hi .Lqn;l .Lq3K;ci 9 16;bc lo .Lq3L;si 9 9 16;ai 11 10 240;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 31 11 16;sw 2 22 0;ai 22 22 4;b .Lq3K;l .Lq3L;sb 6 14 63 63;eor-r 2 14 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 14 6;lv 2 2 3;lsrv 2 2 3;orr-r-lsl 11 1 9 4;ar 11 11 10;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;nz 27 .Lq3J;l .Lq3I;ci 13 63;bc ge .Lqq;ldr-rw 0 12 10 1;ai 0 0 1;str-rw 0 12 10 1;orr-r-lsl 2 31 10 16;sw 2 22 0;ai 22 22 4",
        _Th1
    ).

%% Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/14/15` fused JPEG fast & opt encoder with hoisted FDCT constants!
% local
xa_r5a_jenc_row_onto(Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = xa_sba_s(
            "l .Lqa;si 31 31 1280;sx 19 31 1120;sx 20 31 1128;sx 21 31 1136;sx 22 31 1144;sx 23 31 1152;sx 24 31 1160;sx 25 31 1168;sx 26 31 1176;sx 27 31 1184",
            _Th1
        ),
        _Th3 = xa_r5a_ldst_d8('str-d', 1200, 0, _Th2),
        _Th4 = xa_r5a_idct8_load_k(_Th3),
        xa_sba_s(
            "mr 19 1;mr 20 2;mr 21 3;sx 5 31 1024;ub 0 15 4 27;sx 0 31 1032;sx 4 31 1040;lw 22 19 0;ar 22 19 22;lw 23 19 4;ar 23 19 23;mz 0 0 0;ci 5 4;bc eq .Lq09;ci 5 5;bc eq .Lq09;ci 5 15;bc ne .Lq3M;l .Lq09;mz 0 1 0;si 23 23 1600;b .Lq3N;l .Lq3M;si 23 23 3072;l .Lq3N;sx 0 31 1048;ldur-x 24 19 12;lw 25 19 20;lw 0 19 28;si 0 0 2048;sx 0 31 1072;lw 0 19 32;si 0 0 2048;sx 0 31 1080;lw 0 19 36;si 0 0 2048;sx 0 31 1088;mz 26 0 0;l .Lq1A;lx 0 31 1040;cr 26 0;bc hs .LqY;cr 22 23;bc hi .LqY;lx 0 31 1024;ci 0 13;bc eq .Lq3w;ci 0 11;bc eq .Lq3O;ci 0 15;bc ne .Lqy;l .Lq3O",
            _Th4
        )
    end,
    A1 = begin
        _Th1_1 = xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(A0)),
        _Th2_1 = xa_sba_s("l .Lqy", _Th1_1),
        _Th3_1 = xa_r5a_dup_s4(29, -11362, _Th2_1),
        _Th4_1 = xa_r5a_dup_s4(30, 6437, _Th3_1),
        _Th5 = xa_r5a_dup_s4(31, -2259, _Th4_1),
        _Th6 = xa_sba_s(
            "mz 0 0 0;sx 0 31 1056;l .Lq1z;lx 5 31 1024;lx 7 31 1056;cz 5 .Lq3P;ci 5 4;bc ne .Lq3Q;l .Lq3P;al 6 20 26 3;lx 8 31 1032;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3Q;ci 5 12;bc eq .Lq3R;ci 5 13;bc eq .Lq3S;ci 5 11;bc eq .Lq0a;ci 5 15;bc eq .Lq0a;lx 8 31 1032;ci 7 4;bc hs .Lq3T;ci 5 14;bc ne .Lq6e;ci 7 2;bc hs .Lqdm;l .Lq6e;al 6 20 26 4;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lq3U;al 6 6 8 3;l .Lq3U;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3T;al 6 20 26 3;al 6 6 8 4;ci 7 4;bc eq .Lq3V;al 6 6 8 2;l .Lq3V;ub 8 8 1 63;si 0 7 3;sx 0 31 1064;b .Lqe;l .Lq3R;lx 8 31 1032;al 6 20 26 3;cz 7 .Lq0b;al 6 6 8 3;ci 7 1;bc eq .Lq0b;al 6 6 8 3;l .Lq0b;sx 7 31 1064;b .Lqe;l .Lq3S;ai 6 31 640;al 6 6 7 6;mz 8 8 0;sx 7 31 1064;b .Lqe;l .Lq0a;ci 7 4;bc hs .Lq3W;ai 6 31 640;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lq3X;ai 6 6 128;l .Lq3X;mz 8 16 0;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3W;ai 6 31 896;ci 7 4;bc eq .Lq3Y;ai 6 6 64;l .Lq3Y;mz 8 8 0;si 0 7 3;sx 0 31 1064;l .Lqe",
            _Th5
        ),
        xa_r5a_jenc_ld8x8_neon(_Th6)
    end,
    A2 = xa_r5a_fdct_hoisted_onto(A1, ".Lq5T", 256, 0, nil),
    A3 = xa_r5a_trn_quad(
        xa_r5a_trn_quad(xa_r5a_trn_quad(xa_r5a_trn_quad(A2, 0, 256), 16, 384), 128, 272),
        144,
        400
    ),
    A4 = xa_r5a_fdct_hoisted_onto(A3, ".Lq5U", 256, 0, true),
    _Th1_3 = begin
        _Th1_2 = xa_r5a_jenc_quant_neon(A4),
        xa_sba_s("lx 0 31 1048;nz 0 .Lq3D", _Th1_2)
    end,
    _Th2_2 = xa_r5a_jenc_huff(_Th1_3),
    _Th3_2 = xa_sba_s("b .Lqq;l .Lqdm;ai 6 21 1792;lw 0 6 0;lw 1 6 4;mr 15 0", _Th2_2),
    _Th4_2 = xa_r5a_jenc_put64(".Lq6c", _Th3_2),
    _Th5_1 = xa_sba_s("add-i12 6 21 3;ai 6 6 2048;lw 0 6 0;lw 1 6 4;mr 15 0", _Th4_2),
    _Th6_1 = xa_r5a_jenc_put64(".Lq6d", _Th5_1),
    _Th7 = xa_sba_s("b .Lqq", _Th6_1),
    _Th8 = xa_r5a_jenc_tok(_Th7),
    xa_r5a_jenc_row_epilogue(_Th8).

%% Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
% local
xa_r5a_nv12_ld(Pfx, Acc) ->
    Lsw = (Pfx ++ "_sw"),
    Ldn = (Pfx ++ "_dn"),
    _Th1 = Acc,
    _Th2 = xa_sba_s("ru 215973988", _Th1),
    _Th3 = al_cons([tbnz, 7, 1, Lsw], _Th2),
    _Th4 = xa_sba_s("ru 1308899460;ru 1308965030", _Th3),
    _Th5 = al_cons([b, Ldn], _Th4),
    _Th6 = al_cons([lbl, Lsw], _Th5),
    _Th7 = xa_sba_s("ru 1308899462;ru 1308965028", _Th6),
    _Th8 = al_cons([lbl, Ldn], _Th7),
    xa_sba_s("q5 5 4;q1 4 4;q5 7 6;q1 6 6;q7 0 2;q5 1 0;q1 0 0", _Th8).

%% Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
%% Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
% local
xa_r5a_nv12_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s(
        "l .Lq2I;ub 6 4 4 63;ub 6 6 60 59;cz 6 .Lq2;ub 7 15 0 3;mr 12 6;ru 1325918195;tbnz 7 0 .Lq0c",
        _Th1
    ),
    _Th3 = xa_r5a_dup_s4_full(20, 19077, _Th2),
    _Th4 = xa_r5a_dup_s4_full(21, 26149, _Th3),
    _Th5 = xa_r5a_dup_s4_full(22, 6419, _Th4),
    _Th6 = xa_r5a_dup_s4_full(23, 13320, _Th5),
    _Th7 = xa_r5a_dup_s4_full(24, 33050, _Th6),
    _Th8 = xa_r5a_dup_s4_full(25, -14234, _Th7),
    _Th9 = xa_r5a_dup_s4_full(26, 8708, _Th8),
    _Th10 = xa_sba_s("l .Lq3Z", _Th9),
    _Th11 = xa_r5a_nv12_ld(".Lq5V", _Th10),
    _Th12 = xa_r5a_dup_s4_full(18, -17685, _Th11),
    _Th13 = xa_r5a_vp8_yuv8(0, 4, 6, _Th12),
    _Th14 = xa_sba_s("v-mov 0 28;v-mov 4 29;v-mov 6 30", _Th13),
    _Th15 = xa_r5a_vp8_yuv8(1, 5, 7, _Th14),
    _Th16 = xa_sba_s(
        "q2 16 0;q2 17 4;q2 18 6;q6 16 28;q6 17 29;q6 18 30;ru 1285488688;si 12 12 16;nz 12 .Lq3Z;mr 0 6;b .Lq9;l .Lq0c",
        _Th15
    ),
    _Th17 = xa_r5a_hoist_jpeg_ycc(_Th16),
    _Th18 = xa_sba_s("mz 14 128 0;q3 26 14;l .Lq40", _Th17),
    _Th19 = xa_r5a_nv12_ld(".Lq0c", _Th18),
    _Th20 = xa_sba_s("v-sub h8 4 4 26;v-sub h8 5 5 26;v-sub h8 6 6 26;v-sub h8 7 7 26", _Th19),
    _Th21 = xa_r5a_jpeg_ycc8(0, 4, 6, _Th20),
    _Th22 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", _Th21),
    _Th23 = xa_r5a_jpeg_ycc8(1, 5, 7, _Th22),
    xa_sba_s("q6 16 28;q6 17 29;q6 18 30;ru 1285488688;si 12 12 16;nz 12 .Lq40;mr 0 6;b .Lq9", _Th23).

%% Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
% local
xa_r5a_color_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", _Th1),
    _Th3 = xa_r5a_color_row_onto(_Th2),
    _Th4 = xa_r5a_color_rgb420_onto(_Th3),
    _Th5 = xa_r5a_color_onto(_Th4),
    _Th6 = xa_r5a_nv12_onto(_Th5),
    xa_sba_s("l .Lq2;mz 0 0 0;l .Lq9;sx 31 28 224;ret", _Th6)
end).

%% Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT with NEON dequant + 15-diag zigzag + shared hoisted-s4 IDCT!
% local
xa_r5a_jprog_idct_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lq41;si 31 31 704", _Th1),
    _Th3 = xa_r5a_ldst_x19('str-x', 512, 0, _Th2),
    _Th4 = xa_r5a_ldst_d8('str-d', 592, 0, _Th3),
    _Th5 = xa_sba_s(
        "mr 19 1;mr 20 2;mr 21 3;mr 22 15;mr 23 4;ub 24 15 61 60;v-movi0 0;sq 0 31 112;sq 0 31 256",
        _Th4
    ),
    _Th6 = xa_r5a_idct8_load_h8(_Th5),
    _Th7 = xa_sba_s(
        "mz 25 0 0;l .Lq42;cr 25 23;bc hs .Lq43;mz 26 0 0;l .Lq44;cr 26 22;bc hs .Lq45;mul 6 25 22;ar 6 6 26;al 6 20 6 7;ub 0 25 61 60;mul 27 0 24;al 27 27 26 3;ar 27 27 19",
        _Th6
    ),
    _Th8 = xa_r5a_ldq8(16, 6, 0, 0, _Th7),
    _Th9 = xa_sba_s(
        "p6 0 17 18;p6 1 19 20;p6 2 21 22;p6 0 0 1;p6 2 2 23;p6 0 0 2;qe 0 0;r2 1310211072 1 0;or 0 0 1;qe 1 16;ub 1 1 16 63;or 0 0 1;r2 1310211072 1 16;or 0 0 1;nz 0 .Lq46;ldr-h 0 6 0;sb 0 0 0 15;ldr-h 1 21 0;sb 1 1 0 15;mul 0 0 1;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lq47;mz 0 0 0;l .Lq47;ci 0 255;bc le .Lq48;mz 0 255 0;l .Lq48;q8 0 0;mr 1 27;mz 2 8 0;l .Lq49;str-d 0 1 0;ar 1 1 24;si 2 2 1;nz 2 .Lq49;b .Lq4a;l .Lq46;lq 0 21 0;lq 1 21 16;lq 2 21 32;lq 3 21 48;p1 16 16 0;p1 17 17 1;p1 18 18 2;p1 19 19 3;sq 16 31 128;sq 17 31 144;sq 18 31 160;sq 19 31 176;lq 0 21 64;lq 1 21 80;lq 2 21 96;lq 3 21 112;p1 20 20 0;p1 21 21 1;p1 22 22 2;p1 23 23 3;sq 20 31 192;sq 21 31 208;sq 22 31 224;sq 23 31 240",
        _Th8
    ),
    _Th10 = xa_r5a_izz16_load(128, 256, _Th9),
    _Th11 = xa_sba_s(
        "mr 0 27;mr 1 24;ai 2 31 256;bl .Lqw;l .Lq4a;ai 26 26 1;b .Lq44;l .Lq45;ai 25 25 1;b .Lq42;l .Lq43",
        _Th10
    ),
    _Th12 = xa_r5a_ldst_x19('ldr-x', 512, 0, _Th11),
    _Th13 = xa_r5a_ldst_d8('ldr-d', 592, 0, _Th12),
    xa_sba_s("ai 31 31 704;mz 0 1 0;b .Lqj", _Th13).

%% Emit 8-chunk wrap-free NEON s16*s16 -> s32 range check (`-1024 <= c*q <= 1023`, v8..v23=q_s32[0..15], v24=1024, v25=-2048, v26=fail_or).
% local
xa_r5a_jps_chk8(K, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false ->
            Ql = (8 + (K * 2)),
            Qh = (9 + (K * 2)),
            xa_r5a_jps_chk8(
                (K + 1),
                begin
                    _Th1 = Acc,
                    _Th2 = al_cons(xa_r4a_r2(252748800, 27, K), _Th1),
                    _Th3 = al_cons(['v-mul', s4, 27, 27, Ql], _Th2),
                    _Th4 = xa_sba_s("a 27 27 24;n 27 27 25;o 26 26 27", _Th3),
                    _Th5 = al_cons(xa_r4a_r2(1326490624, 27, K), _Th4),
                    _Th6 = al_cons(['v-mul', s4, 27, 27, Qh], _Th5),
                    xa_sba_s("a 27 27 24;n 27 27 25;o 26 26 27", _Th6)
                end
            )
    end.

%% Hoist all 64 s16 quant entries from [x3] widened into s32 vectors v8..v23 (16 vectors, zero per-block q widen!).
% local
xa_r5a_jps_ldq(K, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false ->
            xa_r5a_jps_ldq(
                (K + 1),
                [xa_r4a_r2(1326490624, (9 + (K * 2)), 0) | [xa_r4a_r2(252748800, (8 + (K * 2)), 0) | al_cons(['ldr-q', 0, 3, (K * 16)], Acc)]]
            )
    end.

%% Emit AArch64 NEON `flt 19 mode=5` (bpp=10 on rt_r5_jdec_hw) wrap-free progressive dequant range checker!
% local
xa_r5a_jprog_safe_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lq4b;si 31 31 64", _Th1),
    _Th3 = xa_r5a_ldst_d8('str-d', 0, 0, _Th2),
    _Th4 = xa_r5a_jps_ldq(0, _Th3),
    _Th5 = xa_r5a_dup_s4(24, 1024, _Th4),
    _Th6 = xa_r5a_dup_s4(25, -2048, _Th5),
    _Th7 = xa_sba_s("v-movi0 26;l .Lq4c;cz 4 .Lq4d", _Th6),
    _Th8 = xa_r5a_ldq8(0, 2, 0, 0, _Th7),
    _Th9 = xa_sba_s(
        "o 27 1 2;o 28 3 4;o 29 5 6;o 27 27 28;o 29 29 7;o 27 27 29;qe 0 27;r2 1310211072 6 27;or 0 0 6;qe 6 0;ub 6 6 16 63;or 0 0 6;r2 1310211072 6 0;or 0 0 6;cz 0 .Lq4e",
        _Th8
    ),
    _Th10 = xa_r5a_jps_chk8(0, _Th9),
    _Th11 = xa_sba_s(
        "l .Lq4e;ai 2 2 128;si 4 4 1;b .Lq4c;l .Lq4d;qe 0 26;r2 1310211072 6 26;or 0 0 6;mz 7 1 0;cz 0 .Lq4f;mz 7 2 0;l .Lq4f;str-b 7 1 0",
        _Th10
    ),
    _Th12 = xa_r5a_ldst_d8('ldr-d', 0, 0, _Th11),
    xa_sba_s("ai 31 31 64;mz 0 1 0;b .Lqj", _Th12).

%% Emit inline Progressive AC Huffman decode from x20=pp (10-bit fast + 1..16-bit slow) -> x0=sym, else jump `rb`.
% local
xa_r5a_jp_achuff(Pfx, Rb, Acc) ->
    Lsl = (Pfx ++ "_sl"),
    Llp = (Pfx ++ "_lp"),
    Lnx = (Pfx ++ "_nx"),
    Lgot = (Pfx ++ "_gt"),
    _Th1 = xa_r5a_jdec_refill_ex((Pfx ++ "_r"), -1, Acc),
    _Th2 = xa_sba_s("ci 25 10", _Th1),
    _Th3 = al_cons([bcond, "lo", Lsl], _Th2),
    _Th4 = xa_sba_s("ub 0 24 54 63;ldr-rw 0 20 0 1", _Th3),
    _Th5 = al_cons([cbz, 0, Lsl], _Th4),
    _Th6 = xa_sba_s("ub 1 0 0 4;cr 1 25", _Th5),
    _Th7 = al_cons([bcond, "hi", Rb], _Th6),
    _Th8 = xa_sba_s("lv 24 24 1;sr 25 25 1;ub 0 0 6 31", _Th7),
    _Th9 = al_cons([b, Lgot], _Th8),
    _Th10 = al_cons([lbl, Lsl], _Th9),
    _Th11 = xa_sba_s("add-i12 11 20 1;mz 6 1 0", _Th10),
    _Th12 = al_cons([lbl, Llp], _Th11),
    _Th13 = xa_sba_s("ci 6 16", _Th12),
    _Th14 = al_cons([bcond, "hi", Rb], _Th13),
    _Th15 = xa_sba_s("cr 6 25", _Th14),
    _Th16 = al_cons([bcond, "hi", Rb], _Th15),
    _Th17 = xa_sba_s("si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9", _Th16),
    _Th18 = al_cons([bcond, "ge", Lnx], _Th17),
    _Th19 = xa_sba_s("lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0", _Th18),
    _Th20 = al_cons([bcond, "lt", Rb], _Th19),
    _Th21 = xa_sba_s("ci 0 255", _Th20),
    _Th22 = al_cons([bcond, "hi", Rb], _Th21),
    _Th23 = xa_sba_s("ar 0 11 0;lb 0 0 128", _Th22),
    _Th24 = al_cons([b, Lgot], _Th23),
    _Th25 = al_cons([lbl, Lnx], _Th24),
    _Th26 = xa_sba_s("ai 6 6 1", _Th25),
    _Th27 = al_cons([b, Llp], _Th26),
    al_cons([lbl, Lgot], _Th27).

%% Emit fast 1-bit refill for Progressive AC Refine (98.5% skipped via single `cbnz x25`).
% local
xa_r5a_jp_refill1(Pfx, Acc) ->
    Lok = (Pfx ++ "_1ok"),
    _Th1 = Acc,
    _Th2 = al_cons([cbnz, 25, Lok], _Th1),
    _Th3 = xa_r5a_jdec_refill_ex((Pfx ++ "_1r"), -1, _Th2),
    al_cons([lbl, Lok], _Th3).

%% Emit Progressive AC First (mode=0) block body: x19=bptr, x26=eb, x27=se, x16=k, [sp+248]=ss, [sp+256]=al.
% local
xa_r5a_jprog_ac_first_onto(Acc) ->
    _Th1 = xa_sba_s(
        "l .Lq4g;cz 26 .Lq4h;si 26 26 1;b .Lqf;l .Lq4h;lx 16 31 248;l .Lq0d;cr 16 27;bc gt .Lqf",
        Acc
    ),
    _Th2 = xa_r5a_jp_achuff(".Lq5W", ".Lq7", _Th1),
    _Th3 = xa_sba_s(
        "ub 9 0 0 3;ub 0 0 4 7;nz 9 .Lq4i;ci 0 15;bc ne .Lq4j;ai 16 16 16;ai 6 27 1;cr 16 6;bc gt .Lq7;b .Lq0d;l .Lq4j;cz 0 .Lqf;mr 9 0;cr 9 25;bc ls .Lq4k",
        _Th2
    ),
    _Th4 = xa_r5a_jdec_refill_ex(".Lq5X", -1, _Th3),
    xa_sba_s(
        "cr 9 25;bc hi .Lq7;l .Lq4k;mz 1 64 0;sr 1 1 9;lsrv 6 24 1;lv 24 24 9;sr 25 25 9;mz 26 1 0;lv 26 26 9;ar 26 26 6;si 26 26 1;b .Lqf;l .Lq4i;ci 9 10;bc hi .Lq7;ar 16 16 0;cr 16 27;bc gt .Lq7;cr 9 25;bc hi .Lq7;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lq4l;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lq4l;lv 24 24 9;sr 25 25 9;lx 1 31 256;lv 0 0 1;al 11 19 16 1;str-h 0 11 0;ai 16 16 1;b .Lq0d",
        _Th4
    ).

%% Emit Progressive AC Refine (mode=1) block body: NEON all-zero AC skip on eb>0 + lazy 128B snapshot at [sp+0..127] for exact rollback!
% local
xa_r5a_jprog_ac_ref_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lq4m;lx 16 31 248;nz 26 .Lq4n", _Th1),
    _Th3 = xa_r5a_ldq8(0, 19, 0, 0, _Th2),
    _Th4 = xa_r5a_stq8(0, 31, 0, 0, _Th3),
    _Th5 = xa_sba_s("mz 6 1 0;sx 6 31 352;l .Lq4o;cr 16 27;bc gt .Lqf", _Th4),
    _Th6 = xa_r5a_jp_achuff(".Lq5Y", ".Lqb", _Th5),
    _Th7 = xa_sba_s(
        "ub 9 0 0 3;ub 0 0 4 7;ci 9 1;bc hi .Lqb;cz 9 .Lq4p;cz 25 .Lqb;mr 11 14;ci 24 0;bc lt .Lq4q;mr 11 15;l .Lq4q;sx 11 31 344;ar 24 24 24;si 25 25 1;mr 9 0;mz 10 1 0;b .Lqo;l .Lq4p;ci 0 15;bc ne .Lq4r;mz 9 15 0;mz 10 0 0;b .Lqo;l .Lq4r;nz 0 .Lq4s;mz 26 1 0;b .Lqz;l .Lq4s;mr 9 0;cr 9 25;bc ls .Lq4t",
        _Th6
    ),
    _Th8 = xa_r5a_jdec_refill_ex(".Lq5Z", -1, _Th7),
    _Th9 = xa_sba_s(
        "cr 9 25;bc hi .Lqb;l .Lq4t;mz 1 64 0;sr 1 1 9;lsrv 6 24 1;lv 24 24 9;sr 25 25 9;mz 26 1 0;lv 26 26 9;ar 26 26 6;b .Lqz;l .Lqo;cr 16 27;bc gt .Lqb;al 11 19 16 1;ldr-h 0 11 0;cz 0 .Lq4u",
        _Th8
    ),
    _Th10 = xa_r5a_jp_refill1(".Lq60", _Th9),
    _Th11 = xa_sba_s(
        "cz 25 .Lqb;ub 6 24 63 63;ar 24 24 24;si 25 25 1;cz 6 .Lq4v;al 11 19 16 1;ldr-h 0 11 0;sb 0 0 0 15;mr 2 14;ci 0 0;bc ge .Lq4w;mr 2 15;l .Lq4w;ar 0 0 2;str-h 0 11 0;l .Lq4v;ai 16 16 1;b .Lqo;l .Lq4u;cz 9 .Lq4x;si 9 9 1;ai 16 16 1;b .Lqo;l .Lq4x;cz 10 .Lq4y;lx 0 31 344;str-h 0 11 0;l .Lq4y;ai 16 16 1;b .Lq4o;l .Lq4n",
        _Th10
    ),
    _Th12 = xa_r5a_ldq8(0, 19, 0, 0, _Th11),
    _Th13 = xa_sba_s(
        "o 16 1 2;o 17 3 4;o 18 5 6;o 16 16 17;o 18 18 7;o 16 16 18;qe 0 16;r2 1310211072 6 16;or 0 0 6;qe 6 0;ub 6 6 16 63;or 0 0 6;r2 1310211072 6 0;or 0 0 6;cz 0 .Lq0e",
        _Th12
    ),
    _Th14 = xa_r5a_stq8(0, 31, 0, 0, _Th13),
    _Th15 = xa_sba_s(
        "mz 6 1 0;sx 6 31 352;l .Lqz;cr 16 27;bc gt .Lq0e;al 11 19 16 1;ldr-h 0 11 0;cz 0 .Lq0f",
        _Th14
    ),
    _Th16 = xa_r5a_jp_refill1(".Lq61", _Th15),
    _Th17 = xa_sba_s(
        "cz 25 .Lqb;ub 6 24 63 63;ar 24 24 24;si 25 25 1;cz 6 .Lq0f;al 11 19 16 1;ldr-h 0 11 0;sb 0 0 0 15;mr 2 14;ci 0 0;bc ge .Lq4z;mr 2 15;l .Lq4z;ar 0 0 2;str-h 0 11 0;l .Lq0f;ai 16 16 1;b .Lqz;l .Lq0e;si 26 26 1;b .Lqf;l .Lqb;lx 6 31 352;cz 6 .Lq7",
        _Th16
    ),
    _Th18 = xa_r5a_ldq8(0, 31, 0, 0, _Th17),
    _Th19 = xa_r5a_stq8(0, 19, 0, 0, _Th18),
    xa_sba_s("b .Lq7", _Th19).

%% Emit AArch64 `flt 19 mode=0/1` (bpp=6/7 on rt_r5_jdec_hw) Progressive AC First / AC Refine leaf!
% local
xa_r5a_jprog_ac_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lq0g;si 31 31 384", _Th1),
    _Th3 = xa_r5a_ldst_x19('str-x', 128, 0, _Th2),
    _Th4 = xa_sba_s(
        "sx 1 31 208;sx 2 31 216;mr 20 3;si 0 5 6;sx 0 31 232;ar 21 2 15;si 23 21 4;ar 8 1 4;sx 8 31 224;lx 22 8 0;ar 22 2 22;lx 24 8 8;lx 25 8 16;nz 25 .Lq4A;mz 24 0 0;b .Lq4B;l .Lq4A;mz 1 64 0;sr 1 1 25;lv 24 24 1;l .Lq4B;lx 0 8 24;sx 0 31 280;lx 1 8 32;sx 1 31 240;lx 26 8 40;lx 6 8 48;ub 7 6 0 5;sx 7 31 248;ub 27 6 8 13;ub 1 6 16 19;sx 1 31 256;mz 14 1 0;lv 14 14 1;sr 15 31 14;ub 7 6 24 39;sx 7 31 264;ub 7 6 40 55;sx 7 31 272;udiv 1 0 7;sx 1 31 296;mul 2 1 7;sr 2 0 2;sx 2 31 288",
        _Th3
    ),
    _Th5 = xa_r5a_hoist_swar_ff(_Th4),
    _Th6 = xa_sba_s(
        "l .Lq4C;lx 0 31 280;lx 1 31 240;cr 0 1;bc hs .Lq4D;sx 22 31 304;sx 24 31 312;sx 25 31 320;sx 26 31 328;sx 31 31 352;lx 0 31 296;lx 1 31 264;mul 19 0 1;lx 0 31 288;ar 19 19 0;lx 0 31 208;al 19 0 19 7;lx 0 31 232;cz 0 .Lq4g;b .Lq4m",
        _Th5
    ),
    _Th7 = xa_r5a_jprog_ac_first_onto(_Th6),
    _Th8 = xa_r5a_jprog_ac_ref_onto(_Th7),
    _Th9 = xa_sba_s(
        "l .Lqf;lx 0 31 280;ai 0 0 1;sx 0 31 280;lx 0 31 288;ai 0 0 1;lx 1 31 272;cr 0 1;bc lo .Lq4E;mz 0 0 0;lx 1 31 296;ai 1 1 1;sx 1 31 296;l .Lq4E;sx 0 31 288;b .Lq4C;l .Lq7;lx 22 31 304;lx 24 31 312;lx 25 31 320;lx 26 31 328;mz 7 2 0;b .Lq4F;l .Lq4D;mz 7 1 0;l .Lq4F;nz 25 .Lq4G;mz 24 0 0;b .Lq4H;l .Lq4G;mz 1 64 0;sr 1 1 25;lsrv 24 24 1;l .Lq4H;lx 8 31 224;lx 2 31 216;sr 22 22 2;sx 22 8 0;sx 24 8 8;sx 25 8 16;lx 0 31 280;sx 0 8 24;sx 26 8 40;sx 7 8 56",
        _Th8
    ),
    _Th10 = xa_r5a_ldst_x19('ldr-x', 128, 0, _Th9),
    xa_sba_s("ai 31 31 384;mz 0 1 0;b .Lqj", _Th10).

%% Emit Progressive DC Refine (ah>0) MCU body for `.Lq0h` (6 raw bits -> 4 Y + Cb + Cr s16 slots).
% local
xa_r5a_jprog_dc_ref_onto(Acc) ->
    _Th1 = xa_r5a_jdec_refill_ex(".Lq62", -1, xa_sba_s("l .Lq4I", Acc)),
    xa_sba_s(
        "ci 25 6;bc lo .Lq8;ub 8 24 58 63;mz 1 6 0;lv 24 24 1;si 25 25 6;lx 1 31 96;mz 9 1 0;lv 9 9 1;lx 11 31 120;ar 6 26 26;mul 6 6 11;ar 6 6 27;ar 6 6 27;al 6 19 6 1;ar 11 11 11;mz 0 0 0;tbz 8 5 .Lq4J;mr 0 9;l .Lq4J;str-h 0 6 0;mz 0 0 0;tbz 8 4 .Lq4K;mr 0 9;l .Lq4K;str-h 0 6 2;ar 6 6 11;mz 0 0 0;tbz 8 3 .Lq4L;mr 0 9;l .Lq4L;str-h 0 6 0;mz 0 0 0;tbz 8 2 .Lq4M;mr 0 9;l .Lq4M;str-h 0 6 2;lx 11 31 128;mul 6 26 11;ar 6 6 27;ar 6 6 6;lx 7 31 136;ar 7 7 6;ar 7 7 19;mz 0 0 0;tbz 8 1 .Lq4N;mr 0 9;l .Lq4N;str-h 0 7 0;lx 7 31 144;ar 7 7 6;ar 7 7 19;mz 0 0 0;tbz 8 0 .Lq4O;mr 0 9;l .Lq4O;str-h 0 7 0;b .Lq0i",
        _Th1
    ).

%% Emit AArch64 `flt 19 mode=3` (bpp=9 on rt_r5_jdec_hw) Progressive 4:2:0 Interleaved DC First/Refine leaf!
% local
xa_r5a_jprog_dc_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_sba_s("l .Lq0h;si 31 31 224", _Th1),
    _Th3 = xa_r5a_ldst_x19('str-x', 0, 0, _Th2),
    _Th4 = xa_sba_s(
        "mr 19 1;mr 20 2;mr 14 3;ar 8 1 4;sx 8 31 80;lx 22 8 0;ar 22 2 22;lx 0 8 8;sx 0 31 88;lx 0 8 16;sx 0 31 96;lx 6 8 24;ub 0 6 0 15;sx 0 31 104;ub 0 6 16 31;sx 0 31 112;ub 0 6 32 47;sx 0 31 120;ub 0 6 48 63;sx 0 31 128;lx 0 8 32;sx 0 31 136;lx 0 8 40;sx 0 31 144;lx 0 8 48;sx 0 31 152;lx 21 8 56;ar 21 2 21;si 23 21 4;mz 24 0 0;mz 25 0 0;sx 24 31 160;sx 24 31 168;sx 24 31 176",
        _Th3
    ),
    _Th5 = xa_r5a_hoist_swar_ff(_Th4),
    _Th6 = xa_sba_s(
        "mz 26 0 0;l .Lq4P;lx 0 31 112;cr 26 0;bc hs .Lq4Q;mz 27 0 0;l .Lq4R;lx 0 31 104;cr 27 0;bc hs .Lq4S;lx 0 31 88;nz 0 .Lq4I;mz 16 0 0;l .Lq4T;ci 16 6;bc hs .Lq0i;mz 17 0 0;ci 16 4;bc lo .Lq4U;si 17 16 3;l .Lq4U;lx 7 31 152;ub 1 17 61 60;lsrv 7 7 1;ub 7 7 0 0",
        _Th5
    ),
    _Th7 = xa_r5a_jdec_refill_ex(".Lq63", -1, _Th6),
    _Th8 = xa_sba_s(
        "ci 25 10;bc lo .Lq0j;ub 0 24 54 63;al 11 14 7 12;ldr-rw 0 11 0 1;cz 0 .Lq0j;ub 1 0 0 4;cr 1 25;bc hi .Lq8;lv 24 24 1;sr 25 25 1;ub 6 0 5 5;cz 6 .Lq4V;ub 0 0 10 31;si 0 0 2048;b .Lq0k;l .Lq0j;add-i12 11 14 2;al 11 11 7 9;mz 6 1 0;l .Lq4W;ci 6 16;bc hi .Lq8;cr 6 25;bc hi .Lq8;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9;bc ge .Lq4X;lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lq8;ci 0 255;bc hi .Lq8;ar 0 11 0;lb 0 0 128;b .Lq4Y;l .Lq4X;ai 6 6 1;b .Lq4W;l .Lq4V;ub 0 0 6 31;l .Lq4Y;ci 0 11;bc hi .Lq8;cz 0 .Lq0k;mr 9 0",
        _Th7
    ),
    _Th9 = xa_r5a_jdec_refill_ex(".Lq64", -1, _Th8),
    _Th10 = xa_sba_s(
        "cr 9 25;bc hi .Lq8;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lq4Z;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lq4Z;lv 24 24 9;sr 25 25 9;l .Lq0k;ai 11 31 160;al 11 11 17 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;lx 1 31 96;lv 0 0 1;ci 16 4;bc hs .Lq50;ar 6 26 26;ub 1 16 1 1;ar 6 6 1;lx 11 31 120;mul 6 6 11;ar 2 27 27;ub 1 16 0 0;ar 6 6 2;ar 6 6 1;al 6 19 6 1;str-h 0 6 0;b .Lq51;l .Lq50;lx 11 31 128;mul 6 26 11;ar 6 6 27;ar 6 6 6;lx 11 31 136;ci 16 4;bc eq .Lq52;lx 11 31 144;l .Lq52;ar 6 6 11;ar 6 6 19;str-h 0 6 0;l .Lq51;ai 16 16 1;b .Lq4T",
        _Th9
    ),
    _Th11 = xa_r5a_jprog_dc_ref_onto(_Th10),
    _Th12 = xa_sba_s(
        "l .Lq0i;ai 27 27 1;b .Lq4R;l .Lq4S;ai 26 26 1;b .Lq4P;l .Lq8;mz 7 2 0;b .Lq53;l .Lq4Q;mz 7 1 0;l .Lq53;lx 8 31 80;sr 22 22 20;ub 0 25 3 63;sr 22 22 0;sx 22 8 0;sx 7 8 56",
        _Th11
    ),
    _Th13 = xa_r5a_ldst_x19('ldr-x', 0, 0, _Th12),
    xa_sba_s("ai 31 31 224;mz 0 1 0;b .Lqj", _Th13).

%% Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=6/7/8/9/10).
% local
xa_r5a_jdec_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 5 6;bc eq .Lq0g;ci 5 7;bc eq .Lq0g;ci 5 8;bc eq .Lq41;ci 5 9;bc eq .Lq0h;ci 5 10;bc eq .Lq4b;ci 5 2;bc ne .Lq54",
        _Th1
    ),
    _Th3 = xa_r5a_jdec_row_onto(_Th2),
    _Th4 = xa_r5a_jprog_idct_onto(_Th3),
    _Th5 = xa_r5a_jprog_ac_onto(_Th4),
    _Th6 = xa_r5a_jprog_dc_onto(_Th5),
    _Th7 = xa_r5a_jprog_safe_onto(_Th6),
    _Th8 = xa_sba_s("l .Lq54;mz 0 0 0;l .Lqj;sx 31 28 224;ret", _Th7),
    _Th9 = xa_r5a_idct8_inreg_onto(_Th8),
    xa_r5a_jdec_slow_refill_onto(_Th9)
end).

%% Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
% local
xa_r5a_jenc_emit_onto(Acc) ->
    _Th1 = Acc,
    xa_sba_s(
        "l .Lq55;nz 5 .LqA;lw 5 1 0;ar 5 1 5;lw 8 1 4;si 8 8 16;ar 8 1 8;ldur-x 12 1 12;lw 13 1 20;mz 9 0 0;mz 14 257 0;movk 14 257 1;mz 15 32896 0;movk 15 32896 1;l .Lq56;cr 9 4;bc hs .Lqg;cr 5 8;bc hi .Lqg;ldr-rw 7 2 9 1;ub 6 7 26 31;nz 6 .Lqg;ub 11 7 16 25;ldr-rw 0 3 11 1;ub 6 0 16 31;ub 0 0 0 15;ub 11 7 12 15;ar 10 6 11;ci 10 32;bc hi .Lqg;lv 0 0 11;ub 7 7 0 11;or 0 0 7;lv 12 12 10;or 12 12 0;ar 13 13 10;ci 13 32;bc lo .Lq0l;si 13 13 32;lsrv 0 12 13;ub 0 0 0 31;mvn-r 6 0;sr 6 6 14;and-r 6 6 0;and-r 6 6 15;nz 6 .Lq57;rev32 0 0;sw 0 5 0;ai 5 5 4;b .Lq0l;l .Lq57;rev32 0 0;mz 6 4 0;l .Lq58;ub 7 0 0 7;str-b 7 5 0;ai 5 5 1;ci 7 255;bc ne .Lq59;str-b 31 5 0;ai 5 5 1;l .Lq59;ub 0 0 8 63;si 6 6 1;nz 6 .Lq58;l .Lq0l;ai 9 9 1;b .Lq56;l .Lqg;ci 13 8;bc lo .Lq5a;si 13 13 8;lsrv 6 12 13;ub 6 6 0 7;str-b 6 5 0;ai 5 5 1;ci 6 255;bc ne .Lqg;str-b 31 5 0;ai 5 5 1;b .Lqg;l .Lq5a;mz 6 1 0;lv 6 6 13;si 6 6 1;and-r 12 12 6;sr 5 5 1;sw 5 1 0;stur-x 12 1 12;sw 13 1 20;sw 9 1 56;mz 0 1 0;b .Lq00",
        _Th1
    ).

%% Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
% local
xa_r5a_jenc_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 14;bc eq .Lq55;ci 0 15;bc ne .LqA;ci 5 0;bc eq .Lqa;ci 5 1;bc eq .Lqa;ci 5 4;bc eq .Lqa;ci 5 5;bc eq .Lqa;ci 5 11;bc eq .Lqa;ci 5 12;bc eq .Lqa;ci 5 13;bc eq .Lqa;ci 5 14;bc eq .Lqa;ci 5 15;bc ne .LqA",
        _Th1
    ),
    _Th3 = xa_r5a_jenc_row_onto(_Th2),
    _Th4 = xa_r5a_jenc_emit_onto(_Th3),
    xa_sba_s("l .LqA;mz 0 0 0;l .Lq00;sx 31 28 224;ret", _Th4)
end).

%% --- Hand-assembled AArch64 ARMv8.0 NEON SIMD Batch Leaf (`rt_simd_batch_hw`) ---
%% Materialize 32-bit unsigned constant `v` into AArch64 GPR `r`.
% local
xa_sba_li32(R, V, Acc) ->
    Lo = (V band 65535),
    Hi = ((V bsr 16) band 65535),
    case (Hi == 0) of
        true -> al_cons([movz, R, Lo, 0], Acc);
        false -> [[movk, R, Hi, 1] | al_cons([movz, R, Lo, 0], Acc)]
    end.

%% Broadcast 32-bit constant `v` into NEON `s4` vector register `vd` via `x14`.
% local
xa_sba_dup(Vd, V, Acc) ->
    al_cons(['v-dup-gpr', s4, Vd, 14], xa_sba_li32(14, V, Acc)).

%% Broadcast space-separated `vd val` pairs from string `s[i..n)`.
% local
xa_sba_dups_lp(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            S1 = string_find(S, " ", I),
            S2 = string_find(S, " ", al_wrap((S1 + 1))),
            E = case (S2 < 0) of
                true -> N;
                false -> S2
            end,
            xa_sba_dups_lp(
                S,
                al_wrap((E + 1)),
                N,
                xa_sba_dup(xa_sba_du(S, I, S1, 0), xa_sba_du(S, al_wrap((S1 + 1)), E, 0), Acc)
            )
    end.

%% Broadcast space-separated `vd val` pairs from string `s` onto `acc`.
% local
xa_sba_dups(S, Acc) ->
    case (S =:= "") of
        true -> Acc;
        false -> xa_sba_dups_lp(S, 0, al_len(S), Acc)
    end.

%% Emit NEON `shl.4s vd, vn, #s`.
% local
xa_sba_shl(Vd, Vn, S, Acc) ->
    al_cons(xa_r4a_r2((1327518720 bor al_wrap((S bsl 16))), Vd, Vn), Acc).

%% Emit NEON `sshr.4s vd, vn, #s`.
% local
xa_sba_sshr(Vd, Vn, S, Acc) ->
    al_cons(xa_r4a_r2((1327498240 bor al_wrap((al_wrap((32 - S)) bsl 16))), Vd, Vn), Acc).

%% Emit NEON unsigned 32x32->64 high-multiply `(vn * vm) >> sh` into `vd` using scratch `t0, t1`.
% local
xa_sba_mulhi(Vd, Vn, Vm, Sh, T0, T1, Acc) ->
    A0 = [xa_r4a_r3(1856028672, T1, Vn, Vm) | al_cons(xa_r4a_r3(782286848, T0, Vn, Vm), Acc)],
    case (Sh == 32) of
        true -> al_cons(xa_r4a_r3(1317033984, Vd, T0, T1), A0);
        false ->
            Shw = (1866466304 bor al_wrap((al_wrap((64 - Sh)) bsl 16))),
            [xa_r4a_r3(1317017600, Vd, T0, T1) | [xa_r4a_r2(Shw, T1, T1) | al_cons(xa_r4a_r2(Shw, T0, T0), A0)]]
    end.

%% Emit branchless lane-wise `vx == 0 ? 1 : 0` into `vd` (`vz = 0`, `v1 = 1`).
% local
xa_sba_isz(Vd, Vx, Vz, V1, Vt, Acc) ->
    [['v-eor', b16, Vd, Vd, V1] | [['v-ushr', s4, Vd, Vd, 31] | [['v-orr', b16, Vd, Vx, Vt] | al_cons(['v-sub', s4, Vt, Vz, Vx], Acc)]]].

%% Emit 4-key scalar `fmix64` spilling lo32 / (hi32 | 1) to `[sp + 0..31]`.
% local
xa_sba_fmix4(K, Acc) ->
    case (K >= 4) of
        true -> Acc;
        false ->
            xa_sba_fmix4(
                (K + 1),
                al_cons(['str-w', 6, 31, (16 + (K * 4))], xa_sba_s(
                    "ubfm 6 6 32 63;movz 7 1 0;or 6 6 7",
                    al_cons(['str-w', 6, 31, (K * 4)], xa_sba_s(
                        "eor-r 6 6 14;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 12;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 13;ubfm 7 6 33 63;eor-r 6 6 7",
                        al_cons(['ldr-x', 6, 2, (K * 8)], Acc)
                    ))
                ))
            )
    end.

%% Emit 4-lane NEON Murmur3 finalizer + Lemire fast-range column index into `vd`.
% local
xa_sba_col4(Vd, Vn, Acc) ->
    xa_sba_mulhi(
        Vd,
        Vd,
        22,
        32,
        4,
        5,
        begin
            _Th1 = Acc,
            _Th2 = al_cons(['v-ushr', s4, 4, Vn, 16], _Th1),
            _Th3 = al_cons(['v-eor', b16, Vd, Vn, 4], _Th2),
            _Th4 = al_cons(['v-mul', s4, Vd, Vd, 20], _Th3),
            _Th5 = al_cons(['v-ushr', s4, 4, Vd, 13], _Th4),
            _Th6 = al_cons(['v-eor', b16, Vd, Vd, 4], _Th5),
            _Th7 = al_cons(['v-mul', s4, Vd, Vd, 21], _Th6),
            _Th8 = al_cons(['v-ushr', s4, 4, Vd, 16], _Th7),
            al_cons(['v-eor', b16, Vd, Vd, 4], _Th8)
        end
    ).

%% Emit one CMS3 row saturating-add (`add-p`) or running-min lookup for lane offset `o`.
% local
xa_sba_cms_row(R, O, Base, AddP, Acc) ->
    xa_sba_s(
        case al_truthy(AddP) of
            true -> "ldr-w 7 6 0;sbfm 7 7 0 31;add-r 7 7 15;cmp-r 7 16;csel 7 16 7 \"gt\";str-w 7 6 0";
            false -> case (R == 0) of
                true -> "ldr-w 7 6 0;sbfm 7 7 0 31";
                false -> "ldr-w 8 6 0;sbfm 8 8 0 31;cmp-r 8 7;csel 7 8 7 \"lt\""
            end
        end,
        [['add-r', 6, Base, 6] | [[ubfm, 6, 6, 62, 61] | al_cons(['ldr-w', 6, 31, ((R * 16) + O)], Acc)]]
    ).

%% Apply 4-key CMS3 row updates or unbiased min-sum accumulation across all 3 rows.
% local
xa_sba_cms_apply4(J, AddP, Acc) ->
    case (J >= 4) of
        true -> Acc;
        false ->
            O = (J * 4),
            A1 = begin
                _Th1 = Acc,
                _Th2 = xa_sba_cms_row(0, O, 1, AddP, _Th1),
                _Th3 = xa_sba_cms_row(1, O, 10, AddP, _Th2),
                xa_sba_cms_row(2, O, 11, AddP, _Th3)
            end,
            xa_sba_cms_apply4(
                (J + 1),
                AddP,
                case al_truthy(AddP) of
                    true -> A1;
                    false -> xa_sba_s("add-r 7 7 16;add-r 15 15 7", A1)
                end
            )
    end.

%% Emit 4-key NEON CMS3 add (`add-p = t`) or query-sum (`add-p = nil`) loop body.
% local
xa_sba_cms_loop(LblL, AddP, Acc) ->
    _Th1 = al_cons([lbl, LblL], Acc),
    _Th2 = xa_sba_fmix4(0, _Th1),
    _Th3 = xa_sba_s("add-i 2 2 32;lq 0 31 0;lq 1 31 16;v-add s4 2 0 1;v-add s4 3 2 1", _Th2),
    _Th4 = xa_sba_col4(0, 0, _Th3),
    _Th5 = xa_sba_col4(2, 2, _Th4),
    _Th6 = xa_sba_col4(3, 3, _Th5),
    _Th7 = xa_sba_s("sq 0 31 0;sq 2 31 16;sq 3 31 32", _Th6),
    _Th8 = xa_sba_cms_apply4(0, AddP, _Th7),
    _Th9 = al_cons(['sub-i', 17, 17, 4], _Th8),
    _Th10 = al_cons([cbnz, 17, LblL], _Th9),
    xa_sba_s(
        case al_truthy(AddP) of
            true -> "add-i 31 31 64;mov-rr 0 4;b .Lqh";
            false -> "add-i 31 31 64;mov-rr 0 15;b .Lqh"
        end,
        _Th10
    ).

%% Emit one unary or binary 4-lane NEON vector loop arm (`op` in `2..6`).
% local
xa_sba_op_loop(Le, Ll, TwoP, Pre, Body, Acc) ->
    _Th1 = al_cons([lbl, Le], Acc),
    _Th2 = xa_sba_s(
        case al_truthy(TwoP) of
            true -> "mov-rr 6 2;mov-rr 7 3;mov-rr 8 1;mov-rr 9 4";
            false -> "mov-rr 6 2;mov-rr 7 1;mov-rr 8 4"
        end,
        _Th1
    ),
    _Th3 = xa_sba_dups(Pre, _Th2),
    _Th4 = al_cons([lbl, Ll], _Th3),
    _Th5 = xa_sba_s(
        case al_truthy(TwoP) of
            true -> "ldr-q 0 6 0;ldr-q 1 7 0";
            false -> "ldr-q 0 6 0"
        end,
        _Th4
    ),
    _Th6 = xa_sba_s(Body, _Th5),
    _Th7 = xa_sba_s(
        case al_truthy(TwoP) of
            true -> "str-q 0 8 0;add-i 6 6 16;add-i 7 7 16;add-i 8 8 16;sub-i 9 9 4";
            false -> "str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4"
        end,
        _Th6
    ),
    _Th8 = al_cons([
    cbnz,
    case al_truthy(TwoP) of
        true -> 9;
        false -> 8
    end,
    Ll
], _Th7),
    xa_sba_s("mov-rr 0 4;b .Lqh", _Th8).

%% Emit AArch64 NEON `rt_simd_batch_hw(x0=opm, x1=p0, x2=p1, x3=p2, x4=p3, x5=p4) -> x0`.
% local
xa_a64_simd_batch_ir(Lbl) ->
    lists:reverse(begin
    _Th1 = [[lbl, Lbl]],
    _Th2 = xa_sba_s(
        "ubfm 0 0 0 7;cmp-i 0 0;bcond \"eq\" .Lq5b;cmp-i 0 1;bcond \"eq\" .Lq5c;cmp-i 0 2;bcond \"eq\" .Lq5d;cmp-i 0 3;bcond \"eq\" .Lq5e;cmp-i 0 4;bcond \"eq\" .Lq5f;cmp-i 0 5;bcond \"eq\" .Lq5g;cmp-i 0 6;bcond \"eq\" .Lq5h;cmp-i 0 7;bcond \"eq\" .Lq5i;cmp-i 0 8;bcond \"eq\" .Lq5j;movz 0 0 0;b .Lqh;lbl .Lq5b;mov-rr 6 2;mov-rr 7 4",
        _Th1
    ),
    _Th3 = xa_sba_dups("16 1887938 17 0", _Th2),
    _Th4 = xa_sba_s(
        "lbl .Lq5k;lq 0 6 0;a 0 0 16;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;nz 7 .Lq5k;r2 1857071104 0 17;r2 505806848 8 0",
        _Th3
    ),
    _Th5 = xa_sba_li32(9, 74217275, _Th4),
    _Th6 = xa_sba_s("cmp-r 8 9;bcond \"hi\" .LqB;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4", _Th5),
    _Th7 = xa_sba_dups(
        "16 1888244 17 30103606 18 146097 19 2939745 20 1461 21 2141 22 197913 23 31345 24 3 25 100 26 3200 27 12 28 1",
        _Th6
    ),
    _Th8 = xa_sba_s("lbl .Lq5l;lq 0 6 0;a 0 0 16", _Th7),
    _Th9 = xa_sba_shl(0, 0, 2, _Th8),
    _Th10 = xa_sba_s("a 0 0 24", _Th9),
    _Th11 = xa_sba_mulhi(1, 0, 17, 42, 2, 3, _Th10),
    _Th12 = xa_sba_s("m 2 1 18;s 0 0 2;u 0 0 2", _Th11),
    _Th13 = xa_sba_shl(0, 0, 2, _Th12),
    _Th14 = xa_sba_s("a 0 0 24", _Th13),
    _Th15 = xa_sba_mulhi(2, 0, 19, 32, 3, 4, _Th14),
    _Th16 = xa_sba_s("m 3 2 20;s 0 0 3;u 0 0 2;m 0 0 21;a 0 0 22;u 3 0 16", _Th15),
    _Th17 = xa_sba_shl(0, 0, 16, _Th16),
    _Th18 = xa_sba_s(
        "u 0 0 16;m 0 0 23;u 0 0 26;a 0 0 28;a 4 3 24;u 4 4 4;m 5 1 25;a 5 5 2;a 5 5 4;s 5 5 26;m 1 4 27;s 3 3 1",
        _Th17
    ),
    _Th19 = xa_sba_shl(5, 5, 9, _Th18),
    _Th20 = xa_sba_shl(3, 3, 5, _Th19),
    _Th21 = xa_sba_s(
        "o 5 5 3;o 0 5 0;sq 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;nz 8 .Lq5l;mov-rr 0 4;b .Lqh;lbl .Lq5c;mov-rr 6 2;mov-rr 7 4",
        _Th20
    ),
    _Th22 = xa_sba_dups("16 0 17 0 18 3199 19 83887 20 100 21 3 22 1 23 0 24 2 25 14", _Th21),
    _Th23 = xa_sba_s("lbl .Lq5m;lq 0 6 0", _Th22),
    _Th24 = xa_sba_sshr(1, 0, 9, _Th23),
    _Th25 = xa_sba_shl(2, 0, 23, _Th24),
    _Th26 = xa_sba_s("u 2 2 28", _Th25),
    _Th27 = xa_sba_shl(0, 0, 27, _Th26),
    _Th28 = xa_sba_s("u 0 0 27;a 3 1 18;r3 1856005120 16 16 3;s 4 2 22", _Th27),
    _Th29 = xa_sba_shl(4, 4, 2, _Th28),
    _Th30 = xa_sba_s(
        "r3 1856005120 17 17 4;s 4 0 22;r3 1856005120 17 17 4;a 3 3 22;u 4 3 2;m 5 4 19;u 5 5 21;n 1 3 21",
        _Th29
    ),
    _Th31 = xa_sba_isz(1, 1, 23, 22, 4, _Th30),
    _Th32 = xa_sba_s("m 4 5 20;s 3 3 4;s 4 23 3;o 3 3 4;u 3 3 31;n 5 5 21", _Th31),
    _Th33 = xa_sba_isz(5, 5, 23, 22, 4, _Th32),
    _Th34 = xa_sba_s("o 3 3 5;n 1 1 3;s 3 2 24", _Th33),
    _Th35 = xa_sba_isz(3, 3, 23, 22, 4, _Th34),
    _Th36 = xa_sba_s("u 4 2 3;a 4 2 4;n 4 4 22;a 0 0 25;s 0 0 4", _Th35),
    _Th37 = xa_sba_shl(5, 3, 1, _Th36),
    _Th38 = xa_sba_s(
        "n 3 3 1;s 5 5 3;a 0 0 5;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;nz 7 .Lq5m;r2 1857071104 0 16;r2 505806848 8 0",
        _Th37
    ),
    _Th39 = xa_sba_li32(9, 203199, _Th38),
    _Th40 = xa_sba_s(
        "cmp-r 8 9;bcond \"hi\" .LqB;r2 1857071104 0 17;r2 505806848 8 0;cmp-i 8 44;bcond \"hi\" .LqB;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4",
        _Th39
    ),
    _Th41 = xa_sba_dups("16 3200 20 153 22 13108 23 365 25 1888245 26 12", _Th40),
    _Th42 = xa_sba_s("lbl .Lq5n;lq 0 6 0", _Th41),
    _Th43 = xa_sba_sshr(1, 0, 9, _Th42),
    _Th44 = xa_sba_shl(2, 0, 23, _Th43),
    _Th45 = xa_sba_s("u 2 2 28", _Th44),
    _Th46 = xa_sba_shl(0, 0, 27, _Th45),
    _Th47 = xa_sba_s(
        "u 0 0 27;s 3 2 21;u 3 3 31;s 1 1 3;a 1 1 16;u 4 1 2;m 5 4 19;u 5 5 21;s 4 4 5;u 5 5 2;a 4 4 5;s 2 2 21;m 5 3 26;a 2 2 5;m 2 2 20;a 2 2 24;m 2 2 22;u 2 2 16;m 1 1 23;a 1 1 4;a 2 2 0;a 0 1 2;s 0 0 25;sq 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;nz 8 .Lq5n;mov-rr 0 4;b .Lqh",
        _Th46
    ),
    _Th48 = xa_sba_op_loop(
        ".Lq5d",
        ".Lq65",
        true,
        "16 2147483648",
        "e 0 0 16;e 1 1 16;r3 1855982592 0 0 1;e 0 0 16",
        _Th47
    ),
    _Th49 = xa_sba_op_loop(".Lq5e", ".Lq66", true, "", "v-smin s4 0 0 1", _Th48),
    _Th50 = xa_sba_op_loop(".Lq5f", ".Lq67", nil, "", "r2 1329005568 0 0", _Th49),
    _Th51 = xa_sba_op_loop(".Lq5g", ".Lq68", nil, "", "r2 1329026048 0 0;u 0 0 28", _Th50),
    _Th52 = xa_sba_op_loop(".Lq5h", ".Lq69", nil, "", "r2 1329288192 0 0;u 0 0 27", _Th51),
    _Th53 = xa_sba_s(
        "lbl .Lq5i;b .Lq5o;lbl .Lq5j;lbl .Lq5o;sub-i 31 31 64;ubfm 10 3 62 61;add-r 10 1 10;ubfm 11 3 61 60;add-r 11 1 11;movz 12 36045 0;movk 12 60757 1;movk 12 45015 2;movk 12 65361 3;movz 13 60499 0;movk 13 6789 1;movk 13 47614 2;movk 13 50382 3;mov-rr 17 4",
        _Th52
    ),
    _Th54 = xa_sba_dups("20 2246822507 21 3266489909", _Th53),
    _Th55 = xa_sba_s("v-dup-gpr s4 22 3;cmp-i 0 8;bcond \"eq\" .Lq5p;ldr-x 14 5 0;ldr-x 15 5 8", _Th54),
    _Th56 = xa_sba_li32(16, 2147483647, _Th55),
    _Th57 = xa_sba_cms_loop(".Lq6a", true, _Th56),
    _Th58 = xa_sba_s("lbl .Lq5p;mov-rr 14 5;movz 15 0 0", _Th57),
    _Th59 = xa_sba_li32(16, 2147483648, _Th58),
    _Th60 = xa_sba_cms_loop(".Lq6b", nil, _Th59),
    xa_sba_s("lbl .LqB;movn 0 0 0;lbl .Lqh;str-x 31 28 224;ret", _Th60)
end).

%% Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
xa_a64_r5_media_leaf_ir(Fname, Lbl) ->
    case (Fname =:= "rt_r5_png_unfilter_hw") of
        true -> xa_r5a_png_unfilter_ir(Lbl);
        false -> case (Fname =:= "rt_r5_media_ext_hw") of
            true -> xa_r5a_media_ext_ir(Lbl);
            false -> case (Fname =:= "rt_r5_inflate_hw") of
                true -> xa_r5a_inflate_ir(Lbl);
                false -> case (Fname =:= "rt_r5_color_hw") of
                    true -> xa_r5a_color_ir(Lbl);
                    false -> case (Fname =:= "rt_r5_jdec_hw") of
                        true -> xa_r5a_jdec_ir(Lbl);
                        false -> case (Fname =:= "rt_r5_jenc_hw") of
                            true -> xa_r5a_jenc_ir(Lbl);
                            false -> case (Fname =:= "rt_r5_vp8l_xform_hw") of
                                true -> xa_r5a_vp8l_xform_ir(Lbl);
                                false -> case (Fname =:= "rt_r5_idct8x8_hw") of
                                    true -> xa_r5a_idct8x8_ir(Lbl);
                                    false -> case (Fname =:= "rt_r5_fdct8x8_hw") of
                                        true -> xa_r5a_fdct8x8_ir(Lbl);
                                        false -> case (Fname =:= "rt_r5_vp8_lpf_hw") of
                                            true -> xa_r5a_vp8_lpf_ir(Lbl);
                                            false -> case (Fname =:= "rt_simd_batch_hw") of
                                                true -> xa_a64_simd_batch_ir(Lbl);
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
%% Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
% local
xa_r5a_vp8l_reload() ->
    ['set!', bw, [shr, [load, i64, ['i64->ptr', rp], [shr, q, 3]], ['and', q, 7]]].

%% Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss.
% local
xa_r5a_vp8l_look(Off, IsB) ->
    [progn, ['set!', e, [zext, i64, [load, i32, ['i64->ptr', vt], ['+', Off, [shl, ['and', bw, 1023], 2]]]]], ['if', ['==', ['and', case al_truthy(IsB) of
    true -> [shr, e, 8];
    false -> e
end, 15], 15], ['let*', [[sb, i64, case al_truthy(IsB) of
    true -> ['and', e, 7];
    false -> ['and', [shr, e, 4], 7]
end], [ix, i64, ['+', ['and', [shr, e, case al_truthy(IsB) of
    true -> 12;
    false -> 8
end], 65535], ['and', [shr, bw, 10], ['-', [shl, 1, sb], 1]]]]], ['if', ['or', ['<', sb, 1], ['>', sb, 5], ['u>=', ix, sec_len]], ['set!', e, 0], ['set!', e, [zext, i64, [load, i32, ['i64->ptr', secp], [shl, ix, 2]]]]]]]].

%% Consumes the low `ln` bits of bw (advancing q by ln).
% local
xa_r5a_vp8l_eat(Ln) ->
    ['let', [[k, i64, Ln]], ['set!', q, ['+', q, k]], ['set!', bw, [shr, bw, k]]].

%% Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl).
% local
xa_r5a_vp8l_prefix(Code, V, Rl) ->
    ['if', ['u<', Code, 4], ['set!', V, ['+', Code, 1]], ['let', [[eb, i64, [shr, ['-', Code, 2], 1]]], case al_truthy(Rl) of
    true -> xa_r5a_vp8l_reload();
    false -> [progn]
end, ['set!', V, ['+', ['+', [shl, ['+', 2, ['and', Code, 1]], eb], ['and', bw, ['-', [shl, 1, eb], 1]]], 1]], xa_r5a_vp8l_eat(eb)]].

%% Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1.
% local
xa_r5a_vp8l_emit() ->
    [
        progn,
        [store, i32, ['i64->ptr', dp], [shl, i, 2], [trunc, i32, px]],
        [
            'if',
            ['>', cb, 0],
            [
                store,
                i32,
                ['i64->ptr', ccp],
                [shl, [shr, ['and', ['*', px, 506832829], 4294967295], ccsh], 2],
                [trunc, i32, px]
            ]
        ],
        ['set!', i, ['+', i, 1]],
        ['set!', p, q]
    ].

%% Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference.
% local
xa_r5a_vp8l_lz77() ->
    [
        'if',
        ['or', ['u>', dist, i], ['u>', ml, ['-', n, i]]],
        ['set!', st, -10],
        [
            'let',
            [[k, i64, 0]],
            [
                while,
                ['<', k, ml],
                ['set!', px, [zext, i64, [load, i32, ['i64->ptr', dp], [shl, ['-', ['+', i, k], dist], 2]]]],
                [store, i32, ['i64->ptr', dp], [shl, ['+', i, k], 2], [trunc, i32, px]],
                [
                    'if',
                    ['>', cb, 0],
                    [
                        store,
                        i32,
                        ['i64->ptr', ccp],
                        [shl, [shr, ['and', ['*', px, 506832829], 4294967295], ccsh], 2],
                        [trunc, i32, px]
                    ]
                ],
                ['set!', k, ['+', k, 1]]
            ],
            ['set!', i, ['+', i, ml]],
            ['set!', p, q]
        ]
    ].

%% Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference.
% local
xa_r5a_vp8l_copy() ->
    ['if', ['u>=', sym, 280], ['if', ['u>=', ['-', sym, 280], cc_sz], ['set!', st, 2], [progn, ['set!', px, [zext, i64, [load, i32, ['i64->ptr', ccp], [shl, ['-', sym, 280], 2]]]], xa_r5a_vp8l_emit()]], ['let', [[lc, i64, ['-', sym, 256]], [ml, i64, 0], [dc, i64, 0], [dv, i64, 0], [dist, i64, 0]], xa_r5a_vp8l_prefix(lc, ml, nil), xa_r5a_vp8l_look(16384, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', dc, ['and', [shr, e, 4], 63]], xa_r5a_vp8l_eat(['and', e, 15]), ['if', ['u>=', dc, 40], ['set!', st, 2], [progn, xa_r5a_vp8l_prefix(dc, dv, true), ['if', ['>', dv, 120], ['set!', dist, ['-', dv, 120]], ['let', [[b, i64, [zext, i64, [load, i8, ['i64->ptr', pp], ['-', dv, 1]]]]], ['set!', dist, ['+', ['*', [shr, b, 4], w], ['-', 8, ['and', b, 15]]]], ['if', ['<', dist, 1], ['set!', dist, 1]]]], xa_r5a_vp8l_lz77()]]]]]].

%% Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel.
% local
xa_r5a_vp8l_rba() ->
    [progn, xa_r5a_vp8l_look(4096, nil), ['if', ['==', e, 0], ['set!', st, 2], ['let', [[r, i64, ['and', [shr, e, 16], 255]]], xa_r5a_vp8l_eat(['and', e, 15]), xa_r5a_vp8l_look(8192, true), ['if', ['==', e, 0], ['set!', st, 2], ['let', [[b, i64, ['and', e, 255]]], ['set!', q, ['+', q, ['and', [shr, e, 8], 15]]], xa_r5a_vp8l_reload(), xa_r5a_vp8l_look(12288, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', q, ['+', q, ['and', e, 15]]], ['set!', px, ['or', ['and', e, 4278190080], ['or', [shl, r, 16], ['or', [shl, g, 8], b]]]], xa_r5a_vp8l_emit()]]]]]]].

%% Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body.
% local
xa_r5a_vp8l_m12() ->
    [progn, xa_r5a_vp8l_look(0, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', sym, ['and', [shr, e, 4], 4095]], xa_r5a_vp8l_eat(['and', e, 15]), ['if', ['u>=', sym, 256], xa_r5a_vp8l_copy(), ['let', [[g, i64, sym]], ['if', ['==', mode, 1], [progn, ['set!', px, ['or', cpx, [shl, g, 8]]], xa_r5a_vp8l_emit()], xa_r5a_vp8l_rba()]]]]]].

%% Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion).
% local
xa_r5a_vp8l_m0() ->
    [progn, ['set!', e, [zext, i64, [load, i32, ['i64->ptr', vt], [shl, ['and', bw, 1023], 2]]]], ['let', [[g, i64, -1], [r, i64, -1], [sec, i64, 0]], ['if', ['and', ['u<', e, 16777216], ['==', ['and', e, 15], 15]], ['let*', [[sb, i64, ['and', [shr, e, 4], 7]], [ix, i64, ['+', ['and', [shr, e, 8], 65535], ['and', [shr, bw, 10], ['-', [shl, 1, sb], 1]]]]], ['set!', sec, 1], ['if', ['or', ['<', sb, 1], ['>', sb, 5], ['u>=', ix, sec_len]], ['set!', e, 0], ['set!', e, [zext, i64, [load, i32, ['i64->ptr', secp], [shl, ix, 2]]]]]]], ['if', ['==', e, 0], ['set!', st, 2], ['if', ['!=', ['and', e, 2147483648], 0], [progn, ['set!', sym, ['and', [shr, e, 4], 4095]], ['if', ['u<', sym, 256], ['set!', st, 2], [progn, xa_r5a_vp8l_eat(['and', e, 15]), xa_r5a_vp8l_copy()]]], [progn, ['set!', g, ['and', [shr, e, 8], 255]], ['if', ['and', ['==', sec, 0], ['u>=', e, 16777216]], ['set!', r, ['and', [shr, e, 16], 255]]], xa_r5a_vp8l_eat(['and', e, 15]), ['if', ['<', r, 0], [progn, xa_r5a_vp8l_look(4096, nil), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', r, ['and', [shr, e, 16], 255]], xa_r5a_vp8l_eat(['and', e, 15])]]]], ['if', ['>=', r, 0], [progn, xa_r5a_vp8l_look(8192, true), ['if', ['==', e, 0], ['set!', st, 2], [progn, ['set!', q, ['+', q, ['and', [shr, e, 8], 15]]], ['set!', px, ['or', ['and', e, 4278190335], ['or', [shl, r, 16], [shl, g, 8]]]], xa_r5a_vp8l_emit()]]]]]]]]].

%% Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid.
% local
xa_r5a_vp8l_tile() ->
    [
        'if',
        ['u>=', i, n],
        ['set!', st, 1],
        [
            'let*',
            [[y, i64, [udiv, i, w]], [x, i64, ['-', i, ['*', y, w]]], [gid, i64, 0]],
            [
                'if',
                ['==', sh, 0],
                ['set!', tend, n],
                [
                    'let',
                    [[xe, i64, [shl, ['+', [shr, x, sh], 1], sh]]],
                    [
                        'set!',
                        gid,
                        [
                            zext,
                            i64,
                            [
                                load,
                                i32,
                                ['i64->ptr', pp],
                                ['+', moff, [shl, ['+', ['*', [shr, y, sh], stride], [shr, x, sh]], 2]]
                            ]
                        ]
                    ],
                    ['set!', tend, ['+', ['-', i, x], ['if', ['u<', xe, w], xe, w]]]
                ]
            ],
            [
                'if',
                ['u>=', gid, cnt],
                ['set!', st, 2],
                [
                    progn,
                    ['set!', mode, [zext, i64, [load, i32, ['i64->ptr', pp], ['+', 128, [shl, gid, 3]]]]],
                    ['set!', cpx, [zext, i64, [load, i32, ['i64->ptr', pp], ['+', 132, [shl, gid, 3]]]]],
                    ['set!', vt, ['+', pp, ['+', vtabs_off, ['*', gid, 20480]]]]
                ]
            ]
        ]
    ].

%% Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub).
xa_r5a_vp8l_port_body() ->
    ['let*', [[stp, i64, ['+', dp, st_off]], [p, i64, p0], [i, i64, i0], [n, i64, n0], [cb, i64, cb0], [w, i64, w0], [sh, i64, sh0], [stride, i64, str0], [sec_len, i64, [shr, ['-', plen, ['+', vtabs_off, ['*', cnt, 20480]]], 2]], [secp, i64, ['+', pp, ['+', vtabs_off, ['*', cnt, 20480]]]], [ccp, i64, ['+', dp, [shl, n, 2]]], [ccsh, i64, ['-', 32, cb]], [safe, i64, [shl, ['-', send, 16], 3]], [st, i64, 0], [tend, i64, 0], [mode, i64, 0], [cpx, i64, 0], [vt, i64, 0], [q, i64, 0], [bw, i64, 0], [e, i64, 0], [sym, i64, 0], [px, i64, 0]], [while, ['==', st, 0], ['if', ['u>=', i, tend], xa_r5a_vp8l_tile(), ['if', ['u>', p, safe], ['set!', st, 1], [progn, ['set!', q, p], xa_r5a_vp8l_reload(), ['if', ['==', mode, 0], xa_r5a_vp8l_m0(), xa_r5a_vp8l_m12()]]]]], ['let', [[y, i64, [udiv, i, w]]], [store, i64, ['i64->ptr', stp], 0, p], [store, i64, ['i64->ptr', stp], 8, i], [store, i64, ['i64->ptr', stp], 16, ['-', i, ['*', y, w]]], [store, i64, ['i64->ptr', stp], 24, y], [store, i64, ['i64->ptr', stp], 72, st]]].

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

