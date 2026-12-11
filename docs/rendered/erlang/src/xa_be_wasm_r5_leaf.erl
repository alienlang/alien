% [Alien pure view (erlang) | 42 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_r5_media_leaf_rec/1]).

%% Emit a 0xFD-prefixed SIMD128 memory instruction with (align, offset) memarg.
% local
xa_r5w_vmem(Sub, Align, Off, Acc) ->
    xa_obj_wasm_uleb(Off, xa_obj_wasm_uleb(Align, xa_obj_wasm_simd(Sub, Acc))).

%% Emit v128.load align=0 offset=off.
% local
xa_r5w_vld(Off, Acc) ->
    xa_r5w_vmem(0, 0, Off, Acc).

%% Emit v128.store align=0 offset=off.
% local
xa_r5w_vst(Off, Acc) ->
    xa_r5w_vmem(11, 0, Off, Acc).

%% Emit v128.load32_zero align=0 offset=off (sub=92).
% local
xa_r5w_vld32z(Off, Acc) ->
    xa_r5w_vmem(92, 0, Off, Acc).

%% Emit v128.load64_zero align=0 offset=off (sub=93).
% local
xa_r5w_vld64z(Off, Acc) ->
    xa_r5w_vmem(93, 0, Off, Acc).

%% Emit v128.store16/32/64_lane (sub=89/90/91) align=0 offset=off lane=lane.
% local
xa_r5w_vst_lane(Sub, Off, Lane, Acc) ->
    al_cons(Lane, xa_r5w_vmem(Sub, 0, Off, Acc)).

%% Emit i8x16.shuffle (sub=13) with 16 lane bytes.
% local
xa_r5w_shuf(Lanes, Acc) ->
    xa_obj_wasm_simd_bytes(13, Lanes, Acc).

%% Emit v128.const with 16 raw immediate bytes.
% local
xa_r5w_vconst(Bs, Acc) ->
    xa_obj_wasm_simd_bytes(12, Bs, Acc).

%% Emit local.set dst (i32.wrap_i64 (local.get src)).
% local
xa_r5w_wrap(Src, Dst, Acc) ->
    xa_be_wasm_asm(Acc, lget(Src), op(167), lset(Dst)).

%% Emit local.set loc (i32.add (local.get loc) (i32.const imm)).
% local
xa_r5w_add32(Loc, Imm, Acc) ->
    xa_be_wasm_asm(Acc, lget(Loc), i32(Imm), op(106), lset(Loc)).

%% Emit a list of n repeated valtype bytes onto acc.
% local
xa_r5w_rep(N, Vt, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_r5w_rep(al_wrap((N - 1)), Vt, al_cons(Vt, Acc))
    end.

%% Emit exact 3-byte (bpp==3) or 4-byte (bpp==4) store of i32 local `vloc` to [dp=local 6], advance by bpp=local 10.
%% Params/locals: 6=dp, 7=rp, 8=pp, 9=rb, 10=bpp, 11=done, vloc=pixel i32.
% local
xa_r5w_png_st_px(Vloc, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(10),
        i32(3),
        op(70),
        nil,
        lget(6),
        lget(Vloc),
        op(59),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        lget(6),
        lget(Vloc),
        i32(16),
        op(118),
        op(58),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(2),
        else_(),
        lget(6),
        lget(Vloc),
        op(54),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        end_(),
        lget(6),
        lget(10),
        op(106),
        lset(6),
        lget(7),
        lget(10),
        op(106),
        lset(7),
        lget(8),
        lget(10),
        op(106),
        lset(8),
        lget(11),
        lget(10),
        op(106),
        ltee(11),
        i32(4),
        op(106),
        lget(9),
        op(77),
        xa_obj_wasm_br_if(0)
    ).

%% Emit SIMD128 `rt_r5_png_unfilter_hw(fbm, dp, rp, pp, rb) -> done`.
%% Accelerates Up (16B/iter across all bpp) + Sub/FirstPaeth/Avg/FirstAvg/Paeth for bpp in {3, 4} (exact 3B stores).
% local
xa_r5w_png_unfilter_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r5w_wrap(0, 5),
        xa_r5w_wrap(1, 6),
        xa_r5w_wrap(2, 7),
        xa_r5w_wrap(3, 8),
        xa_r5w_wrap(4, 9),
        lget(5),
        i32(4),
        op(118),
        i32(15),
        op(113),
        lset(10),
        lget(5),
        i32(15),
        op(113),
        lset(5),
        i32(0),
        lset(11),
        lget(5),
        i32(2),
        op(70),
        nil,
        lget(9),
        i32(16),
        op(79),
        nil,
        lget(9),
        i32(-16),
        op(113),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(7),
        xa_r5w_vld(0),
        lget(8),
        xa_r5w_vld(0),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(6, 16),
        xa_r5w_add32(7, 16),
        xa_r5w_add32(8, 16),
        lget(12),
        i32(16),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        end_(),
        else_(),
        lget(9),
        i32(4),
        op(79),
        lget(10),
        i32(3),
        op(70),
        lget(10),
        i32(4),
        op(70),
        op(114),
        op(113),
        nil,
        lget(5),
        i32(4),
        op(70),
        nil,
        i32(0),
        xa_obj_wasm_simd(17),
        ltee(13),
        lset(14),
        i32(255),
        xa_obj_wasm_simd(16),
        lset(21),
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        lset(15),
        lget(8),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        lset(16),
        lget(16),
        lget(14),
        xa_obj_wasm_simd(145),
        ltee(17),
        lget(13),
        lget(14),
        xa_obj_wasm_simd(145),
        ltee(18),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(128),
        lset(19),
        lget(17),
        xa_obj_wasm_simd(128),
        lset(17),
        lget(18),
        xa_obj_wasm_simd(128),
        lset(18),
        lget(17),
        lget(18),
        xa_obj_wasm_simd(150),
        lget(19),
        xa_obj_wasm_simd(150),
        lset(20),
        lget(13),
        lget(16),
        lget(14),
        lget(18),
        lget(20),
        xa_obj_wasm_simd(45),
        xa_obj_wasm_simd(82),
        lget(17),
        lget(20),
        xa_obj_wasm_simd(45),
        xa_obj_wasm_simd(82),
        lget(15),
        xa_obj_wasm_simd(142),
        lget(21),
        xa_obj_wasm_simd(78),
        ltee(13),
        lget(13),
        xa_obj_wasm_simd(102),
        xa_obj_wasm_simd_bytes(27, [0]),
        lset(12),
        lget(16),
        lset(14),
        xa_r5w_png_st_px(12),
        end_(),
        else_(),
        lget(5),
        i32(1),
        op(70),
        lget(5),
        i32(6),
        op(70),
        op(114),
        nil,
        i32(0),
        xa_obj_wasm_simd(17),
        lset(13),
        xa_obj_wasm_loop(64),
        lget(13),
        lget(7),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(13),
        xa_obj_wasm_simd_bytes(27, [0]),
        lset(12),
        xa_r5w_png_st_px(12),
        end_(),
        else_(),
        lget(5),
        i32(3),
        op(70),
        lget(5),
        i32(5),
        op(70),
        op(114),
        nil,
        i32(0),
        xa_obj_wasm_simd(17),
        ltee(13),
        lset(16),
        i32(1),
        xa_obj_wasm_simd(15),
        lset(21),
        xa_obj_wasm_loop(64),
        lget(5),
        i32(3),
        op(70),
        nil,
        lget(8),
        xa_r5w_vld32z(0),
        lset(16),
        end_(),
        lget(13),
        lget(16),
        xa_obj_wasm_simd(123),
        lget(13),
        lget(16),
        xa_obj_wasm_simd(81),
        lget(21),
        xa_obj_wasm_simd(78),
        xa_obj_wasm_simd(113),
        lget(7),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(13),
        xa_obj_wasm_simd_bytes(27, [0]),
        lset(12),
        xa_r5w_png_st_px(12),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        lget(11),
        op(173)
    ),
    [
        "rt_r5_png_unfilter_hw",
        xa_r5w_rep(5, 126, nil),
        [126],
        xa_r5w_rep(8, 127, xa_r5w_rep(9, 123, nil)),
        Body
    ].

%% Emit SIMD128 `rt_r5_vp8l_xform_hw(opm, dp, pp, px) -> done`.
%% Accelerates op 0 (SubtractGreen 4px/iter) and parallel ops 2, 3, 4, 8, 9 (4px/iter); returns 0 for serial ops.
% local
xa_r5w_vp8l_xform_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r5w_wrap(0, 4),
        xa_r5w_wrap(1, 5),
        xa_r5w_wrap(2, 6),
        xa_r5w_wrap(3, 7),
        lget(4),
        i32(255),
        op(113),
        lset(4),
        i32(0),
        lset(8),
        lget(4),
        op(69),
        nil,
        lget(7),
        i32(4),
        op(79),
        nil,
        xa_r5w_vconst([1, 255, 1, 255, 5, 255, 5, 255, 9, 255, 9, 255, 13, 255, 13, 255]),
        lset(10),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(5),
        xa_r5w_vld(0),
        ltee(11),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(14),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(5, 16),
        lget(9),
        i32(4),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        end_(),
        else_(),
        lget(4),
        i32(2),
        op(70),
        lget(4),
        i32(3),
        op(70),
        op(114),
        lget(4),
        i32(4),
        op(70),
        op(114),
        nil,
        lget(7),
        i32(4),
        op(79),
        nil,
        lget(4),
        i32(2),
        op(70),
        nil,
        xa_r5w_add32(6, 4),
        else_(),
        lget(4),
        i32(3),
        op(70),
        nil,
        xa_r5w_add32(6, 8),
        end_(),
        end_(),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(5),
        xa_r5w_vld(0),
        lget(6),
        xa_r5w_vld(0),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(5, 16),
        xa_r5w_add32(6, 16),
        lget(9),
        i32(4),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        end_(),
        else_(),
        lget(4),
        i32(8),
        op(70),
        lget(4),
        i32(9),
        op(70),
        op(114),
        nil,
        lget(7),
        i32(4),
        op(79),
        nil,
        lget(4),
        i32(9),
        op(70),
        nil,
        xa_r5w_add32(6, 4),
        end_(),
        i32(1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(6),
        xa_r5w_vld(0),
        lset(11),
        lget(6),
        xa_r5w_vld(4),
        lset(12),
        lget(5),
        lget(5),
        xa_r5w_vld(0),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(123),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(81),
        lget(10),
        xa_obj_wasm_simd(78),
        xa_obj_wasm_simd(113),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(5, 16),
        xa_r5w_add32(6, 16),
        lget(9),
        i32(4),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        lget(8),
        op(173)
    ),
    [
        "rt_r5_vp8l_xform_hw",
        xa_r5w_rep(4, 126, nil),
        [126],
        xa_r5w_rep(6, 127, xa_r5w_rep(3, 123, nil)),
        Body
    ].

%% Pack two signed 16-bit constants into one 32-bit word for i32x4.splat.
% local
xa_r5w_p16(A, B) ->
    (al_mod((A + 65536), 65536) + (al_mod((B + 65536), 65536) * 65536)).

%% Emit 8x8 i16 in-register transpose on v128 locals [base..base+7] using scratch [tmp..tmp+7].
% local
xa_r5w_tr8x8_i16(Base, Tmp, Acc) ->
    Lo16 = [0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23],
    Hi16 = [8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31],
    Lo32 = [0, 1, 2, 3, 16, 17, 18, 19, 4, 5, 6, 7, 20, 21, 22, 23],
    Hi32 = [8, 9, 10, 11, 24, 25, 26, 27, 12, 13, 14, 15, 28, 29, 30, 31],
    Lo64 = [0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23],
    Hi64 = [8, 9, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31],
    R0 = Base,
    R1 = (Base + 1),
    R2 = (Base + 2),
    R3 = (Base + 3),
    R4 = (Base + 4),
    R5 = (Base + 5),
    R6 = (Base + 6),
    R7 = (Base + 7),
    T0 = Tmp,
    T1 = (Tmp + 1),
    T2 = (Tmp + 2),
    T3 = (Tmp + 3),
    T4 = (Tmp + 4),
    T5 = (Tmp + 5),
    T6 = (Tmp + 6),
    T7 = (Tmp + 7),
    xa_be_wasm_asm(
        Acc,
        lget(R0),
        lget(R1),
        xa_r5w_shuf(Lo16),
        lset(T0),
        lget(R0),
        lget(R1),
        xa_r5w_shuf(Hi16),
        lset(T1),
        lget(R2),
        lget(R3),
        xa_r5w_shuf(Lo16),
        lset(T2),
        lget(R2),
        lget(R3),
        xa_r5w_shuf(Hi16),
        lset(T3),
        lget(R4),
        lget(R5),
        xa_r5w_shuf(Lo16),
        lset(T4),
        lget(R4),
        lget(R5),
        xa_r5w_shuf(Hi16),
        lset(T5),
        lget(R6),
        lget(R7),
        xa_r5w_shuf(Lo16),
        lset(T6),
        lget(R6),
        lget(R7),
        xa_r5w_shuf(Hi16),
        lset(T7),
        lget(T0),
        lget(T2),
        xa_r5w_shuf(Lo32),
        lset(R0),
        lget(T0),
        lget(T2),
        xa_r5w_shuf(Hi32),
        lset(R1),
        lget(T1),
        lget(T3),
        xa_r5w_shuf(Lo32),
        lset(R2),
        lget(T1),
        lget(T3),
        xa_r5w_shuf(Hi32),
        lset(R3),
        lget(T4),
        lget(T6),
        xa_r5w_shuf(Lo32),
        lset(R4),
        lget(T4),
        lget(T6),
        xa_r5w_shuf(Hi32),
        lset(R5),
        lget(T5),
        lget(T7),
        xa_r5w_shuf(Lo32),
        lset(R6),
        lget(T5),
        lget(T7),
        xa_r5w_shuf(Hi32),
        lset(R7),
        lget(R0),
        lget(R4),
        xa_r5w_shuf(Lo64),
        lset(T0),
        lget(R0),
        lget(R4),
        xa_r5w_shuf(Hi64),
        lset(T1),
        lget(R1),
        lget(R5),
        xa_r5w_shuf(Lo64),
        lset(T2),
        lget(R1),
        lget(R5),
        xa_r5w_shuf(Hi64),
        lset(T3),
        lget(R2),
        lget(R6),
        xa_r5w_shuf(Lo64),
        lset(T4),
        lget(R2),
        lget(R6),
        xa_r5w_shuf(Hi64),
        lset(T5),
        lget(R3),
        lget(R7),
        xa_r5w_shuf(Lo64),
        lset(T6),
        lget(R3),
        lget(R7),
        xa_r5w_shuf(Hi64),
        lset(T7),
        lget(T0),
        lset(R0),
        lget(T1),
        lset(R1),
        lget(T2),
        lset(R2),
        lget(T3),
        lset(R3),
        lget(T4),
        lset(R4),
        lget(T5),
        lset(R5),
        lget(T6),
        lset(R6),
        lget(T7),
        lset(R7)
    ).

%% Push i32x4.dot_i16x8_s(pA, splat(cA)) + i32x4.dot_i16x8_s(pB, splat(cB)) onto Wasm stack.
% local
xa_r5w_dot4(Pa, Ca, Pb, Cb, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(Pa),
        i32(Ca),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lget(Pb),
        i32(Cb),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        xa_obj_wasm_simd(174)
    ).

%% Store one IDCT 4-col half output lane k: hi-p=nil stores to t_k (18+k), hi-p=t narrows (t_k, hi_k) to r_k (10+k).
% local
xa_r5w_idct_st(HiP, Shift, K, Tloc, OpSign, Sloc, A) ->
    case al_truthy(HiP) of
        true ->
            xa_be_wasm_asm(
                A,
                lget((18 + K)),
                lget(Tloc),
                lget(Sloc),
                xa_obj_wasm_simd(OpSign),
                i32(Shift),
                xa_obj_wasm_simd(172),
                xa_obj_wasm_simd(133),
                lset((10 + K))
            );
        false ->
            xa_be_wasm_asm(
                A,
                lget(Tloc),
                lget(Sloc),
                xa_obj_wasm_simd(OpSign),
                i32(Shift),
                xa_obj_wasm_simd(172),
                lset((18 + K))
            )
    end.

%% Emit one 4-col IDCT half (hi-p=nil stores 8 i32x4 into t0..t7; hi-p=t narrows (t_k, hi_k) into r0..r7).
%% Locals: r0..r7 at base (10..17), t0..t7 at tmp (18..25), e0..e7 at 26..33, p0..p3 at 34..37.
% local
xa_r5w_idct_half(HiP, Bias, Shift, Acc) ->
    Shf = case al_truthy(HiP) of
        true -> [8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31];
        false -> [0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23]
    end,
    A0 = xa_be_wasm_asm(
        Acc,
        lget(10),
        lget(14),
        xa_r5w_shuf(Shf),
        lset(34),
        lget(12),
        lget(16),
        xa_r5w_shuf(Shf),
        lset(35),
        lget(17),
        lget(15),
        xa_r5w_shuf(Shf),
        lset(36),
        lget(13),
        lget(11),
        xa_r5w_shuf(Shf),
        lset(37),
        lget(34),
        i32(xa_r5w_p16(8192, 8192)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(30),
        lget(34),
        i32(xa_r5w_p16(8192, -8192)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(31),
        lget(35),
        i32(xa_r5w_p16(4433, -10704)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(32),
        lget(35),
        i32(xa_r5w_p16(10703, 4433)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(33),
        lget(30),
        lget(33),
        xa_obj_wasm_simd(174),
        i32(Bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(26),
        lget(30),
        lget(33),
        xa_obj_wasm_simd(177),
        i32(Bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(27),
        lget(31),
        lget(32),
        xa_obj_wasm_simd(174),
        i32(Bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(28),
        lget(31),
        lget(32),
        xa_obj_wasm_simd(177),
        i32(Bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(29),
        xa_r5w_dot4(36, xa_r5w_p16(-11363, 9633), 37, xa_r5w_p16(-6436, 2260)),
        lset(30),
        xa_r5w_dot4(36, xa_r5w_p16(9633, 2261), 37, xa_r5w_p16(-11362, 6437)),
        lset(31),
        xa_r5w_dot4(36, xa_r5w_p16(-6436, -11362), 37, xa_r5w_p16(-2259, 9633)),
        lset(32),
        xa_r5w_dot4(36, xa_r5w_p16(2260, 6437), 37, xa_r5w_p16(9633, 11363)),
        lset(33)
    ),
    xa_r5w_idct_st(
        HiP,
        Shift,
        7,
        26,
        177,
        33,
        xa_r5w_idct_st(
            HiP,
            Shift,
            6,
            28,
            177,
            32,
            xa_r5w_idct_st(
                HiP,
                Shift,
                5,
                29,
                177,
                31,
                xa_r5w_idct_st(
                    HiP,
                    Shift,
                    4,
                    27,
                    177,
                    30,
                    xa_r5w_idct_st(
                        HiP,
                        Shift,
                        3,
                        27,
                        174,
                        30,
                        xa_r5w_idct_st(
                            HiP,
                            Shift,
                            2,
                            29,
                            174,
                            31,
                            xa_r5w_idct_st(HiP, Shift, 1, 28, 174, 32, xa_r5w_idct_st(HiP, Shift, 0, 26, 174, 33, A0))
                        )
                    )
                )
            )
        )
    ).

%% Load 8 i64 coefficients of row `r` from `[cp + r*64]`, OR (cv+1024) into local 8, pack 8 i16s into local (10+r).
% local
xa_r5w_idct_ld_row(R, C, Acc) ->
    case (C >= 8) of
        true -> Acc;
        false ->
            xa_r5w_idct_ld_row(
                R,
                al_wrap((C + 1)),
                xa_be_wasm_asm(
                    Acc,
                    lget(6),
                    mem(41, 3, al_wrap((al_wrap((al_wrap((R * 8)) + C)) * 8))),
                    ltee(9),
                    i64(1024),
                    op(124),
                    lget(8),
                    op(132),
                    lset(8),
                    lget(9),
                    op(167),
                    xa_obj_wasm_simd_bytes(26, [C])
                )
            )
    end.

%% Load all 8 rows of i64 coefficients into v128 locals 10..17 with single-pass [-1024, 1023] range accumulator.
% local
xa_r5w_idct_ld_all(R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5w_idct_ld_all(
                al_wrap((R + 1)),
                xa_be_wasm_asm(
                    xa_r5w_idct_ld_row(R, 0, xa_be_wasm_asm(Acc, i32(0), xa_obj_wasm_simd(17))),
                    lset((10 + R))
                )
            )
    end.

%% Store 8 rows of 8 clamped u8 pixels from v128 locals 10..17 into [dp + r * stride_b].
% local
xa_r5w_idct_st_all(R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5w_idct_st_all(
                al_wrap((R + 1)),
                xa_be_wasm_asm(
                    Acc,
                    lget(4),
                    lget((10 + R)),
                    i32(128),
                    xa_obj_wasm_simd(16),
                    xa_obj_wasm_simd(142),
                    ltee(18),
                    lget(18),
                    xa_obj_wasm_simd(102),
                    xa_r5w_vst_lane(91, 0, 0),
                    lget(4),
                    lget(5),
                    op(106),
                    lset(4)
                )
            )
    end.

%% Emit SIMD128 `rt_r5_idct8x8_hw(dp, stride4, cp, mode) -> 1` (returns 0 if any |c| > 1023).
% local
xa_r5w_idct8x8_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r5w_wrap(0, 4),
        xa_r5w_wrap(1, 5),
        xa_r5w_wrap(2, 6),
        lget(5),
        i32(2),
        op(116),
        lset(5),
        i64(0),
        lset(8),
        xa_r5w_idct_ld_all(0),
        lget(8),
        i64(-2048),
        op(131),
        op(80),
        nil,
        xa_r5w_idct_half(nil, 1024, 11),
        xa_r5w_idct_half(true, 1024, 11),
        xa_r5w_tr8x8_i16(10, 18),
        xa_r5w_idct_half(nil, 131072, 18),
        xa_r5w_idct_half(true, 131072, 18),
        xa_r5w_tr8x8_i16(10, 18),
        xa_r5w_idct_st_all(0),
        i64(1),
        else_(),
        i64(0),
        end_()
    ),
    [
        "rt_r5_idct8x8_hw",
        xa_r5w_rep(4, 126, nil),
        [126],
        xa_r5w_rep(4, 127, xa_r5w_rep(2, 126, xa_r5w_rep(28, 123, nil))),
        Body
    ].

%% Store one FDCT 4-col half output lane k: hi-p=nil stores to t_k (26+k), hi-p=t narrows (t_k, hi_k) to r_k (18+k).
% local
xa_r5w_fdct_st(HiP, K, A) ->
    case al_truthy(HiP) of
        true -> xa_be_wasm_asm(A, lset(42), lget((26 + K)), lget(42), xa_obj_wasm_simd(133), lset((18 + K)));
        false -> xa_be_wasm_asm(A, lset((26 + K)))
    end.

%% Emit one 4-col FDCT half on v128 locals 18..25 (hi-p=nil -> t0..t7 at 26..33; hi-p=t -> narrow into 18..25).
%% Scratch: b0..b3 at 34..37 (t10,t13,t11,t12 / t4..t7), p0..p3 at 38..41.
% local
xa_r5w_fdct_half(HiP, P2, Acc) ->
    Shf = case al_truthy(HiP) of
        true -> [8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31];
        false -> [0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23]
    end,
    Bias = case al_truthy(P2) of
        true -> 16384;
        false -> 1024
    end,
    Sh = case al_truthy(P2) of
        true -> 15;
        false -> 11
    end,
    A0 = xa_be_wasm_asm(
        Acc,
        lget(18),
        lget(25),
        xa_obj_wasm_simd(142),
        lset(34),
        lget(19),
        lget(24),
        xa_obj_wasm_simd(142),
        lset(35),
        lget(20),
        lget(23),
        xa_obj_wasm_simd(142),
        lset(36),
        lget(21),
        lget(22),
        xa_obj_wasm_simd(142),
        lset(37),
        lget(18),
        lget(25),
        xa_obj_wasm_simd(145),
        lset(38),
        lget(19),
        lget(24),
        xa_obj_wasm_simd(145),
        lset(39),
        lget(20),
        lget(23),
        xa_obj_wasm_simd(145),
        lset(40),
        lget(21),
        lget(22),
        xa_obj_wasm_simd(145),
        lset(41),
        lget(41),
        lget(40),
        xa_r5w_shuf(Shf),
        lset(42),
        lget(39),
        lget(38),
        xa_r5w_shuf(Shf),
        lset(39),
        lget(42),
        lset(38),
        lget(34),
        lget(37),
        xa_obj_wasm_simd(142),
        lget(35),
        lget(36),
        xa_obj_wasm_simd(142),
        xa_r5w_shuf(Shf),
        lset(40),
        lget(35),
        lget(36),
        xa_obj_wasm_simd(145),
        lget(34),
        lget(37),
        xa_obj_wasm_simd(145),
        xa_r5w_shuf(Shf),
        lset(41)
    ),
    A1 = xa_r5w_fdct_st(
        HiP,
        0,
        case al_truthy(P2) of
            true ->
                xa_be_wasm_asm(
                    A0,
                    lget(40),
                    i32(xa_r5w_p16(1, 1)),
                    xa_obj_wasm_simd(17),
                    xa_obj_wasm_simd(186),
                    i32(2),
                    xa_obj_wasm_simd(17),
                    xa_obj_wasm_simd(174),
                    i32(2),
                    xa_obj_wasm_simd(172)
                );
            false ->
                xa_be_wasm_asm(
                    A0,
                    lget(40),
                    i32(xa_r5w_p16(1, 1)),
                    xa_obj_wasm_simd(17),
                    xa_obj_wasm_simd(186),
                    i32(2),
                    xa_obj_wasm_simd(171)
                )
        end
    ),
    A2 = xa_r5w_fdct_st(
        HiP,
        4,
        case al_truthy(P2) of
            true ->
                xa_be_wasm_asm(
                    A1,
                    lget(40),
                    i32(xa_r5w_p16(1, -1)),
                    xa_obj_wasm_simd(17),
                    xa_obj_wasm_simd(186),
                    i32(2),
                    xa_obj_wasm_simd(17),
                    xa_obj_wasm_simd(174),
                    i32(2),
                    xa_obj_wasm_simd(172)
                );
            false ->
                xa_be_wasm_asm(
                    A1,
                    lget(40),
                    i32(xa_r5w_p16(1, -1)),
                    xa_obj_wasm_simd(17),
                    xa_obj_wasm_simd(186),
                    i32(2),
                    xa_obj_wasm_simd(171)
                )
        end
    ),
    A3 = xa_r5w_fdct_st(
        HiP,
        2,
        xa_be_wasm_asm(
            A2,
            lget(41),
            i32(xa_r5w_p16(4433, 10703)),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(186),
            i32(Bias),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(Sh),
            xa_obj_wasm_simd(172)
        )
    ),
    A4 = xa_r5w_fdct_st(
        HiP,
        6,
        xa_be_wasm_asm(
            A3,
            lget(41),
            i32(xa_r5w_p16(-10704, 4433)),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(186),
            i32(Bias),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(Sh),
            xa_obj_wasm_simd(172)
        )
    ),
    A5 = xa_r5w_fdct_st(
        HiP,
        7,
        xa_be_wasm_asm(
            A4,
            xa_r5w_dot4(38, xa_r5w_p16(-11363, 9633), 39, xa_r5w_p16(-6436, 2260)),
            i32(Bias),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(Sh),
            xa_obj_wasm_simd(172)
        )
    ),
    A6 = xa_r5w_fdct_st(
        HiP,
        5,
        xa_be_wasm_asm(
            A5,
            xa_r5w_dot4(38, xa_r5w_p16(9633, 2261), 39, xa_r5w_p16(-11362, 6437)),
            i32(Bias),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(Sh),
            xa_obj_wasm_simd(172)
        )
    ),
    A7 = xa_r5w_fdct_st(
        HiP,
        3,
        xa_be_wasm_asm(
            A6,
            xa_r5w_dot4(38, xa_r5w_p16(-6436, -11362), 39, xa_r5w_p16(-2259, 9633)),
            i32(Bias),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(Sh),
            xa_obj_wasm_simd(172)
        )
    ),
    xa_r5w_fdct_st(
        HiP,
        1,
        xa_be_wasm_asm(
            A7,
            xa_r5w_dot4(38, xa_r5w_p16(2260, 6437), 39, xa_r5w_p16(9633, 11363)),
            i32(Bias),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(Sh),
            xa_obj_wasm_simd(172)
        )
    ).

%% Load 8 rows of 8 u8s - 128 from [sp + r*stride] into v128 locals 18..25.
% local
xa_r5w_fdct_ld_all(R, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5w_fdct_ld_all(
                al_wrap((R + 1)),
                xa_be_wasm_asm(
                    Acc,
                    lget(8),
                    xa_r5w_vld64z(0),
                    xa_obj_wasm_simd(137),
                    i32(128),
                    xa_obj_wasm_simd(16),
                    xa_obj_wasm_simd(145),
                    lset((18 + R)),
                    lget(8),
                    lget(9),
                    op(106),
                    lset(8)
                )
            )
    end.

%% Quantize + zigzag scatter 8 lanes (c=0..7) of current row `v42` at row index `local 12`.
%% Uses divide-free 24-bit reciprocal table at `local 11` (`rtab`); updates `local 13` (`lnz`).
% local
xa_r5w_fdct_quant_cols(C, Acc) ->
    case (C >= 8) of
        true -> Acc;
        false ->
            xa_r5w_fdct_quant_cols(
                al_wrap((C + 1)),
                xa_be_wasm_asm(
                    Acc,
                    lget(42),
                    xa_obj_wasm_simd_bytes(24, [C]),
                    ltee(14),
                    i32(31),
                    op(117),
                    ltee(16),
                    lget(14),
                    op(115),
                    lget(16),
                    op(107),
                    lset(14),
                    lget(10),
                    lget(12),
                    i32(3),
                    op(116),
                    i32(C),
                    op(106),
                    i32(3),
                    op(116),
                    op(106),
                    mem(40, 2, 0),
                    lset(15),
                    lget(14),
                    lget(15),
                    i32(2),
                    op(116),
                    op(106),
                    i32(3),
                    op(118),
                    op(173),
                    lget(11),
                    lget(15),
                    i32(2),
                    op(116),
                    op(106),
                    mem(53, 2, 0),
                    op(126),
                    i64(24),
                    op(136),
                    lset(17),
                    lget(16),
                    nil,
                    i64(0),
                    lget(17),
                    op(125),
                    lset(17),
                    end_(),
                    lget(12),
                    i32(C),
                    op(106),
                    ltee(15),
                    i32(7),
                    op(76),
                    nil,
                    lget(15),
                    lget(15),
                    i32(1),
                    op(106),
                    op(108),
                    i32(1),
                    op(118),
                    lget(15),
                    i32(1),
                    op(113),
                    nil,
                    lget(12),
                    else_(),
                    i32(C),
                    end_(),
                    op(106),
                    else_(),
                    i32(14),
                    lget(15),
                    op(107),
                    lset(14),
                    i32(64),
                    lget(14),
                    i32(1),
                    op(106),
                    lget(14),
                    i32(2),
                    op(106),
                    op(108),
                    i32(1),
                    op(118),
                    op(107),
                    lget(15),
                    i32(1),
                    op(113),
                    nil,
                    lget(12),
                    else_(),
                    i32(C),
                    end_(),
                    lget(15),
                    i32(7),
                    op(107),
                    op(107),
                    op(106),
                    end_(),
                    lset(14),
                    lget(7),
                    lget(14),
                    i32(3),
                    op(116),
                    op(106),
                    lget(17),
                    mem(55, 3, 0),
                    lget(17),
                    i64(0),
                    op(82),
                    lget(14),
                    lget(13),
                    op(74),
                    op(113),
                    nil,
                    lget(14),
                    lset(13),
                    end_()
                )
            )
    end.

%% Emit SIMD128 `rt_r5_fdct8x8_hw(wsp, coff, sp, stride, qp, rtab) -> 1`.
% local
xa_r5w_fdct8x8_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r5w_wrap(0, 6),
        xa_r5w_wrap(1, 7),
        xa_r5w_wrap(2, 8),
        xa_r5w_wrap(3, 9),
        xa_r5w_wrap(4, 10),
        xa_r5w_wrap(5, 11),
        lget(6),
        lget(7),
        i32(3),
        op(116),
        op(106),
        lset(7),
        xa_r5w_fdct_ld_all(0),
        xa_r5w_tr8x8_i16(18, 26),
        xa_r5w_fdct_half(nil, nil),
        xa_r5w_fdct_half(true, nil),
        xa_r5w_tr8x8_i16(18, 26),
        xa_r5w_fdct_half(nil, true),
        xa_r5w_fdct_half(true, true),
        i32(0),
        lset(12),
        i32(0),
        lset(13),
        xa_obj_wasm_loop(64),
        lget(12),
        op(69),
        nil,
        lget(18),
        else_(),
        lget(12),
        i32(1),
        op(70),
        nil,
        lget(19),
        else_(),
        lget(12),
        i32(2),
        op(70),
        nil,
        lget(20),
        else_(),
        lget(12),
        i32(3),
        op(70),
        nil,
        lget(21),
        else_(),
        lget(12),
        i32(4),
        op(70),
        nil,
        lget(22),
        else_(),
        lget(12),
        i32(5),
        op(70),
        nil,
        lget(23),
        else_(),
        lget(12),
        i32(6),
        op(70),
        nil,
        lget(24),
        else_(),
        lget(25),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        lset(42),
        xa_r5w_fdct_quant_cols(0),
        lget(12),
        i32(1),
        op(106),
        ltee(12),
        i32(8),
        op(72),
        xa_obj_wasm_br_if(0),
        end_(),
        lget(6),
        lget(13),
        op(173),
        mem(55, 3, 0),
        i64(1)
    ),
    [
        "rt_r5_fdct8x8_hw",
        xa_r5w_rep(6, 126, nil),
        [126],
        xa_r5w_rep(11, 127, xa_r5w_rep(1, 126, xa_r5w_rep(25, 123, nil))),
        Body
    ].

%% Push unsigned byte |a - b| of two v128 locals onto Wasm stack.
% local
xa_r5w_lpf_adiff(A, B, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(A),
        lget(B),
        xa_obj_wasm_simd(115),
        lget(B),
        lget(A),
        xa_obj_wasm_simd(115),
        xa_obj_wasm_simd(80)
    ).

%% Apply signed saturating delta dloc to u8 v128 local rloc via XOR 0x80 (local 29): add-p -> add_sat_s else sub_sat_s.
% local
xa_r5w_lpf_apply(Rloc, Dloc, AddP, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(Rloc),
        lget(29),
        xa_obj_wasm_simd(81),
        lget(Dloc),
        xa_obj_wasm_simd(
            case al_truthy(AddP) of
                true -> 111;
                false -> 114
            end
        ),
        lget(29),
        xa_obj_wasm_simd(81),
        lset(Rloc)
    ).

%% Compute MB delta (a_nh_lo/hi in 30/31, 63 in 32) * fac + 63 >> 7 -> narrow_s into local 27.
% local
xa_r5w_lpf_mb_delta(Fac, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(30),
        i32(Fac),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lget(32),
        xa_obj_wasm_simd(142),
        i32(7),
        xa_obj_wasm_simd(140),
        lget(31),
        i32(Fac),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lget(32),
        xa_obj_wasm_simd(142),
        i32(7),
        xa_obj_wasm_simd(140),
        xa_obj_wasm_simd(101),
        lset(27)
    ).

%% Emit 8x8 u8 in-register transpose on v128 locals 14..21 (p3..q3) using scratch 22..25.
% local
xa_r5w_lpf_tr8x8(Acc) ->
    Lo8 = [0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23],
    Lo16 = [0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23],
    Hi16 = [8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31],
    Lo32 = [0, 1, 2, 3, 16, 17, 18, 19, 4, 5, 6, 7, 20, 21, 22, 23],
    Hi32 = [8, 9, 10, 11, 24, 25, 26, 27, 12, 13, 14, 15, 28, 29, 30, 31],
    Hi64 = [8, 9, 10, 11, 12, 13, 14, 15, 8, 9, 10, 11, 12, 13, 14, 15],
    xa_be_wasm_asm(
        Acc,
        lget(14),
        lget(15),
        xa_r5w_shuf(Lo8),
        lset(22),
        lget(16),
        lget(17),
        xa_r5w_shuf(Lo8),
        lset(23),
        lget(18),
        lget(19),
        xa_r5w_shuf(Lo8),
        lset(24),
        lget(20),
        lget(21),
        xa_r5w_shuf(Lo8),
        lset(25),
        lget(22),
        lget(23),
        xa_r5w_shuf(Lo16),
        lset(14),
        lget(22),
        lget(23),
        xa_r5w_shuf(Hi16),
        lset(15),
        lget(24),
        lget(25),
        xa_r5w_shuf(Lo16),
        lset(16),
        lget(24),
        lget(25),
        xa_r5w_shuf(Hi16),
        lset(17),
        lget(14),
        lget(16),
        xa_r5w_shuf(Lo32),
        lset(22),
        lget(14),
        lget(16),
        xa_r5w_shuf(Hi32),
        lset(23),
        lget(15),
        lget(17),
        xa_r5w_shuf(Lo32),
        lset(24),
        lget(15),
        lget(17),
        xa_r5w_shuf(Hi32),
        lset(25),
        lget(22),
        lset(14),
        lget(22),
        lget(22),
        xa_r5w_shuf(Hi64),
        lset(15),
        lget(23),
        lset(16),
        lget(23),
        lget(23),
        xa_r5w_shuf(Hi64),
        lset(17),
        lget(24),
        lset(18),
        lget(24),
        lget(24),
        xa_r5w_shuf(Hi64),
        lset(19),
        lget(25),
        lset(20),
        lget(25),
        lget(25),
        xa_r5w_shuf(Hi64),
        lset(21)
    ).

%% Mask upper 8 bytes of v128 local 25 (fmask) when eight-only or when local 7 == 8.
% local
xa_r5w_lpf_mask8(EightOnly, Acc) ->
    case al_truthy(EightOnly) of
        true ->
            xa_be_wasm_asm(
                Acc,
                lget(25),
                xa_r5w_vconst([255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0]),
                xa_obj_wasm_simd(78),
                lset(25)
            );
        false ->
            xa_be_wasm_asm(
                Acc,
                lget(7),
                i32(8),
                op(70),
                nil,
                lget(25),
                xa_r5w_vconst([255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0]),
                xa_obj_wasm_simd(78),
                lset(25),
                end_()
            )
    end.

%% Emit v128.load64_zero when ld64-p else v128.load.
% local
xa_r5w_vld_sel(Ld64P, Acc) ->
    case al_truthy(Ld64P) of
        true -> xa_r5w_vld64z(0, Acc);
        false -> xa_r5w_vld(0, Acc)
    end.

%% Emit v128.store64_lane 0 when st64-p else v128.store.
% local
xa_r5w_vst_sel(St64P, Acc) ->
    case al_truthy(St64P) of
        true -> xa_r5w_vst_lane(91, 0, 0, Acc);
        false -> xa_r5w_vst(0, Acc)
    end.

%% Core SIMD128 VP8 normal filter on v128 locals 14..21 (p3..q3).
%% Inputs: i32 locals 7=cnt, 8=thresh2, 9=lim, 10=hev, 11=is_mb.
%% Sets i32 local 12 = any_filtered (0/1), local 13 = nonhev_any (0/1).
% local
xa_r5w_lpf_core(EightOnly, Acc) ->
    xa_be_wasm_asm(
        Acc,
        i32(0),
        xa_obj_wasm_simd(17),
        lset(28),
        i32(128),
        xa_obj_wasm_simd(15),
        lset(29),
        xa_r5w_lpf_adiff(16, 17),
        xa_r5w_lpf_adiff(18, 19),
        xa_obj_wasm_simd(121),
        ltee(22),
        lget(10),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(115),
        lget(28),
        xa_obj_wasm_simd(35),
        xa_obj_wasm_simd(77),
        lset(24),
        lget(22),
        xa_r5w_lpf_adiff(15, 16),
        xa_obj_wasm_simd(121),
        xa_r5w_lpf_adiff(19, 20),
        xa_obj_wasm_simd(121),
        xa_r5w_lpf_adiff(14, 15),
        xa_obj_wasm_simd(121),
        xa_r5w_lpf_adiff(20, 21),
        xa_obj_wasm_simd(121),
        lget(9),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(115),
        lget(28),
        xa_obj_wasm_simd(35),
        lset(25),
        xa_r5w_lpf_adiff(17, 18),
        lset(22),
        xa_r5w_lpf_adiff(16, 19),
        lset(23),
        lget(8),
        i32(1),
        op(106),
        xa_obj_wasm_simd(16),
        ltee(26),
        lget(22),
        xa_obj_wasm_simd(137),
        i32(2),
        xa_obj_wasm_simd(139),
        lget(23),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(49),
        lget(26),
        lget(22),
        xa_obj_wasm_simd(138),
        i32(2),
        xa_obj_wasm_simd(139),
        lget(23),
        xa_obj_wasm_simd(138),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(49),
        xa_obj_wasm_simd(101),
        lget(25),
        xa_obj_wasm_simd(78),
        lset(25),
        xa_r5w_lpf_mask8(EightOnly),
        lget(25),
        xa_obj_wasm_simd(83),
        ltee(12),
        nil,
        lget(25),
        lget(24),
        xa_obj_wasm_simd(79),
        ltee(26),
        xa_obj_wasm_simd(83),
        lset(13),
        lget(18),
        xa_obj_wasm_simd(137),
        lget(17),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(145),
        i32(3),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lset(30),
        lget(18),
        xa_obj_wasm_simd(138),
        lget(17),
        xa_obj_wasm_simd(138),
        xa_obj_wasm_simd(145),
        i32(3),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lset(31),
        lget(16),
        lget(29),
        xa_obj_wasm_simd(81),
        lget(19),
        lget(29),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(114),
        lset(27),
        lget(30),
        lget(27),
        xa_obj_wasm_simd(135),
        xa_obj_wasm_simd(142),
        lget(31),
        lget(27),
        xa_obj_wasm_simd(136),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(101),
        lget(25),
        xa_obj_wasm_simd(78),
        ltee(27),
        i32(4),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(22),
        lget(27),
        i32(3),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(23),
        lget(11),
        nil,
        lget(27),
        lget(24),
        xa_obj_wasm_simd(79),
        ltee(27),
        xa_obj_wasm_simd(135),
        lset(30),
        lget(27),
        xa_obj_wasm_simd(136),
        lset(31),
        i32(63),
        xa_obj_wasm_simd(16),
        lset(32),
        xa_r5w_lpf_mb_delta(27),
        lget(23),
        lget(27),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(33),
        xa_r5w_lpf_apply(17, 33, true),
        lget(22),
        lget(27),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(33),
        xa_r5w_lpf_apply(18, 33, nil),
        lget(13),
        nil,
        xa_r5w_lpf_mb_delta(18),
        xa_r5w_lpf_apply(16, 27, true),
        xa_r5w_lpf_apply(19, 27, nil),
        xa_r5w_lpf_mb_delta(9),
        xa_r5w_lpf_apply(15, 27, true),
        xa_r5w_lpf_apply(20, 27, nil),
        end_(),
        else_(),
        lget(30),
        lget(31),
        xa_obj_wasm_simd(101),
        lget(26),
        xa_obj_wasm_simd(78),
        ltee(27),
        i32(4),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(32),
        lget(27),
        i32(3),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(33),
        lget(23),
        lget(33),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(27),
        xa_r5w_lpf_apply(17, 27, true),
        lget(22),
        lget(32),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(27),
        xa_r5w_lpf_apply(18, 27, nil),
        lget(13),
        nil,
        lget(32),
        xa_obj_wasm_simd(135),
        i32(1),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(140),
        lget(32),
        xa_obj_wasm_simd(136),
        i32(1),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(140),
        xa_obj_wasm_simd(101),
        lset(27),
        xa_r5w_lpf_apply(16, 27, true),
        xa_r5w_lpf_apply(19, 27, nil),
        end_(),
        end_(),
        end_()
    ).

%% Load 8 rows of 16B (or 8B when ld64-p) at [ptr=local 4] advancing by stride (local 6) into v128 locals 14..21.
% local
xa_r5w_lpf_ld8(R, Ld64P, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5w_lpf_ld8(
                al_wrap((R + 1)),
                Ld64P,
                xa_be_wasm_asm(
                    Acc,
                    lget(4),
                    xa_r5w_vld_sel(Ld64P),
                    lset((14 + R)),
                    lget(4),
                    lget(6),
                    op(106),
                    lset(4)
                )
            )
    end.

%% Store 8 transposed V-chunk rows from v128 locals 14..21 into [local 4 + r*stride]: kind 0=2B, 1=4B, 2=6B.
% local
xa_r5w_lpf_vst8(R, Kind, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            xa_r5w_lpf_vst8(
                al_wrap((R + 1)),
                Kind,
                case (Kind == 0) of
                    true -> xa_be_wasm_asm(
                        Acc,
                        lget(4),
                        i32(1),
                        op(107),
                        lget((14 + R)),
                        xa_obj_wasm_simd_bytes(29, [0]),
                        i64(24),
                        op(136),
                        op(167),
                        mem(59, 0, 0),
                        lget(4),
                        lget(6),
                        op(106),
                        lset(4)
                    );
                    false -> case (Kind == 1) of
                        true -> xa_be_wasm_asm(
                            Acc,
                            lget(4),
                            i32(2),
                            op(107),
                            lget((14 + R)),
                            xa_obj_wasm_simd_bytes(29, [0]),
                            i64(16),
                            op(136),
                            op(167),
                            mem(54, 0, 0),
                            lget(4),
                            lget(6),
                            op(106),
                            lset(4)
                        );
                        false -> xa_be_wasm_asm(
                            Acc,
                            lget(4),
                            i32(3),
                            op(107),
                            lget((14 + R)),
                            xa_obj_wasm_simd_bytes(29, [0]),
                            i64(8),
                            op(136),
                            op(167),
                            mem(54, 0, 0),
                            lget(4),
                            i32(1),
                            op(106),
                            lget((14 + R)),
                            xa_obj_wasm_simd_bytes(29, [0]),
                            i64(40),
                            op(136),
                            op(167),
                            mem(59, 0, 0),
                            lget(4),
                            lget(6),
                            op(106),
                            lset(4)
                        )
                    end
                end
            )
    end.

%% Store one H-16 or H-8 LPF row v into [local 4].
% local
xa_r5w_lpf_hst1(St64P, V, Acc) ->
    xa_be_wasm_asm(Acc, lget(4), lget(V), xa_r5w_vst_sel(St64P)).

%% Emit H-16 or H-8 store (st64-p=nil -> v128.store; st64-p=t -> v128.store64_lane 0) for p2..q2 respecting HEV/inner.
% local
xa_r5w_lpf_hst(St64P, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(5),
        lget(6),
        i32(3),
        op(108),
        op(107),
        lset(4),
        lget(13),
        nil,
        lget(11),
        nil,
        xa_r5w_lpf_hst1(St64P, 15),
        end_(),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(St64P, 16),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(St64P, 17),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(St64P, 18),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(St64P, 19),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        lget(11),
        nil,
        xa_r5w_lpf_hst1(St64P, 20),
        end_(),
        else_(),
        lget(4),
        lget(6),
        i32(2),
        op(108),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(St64P, 17),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(St64P, 18),
        end_()
    ).

%% Emit SIMD128 `rt_r5_vp8_lpf_hw(mcm, dp, stride, blh) -> cnt` (full H-16/H-8/V-16/V-8 MB & inner).
% local
xa_r5w_vp8_lpf_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r5w_wrap(0, 4),
        xa_r5w_wrap(1, 5),
        xa_r5w_wrap(2, 6),
        xa_r5w_wrap(3, 8),
        lget(4),
        i32(4),
        op(118),
        i32(255),
        op(113),
        lset(7),
        lget(4),
        i32(15),
        op(113),
        ltee(4),
        i32(2),
        op(72),
        lset(11),
        lget(8),
        i32(255),
        op(113),
        lset(10),
        lget(8),
        i32(8),
        op(118),
        i32(255),
        op(113),
        lset(9),
        lget(8),
        i32(16),
        op(118),
        i32(255),
        op(113),
        i32(1),
        op(116),
        i32(1),
        op(106),
        lset(8),
        lget(4),
        i32(1),
        op(113),
        op(69),
        nil,
        lget(5),
        lget(6),
        i32(2),
        op(116),
        op(107),
        lset(4),
        lget(7),
        i32(16),
        op(70),
        nil,
        xa_r5w_lpf_ld8(0, nil),
        else_(),
        xa_r5w_lpf_ld8(0, true),
        end_(),
        xa_r5w_lpf_core(nil),
        lget(12),
        nil,
        lget(7),
        i32(16),
        op(70),
        nil,
        xa_r5w_lpf_hst(nil),
        else_(),
        xa_r5w_lpf_hst(true),
        end_(),
        end_(),
        else_(),
        lget(7),
        i32(3),
        op(118),
        op(173),
        lset(0),
        xa_obj_wasm_loop(64),
        lget(5),
        i32(4),
        op(107),
        lset(4),
        xa_r5w_lpf_ld8(0, true),
        xa_r5w_lpf_tr8x8(),
        xa_r5w_lpf_core(true),
        lget(12),
        nil,
        xa_r5w_lpf_tr8x8(),
        lget(5),
        lset(4),
        lget(13),
        nil,
        lget(11),
        nil,
        xa_r5w_lpf_vst8(0, 2),
        else_(),
        xa_r5w_lpf_vst8(0, 1),
        end_(),
        else_(),
        xa_r5w_lpf_vst8(0, 0),
        end_(),
        end_(),
        lget(5),
        lget(6),
        i32(3),
        op(116),
        op(106),
        lset(5),
        lget(0),
        i64(1),
        op(125),
        ltee(0),
        i64(0),
        op(82),
        xa_obj_wasm_br_if(0),
        end_(),
        end_(),
        lget(7),
        op(173)
    ),
    [
        "rt_r5_vp8_lpf_hw",
        xa_r5w_rep(4, 126, nil),
        [126],
        xa_r5w_rep(10, 127, xa_r5w_rep(20, 123, nil)),
        Body
    ].

%% Dispatch Wasm32 SIMD128 R5 media leaf routines by name (never called when --wasm-no-simd is active).
xa_be_wasm_r5_media_leaf_rec(Nm) ->
    case (Nm =:= "rt_r5_png_unfilter_hw") of
        true -> xa_r5w_png_unfilter_rec();
        false -> case (Nm =:= "rt_r5_vp8l_xform_hw") of
            true -> xa_r5w_vp8l_xform_rec();
            false -> case (Nm =:= "rt_r5_idct8x8_hw") of
                true -> xa_r5w_idct8x8_rec();
                false -> case (Nm =:= "rt_r5_fdct8x8_hw") of
                    true -> xa_r5w_fdct8x8_rec();
                    false -> case (Nm =:= "rt_r5_vp8_lpf_hw") of
                        true -> xa_r5w_vp8_lpf_rec();
                        false -> nil
                    end
                end
            end
        end
    end.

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

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

