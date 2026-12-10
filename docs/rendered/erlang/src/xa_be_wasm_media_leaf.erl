% [Alien pure view (erlang) | 30 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_media_leaf_rec/2]).

%% Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg.
% local
xa_r4w_vmem(Sub, Align, Off, Acc) ->
    xa_obj_wasm_uleb(Off, xa_obj_wasm_uleb(Align, xa_obj_wasm_simd(Sub, Acc))).

%% Emit `v128.load align=0 offset=off`.
% local
xa_r4w_vld(Off, Acc) ->
    xa_r4w_vmem(0, 0, Off, Acc).

%% Emit `v128.store align=0 offset=off`.
% local
xa_r4w_vst(Off, Acc) ->
    xa_r4w_vmem(11, 0, Off, Acc).

%% Emit `i8x16.shuffle` with 16 lane-index immediate bytes.
% local
xa_r4w_shuf(Lanes, Acc) ->
    xa_obj_wasm_simd_bytes(13, Lanes, Acc).

%% Emit `v128.const` with 16 raw immediate bytes.
% local
xa_r4w_vconst(Bs, Acc) ->
    xa_obj_wasm_simd_bytes(12, Bs, Acc).

%% Emit `v128.const` all-zero vector.
% local
xa_r4w_vzero(Acc) ->
    xa_r4w_vconst([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], Acc).

%% Emit `local.set dst (i32.wrap_i64 (local.get src))`.
% local
xa_r4w_wrap(Src, Dst, Acc) ->
    xa_be_wasm_asm(Acc, lget(Src), op(167), lset(Dst)).

%% Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`.
% local
xa_r4w_add32(Loc, Imm, Acc) ->
    xa_be_wasm_asm(Acc, lget(Loc), i32(Imm), op(106), lset(Loc)).

%% Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`.
% local
xa_r4w_loop_dec(Loc, Step, Acc) ->
    xa_be_wasm_asm(Acc, lget(Loc), i32(Step), op(107), ltee(Loc), i32(0), op(74), xa_obj_wasm_br_if(0)).

%% Emit a list of `n` repeated valtype bytes onto `acc`.
% local
xa_r4w_rep(N, Vt, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_r4w_rep(al_wrap((N - 1)), Vt, al_cons(Vt, Acc))
    end.

%% Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone).
% local
xa_r4w_byte_op_loop(Kind, Acc) ->
    A0 = xa_be_wasm_asm(Acc, xa_obj_wasm_loop(64), lget(6), lget(7), xa_r4w_vld(0), lget(8), xa_r4w_vld(0)),
    A1 = case (Kind =:= 0) of
        true -> xa_obj_wasm_simd(110, A0);
        false -> case (Kind =:= 1) of
            true -> xa_obj_wasm_simd(113, A0);
            false -> case (Kind =:= 2) of
                true -> xa_be_wasm_asm(
                    A0,
                    lset(12),
                    lset(11),
                    lget(11),
                    lget(12),
                    xa_obj_wasm_simd(123),
                    lget(11),
                    lget(12),
                    xa_obj_wasm_simd(81),
                    lget(13),
                    xa_obj_wasm_simd(78),
                    xa_obj_wasm_simd(113)
                );
                false -> case (Kind =:= 3) of
                    true -> xa_be_wasm_asm(
                        A0,
                        lset(12),
                        lset(11),
                        lget(11),
                        lget(12),
                        xa_obj_wasm_simd(121),
                        lget(11),
                        lget(12),
                        xa_obj_wasm_simd(119),
                        xa_obj_wasm_simd(113)
                    );
                    false -> case (Kind =:= 4) of
                        true -> xa_obj_wasm_simd(119, A0);
                        false -> xa_obj_wasm_simd(121, A0)
                    end
                end
            end
        end
    end,
    xa_be_wasm_asm(
        A1,
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(9, 16),
        end_()
    ).

%% Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5.
% local
xa_r4w_byte_op_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        xa_r4w_wrap(4, 9),
        xa_r4w_wrap(0, 10),
        lget(10),
        op(69),
        nil,
        xa_r4w_byte_op_loop(0),
        else_(),
        lget(10),
        i32(1),
        op(70),
        nil,
        xa_r4w_byte_op_loop(1),
        else_(),
        lget(10),
        i32(2),
        op(70),
        nil,
        i32(1),
        xa_obj_wasm_simd(15),
        lset(13),
        xa_r4w_byte_op_loop(2),
        else_(),
        lget(10),
        i32(3),
        op(70),
        nil,
        xa_r4w_byte_op_loop(3),
        else_(),
        lget(10),
        i32(4),
        op(70),
        nil,
        xa_r4w_byte_op_loop(4),
        else_(),
        xa_r4w_byte_op_loop(5),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        i64(0)
    ),
    ["rt_r4_byte_op_hw", xa_r4w_rep(6, 126, nil), [126], [127, 127, 127, 127, 127, 123, 123, 123], Body].

%% Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`).
% local
xa_r4w_swizzle_lane(K, Acc) ->
    Sh = al_wrap((K * 3)),
    Bsh = al_wrap((K * 8)),
    xa_be_wasm_asm(
        Acc,
        lget(7),
        i32(Sh),
        op(118),
        i32(7),
        op(113),
        ltee(11),
        i32(4),
        op(72),
        nil,
        lget(11),
        else_(),
        i32(255),
        end_(),
        i32(Bsh),
        op(116),
        lget(9),
        op(114),
        lset(9),
        lget(11),
        i32(5),
        op(70),
        nil,
        lget(10),
        i32(255),
        i32(Bsh),
        op(116),
        op(114),
        lset(10),
        end_()
    ).

%% Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter.
% local
xa_r4w_swizzle4_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 5),
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        xa_r4w_swizzle_lane(0),
        xa_r4w_swizzle_lane(1),
        xa_r4w_swizzle_lane(2),
        xa_r4w_swizzle_lane(3),
        lget(9),
        xa_obj_wasm_simd(17),
        xa_r4w_vconst([0, 0, 0, 0, 4, 4, 4, 4, 8, 8, 8, 8, 12, 12, 12, 12]),
        xa_obj_wasm_simd(112),
        lset(12),
        lget(10),
        xa_obj_wasm_simd(17),
        lset(13),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(6),
        xa_r4w_vld(0),
        lget(12),
        xa_obj_wasm_simd(14),
        lget(13),
        xa_obj_wasm_simd(80),
        xa_r4w_vst(0),
        xa_r4w_add32(5, 16),
        xa_r4w_add32(6, 16),
        xa_r4w_loop_dec(8, 4),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_swizzle4_hw",
        xa_r4w_rep(5, 126, nil),
        [126],
        [127, 127, 127, 127, 127, 127, 127, 123, 123],
        Body
    ].

%% Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1).
% local
xa_r4w_deint2_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(10, 32),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2).
% local
xa_r4w_deint3_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(10),
        xa_r4w_vld(32),
        lset(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf([1, 4, 7, 10, 13, 16, 19, 22, 25, 28, 31, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 18, 21, 24, 27, 30]),
        xa_r4w_vst(0),
        lget(8),
        lget(14),
        lget(15),
        xa_r4w_shuf([2, 5, 8, 11, 14, 17, 20, 23, 26, 29, 0, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 16, 19, 22, 25, 28, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(10, 48),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3).
% local
xa_r4w_deint4_loop(Acc) ->
    Lo8 = [0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23],
    Hi8 = [8, 9, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31],
    G01 = [0, 4, 8, 12, 16, 20, 24, 28, 1, 5, 9, 13, 17, 21, 25, 29],
    G23 = [2, 6, 10, 14, 18, 22, 26, 30, 3, 7, 11, 15, 19, 23, 27, 31],
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(10),
        xa_r4w_vld(32),
        lset(16),
        lget(10),
        xa_r4w_vld(48),
        lset(17),
        lget(14),
        lget(15),
        xa_r4w_shuf(G01),
        lset(18),
        lget(16),
        lget(17),
        xa_r4w_shuf(G01),
        lset(19),
        lget(14),
        lget(15),
        xa_r4w_shuf(G23),
        lset(20),
        lget(16),
        lget(17),
        xa_r4w_shuf(G23),
        lset(21),
        lget(6),
        lget(18),
        lget(19),
        xa_r4w_shuf(Lo8),
        xa_r4w_vst(0),
        lget(7),
        lget(18),
        lget(19),
        xa_r4w_shuf(Hi8),
        xa_r4w_vst(0),
        lget(8),
        lget(20),
        lget(21),
        xa_r4w_shuf(Lo8),
        xa_r4w_vst(0),
        lget(9),
        lget(20),
        lget(21),
        xa_r4w_shuf(Hi8),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_add32(10, 64),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
% local
xa_r4w_deinterleave_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 13),
        xa_r4w_wrap(2, 10),
        xa_r4w_wrap(3, 12),
        xa_r4w_wrap(4, 11),
        lget(6),
        lget(13),
        op(106),
        ltee(7),
        lget(13),
        op(106),
        ltee(8),
        lget(13),
        op(106),
        lset(9),
        lget(12),
        i32(2),
        op(70),
        nil,
        xa_r4w_deint2_loop(),
        else_(),
        lget(12),
        i32(3),
        op(70),
        nil,
        xa_r4w_deint3_loop(),
        else_(),
        xa_r4w_deint4_loop(),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_deinterleave_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, nil)),
        Body
    ].

%% Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1).
% local
xa_r4w_int2_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31]),
        xa_r4w_vst(16),
        xa_r4w_add32(6, 32),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2).
% local
xa_r4w_int3_loop(Acc) ->
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(9),
        xa_r4w_vld(0),
        lset(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 16, 0, 1, 17, 0, 2, 18, 0, 3, 19, 0, 4, 20, 0, 5]),
        lget(16),
        xa_r4w_shuf([0, 1, 16, 3, 4, 17, 6, 7, 18, 9, 10, 19, 12, 13, 20, 15]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([21, 0, 6, 22, 0, 7, 23, 0, 8, 24, 0, 9, 25, 0, 10, 26]),
        lget(16),
        xa_r4w_shuf([0, 21, 2, 3, 22, 5, 6, 23, 8, 9, 24, 11, 12, 25, 14, 15]),
        xa_r4w_vst(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 11, 27, 0, 12, 28, 0, 13, 29, 0, 14, 30, 0, 15, 31, 0]),
        lget(16),
        xa_r4w_shuf([26, 1, 2, 27, 4, 5, 28, 7, 8, 29, 10, 11, 30, 13, 14, 31]),
        xa_r4w_vst(32),
        xa_r4w_add32(6, 48),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3).
% local
xa_r4w_int4_loop(Acc) ->
    Z0 = [0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23],
    Z1 = [8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31],
    W0 = [0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23],
    W1 = [8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31],
    xa_be_wasm_asm(
        Acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(9),
        xa_r4w_vld(0),
        lset(16),
        lget(10),
        xa_r4w_vld(0),
        lset(17),
        lget(14),
        lget(15),
        xa_r4w_shuf(Z0),
        lset(18),
        lget(14),
        lget(15),
        xa_r4w_shuf(Z1),
        lset(19),
        lget(16),
        lget(17),
        xa_r4w_shuf(Z0),
        lset(20),
        lget(16),
        lget(17),
        xa_r4w_shuf(Z1),
        lset(21),
        lget(6),
        lget(18),
        lget(20),
        xa_r4w_shuf(W0),
        xa_r4w_vst(0),
        lget(6),
        lget(18),
        lget(20),
        xa_r4w_shuf(W1),
        xa_r4w_vst(16),
        lget(6),
        lget(19),
        lget(21),
        xa_r4w_shuf(W0),
        xa_r4w_vst(32),
        lget(6),
        lget(19),
        lget(21),
        xa_r4w_shuf(W1),
        xa_r4w_vst(48),
        xa_r4w_add32(6, 64),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_add32(10, 16),
        xa_r4w_loop_dec(11, 16),
        end_()
    ).

%% Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
% local
xa_r4w_interleave_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 13),
        xa_r4w_wrap(3, 12),
        xa_r4w_wrap(4, 11),
        lget(7),
        lget(13),
        op(106),
        ltee(8),
        lget(13),
        op(106),
        ltee(9),
        lget(13),
        op(106),
        lset(10),
        lget(12),
        i32(2),
        op(70),
        nil,
        xa_r4w_int2_loop(),
        else_(),
        lget(12),
        i32(3),
        op(70),
        nil,
        xa_r4w_int3_loop(),
        else_(),
        xa_r4w_int4_loop(),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_interleave_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, nil)),
        Body
    ].

%% Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1).
% local
xa_r4w_macc_load(Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(13),
        i32(1),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        lset(23),
        xa_r4w_add32(12, 16),
        else_(),
        lget(13),
        i32(-4),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        ltee(27),
        lget(27),
        xa_r4w_shuf([0, 0, 2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 14, 14]),
        lset(23),
        xa_r4w_add32(12, 16),
        else_(),
        lget(13),
        i32(-2),
        op(70),
        nil,
        lget(12),
        xa_r4w_vmem(93, 0, 0),
        ltee(27),
        lget(27),
        xa_r4w_shuf([0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7]),
        lset(23),
        xa_r4w_add32(12, 8),
        else_(),
        lget(13),
        op(69),
        nil,
        lget(12),
        xa_r4w_vmem(7, 0, 0),
        lset(23),
        else_(),
        lget(13),
        i32(2),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
        lset(23),
        xa_r4w_add32(12, 32),
        else_(),
        lget(13),
        i32(3),
        op(70),
        nil,
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf([0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(12),
        xa_r4w_vld(32),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        lset(23),
        xa_r4w_add32(12, 48),
        else_(),
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf([0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(27),
        lget(12),
        xa_r4w_vld(32),
        lget(12),
        xa_r4w_vld(48),
        xa_r4w_shuf([0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(28),
        lget(27),
        lget(28),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23]),
        lset(23),
        xa_r4w_add32(12, 64),
        end_(),
        end_(),
        end_(),
        end_(),
        end_(),
        end_()
    ).

%% Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes.
% local
xa_r4w_macc_q(AccLoc, SrcLoc, ExtOp, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(AccLoc),
        lget(SrcLoc),
        xa_obj_wasm_simd(ExtOp),
        lget(24),
        xa_obj_wasm_simd(181),
        xa_obj_wasm_simd(174),
        lset(AccLoc)
    ).

%% Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter.
% local
xa_r4w_macc_u8_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 5),
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        lget(6),
        mem(40, 2, 0),
        lset(14),
        lget(6),
        mem(40, 2, 8),
        lset(15),
        lget(6),
        mem(40, 2, 16),
        lset(16),
        lget(6),
        mem(40, 2, 24),
        lset(17),
        lget(7),
        mem(40, 2, 0),
        lset(9),
        lget(7),
        mem(40, 2, 80),
        xa_obj_wasm_simd(17),
        lset(18),
        lget(7),
        mem(40, 2, 88),
        lset(10),
        xa_obj_wasm_loop(64),
        lget(18),
        lset(19),
        lget(18),
        lset(20),
        lget(18),
        lset(21),
        lget(18),
        lset(22),
        i32(0),
        lset(11),
        xa_obj_wasm_loop(64),
        lget(11),
        op(69),
        nil,
        lget(14),
        else_(),
        lget(11),
        i32(1),
        op(70),
        nil,
        lget(15),
        else_(),
        lget(11),
        i32(2),
        op(70),
        nil,
        lget(16),
        else_(),
        lget(17),
        end_(),
        end_(),
        end_(),
        lset(12),
        lget(7),
        lget(11),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 48),
        lset(13),
        xa_r4w_macc_load(),
        lget(11),
        op(69),
        nil,
        lget(12),
        lset(14),
        else_(),
        lget(11),
        i32(1),
        op(70),
        nil,
        lget(12),
        lset(15),
        else_(),
        lget(11),
        i32(2),
        op(70),
        nil,
        lget(12),
        lset(16),
        else_(),
        lget(12),
        lset(17),
        end_(),
        end_(),
        end_(),
        lget(7),
        lget(11),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 16),
        xa_obj_wasm_simd(17),
        lset(24),
        lget(23),
        xa_obj_wasm_simd(137),
        lset(25),
        lget(23),
        xa_obj_wasm_simd(138),
        lset(26),
        xa_r4w_macc_q(19, 25, 169),
        xa_r4w_macc_q(20, 25, 170),
        xa_r4w_macc_q(21, 26, 169),
        xa_r4w_macc_q(22, 26, 170),
        lget(11),
        i32(1),
        op(106),
        ltee(11),
        lget(9),
        op(72),
        xa_obj_wasm_br_if(0),
        end_(),
        lget(5),
        lget(19),
        lget(10),
        xa_obj_wasm_simd(172),
        lget(20),
        lget(10),
        xa_obj_wasm_simd(172),
        xa_obj_wasm_simd(133),
        lget(21),
        lget(10),
        xa_obj_wasm_simd(172),
        lget(22),
        lget(10),
        xa_obj_wasm_simd(172),
        xa_obj_wasm_simd(133),
        xa_obj_wasm_simd(102),
        xa_r4w_vst(0),
        xa_r4w_add32(5, 16),
        xa_r4w_loop_dec(8, 16),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_macc_u8_hw",
        xa_r4w_rep(5, 126, nil),
        [126],
        xa_r4w_rep(13, 127, xa_r4w_rep(11, 123, nil)),
        Body
    ].

%% Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`.
% local
xa_r4w_rh_store_lane(Vloc, Lane, Off, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(6),
        lget(Vloc),
        xa_obj_wasm_simd_lane(29, Lane),
        lset(19),
        lget(13),
        nil,
        lget(19),
        i64(8),
        op(134),
        lget(17),
        op(124),
        lget(18),
        op(128),
        else_(),
        lget(19),
        lget(17),
        op(124),
        lget(18),
        op(135),
        end_(),
        ltee(19),
        i64(-2147483648),
        op(83),
        nil,
        i64(-2147483648),
        else_(),
        lget(19),
        i64(2147483647),
        op(85),
        nil,
        i64(2147483647),
        else_(),
        lget(19),
        end_(),
        end_(),
        op(167),
        mem(54, 2, Off)
    ).

%% Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4).
% local
xa_r4w_resample_h_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 8),
        xa_r4w_wrap(3, 9),
        xa_r4w_wrap(4, 10),
        xa_r4w_wrap(5, 11),
        lget(11),
        mem(40, 2, 0),
        lset(12),
        lget(11),
        mem(40, 2, 16),
        lset(13),
        lget(11),
        mem(41, 3, 24),
        lset(17),
        lget(11),
        mem(41, 3, 32),
        lset(18),
        i32(0),
        lset(14),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(14),
        lget(12),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(10),
        lget(14),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        lset(15),
        lget(10),
        lget(14),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 8),
        lset(16),
        xa_r4w_vzero(),
        lset(20),
        xa_r4w_vzero(),
        lset(21),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(15),
        lget(16),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(7),
        lget(8),
        lget(15),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        i32(2),
        op(116),
        op(106),
        xa_r4w_vmem(92, 0, 0),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(169),
        lset(22),
        lget(9),
        lget(15),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        xa_obj_wasm_simd(17),
        lset(23),
        lget(20),
        lget(22),
        lget(23),
        xa_obj_wasm_simd(220),
        xa_obj_wasm_simd(206),
        lset(20),
        lget(21),
        lget(22),
        lget(23),
        xa_obj_wasm_simd(221),
        xa_obj_wasm_simd(206),
        lset(21),
        xa_r4w_add32(15, 1),
        br(0),
        end_(),
        end_(),
        xa_r4w_rh_store_lane(20, 0, 0),
        xa_r4w_rh_store_lane(20, 1, 4),
        xa_r4w_rh_store_lane(21, 0, 8),
        xa_r4w_rh_store_lane(21, 1, 12),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(14, 1),
        br(0),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_resample_h_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(11, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, nil))),
        Body
    ].

%% Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`.
% local
xa_r4w_rv_store_lane(Vloc, Lane, Off, Acc) ->
    xa_be_wasm_asm(
        Acc,
        lget(6),
        lget(Vloc),
        xa_obj_wasm_simd_lane(29, Lane),
        lget(19),
        op(124),
        lset(21),
        lget(14),
        nil,
        lget(21),
        i64(0),
        op(87),
        nil,
        i64(0),
        else_(),
        lget(21),
        lget(20),
        op(128),
        end_(),
        else_(),
        lget(21),
        lget(20),
        op(135),
        end_(),
        ltee(21),
        i64(0),
        op(83),
        nil,
        i64(0),
        else_(),
        lget(21),
        i64(255),
        op(85),
        nil,
        i64(255),
        else_(),
        lget(21),
        end_(),
        end_(),
        op(167),
        mem(58, 0, Off)
    ).

%% Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter.
% local
xa_r4w_resample_v16_rec() ->
    Body = xa_be_wasm_asm(
        nil,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 8),
        xa_r4w_wrap(3, 9),
        xa_r4w_wrap(4, 10),
        xa_r4w_wrap(5, 11),
        lget(11),
        mem(40, 2, 8),
        lset(12),
        lget(11),
        mem(40, 2, 16),
        lset(18),
        lget(11),
        mem(40, 2, 24),
        lset(17),
        lget(11),
        mem(40, 2, 32),
        lset(13),
        lget(11),
        mem(40, 2, 40),
        lset(14),
        lget(11),
        mem(41, 3, 48),
        lset(19),
        lget(11),
        mem(41, 3, 56),
        lset(20),
        i32(0),
        lset(15),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(15),
        lget(12),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(18),
        lset(16),
        xa_r4w_vzero(),
        lset(22),
        xa_r4w_vzero(),
        lset(23),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(16),
        lget(17),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(7),
        lget(9),
        lget(16),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        lget(13),
        op(107),
        lget(8),
        op(108),
        lget(15),
        op(106),
        i32(2),
        op(116),
        op(106),
        xa_r4w_vld(0),
        lset(24),
        lget(10),
        lget(16),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        xa_obj_wasm_simd(17),
        lset(25),
        lget(22),
        lget(24),
        lget(25),
        xa_obj_wasm_simd(220),
        xa_obj_wasm_simd(206),
        lset(22),
        lget(23),
        lget(24),
        lget(25),
        xa_obj_wasm_simd(221),
        xa_obj_wasm_simd(206),
        lset(23),
        xa_r4w_add32(16, 1),
        br(0),
        end_(),
        end_(),
        xa_r4w_rv_store_lane(22, 0, 0),
        xa_r4w_rv_store_lane(22, 1, 1),
        xa_r4w_rv_store_lane(23, 0, 2),
        xa_r4w_rv_store_lane(23, 1, 3),
        xa_r4w_add32(6, 4),
        xa_r4w_add32(15, 4),
        br(0),
        end_(),
        end_(),
        i64(0)
    ),
    [
        "rt_r4_resample_v16_hw",
        xa_r4w_rep(6, 126, nil),
        [126],
        xa_r4w_rep(13, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, nil))),
        Body
    ].

%% Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden.
xa_be_wasm_media_leaf_rec(Nm, Ns) ->
    case (Nm =:= "rt_media_hw_probe") of
        true -> [
            Nm,
            [126],
            [126],
            nil,
            xa_obj_wasm_i64_const(
                case al_truthy(Ns) of
                    true -> 0;
                    false -> 1
                end,
                nil
            )
        ];
        false -> case al_truthy(Ns) of
            true -> nil;
            false -> case (Nm =:= "rt_r4_byte_op_hw") of
                true -> xa_r4w_byte_op_rec();
                false -> case (Nm =:= "rt_r4_swizzle4_hw") of
                    true -> xa_r4w_swizzle4_rec();
                    false -> case (Nm =:= "rt_r4_deinterleave_hw") of
                        true -> xa_r4w_deinterleave_rec();
                        false -> case (Nm =:= "rt_r4_interleave_hw") of
                            true -> xa_r4w_interleave_rec();
                            false -> case (Nm =:= "rt_r4_macc_u8_hw") of
                                true -> xa_r4w_macc_u8_rec();
                                false -> case (Nm =:= "rt_r4_resample_h_hw") of
                                    true -> xa_r4w_resample_h_rec();
                                    false -> case (Nm =:= "rt_r4_resample_v16_hw") of
                                        true -> xa_r4w_resample_v16_rec();
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

