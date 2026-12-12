% [Alien pure view (erlang) | 60 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_r5_media_leaf_rec/1, xa_be_wasm_fn_has_f64_loadx_p/3, xa_be_wasm_f64x2_match_dist/6, xa_be_wasm_emit_f64x2_dist_preloop/4, xa_be_wasm_fill64_rec/1, xa_be_wasm_bulk_rt_overrides/0]).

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

%% Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of i32 local `vloc` to [dp=local 6].
%% Params/locals: 6=dp, 7=rp, 8=pp, 9=rb, 10=bpp, 11=done, vloc=pixel i32.
% local
xa_r5w_png_st_px(Vloc, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(10),
        i32(4),
        op(70),
        nil,
        lget(6),
        lget(Vloc),
        op(54),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        else_(),
        lget(6),
        lget(Vloc),
        op(59),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        lget(10),
        i32(3),
        op(70),
        nil,
        lget(6),
        lget(Vloc),
        i32(16),
        op(118),
        op(58),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(2),
        end_(),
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

%% Emit tight Wasm32 bpp=1 PNG unfilter loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, no pp load), Paeth (4).
%% Uses i32 locals: 5=flt, 6=dp, 7=rp, 8=pp, 9=rb, 11=done, 12=cnt, 22=a, 23=c, 24=b, 25=pa/min, 26=pb, 27=pc, 28=pr.
% local
xa_r5w_png_bpp1(Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(9),
        i32(0),
        op(74),
        nil,
        lget(5),
        i32(1),
        op(70),
        lget(5),
        i32(6),
        op(70),
        op(114),
        nil,
        i32(0),
        lset(22),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(22),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        else_(),
        lget(5),
        i32(3),
        op(70),
        nil,
        i32(0),
        lset(22),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(22),
        lget(8),
        mem(45, 0, 0),
        op(106),
        i32(1),
        op(118),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        xa_r5w_add32(8, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        else_(),
        lget(5),
        i32(5),
        op(70),
        nil,
        i32(0),
        lset(22),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(22),
        i32(1),
        op(118),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        else_(),
        lget(5),
        i32(4),
        op(70),
        nil,
        i32(0),
        lset(22),
        i32(0),
        lset(23),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(8),
        mem(45, 0, 0),
        ltee(24),
        lget(23),
        op(107),
        ltee(25),
        lget(22),
        lget(23),
        op(107),
        ltee(26),
        op(106),
        lset(27),
        lget(25),
        i32(0),
        op(72),
        nil,
        i32(0),
        lget(25),
        op(107),
        lset(25),
        end_(),
        lget(26),
        i32(0),
        op(72),
        nil,
        i32(0),
        lget(26),
        op(107),
        lset(26),
        end_(),
        lget(27),
        i32(0),
        op(72),
        nil,
        i32(0),
        lget(27),
        op(107),
        lset(27),
        end_(),
        lget(22),
        lset(28),
        lget(26),
        lget(25),
        op(72),
        nil,
        lget(26),
        lset(25),
        lget(24),
        lset(28),
        end_(),
        lget(27),
        lget(25),
        op(72),
        nil,
        lget(23),
        lset(28),
        end_(),
        lget(6),
        lget(28),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        lget(24),
        lset(23),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        xa_r5w_add32(8, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        end_()
    ).

%% Emit SIMD128 `rt_r5_png_unfilter_hw(fbm, dp, rp, pp, rb) -> done`.
%% Accelerates Up (16B/iter across all bpp), bpp=1 tight loops, and bpp in {2, 3, 4} SIMD loops.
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
        lget(10),
        i32(1),
        op(70),
        nil,
        xa_r5w_png_bpp1(),
        else_(),
        lget(9),
        i32(4),
        op(79),
        lget(10),
        i32(2),
        op(70),
        lget(10),
        i32(3),
        op(70),
        op(114),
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
        end_(),
        lget(11),
        op(173)
    ),
    [
        "rt_r5_png_unfilter_hw",
        xa_r5w_rep(5, 126, nil),
        [126],
        xa_r5w_rep(8, 127, xa_r5w_rep(9, 123, xa_r5w_rep(7, 127, nil))),
        Body
    ].

%% Emit SIMD128 VP8L serial modes 5, 6, 10 (exact floor ~avgr_u(~a,~b)) and 12, 13 (exact ClampAddSubtract Full/Half).
%% Locals: 4=op, 5=dp, 6=pp, 7=px, 8=done, 9=cnt, 10=v_ff/v_L, 11=v_L/v_TL, 12=v_T, 13=v_TR/v_df, 14=v_tmp.
% local
xa_r5w_vp8l_ext(Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(4),
        i32(5),
        op(70),
        nil,
        i32(-1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(8),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(6),
        xa_r5w_vld32z(4),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        else_(),
        lget(4),
        i32(6),
        op(70),
        nil,
        i32(-1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(0),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        else_(),
        lget(4),
        i32(10),
        op(70),
        nil,
        i32(-1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(0),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(6),
        xa_r5w_vld32z(4),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(8),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        xa_obj_wasm_simd(123),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        else_(),
        lget(4),
        i32(12),
        op(70),
        nil,
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        xa_obj_wasm_simd(137),
        lget(6),
        xa_r5w_vld32z(4),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(142),
        lget(6),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(145),
        ltee(12),
        lget(12),
        xa_obj_wasm_simd(102),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end_(),
        else_(),
        lget(4),
        i32(13),
        op(70),
        nil,
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(11),
        xa_obj_wasm_simd(137),
        lget(6),
        xa_r5w_vld32z(4),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(141),
        ltee(12),
        lget(6),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(145),
        ltee(13),
        lget(13),
        i32(15),
        xa_obj_wasm_simd(141),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(140),
        lget(12),
        xa_obj_wasm_simd(142),
        lset(14),
        lget(5),
        lget(14),
        lget(14),
        xa_obj_wasm_simd(102),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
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
        end_()
    ).

%% Emit SIMD128 `rt_r5_vp8l_xform_hw(opm, dp, pp, px) -> done`.
%% Accelerates op 0, parallel ops 2/3/4/8/9 (4px/iter), and serial ops 5/6/10/12/13.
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
        i32(14),
        op(70),
        nil,
        lget(7),
        i32(4),
        op(79),
        nil,
        lget(6),
        op(44),
        op(0),
        op(0),
        i32(65535),
        op(113),
        xa_obj_wasm_simd(17),
        lset(10),
        lget(6),
        op(44),
        op(0),
        op(1),
        i32(65535),
        op(113),
        xa_obj_wasm_simd(17),
        lset(11),
        lget(6),
        op(44),
        op(0),
        op(2),
        i32(65535),
        op(113),
        xa_obj_wasm_simd(17),
        lset(12),
        i32(16711680),
        xa_obj_wasm_simd(17),
        lset(13),
        i32(255),
        xa_obj_wasm_simd(17),
        lset(14),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        xa_r5w_vld(0),
        ltee(15),
        i32(8),
        xa_obj_wasm_simd(140),
        ltee(16),
        lget(10),
        xa_obj_wasm_simd(149),
        i32(5),
        xa_obj_wasm_simd(140),
        i32(16),
        xa_obj_wasm_simd(171),
        lget(13),
        xa_obj_wasm_simd(78),
        lget(15),
        xa_obj_wasm_simd(110),
        lset(15),
        lget(5),
        lget(15),
        lget(16),
        lget(11),
        xa_obj_wasm_simd(149),
        i32(5),
        xa_obj_wasm_simd(140),
        lget(15),
        i32(8),
        xa_obj_wasm_simd(139),
        i32(8),
        xa_obj_wasm_simd(140),
        i32(16),
        xa_obj_wasm_simd(173),
        lget(12),
        xa_obj_wasm_simd(149),
        i32(5),
        xa_obj_wasm_simd(140),
        xa_obj_wasm_simd(142),
        lget(14),
        xa_obj_wasm_simd(78),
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
        else_(),
        xa_r5w_vp8l_ext(),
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
        xa_r5w_rep(6, 127, xa_r5w_rep(7, 123, nil)),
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

%% True when any instruction in `insts[i..n)` is an `f64` `l.loadx` (candidates for SIMD128 f64x2 pre-loop).
% local
xa_be_wasm_blk_has_f64_loadx_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            case ((al_str(xa_air_inst_op(Ins)) =:= "l.loadx") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                (al_str(xa_air_v_dst_type(al_car(Ds))) =:= "f64")) of
                true -> true;
                false -> xa_be_wasm_blk_has_f64_loadx_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% True when any block in `blks[bi..nb)` contains an `f64` `l.loadx`.
xa_be_wasm_fn_has_f64_loadx_p(Blks, Bi, Nb) ->
    case (Bi >= Nb) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, Bi)),
            case al_truthy(xa_be_wasm_blk_has_f64_loadx_p(Insts, 0, xa_air_v_ninsts(Insts))) of
                true -> true;
                false -> xa_be_wasm_fn_has_f64_loadx_p(Blks, al_wrap((Bi + 1)), Nb)
            end
    end.

%% True when block named `bnm` in `blks[0..nb)` is a 0-param, 0-inst block returning `(var iv-nm)` directly.
% local
xa_be_wasm_f64x2_ret_iv_blk_p(Blks, I, Nb, Bnm, IvNm) ->
    case (I >= Nb) of
        true -> nil;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            case (al_str(xa_air_blk_name(B)) =:= Bnm) of
                true ->
                    Tm = xa_air_blk_term(B),
                    (al_null(xa_air_blk_params(B)) andalso
                        (xa_air_v_ninsts(xa_air_blk_insts(B)) =:= 0) andalso
                        (not (Tm =:= nil orelse Tm =:= [])) andalso
                        (al_str(xa_air_term_op(Tm)) =:= "ret") andalso
                        (xa_list_len(xa_air_term_args(Tm)) =:= 1) andalso
                        (xa_air_v_op_tag(al_car(xa_air_term_args(Tm))) =:= var) andalso
                        (al_str(xa_air_v_op_arg1(al_car(xa_air_term_args(Tm)))) =:= IvNm));
                false -> xa_be_wasm_f64x2_ret_iv_blk_p(Blks, al_wrap((I + 1)), Nb, Bnm, IvNm)
            end
    end.

%% True when `ins` matches `(= (d f64) (l.loadx (type f64) base iv (i 1) (i off)))` with `iv` matching `iv-nm` and `base` in `bm`.
% local
xa_be_wasm_f64x2_ld_p(Ins, IvNm, Bm, Tiv32) ->
    Op = al_str(xa_air_inst_op(Ins)),
    As = xa_air_inst_args(Ins),
    Ds = xa_air_inst_dsts(Ins),
    case ((Op =:= "l.loadx") andalso
        (is_list(Ds) andalso Ds =/= []) andalso
        (al_str(xa_air_v_dst_type(al_car(Ds))) =:= "f64") andalso
        (xa_list_len(As) =:= 5) andalso
        (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(2, As)) =:= var) andalso
        (al_str(xa_air_v_op_arg1(al_nth(2, As))) =:= IvNm) andalso
        (xa_air_v_op_tag(al_nth(3, As)) =:= 'imm-i') andalso
        (xa_air_v_op_arg1(al_nth(3, As)) =:= 1) andalso
        (xa_air_v_op_tag(al_nth(4, As)) =:= 'imm-i') andalso
        (xa_air_v_op_arg1(al_nth(4, As)) >= 0) andalso
        (xa_air_v_op_arg1(al_nth(4, As)) =< 4294967295)) of
        true ->
            Bnm = al_str(xa_air_v_op_arg1(al_nth(1, As))),
            Bloc = maps:get(Bnm, Bm, nil),
            case ((Bloc =:= nil orelse Bloc =:= []) orelse
                ((not (Tiv32 =:= nil orelse Tiv32 =:= [])) andalso (Bloc =:= Tiv32))) of
                true -> nil;
                false -> [al_str(xa_air_v_dst_name(al_car(Ds))), Bloc, xa_air_v_op_arg1(al_nth(4, As))]
            end;
        false -> nil
    end.

%% True when `ins` matches `(= (d f64) (l.fsub (var src-nm) (var rhs)))` returning `(dst-nm . rhs-op)`.
% local
xa_be_wasm_f64x2_sub_p(Ins, SrcNm) ->
    As = xa_air_inst_args(Ins),
    Ds = xa_air_inst_dsts(Ins),
    case ((al_str(xa_air_inst_op(Ins)) =:= "l.fsub") andalso
        (is_list(Ds) andalso Ds =/= []) andalso
        (xa_list_len(As) =:= 2) andalso
        (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
        (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= SrcNm) andalso
        (xa_air_v_op_tag(al_nth(1, As)) =:= var)) of
        true -> al_cons(al_str(xa_air_v_dst_name(al_car(Ds))), al_nth(1, As));
        false -> nil
    end.

%% True when `ins` matches `(= (d f64) (l.fmul (var v) (var v)))` returning `dst-nm`.
% local
xa_be_wasm_f64x2_sq_p(Ins, Vnm) ->
    As = xa_air_inst_args(Ins),
    Ds = xa_air_inst_dsts(Ins),
    case ((al_str(xa_air_inst_op(Ins)) =:= "l.fmul") andalso
        (is_list(Ds) andalso Ds =/= []) andalso
        (xa_list_len(As) =:= 2) andalso
        (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
        (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= Vnm) andalso
        (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
        (al_str(xa_air_v_op_arg1(al_nth(1, As))) =:= Vnm)) of
        true -> al_str(xa_air_v_dst_name(al_car(Ds)));
        false -> nil
    end.

%% Verify `b2`'s `jump b0` args: `iv-nm` receives `step-dst`, and every other `b0` param is passed unchanged to itself.
% local
xa_be_wasm_f64x2_b2_args_ok_p(Bps, Jargs, IvNm, StepDst) ->
    case ((Bps =:= nil orelse Bps =:= []) andalso (Jargs =:= nil orelse Jargs =:= [])) of
        true -> true;
        false -> case ((Bps =:= nil orelse Bps =:= []) orelse (Jargs =:= nil orelse Jargs =:= [])) of
            true -> nil;
            false -> Pnm = al_str(xa_air_v_param_name(al_car(Bps))),
            A = al_car(Jargs),
            Want = case (Pnm =:= IvNm) of
                true -> StepDst;
                false -> Pnm
            end,
            case ((xa_air_v_op_tag(A) =:= var) andalso (al_str(xa_air_v_op_arg1(A)) =:= Want)) of
                true -> xa_be_wasm_f64x2_b2_args_ok_p(al_cdr(Bps), al_cdr(Jargs), IvNm, StepDst);
                false -> nil
            end
        end
    end.

%% True when variable name `vnm` is not defined by any instruction in `insts[i..n)`.
% local
xa_be_wasm_f64x2_not_def_in_p(Vnm, Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Ds = xa_air_inst_dsts(xa_air_v_inst_at(Insts, I)),
            case ((is_list(Ds) andalso Ds =/= []) andalso (al_str(xa_air_v_dst_name(al_car(Ds))) =:= Vnm)) of
                true -> nil;
                false -> xa_be_wasm_f64x2_not_def_in_p(Vnm, Insts, al_wrap((I + 1)), N)
            end
    end.

%% True when `op` is a loop-invariant variable (not `iv-nm` and not defined in `b0`, `b1`, or `b2`).
% local
xa_be_wasm_f64x2_inv_var_p(Op, IvNm, I0, N0, I1, N1, I2, N2) ->
    case (not (xa_air_v_op_tag(Op) =:= var)) of
        true -> nil;
        false ->
            Nm = al_str(xa_air_v_op_arg1(Op)),
            case (not (Nm =:= IvNm)) of
                true ->
                    case al_truthy(xa_be_wasm_f64x2_not_def_in_p(Nm, I0, 0, N0)) of
                        true ->
                            case al_truthy(xa_be_wasm_f64x2_not_def_in_p(Nm, I1, 0, N1)) of
                                true ->
                                    xa_be_wasm_f64x2_not_def_in_p(Nm, I2, 0, N2);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Match canonical 3-block read-only early-exit 2D f64 distance search loop `bi..bi+2` safe for f64x2 SIMD128 pre-loop.
%% Returns `(list iv-loc end-op bx-loc by-loc off xi-op yi-op thr-op dir-ret)` or nil.
xa_be_wasm_f64x2_match_dist(Blks, Bi, Le, IvSym, Bm, Fx) ->
    case ((not (al_wrap((Le - Bi)) =:= 2)) orelse
        (IvSym =:= nil orelse IvSym =:= []) orelse
        (Bm =:= nil orelse Bm =:= [])) of
        true -> nil;
        false ->
            IvNm = al_str(IvSym),
            IvLoc = maps:get(IvNm, maps:get("loc", Fx, nil), nil),
            IvSlot = maps:get(IvNm, maps:get("slots", Fx, nil), nil),
            B0 = xa_air_v_blk_at(Blks, Bi),
            B1 = xa_air_v_blk_at(Blks, al_wrap((Bi + 1))),
            B2 = xa_air_v_blk_at(Blks, al_wrap((Bi + 2))),
            I0 = xa_air_blk_insts(B0),
            N0 = xa_air_v_ninsts(I0),
            I1 = xa_air_blk_insts(B1),
            N1 = xa_air_v_ninsts(I1),
            I2 = xa_air_blk_insts(B2),
            N2 = xa_air_v_ninsts(I2),
            T0 = xa_air_blk_term(B0),
            T1 = xa_air_blk_term(B1),
            T2 = xa_air_blk_term(B2),
            case ((IvLoc =:= nil orelse IvLoc =:= []) orelse
                (not (IvSlot =:= nil orelse IvSlot =:= [])) orelse
                (N0 < 2) orelse
                (N0 > 3) orelse
                (not (N1 =:= 8)) orelse
                (N2 < 1) orelse
                (N2 > 2) orelse
                (not al_null(xa_air_blk_params(B1))) orelse
                (not al_null(xa_air_blk_params(B2))) orelse
                (not (al_str(xa_air_term_op(T0)) =:= "br")) orelse
                (not (xa_list_len(xa_air_term_args(T0)) =:= 3)) orelse
                (not (al_str(xa_air_term_op(T1)) =:= "br")) orelse
                (not (xa_list_len(xa_air_term_args(T1)) =:= 3)) orelse
                (not (al_str(xa_air_term_op(T2)) =:= "jump")) orelse
                (not (xa_list_len(xa_air_term_args(T2)) =:= 1))) of
                true -> nil;
                false ->
                    In00 = xa_air_v_inst_at(I0, 0),
                    IvbOk = ((al_str(xa_air_inst_op(In00)) =:= "l.val.bits") andalso
                        (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(In00))) =:= var) andalso
                        (al_str(xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(In00)))) =:= IvNm)),
                    IvbNm = case al_truthy(IvbOk) of
                        true -> al_str(xa_air_v_dst_name(al_car(xa_air_inst_dsts(In00))));
                        false -> ""
                    end,
                    In0c = xa_air_v_inst_at(I0, al_wrap((N0 - 1))),
                    EndR = case (N0 =:= 3) of
                        true -> In01 = xa_air_v_inst_at(I0, 1),
                        Eok = (al_str(xa_air_inst_op(In01)) =:= "l.val.bits"),
                        Enm = case al_truthy(Eok) of
                            true -> al_str(xa_air_v_dst_name(al_car(xa_air_inst_dsts(In01))));
                            false -> ""
                        end,
                        case (al_truthy(Eok) andalso
                            (al_str(xa_air_inst_op(In0c)) =:= "l.lt") andalso
                            (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(In0c))) =:= var) andalso
                            (al_str(xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(In0c)))) =:= IvbNm) andalso
                            (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(In0c))) =:= var) andalso
                            (al_str(xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(In0c)))) =:= Enm)) of
                            true -> al_nth(0, xa_air_inst_args(In01));
                            false -> nil
                        end;
                        false -> case ((al_str(xa_air_inst_op(In0c)) =:= "l.lt") andalso
                            (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(In0c))) =:= var) andalso
                            (al_str(xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(In0c)))) =:= IvbNm) andalso
                            (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(In0c))) =:= 'imm-i')) of
                            true -> al_nth(1, xa_air_inst_args(In0c));
                            false -> nil
                        end
                    end,
                    C0Dst = case (al_truthy(IvbOk) andalso al_pairp(xa_air_inst_dsts(In0c))) of
                        true -> al_str(xa_air_v_dst_name(al_car(xa_air_inst_dsts(In0c))));
                        false -> ""
                    end,
                    T0Cond = al_nth(0, xa_air_term_args(T0)),
                    Cmp0Ok = case al_truthy(IvbOk) of
                        true ->
                            ((not (EndR =:= nil orelse EndR =:= [])) andalso
                                (xa_air_v_op_tag(T0Cond) =:= var) andalso
                                (al_str(xa_air_v_op_arg1(T0Cond)) =:= C0Dst) andalso
                                al_null(xa_air_v_op_arg2(al_nth(1, xa_air_term_args(T0)))));
                        false -> nil
                    end,
                    EndOp = EndR,
                    B0Thn = al_str(xa_air_v_op_arg1(al_nth(1, xa_air_term_args(T0)))),
                    B1Els = al_str(xa_air_v_op_arg1(al_nth(2, xa_air_term_args(T1)))),
                    B2Tgt = al_str(xa_air_v_op_arg1(al_nth(0, xa_air_term_args(T2)))),
                    Tiv32 = maps:get("tiv32", Fx, nil),
                    Ld0 = case al_truthy(Cmp0Ok) of
                        true -> xa_be_wasm_f64x2_ld_p(xa_air_v_inst_at(I1, 0), IvbNm, Bm, Tiv32);
                        false -> nil
                    end,
                    Sub0 = case (Ld0 =:= nil orelse Ld0 =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_f64x2_sub_p(xa_air_v_inst_at(I1, 1), al_nth(0, Ld0))
                    end,
                    Ld1 = case (Sub0 =:= nil orelse Sub0 =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_f64x2_ld_p(xa_air_v_inst_at(I1, 2), IvbNm, Bm, Tiv32)
                    end,
                    Sub1 = case (Ld1 =:= nil orelse Ld1 =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_f64x2_sub_p(xa_air_v_inst_at(I1, 3), al_nth(0, Ld1))
                    end,
                    Sq0 = case (Sub1 =:= nil orelse Sub1 =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_f64x2_sq_p(xa_air_v_inst_at(I1, 4), al_car(Sub0))
                    end,
                    Sq1 = case (Sq0 =:= nil orelse Sq0 =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_f64x2_sq_p(xa_air_v_inst_at(I1, 5), al_car(Sub1))
                    end,
                    In16 = xa_air_v_inst_at(I1, 6),
                    In17 = xa_air_v_inst_at(I1, 7),
                    AddOk = ((not (Sq1 =:= nil orelse Sq1 =:= [])) andalso
                        (al_str(xa_air_inst_op(In16)) =:= "l.fadd") andalso
                        (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(In16))) =:= var) andalso
                        (al_str(xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(In16)))) =:= Sq0) andalso
                        (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(In16))) =:= var) andalso
                        (al_str(xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(In16)))) =:= Sq1)),
                    SumNm = case al_truthy(AddOk) of
                        true -> al_str(xa_air_v_dst_name(al_car(xa_air_inst_dsts(In16))));
                        false -> ""
                    end,
                    T1Cond = al_nth(0, xa_air_term_args(T1)),
                    FcmpOk = case al_truthy(AddOk) of
                        true ->
                            ((al_str(xa_air_inst_op(In17)) =:= "l.fcmp") andalso
                                al_pairp(xa_air_inst_dsts(In17)) andalso
                                (xa_list_len(xa_air_inst_args(In17)) =:= 3) andalso
                                (al_str(xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(In17)))) =:= "olt") andalso
                                (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(In17))) =:= var) andalso
                                (al_str(xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(In17)))) =:= SumNm) andalso
                                (xa_air_v_op_tag(al_nth(2, xa_air_inst_args(In17))) =:= var) andalso
                                (xa_air_v_op_tag(T1Cond) =:= var) andalso
                                (al_str(xa_air_v_op_arg1(T1Cond)) =:= al_str(xa_air_v_dst_name(al_car(xa_air_inst_dsts(In17))))) andalso
                                al_null(xa_air_v_op_arg2(al_nth(2, xa_air_term_args(T1)))));
                        false -> nil
                    end,
                    In20 = xa_air_v_inst_at(I2, 0),
                    StepOk = ((al_str(xa_air_inst_op(In20)) =:= "l.add") andalso
                        (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(In20))) =:= var) andalso
                        (al_str(xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(In20)))) =:= IvbNm) andalso
                        (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(In20))) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(In20))) =:= 8)),
                    StepAddNm = case (al_truthy(StepOk) andalso al_pairp(xa_air_inst_dsts(In20))) of
                        true -> al_str(xa_air_v_dst_name(al_car(xa_air_inst_dsts(In20))));
                        false -> ""
                    end,
                    StepDst = case (not al_truthy(StepOk)) of
                        true -> nil;
                        false -> case (N2 =:= 1) of
                            true -> StepAddNm;
                            false -> In21 = xa_air_v_inst_at(I2, 1),
                            case ((al_str(xa_air_inst_op(In21)) =:= "l.fix.word") andalso
                                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(In21))) =:= var) andalso
                                (al_str(xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(In21)))) =:= StepAddNm) andalso
                                al_pairp(xa_air_inst_dsts(In21))) of
                                true -> al_str(xa_air_v_dst_name(al_car(xa_air_inst_dsts(In21))));
                                false -> nil
                            end
                        end
                    end,
                    B2Jargs = xa_air_v_op_arg2(al_nth(0, xa_air_term_args(T2))),
                    B2Ok = case (not (StepDst =:= nil orelse StepDst =:= [])) of
                        true ->
                            xa_be_wasm_f64x2_b2_args_ok_p(xa_air_blk_params(B0), B2Jargs, IvNm, StepDst);
                        false -> nil
                    end,
                    case (al_truthy(FcmpOk) andalso
                        al_truthy(B2Ok) andalso
                        (B0Thn =:= al_str(xa_air_blk_name(B1))) andalso
                        (B1Els =:= al_str(xa_air_blk_name(B2))) andalso
                        (B2Tgt =:= al_str(xa_air_blk_name(B0))) andalso
                        (al_nth(2, Ld0) =:= al_nth(2, Ld1)) andalso
                        al_truthy(xa_be_wasm_f64x2_inv_var_p(al_cdr(Sub0), IvNm, I0, N0, I1, N1, I2, N2)) andalso
                        al_truthy(xa_be_wasm_f64x2_inv_var_p(al_cdr(Sub1), IvNm, I0, N0, I1, N1, I2, N2)) andalso
                        al_truthy(xa_be_wasm_f64x2_inv_var_p(al_nth(2, xa_air_inst_args(In17)), IvNm, I0, N0, I1, N1, I2, N2)) andalso
                        ((xa_air_v_op_tag(EndOp) =:= 'imm-i') orelse
                            al_truthy(xa_be_wasm_f64x2_inv_var_p(EndOp, IvNm, I0, N0, I1, N1, I2, N2))) andalso
                        (not al_null(maps:get("tv3", Fx, nil)))) of
                        true ->
                            HitNm = al_str(xa_air_v_op_arg1(al_nth(1, xa_air_term_args(T1)))),
                            DirRet = case (not al_truthy(maps:get("framed", Fx, nil))) of
                                true ->
                                    case (not al_truthy(maps:get("cold-wrap", Fx, nil))) of
                                        true ->
                                            case (not al_truthy(maps:get("has-hnd", Fx, nil))) of
                                                true ->
                                                    case (case maps:get("nat", Fx, nil) of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            0
                                                    end =:= 0) of
                                                        true ->
                                                            case (maps:get("res", Fx, nil) =:= [126]) of
                                                                true ->
                                                                    case al_null(xa_air_v_op_arg2(al_nth(1, xa_air_term_args(T1)))) of
                                                                        true ->
                                                                            xa_be_wasm_f64x2_ret_iv_blk_p(Blks, 0, maps:get("nb", Fx, nil), HitNm, IvNm);
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            [
                                IvLoc,
                                EndOp,
                                al_nth(1, Ld0),
                                al_nth(1, Ld1),
                                al_nth(2, Ld0),
                                al_cdr(Sub0),
                                al_cdr(Sub1),
                                al_nth(2, xa_air_inst_args(In17)),
                                DirRet
                            ];
                        false -> nil
                    end
            end
    end.

%% Emit `f64x2.lt(dx*dx + dy*dy, tv2)` for two contiguous f64 lanes at `bx+tiv+off` / `by+tiv+off` using `tmp`.
% local
xa_be_wasm_f64x2_pair_lt(Bx, By, Tiv, Off, Tv0, Tv1, Tv2, Tmp, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(Bx, _Th1),
    _Th3 = xa_obj_wasm_local_get(Tiv, _Th2),
    _Th4 = xa_obj_wasm_op(106, _Th3),
    _Th5 = xa_obj_wasm_simd(0, _Th4),
    _Th6 = xa_obj_wasm_uleb(3, _Th5),
    _Th7 = xa_obj_wasm_uleb(Off, _Th6),
    _Th8 = xa_obj_wasm_local_get(Tv0, _Th7),
    _Th9 = xa_obj_wasm_simd(241, _Th8),
    _Th10 = xa_obj_wasm_local_tee(Tmp, _Th9),
    _Th11 = xa_obj_wasm_local_get(Tmp, _Th10),
    _Th12 = xa_obj_wasm_simd(242, _Th11),
    _Th13 = xa_obj_wasm_local_get(By, _Th12),
    _Th14 = xa_obj_wasm_local_get(Tiv, _Th13),
    _Th15 = xa_obj_wasm_op(106, _Th14),
    _Th16 = xa_obj_wasm_simd(0, _Th15),
    _Th17 = xa_obj_wasm_uleb(3, _Th16),
    _Th18 = xa_obj_wasm_uleb(Off, _Th17),
    _Th19 = xa_obj_wasm_local_get(Tv1, _Th18),
    _Th20 = xa_obj_wasm_simd(241, _Th19),
    _Th21 = xa_obj_wasm_local_tee(Tmp, _Th20),
    _Th22 = xa_obj_wasm_local_get(Tmp, _Th21),
    _Th23 = xa_obj_wasm_simd(242, _Th22),
    _Th24 = xa_obj_wasm_simd(240, _Th23),
    _Th25 = xa_obj_wasm_local_get(Tv2, _Th24),
    xa_obj_wasm_simd(73, _Th25).

%% Emit exact hit-offset exit: `hit = tiv + (((tmsk & 1) == 0) << 3)` -> set `$mvn = 1` + `return`, or `br br-depth`.
% local
xa_be_wasm_f64x2_hit_exit(Tiv, Tmsk, DirRet, BrDepth, Acc) ->
    Ah = xa_obj_wasm_op(
        106,
        xa_obj_wasm_op(
            116,
            xa_obj_wasm_i32_const(
                3,
                xa_obj_wasm_op(
                    69,
                    xa_obj_wasm_op(
                        113,
                        xa_obj_wasm_i32_const(1, xa_obj_wasm_local_get(Tmsk, xa_obj_wasm_local_get(Tiv, Acc)))
                    )
                )
            )
        )
    ),
    case al_truthy(DirRet) of
        true ->
            xa_obj_wasm_op(
                15,
                xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), xa_obj_wasm_i32_const(1, xa_obj_wasm_op(173, Ah)))
            );
        false -> xa_obj_wasm_br(BrDepth, xa_obj_wasm_local_set(Tiv, Ah))
    end.

%% Emit hoisted v128-local f64x2 SIMD128 2-wide pre-loop with i64x2.bitmask exact hit index for early-exit 2D search.
xa_be_wasm_emit_f64x2_dist_preloop(M, Fx, Mc, Acc) ->
    IvLoc = al_nth(0, M),
    EndOp = al_nth(1, M),
    Bx = al_nth(2, M),
    By = al_nth(3, M),
    Off = al_nth(4, M),
    XiOp = al_nth(5, M),
    YiOp = al_nth(6, M),
    ThrOp = al_nth(7, M),
    DirRet = al_nth(8, M),
    Tiv = maps:get("tiv32", Fx, nil),
    Tend = maps:get("ti2", Fx, nil),
    Tmsk = maps:get("ti", Fx, nil),
    Tv0 = maps:get("tv0", Fx, nil),
    Tv1 = maps:get("tv1", Fx, nil),
    Tv2 = maps:get("tv2", Fx, nil),
    Tv3 = maps:get("tv3", Fx, nil),
    REnd = xa_be_wasm_op(EndOp, 126, nil, Fx, Mc, Acc),
    G0 = xa_obj_wasm_op(
        88,
        xa_obj_wasm_i64_const(2147483632, xa_obj_wasm_local_tee(maps:get("ta", Fx, nil), al_car(REnd)))
    ),
    G1 = xa_obj_wasm_op(
        113,
        xa_obj_wasm_op(88, xa_obj_wasm_i64_const(2147483632, xa_obj_wasm_local_get(IvLoc, G0)))
    ),
    A0 = xa_obj_wasm_if(64, G1),
    A1 = xa_obj_wasm_local_set(Tend, xa_obj_wasm_op(167, xa_obj_wasm_local_get(maps:get("ta", Fx, nil), A0))),
    A2 = xa_obj_wasm_local_set(Tiv, xa_obj_wasm_op(167, xa_obj_wasm_local_get(IvLoc, A1))),
    A2b = xa_obj_wasm_if(
        64,
        xa_obj_wasm_op(
            77,
            xa_obj_wasm_local_get(
                Tend,
                xa_obj_wasm_op(106, xa_obj_wasm_i32_const(16, xa_obj_wasm_local_get(Tiv, A2)))
            )
        )
    ),
    A2c = xa_obj_wasm_local_set(
        Tend,
        xa_obj_wasm_op(107, xa_obj_wasm_i32_const(16, xa_obj_wasm_local_get(Tend, A2b)))
    ),
    RXi = xa_be_wasm_op(XiOp, 124, nil, Fx, al_cdr(REnd), A2c),
    AXi = xa_obj_wasm_local_set(Tv0, xa_obj_wasm_simd(20, al_car(RXi))),
    RYi = xa_be_wasm_op(YiOp, 124, nil, Fx, al_cdr(RXi), AXi),
    AYi = xa_obj_wasm_local_set(Tv1, xa_obj_wasm_simd(20, al_car(RYi))),
    RTh = xa_be_wasm_op(ThrOp, 124, nil, Fx, al_cdr(RYi), AYi),
    ATh = xa_obj_wasm_local_set(Tv2, xa_obj_wasm_simd(20, al_car(RTh))),
    A3 = xa_obj_wasm_loop(64, xa_obj_wasm_block(64, ATh)),
    A4 = xa_obj_wasm_br_if(
        1,
        xa_obj_wasm_op(75, xa_obj_wasm_local_get(Tend, xa_obj_wasm_local_get(Tiv, A3)))
    ),
    A7 = xa_obj_wasm_if(
        64,
        xa_obj_wasm_local_tee(
            Tmsk,
            xa_obj_wasm_simd(196, xa_be_wasm_f64x2_pair_lt(Bx, By, Tiv, Off, Tv0, Tv1, Tv2, Tv3, A4))
        )
    ),
    A8 = xa_obj_wasm_end(xa_be_wasm_f64x2_hit_exit(Tiv, Tmsk, DirRet, 2, A7)),
    A10 = xa_obj_wasm_end(
        xa_obj_wasm_end(
            xa_obj_wasm_br(
                0,
                xa_obj_wasm_local_set(
                    Tiv,
                    xa_obj_wasm_op(106, xa_obj_wasm_i32_const(16, xa_obj_wasm_local_get(Tiv, A8)))
                )
            )
        )
    ),
    A11 = xa_obj_wasm_end(xa_obj_wasm_end(xa_obj_wasm_local_set(IvLoc, xa_obj_wasm_op(173, xa_obj_wasm_local_get(Tiv, A10))))),
    al_cons(A11, al_cdr(RTh)).

%% Emit SIMD128 (when `not ns`) or scalar 4x-unrolled unchecked 64-bit word fill loop for `rt_w1x_fill64`.
%% Params: 0=dp, 1=nw, 2=w64, 3=res; Locals: 6=p32 (i32), 7=cnt32 (i32), 8=v (v128 when `not ns`).
% local
xa_be_wasm_fill64_loop(Ns, Acc) ->
    case al_truthy(Ns) of
        true ->
            xa_be_wasm_asm(
                Acc,
                lget(7),
                i32(4),
                op(79),
                nil,
                xa_obj_wasm_loop(64),
                lget(6),
                lget(2),
                mem(55, 3, 0),
                lget(6),
                lget(2),
                mem(55, 3, 8),
                lget(6),
                lget(2),
                mem(55, 3, 16),
                lget(6),
                lget(2),
                mem(55, 3, 24),
                lget(6),
                i32(32),
                op(106),
                lset(6),
                lget(7),
                i32(4),
                op(107),
                ltee(7),
                i32(4),
                op(79),
                xa_obj_wasm_br_if(0),
                end_(),
                end_(),
                lget(7),
                nil,
                xa_obj_wasm_loop(64),
                lget(6),
                lget(2),
                mem(55, 3, 0),
                lget(6),
                i32(8),
                op(106),
                lset(6),
                lget(7),
                i32(1),
                op(107),
                ltee(7),
                xa_obj_wasm_br_if(0),
                end_(),
                end_()
            );
        false ->
            xa_be_wasm_asm(
                Acc,
                lget(2),
                xa_obj_wasm_simd(18),
                lset(8),
                lget(7),
                i32(4),
                op(79),
                nil,
                xa_obj_wasm_loop(64),
                lget(6),
                lget(8),
                xa_r5w_vmem(11, 3, 0),
                lget(6),
                lget(8),
                xa_r5w_vmem(11, 3, 16),
                lget(6),
                i32(32),
                op(106),
                lset(6),
                lget(7),
                i32(4),
                op(107),
                ltee(7),
                i32(4),
                op(79),
                xa_obj_wasm_br_if(0),
                end_(),
                end_(),
                lget(7),
                i32(2),
                op(79),
                nil,
                lget(6),
                lget(8),
                xa_r5w_vmem(11, 3, 0),
                lget(6),
                i32(16),
                op(106),
                lset(6),
                lget(7),
                i32(2),
                op(107),
                lset(7),
                end_(),
                lget(7),
                nil,
                lget(6),
                lget(2),
                mem(55, 3, 0),
                end_()
            )
    end.

%% Native Wasm32 bulk-memory leaf for `rt_w1x_fill64`: single bounds check, `memory.fill` for 0/-1, and unchecked
%% SIMD128 (or scalar under `--wasm-no-simd`) stores for arbitrary 64-bit words.
xa_be_wasm_fill64_rec(Ns) ->
    Body = xa_be_wasm_asm(
        nil,
        lget(1),
        i64(0),
        op(87),
        nil,
        i32(1),
        gset(xa_be_wasm_g_mvn()),
        lget(3),
        op(15),
        end_(),
        lget(1),
        i64(536870911),
        op(86),
        xa_be_wasm_oob_br(),
        lget(1),
        i64(3),
        op(134),
        ltee(4),
        gget(xa_be_wasm_g_memlim()),
        ltee(5),
        op(86),
        xa_be_wasm_oob_br(),
        lget(0),
        i64(4096),
        op(125),
        lget(5),
        lget(4),
        op(125),
        op(86),
        xa_be_wasm_oob_br(),
        lget(2),
        op(80),
        lget(2),
        i64(-1),
        op(81),
        op(114),
        nil,
        lget(0),
        op(167),
        lget(2),
        op(167),
        lget(4),
        op(167),
        mfill(),
        i32(1),
        gset(xa_be_wasm_g_mvn()),
        lget(3),
        op(15),
        end_(),
        lget(0),
        op(167),
        lset(6),
        lget(1),
        op(167),
        lset(7),
        xa_be_wasm_fill64_loop(Ns),
        i32(1),
        gset(xa_be_wasm_g_mvn()),
        lget(3)
    ),
    [
        "rt_w1x_fill64",
        [126, 126, 126, 126],
        [126],
        case al_truthy(Ns) of
            true -> [126, 126, 127, 127];
            false -> [126, 126, 127, 127, 123]
        end,
        Body
    ].

%% Bulk-memory Wasm32 overrides for strbuf/string/GC copy routines (replaces per-16B `__wasm_chk16` SIMD copy ladders
%% with single hardware `memory.copy` ops; compatible with default, `--wasm-compact`, and `--wasm-embedded`).
xa_be_wasm_bulk_rt_overrides() ->
    [
        [
            routine,
            "rt_w1d_strbuf_reserve",
            [[sb, val], [extra, i64], [unique, i64]],
            '->',
            [val, i64],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', sb]]],
                [
                    'if',
                    ['or', ['!=', ['and', w, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 208]],
                    [progn, [call, "rt_w1d_strbuf_err", sb], [ret, [nil], 0]]
                ]
            ],
            [
                'let*',
                [
                    [p, ptr, ['i64->ptr', ['val->i64', sb]]],
                    [n, i64, [load, i64, p, 3]],
                    [cap, i64, [load, i64, p, 11]],
                    [need, i64, ['+', n, extra]]
                ],
                ['if', ['u>', need, 268435456], [progn, ['call-void', "rt_prim_oob"], [ret, [nil], 0]]],
                ['if', ['==', extra, 0], [ret, sb, n]],
                [
                    'if',
                    ['and', ['!=', unique, 0], ['<=', need, cap], ['!=', [call, "rt_w1d_strbuf_writable", sb], 0]],
                    [ret, sb, n]
                ],
                [
                    'let',
                    [[next, i64, cap]],
                    [
                        while,
                        ['<', next, need],
                        ['set!', next, ['if', ['>', next, 134217728], 268435456, [shl, next, 1]]]
                    ],
                    [
                        'let',
                        [[out, val, [call, "rt_w1d_strbuf_alloc", next, n]]],
                        [
                            'if',
                            ['>', n, 0],
                            [memcpy, ['i64->ptr', ['+', ['val->i64', out], 19]], ['i64->ptr', ['+', ['val->i64', sb], 19]], n]
                        ],
                        [ret, out, n]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1d_strbuf_copy_long",
            [[sb, val], [src_i, i64], [dst_i, i64], [count, i64], [new_n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [memcpy, ['i64->ptr', dst_i], ['i64->ptr', src_i], count],
            [store, i64, ['i64->ptr', ['val->i64', sb]], 3, new_n],
            [ret, sb]
        ],
        [
            routine,
            "rt_w1d_strbuf_to_str_slow",
            [[sb, val], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', n, 0], [ret, [data, "rt_d_empty"]]],
            [
                'let',
                [[out, val, [call, "rt_str_alloc_any", n]]],
                [memcpy, ['i64->ptr', ['+', ['val->i64', out], 14]], ['i64->ptr', ['+', ['val->i64', sb], 19]], n],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w1d_str_fill_long",
            [[dst, i64], [src_i, i64], [n, i64]],
            '->',
            [val],
            [attrs, noguard],
            [memcpy, ['i64->ptr', ['+', dst, 16]], ['i64->ptr', src_i], n],
            [ret, ['i64->val', ['or', dst, 2]]]
        ],
        [
            routine,
            "rt_w1s_gc_copy_2gen",
            [[v, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [to_slot, i64], [is_maj, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', v, 7]]],
                ['if', ['u>=', ['-', tg, 1], 6], [ret, v]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', v, tg]],
                        [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                        [osz, i64, ['if', ['and', ['!=', is_maj, 0], ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]]
                    ],
                    [
                        'if',
                        ['not', ['or', ['u<', ['-', obj, os], osz], ['u<', ['-', obj, ns], nsz]]],
                        [
                            progn,
                            [
                                'if',
                                ['and', ['or', ['==', tg, 2], ['==', tg, 5]], ['or', ['!=', is_maj, 0], ['==', os, 0]]],
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 69648]], 0], 0],
                                    [
                                        'let',
                                        [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                                        [
                                            'if',
                                            ['or', ['!=', ['and', hdr, 4], 0], ['==', ['and', hdr, 248], 144]],
                                            ['call-void', "rt_w1s_sbin_mark", ['-', obj, 16]]
                                        ]
                                    ]
                                ]
                            ],
                            [ret, v]
                        ]
                    ],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                        ['if', ['!=', ['and', hdr, 1], 0], [ret, ['or', ['-', hdr, 1], tg]]],
                        [
                            'let',
                            [[totb, i64, [shr, hdr, 8]]],
                            [
                                'if',
                                ['and', ['!=', is_maj, 0], ['u>=', totb, 262144]],
                                [
                                    'let',
                                    [[lv, i64, [call, "rt_w1s_los_try_promote", obj, hdr, tg, 1]]],
                                    ['if', ['!=', lv, 0], [ret, lv]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [dst, i64, [load, i64, ['i64->ptr', to_slot], 0]],
                                    [op, ptr, ['i64->ptr', obj]],
                                    [dp, ptr, ['i64->ptr', dst]]
                                ],
                                [store, i64, ['i64->ptr', to_slot], 0, ['+', dst, totb]],
                                [store, i64, dp, 0, hdr],
                                [
                                    'if',
                                    ['==', totb, 24],
                                    [progn, [store, i64, dp, 8, [load, i64, op, 8]], [store, i64, dp, 16, [load, i64, op, 16]]],
                                    [
                                        'if',
                                        ['==', totb, 16],
                                        [store, i64, dp, 8, [load, i64, op, 8]],
                                        [
                                            'if',
                                            ['==', totb, 32],
                                            [
                                                progn,
                                                [store, i64, dp, 8, [load, i64, op, 8]],
                                                [store, i64, dp, 16, [load, i64, op, 16]],
                                                [store, i64, dp, 24, [load, i64, op, 24]]
                                            ],
                                            [memcpy, ['i64->ptr', ['+', dst, 8]], ['i64->ptr', ['+', obj, 8]], ['-', totb, 8]]
                                        ]
                                    ]
                                ],
                                [store, i64, op, 0, ['or', dst, 1]],
                                [ret, ['or', dst, tg]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

