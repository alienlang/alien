% [Alien pure view (erlang) | 28 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_h2l_tvec_kind_str/1, xa_air_h2l_tvec_subtag/1, xa_air_h2l_tvec_scale/1, xa_air_h2l_tvec_ety/1, xa_air_h2l_tvec_float_p/1, xa_air_h2l_packed_set_kind/1, xa_air_h2l_tvec_len_kind/1, xa_air_h2l_tvec_ref_kind/7, xa_air_h2l_tvec_bits_idx_p/1, xa_air_h2l_emit_tvec_ref/12, xa_air_h2l_emit_tvec_ref_chk/12, xa_air_h2l_emit_tvec_ref_trap/12, xa_air_h2l_close_trap_call/5, xa_air_h2l_emit_tvec_ref_join/12, xa_air_h2l_emit_packed_set/7, xa_air_l_worker_drop_guards/1, xa_air_wproof_certify_fns/2, xa_air_wproof_l_check/1, xa_air_wproof_module_proposals_p/1]).

%% Element kind name string for packed vector kind tag ('f64 'f32 'i64 'i32 'u8).
xa_air_h2l_tvec_kind_str(Ek) ->
    case (Ek =:= f64) of
        true -> "f64-vec";
        false -> case (Ek =:= f32) of
            true -> "f32-vec";
            false -> case (Ek =:= i64) of
                true -> "i64-vec";
                false -> case (Ek =:= i32) of
                    true -> "i32-vec";
                    false -> case (Ek =:= u8) of
                        true -> "u8-vec";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Packed vector runtime subtag for element kind tag ('f64 'f32 'i64 'i32 'u8).
xa_air_h2l_tvec_subtag(Ek) ->
    case (Ek =:= f64) of
        true -> 56;
        false -> case (Ek =:= f32) of
            true -> 88;
            false -> case (Ek =:= i64) of
                true -> 136;
                false -> case (Ek =:= i32) of
                    true -> 184;
                    false -> case (Ek =:= u8) of
                        true -> 248;
                        false -> 0
                    end
                end
            end
        end
    end.

%% Packed vector element byte stride for element kind tag ('f64 'f32 'i64 'i32 'u8).
xa_air_h2l_tvec_scale(Ek) ->
    case ((Ek =:= f64) orelse (Ek =:= i64)) of
        true -> 8;
        false -> case ((Ek =:= f32) orelse (Ek =:= i32)) of
            true -> 4;
            false -> 1
        end
    end.

%% Packed vector raw AIR element type string for element kind tag ('f64 'f32 'i64 'i32 'u8).
xa_air_h2l_tvec_ety(Ek) ->
    case (Ek =:= f64) of
        true -> "f64";
        false -> case (Ek =:= f32) of
            true -> "f32";
            false -> case (Ek =:= i64) of
                true -> "i64";
                false -> case (Ek =:= i32) of
                    true -> "i32";
                    false -> "i8"
                end
            end
        end
    end.

%% True when element kind tag produces a boxed/unboxed f64 result ('f64 or 'f32).
xa_air_h2l_tvec_float_p(Ek) ->
    ((Ek =:= f64) orelse (Ek =:= f32)).

%% Packed vector kind tag for certified affine FBIP setter routine name, else nil.
xa_air_h2l_packed_set_kind(Cname) ->
    case (Cname =:= "rt_fbip_i64_vec_set") of
        true -> i64;
        false -> case (Cname =:= "rt_fbip_f64_vec_set") of
            true -> f64;
            false -> case (Cname =:= "rt_fbip_i32_vec_set") of
                true -> i32;
                false -> case (Cname =:= "rt_fbip_f32_vec_set") of
                    true -> f32;
                    false -> case (Cname =:= "rt_fbip_u8_vec_set") of
                        true -> u8;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Packed vector kind name for explicit `rt_b_*_vec_len` routine name, else nil.
xa_air_h2l_tvec_len_kind(Cname) ->
    case (Cname =:= "rt_b_i64_vec_len") of
        true -> "i64-vec";
        false -> case (Cname =:= "rt_b_f64_vec_len") of
            true -> "f64-vec";
            false -> case (Cname =:= "rt_b_i32_vec_len") of
                true -> "i32-vec";
                false -> case (Cname =:= "rt_b_f32_vec_len") of
                    true -> "f32-vec";
                    false -> case (Cname =:= "rt_b_u8_vec_len") of
                        true -> "u8-vec";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64/'f32/'i64/'i32/'u8 for an explicit
%% typed vector reader or `at` on a vector of known typed-vector kind, else nil.
xa_air_h2l_tvec_ref_kind(Cname, Args, OrigArgs, Dsts, Attrs, Kmap, Valtbl) ->
    case (not (((Cname =:= "rt_b_at") orelse
            (Cname =:= "rt_b_f64_vec_ref") orelse
            (Cname =:= "rt_b_i64_vec_ref") orelse
            (Cname =:= "rt_b_i32_vec_ref") orelse
            (Cname =:= "rt_b_f32_vec_ref") orelse
            (Cname =:= "rt_b_u8_vec_ref")) andalso
        (xa_list_len(Args) =:= 3) andalso
        (is_list(Dsts) andalso Dsts =/= []) andalso
        al_null(al_cdr(Dsts)) andalso
        (not al_null(al_nth(0, al_car(Dsts)))) andalso
        (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
        (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
        (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val"))) of
        true -> nil;
        false -> case (Cname =:= "rt_b_f64_vec_ref") of
            true -> f64;
            false -> case (Cname =:= "rt_b_f32_vec_ref") of
                true -> f32;
                false -> case (Cname =:= "rt_b_i64_vec_ref") of
                    true -> i64;
                    false -> case (Cname =:= "rt_b_i32_vec_ref") of
                        true -> i32;
                        false -> case (Cname =:= "rt_b_u8_vec_ref") of
                            true -> u8;
                            false -> Ak1h = xa_air_v_get_attr(Attrs, "k1"),
                            Ak1 = case (Ak1h =:= nil orelse Ak1h =:= []) of
                                true -> nil;
                                false -> al_cdr(Ak1h)
                            end,
                            case al_truthy(xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "f64-vec")) of
                                true -> f64;
                                false -> case al_truthy(xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "f32-vec")) of
                                    true -> f32;
                                    false -> case al_truthy(xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "i64-vec")) of
                                        true -> i64;
                                        false -> case al_truthy(xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "i32-vec")) of
                                            true -> i32;
                                            false -> case al_truthy(xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "u8-vec")) of
                                                true -> u8;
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

%% True for 8-byte lanes (f64/i64 and boxed `vec` slots): a tagged fixnum index's raw bits (`i << 3`) are already the
%% lane's byte offset, so the read indexes with scale 1 and needs no untagging `l.sar`.
xa_air_h2l_tvec_bits_idx_p(Ek) ->
    (xa_air_h2l_tvec_scale(Ek) =:= 8).

%% Emit the raw element load (constant offset or indexed SIB) for a packed typed vector read; an 8-byte lane takes
%% `ui-op` as the tagged index bits (byte offset, scale 1), narrower lanes the untagged index.
% local
xa_air_h2l_tvec_load_raw(Ek, XOp, UiOp, ConstK, St) ->
    Ety = xa_air_h2l_tvec_ety(Ek),
    Sc = xa_air_h2l_tvec_scale(Ek),
    case (not (ConstK =:= nil orelse ConstK =:= [])) of
        true ->
            xa_air_h2l_emit_fresh(
                Ety,
                "l.load",
                [['imm-type', Ety], XOp, ['imm-i', al_wrap((11 + al_wrap((Sc * ConstK))))]],
                St
            );
        false ->
            xa_air_h2l_emit_fresh(
                Ety,
                "l.loadx",
                [
                    ['imm-type', Ety],
                    XOp,
                    UiOp,
                    [
                        'imm-i',
                        case (Sc =:= 8) of
                            true -> 1;
                            false -> Sc
                        end
                    ],
                    ['imm-i', 11]
                ],
                St
            )
    end.

%% Lower an element read of a packed typed vector inline: fixnum index, unsigned bounds check
%% against count at +3, raw element load at +11. Float elements ('f64/'f32) join unboxed into
%% `f64-unbox-map`; narrow integers ('i32/'u8) sign/zero-extend directly to fixnums without an
%% overflow branch.
xa_air_h2l_emit_tvec_ref(Ek, Rtn, XOp, IOp, Known, ConstK, KnownFix, Inb, Dst, Facts, Attrs, St) ->
    case (al_truthy(Inb) andalso
        al_truthy(Known) andalso
        (not (ConstK =:= nil orelse ConstK =:= [])) andalso
        (not (Ek =:= i64))) of
        true ->
            Er = xa_air_h2l_tvec_load_raw(Ek, XOp, nil, ConstK, St),
            case (Ek =:= f64) of
                true -> al_cdr(xa_air_h2l_box_f64_to(al_car(Er), Dst, Facts, Attrs, al_cdr(Er)));
                false -> case (Ek =:= f32) of
                    true -> Wr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", [[var, al_car(Er)]], al_cdr(Er)),
                    al_cdr(xa_air_h2l_box_f64_to(al_car(Wr), Dst, Facts, Attrs, al_cdr(Wr)));
                    false -> Extop = case (Ek =:= u8) of
                        true -> "l.zext";
                        false -> "l.sext"
                    end,
                    Xr = xa_air_h2l_emit_fresh("i64", Extop, [['imm-type', "i64"], [var, al_car(Er)]], al_cdr(Er)),
                    Sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Xr)], ['imm-i', 3]], al_cdr(Xr)),
                    xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Sr)]], [["tag0", true]], al_cdr(Sr))
                end
            end;
        false -> xa_air_h2l_emit_tvec_ref_chk(Ek, Rtn, XOp, IOp, Known, ConstK, KnownFix, Inb, Dst, Facts, Attrs, St)
    end.

%% Finish the checked element read once the raw lane value `er` has been loaded.
% local
xa_air_h2l_tvec_ref_finish(Ek, Rtn, XOp, IOp, Er, Sblk, Jblk, Src, Dst, Facts, Attrs, St) ->
    case al_truthy(xa_air_h2l_tvec_float_p(Ek)) of
        true -> Fr = case (Ek =:= f32) of
            true -> xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", [[var, al_car(Er)]], St);
            false -> al_cons(al_car(Er), St)
        end,
        St4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fr)], Src), al_cdr(Fr)),
        St5 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St4),
        Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], XOp, IOp], St5),
        Uvr = xa_air_h2l_emit_fresh(
            "f64",
            "call.rt",
            [['imm-sym', "rt_f64_unbox"], [var, al_car(Svr)]],
            al_cdr(Svr)
        ),
        St6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Uvr)], Src), al_cdr(Uvr)),
        Fvr = xa_air_h2l_fresh_val(St6),
        St7 = xa_air_h2l_open_blk(Jblk, [[al_car(Fvr), "f64", nil]], nil, al_cdr(Fvr)),
        al_cdr(xa_air_h2l_box_f64_to(al_car(Fvr), Dst, Facts, Attrs, St7));
        false -> case ((Ek =:= i32) orelse (Ek =:= u8)) of
            true -> Extop = case (Ek =:= u8) of
                true -> "l.zext";
                false -> "l.sext"
            end,
            Xr = xa_air_h2l_emit_fresh("i64", Extop, [['imm-type', "i64"], [var, al_car(Er)]], St),
            Sxr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Xr)], ['imm-i', 3]], al_cdr(Xr)),
            Fwr = xa_air_h2l_emit_fresh_attrs(
                "val",
                "l.fix.word",
                [[var, al_car(Sxr)]],
                [["tag0", true]],
                al_cdr(Sxr)
            ),
            St5_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
            St6_1 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St5_1),
            Svr_1 = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], XOp, IOp], St6_1),
            St7_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr_1)], Src), al_cdr(Svr_1)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St7_1);
            false -> Sxv = xa_air_h2l_fresh_val(St),
            Ovv = xa_air_h2l_fresh_val(al_cdr(Sxv)),
            S1 = xa_air_h2l_emit(
                [[al_car(Sxv), "i64"], [al_car(Ovv), "b1"]],
                "l.mul.ovf",
                [[var, al_car(Er)], ['imm-i', 8]],
                nil,
                al_cdr(Ovv)
            ),
            Bro = xa_air_h2l_fresh_blk(S1),
            St4_1 = begin
                _Th1 = al_cdr(Bro),
                _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ovv), Sblk, nil, al_car(Bro), nil, Src), _Th1),
                xa_air_h2l_open_blk(al_car(Bro), nil, nil, _Th2)
            end,
            Fwr_1 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Sxv)]], [["tag0", true]], St4_1),
            St5_2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr_1)], Src), al_cdr(Fwr_1)),
            St6_2 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St5_2),
            Svr_2 = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], XOp, IOp], St6_2),
            St7_2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr_2)], Src), al_cdr(Svr_2)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St7_2)
        end
    end.

%% Emit the checked form of a typed element read (`xa-air-h2l-emit-tvec-ref`), skipping the bounds comparison when
%% `inb` proves the constant index in range; a read whose every failing check raises takes the call-free trap form.
xa_air_h2l_emit_tvec_ref_chk(Ek, Rtn, XOp, IOp, Known, ConstK, KnownFix, Inb, Dst, Facts, Attrs, St) ->
    case al_truthy(xa_air_h2l_tvec_trap_p(Ek, Rtn, Known, Attrs)) of
        true ->
            xa_air_h2l_emit_tvec_ref_trap(
                Ek,
                Rtn,
                XOp,
                IOp,
                Known,
                ConstK,
                KnownFix,
                Inb,
                Dst,
                Facts,
                Attrs,
                St
            );
        false ->
            xa_air_h2l_emit_tvec_ref_join(
                Ek,
                Rtn,
                XOp,
                IOp,
                Known,
                ConstK,
                KnownFix,
                Inb,
                Dst,
                Facts,
                Attrs,
                St
            )
    end.

%% True when every failing check of a typed element read raises (an explicit `rt_b_*_vec_ref`, or `at` on a proven
%% receiver) and no lane needs a returning call: an i64 lane outside the fixnum range boxes through `rtn` unless
%% `fxuse` proves the immediately following instruction is an `h.fx.*` op that traps `int` on any non-fixnum.
% local
xa_air_h2l_tvec_trap_p(Ek, Rtn, Known, Attrs) ->
    case ((not (Ek =:= i64)) orelse (not al_null(xa_air_v_get_attr(Attrs, "fxuse")))) of
        true ->
            case Known of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not (Rtn =:= "rt_b_at"))
            end;
        false -> nil
    end.

%% Typed element read whose slow path only raises: a bad index reaches the shared `bounds` trap (the readers' own
%% error), a negative one is rebased in a cold block, and a wrong receiver re-runs `rtn` in a never-returning block.
%% An `inb` of `'var` (a variable index the vector shape facts proved within `[0, count)`) drops only the bounds
%% comparison: the receiver and fixnum index checks stay.
xa_air_h2l_emit_tvec_ref_trap(Ek, Rtn, XOp, IOp, Known, ConstK, KnownFix, Inb, Dst, Facts, Attrs, St) ->
    Src = xa_air_h2l_st_src(St),
    Brg = xa_air_h2l_fresh_blk(St),
    Gblk = al_car(Brg),
    Bce = case case al_truthy(Inb) of true -> (not (ConstK =:= nil orelse ConstK =:= [])); false -> nil end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Inb =:= var) of true -> KnownFix; false -> nil end
    end,
    Brt = case al_truthy(Bce) of
        true -> al_cons(nil, al_cdr(Brg));
        false -> xa_air_h2l_ensure_type_trap_blk("bounds", Src, al_cdr(Brg))
    end,
    Tblk = al_car(Brt),
    St1 = case al_truthy(Known) of
        true -> al_cdr(Brt);
        false -> xa_air_h2l_emit_subtag_guard(XOp, xa_air_h2l_tvec_subtag(Ek), Gblk, Src, al_cdr(Brt))
    end,
    St2 = case ((not (ConstK =:= nil orelse ConstK =:= [])) orelse al_truthy(KnownFix)) of
        true -> St1;
        false -> xa_air_h2l_emit_fix_guard(IOp, Tblk, Src, St1)
    end,
    Cr = case ((ConstK =:= nil orelse ConstK =:= []) andalso (Inb =:= var)) of
        true -> xa_air_h2l_tvec_vidx_inb(Ek, IOp, Src, St2);
        false -> case (ConstK =:= nil orelse ConstK =:= []) of
            true -> xa_air_h2l_tvec_vidx_chk(Ek, XOp, IOp, Tblk, Src, St2);
            false -> case (not al_truthy(Inb)) of
                true -> xa_air_h2l_tvec_cidx_chk(ConstK, XOp, Tblk, Src, St2);
                false -> case al_truthy(Known) of
                    true -> nil;
                    false -> Brl = xa_air_h2l_fresh_blk(St2),
                    [al_car(Brl) | al_cons(nil, xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Brl), nil, Src), al_cdr(Brl)))]
                end
            end
        end
    end,
    St3 = case (Cr =:= nil orelse Cr =:= []) of
        true -> St2;
        false ->
            S0 = case al_truthy(Bce) of
                true -> al_cdr(al_cdr(Cr));
                false -> xa_air_h2l_finish_local_trap_blk("bounds", Tblk, Src, al_cdr(al_cdr(Cr)))
            end,
            S1 = case al_truthy(Known) of
                true -> S0;
                false -> xa_air_h2l_tvec_emit_trap_blk(Gblk, Rtn, XOp, IOp, Src, S0)
            end,
            xa_air_h2l_open_blk(
                al_car(Cr),
                case al_null(al_nth(1, Cr)) of
                    true -> nil;
                    false -> [[al_nth(1, Cr), "i64", nil]]
                end,
                nil,
                S1
            )
    end,
    UiOp = case ((not (Cr =:= nil orelse Cr =:= [])) andalso (not al_null(al_nth(1, Cr)))) of
        true -> [var, al_nth(1, Cr)];
        false -> nil
    end,
    Er = xa_air_h2l_tvec_load_raw(Ek, XOp, UiOp, ConstK, St3),
    xa_air_h2l_tvec_ref_finish_tr(Ek, Er, Dst, Facts, Attrs, al_cdr(Er)).

%% Bounds check of a variable fixnum index: below the count, or negative and rebased by `+ n` in a cold block, it
%% enters the load block, else the `bounds` trap `tblk`. An 8-byte lane compares the tagged bits against `n << 3` and
%% passes them on as the byte offset. Leaves no block open; returns `(load-blk index-param . st)`.
% local
xa_air_h2l_tvec_vidx_chk(Ek, XOp, IOp, Tblk, Src, St) ->
    BitsP = xa_air_h2l_tvec_bits_idx_p(Ek),
    Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IOp], St),
    Sr = case al_truthy(BitsP) of
        true -> Wir;
        false -> xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir)], ['imm-i', 3]], al_cdr(Wir))
    end,
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 3]], al_cdr(Sr)),
    L8r = case al_truthy(BitsP) of
        true -> xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lr)], ['imm-i', 3]], al_cdr(Lr));
        false -> Lr
    end,
    Cr = xa_air_h2l_emit_fresh("b1", "l.ult", [[var, al_car(Sr)], [var, al_car(L8r)]], al_cdr(L8r)),
    Brl = xa_air_h2l_fresh_blk(al_cdr(Cr)),
    Brn = xa_air_h2l_fresh_blk(al_cdr(Brl)),
    St1 = begin
        _Th1 = al_cdr(Brn),
        _Th2 = xa_air_h2l_close_blk(
            xa_air_h2l_br_term(al_car(Cr), al_car(Brl), [al_car(Sr)], al_car(Brn), nil, Src),
            _Th1
        ),
        xa_air_h2l_open_blk(al_car(Brn), nil, ["cold"], _Th2)
    end,
    Ur = case al_truthy(BitsP) of
        true -> xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir)], ['imm-i', 3]], St1);
        false -> al_cons(al_car(Sr), St1)
    end,
    Ar = xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Ur)], [var, al_car(Lr)]], al_cdr(Ur)),
    C2r = xa_air_h2l_emit_fresh("b1", "l.ult", [[var, al_car(Ar)], [var, al_car(Lr)]], al_cdr(Ar)),
    Pxr = case al_truthy(BitsP) of
        true -> xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Ar)], ['imm-i', 3]], al_cdr(C2r));
        false -> al_cons(al_car(Ar), al_cdr(C2r))
    end,
    St2 = xa_air_h2l_close_blk(
        xa_air_h2l_br_term(al_car(C2r), al_car(Brl), [al_car(Pxr)], Tblk, nil, Src),
        al_cdr(Pxr)
    ),
    Pr = xa_air_h2l_fresh_val(St2),
    [al_car(Brl) | al_cons(al_car(Pr), al_cdr(Pr))].

%% Variable fixnum index proven within `[0, count)`: enter the load block with no comparison, passing the tagged bits
%% for an 8-byte lane (already the byte offset) or the untagged index otherwise. Leaves no block open; returns
%% `(load-blk index-param . st)` like `xa-air-h2l-tvec-vidx-chk`.
% local
xa_air_h2l_tvec_vidx_inb(Ek, IOp, Src, St) ->
    Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IOp], St),
    Sr = case al_truthy(xa_air_h2l_tvec_bits_idx_p(Ek)) of
        true -> Wir;
        false -> xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir)], ['imm-i', 3]], al_cdr(Wir))
    end,
    Brl = xa_air_h2l_fresh_blk(al_cdr(Sr)),
    St1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Brl), [al_car(Sr)], Src), al_cdr(Brl)),
    Pr = xa_air_h2l_fresh_val(St1),
    [al_car(Brl) | al_cons(al_car(Pr), al_cdr(Pr))].

%% Bounds check of a constant non-negative index (past the count it branches to `tblk`). Leaves no block open;
%% returns `(load-blk nil . st)`.
% local
xa_air_h2l_tvec_cidx_chk(ConstK, XOp, Tblk, Src, St) ->
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 3]], St),
    Cr = xa_air_h2l_emit_fresh("b1", "l.ult", [['imm-i', ConstK], [var, al_car(Lr)]], al_cdr(Lr)),
    Brl = xa_air_h2l_fresh_blk(al_cdr(Cr)),
    [al_car(Brl) | al_cons(nil, xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Cr), al_car(Brl), nil, Tblk, nil, Src), al_cdr(Brl)))].

%% Cold block `tblk` of a failed receiver guard: `rtn` on the original operands raises the exact type error.
% local
xa_air_h2l_tvec_emit_trap_blk(Tblk, Rtn, XOp, IOp, Src, St) ->
    xa_air_h2l_close_trap_call(Rtn, XOp, IOp, Src, xa_air_h2l_open_blk(Tblk, nil, ["cold"], St)).

%% Close the open cold block with `rtn x i`, a runtime reader call on operands it rejects (it raises and never
%% returns), then `unreachable`. Shared by the typed-vector and string reads.
xa_air_h2l_close_trap_call(Rtn, XOp, IOp, Src, St) ->
    Cr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], XOp, IOp], St),
    xa_air_h2l_close_blk(xa_air_mk_term("unreachable", nil, Src, nil), al_cdr(Cr)).

%% Finish a trap-form read in its load block: floats join the unboxed-f64 map, i32/u8 lanes become `tag0`
%% fixnums directly in `dst`, and fixnum-consumed i64 lanes check 61-bit range with `l.mul.ovf` and trap `int`.
% local
xa_air_h2l_tvec_ref_finish_tr(Ek, Er, Dst, Facts, Attrs, St) ->
    case (Ek =:= f64) of
        true -> al_cdr(xa_air_h2l_box_f64_to(al_car(Er), Dst, Facts, Attrs, St));
        false -> case (Ek =:= f32) of
            true -> Wr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", [[var, al_car(Er)]], St),
            al_cdr(xa_air_h2l_box_f64_to(al_car(Wr), Dst, Facts, Attrs, al_cdr(Wr)));
            false -> case (Ek =:= i64) of
                true -> Src = xa_air_h2l_st_src(St),
                Brt = xa_air_h2l_ensure_type_trap_blk("int", Src, St),
                Itblk = al_car(Brt),
                Sxv = xa_air_h2l_fresh_val(al_cdr(Brt)),
                Ovv = xa_air_h2l_fresh_val(al_cdr(Sxv)),
                S1 = xa_air_h2l_emit(
                    [[al_car(Sxv), "i64"], [al_car(Ovv), "b1"]],
                    "l.mul.ovf",
                    [[var, al_car(Er)], ['imm-i', 8]],
                    nil,
                    al_cdr(Ovv)
                ),
                Bro = xa_air_h2l_fresh_blk(S1),
                S2 = xa_air_h2l_close_blk(
                    xa_air_h2l_br_term(al_car(Ovv), Itblk, nil, al_car(Bro), nil, Src),
                    al_cdr(Bro)
                ),
                S3 = xa_air_h2l_finish_local_trap_blk("int", Itblk, Src, S2),
                S4 = xa_air_h2l_open_blk(al_car(Bro), nil, nil, S3),
                S5 = xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Sxv)]], [["tag0", true]], S4),
                xa_air_h2l_st_set_kinds(S5, xa_sb_put(Dst, "fix", xa_air_h2l_st_kmap(S5)), xa_air_h2l_st_dkmap(S5));
                false -> Xr = xa_air_h2l_emit_fresh(
                    "i64",
                    case (Ek =:= u8) of
                        true -> "l.zext";
                        false -> "l.sext"
                    end,
                    [['imm-type', "i64"], [var, al_car(Er)]],
                    St
                ),
                Sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Xr)], ['imm-i', 3]], al_cdr(Xr)),
                xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Sr)]], [["tag0", true]], al_cdr(Sr))
            end
        end
    end.

%% Checked typed element read whose slow path may return (an i64 lane, or `at` on an unproven receiver): every
%% failing check calls `rtn` in one cold block that rejoins the fast path's result.
xa_air_h2l_emit_tvec_ref_join(Ek, Rtn, XOp, IOp, Known, ConstK, KnownFix, Inb, Dst, Facts, Attrs, St) ->
    Src = xa_air_h2l_st_src(St),
    Brs = xa_air_h2l_fresh_blk(St),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    St1 = case al_truthy(Known) of
        true -> al_cdr(Brj);
        false -> xa_air_h2l_emit_subtag_guard(XOp, xa_air_h2l_tvec_subtag(Ek), Sblk, Src, al_cdr(Brj))
    end,
    St2 = case ((not (ConstK =:= nil orelse ConstK =:= [])) orelse al_truthy(KnownFix)) of
        true -> St1;
        false -> xa_air_h2l_emit_fix_guard(IOp, Sblk, Src, St1)
    end,
    BitsP = case (ConstK =:= nil orelse ConstK =:= []) of
        true ->
            xa_air_h2l_tvec_bits_idx_p(Ek);
        false -> nil
    end,
    Uir = case (not (ConstK =:= nil orelse ConstK =:= [])) of
        true -> al_cons(['imm-i', ConstK], St2);
        false ->
            Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IOp], St2),
            Sr = case al_truthy(BitsP) of
                true -> Wir;
                false -> xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir)], ['imm-i', 3]], al_cdr(Wir))
            end,
            al_cons([var, al_car(Sr)], al_cdr(Sr))
    end,
    UiOp = al_car(Uir),
    Bce = case case al_truthy(Inb) of true -> (not (ConstK =:= nil orelse ConstK =:= [])); false -> nil end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (Inb =:= var)
    end,
    St3 = case al_truthy(Bce) of
        true -> al_cdr(Uir);
        false ->
            Lr0 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 3]], al_cdr(Uir)),
            Lr = case al_truthy(BitsP) of
                true -> xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lr0)], ['imm-i', 3]], al_cdr(Lr0));
                false -> Lr0
            end,
            Bndr = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr)),
            Brf = xa_air_h2l_fresh_blk(al_cdr(Bndr)),
            _Th1 = al_cdr(Brf),
            _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bndr), al_car(Brf), nil, Sblk, nil, Src), _Th1),
            xa_air_h2l_open_blk(al_car(Brf), nil, nil, _Th2)
    end,
    Er = xa_air_h2l_tvec_load_raw(Ek, XOp, UiOp, ConstK, St3),
    xa_air_h2l_tvec_ref_finish(Ek, Rtn, XOp, IOp, Er, Sblk, Jblk, Src, Dst, Facts, Attrs, al_cdr(Er)).

%% Unbox/validate lane value `x` for packed setter of kind `ek` and emit `l.storex`. For 8-byte lanes (`f64`/`i64`),
%% `i-var` holds the tagged fixnum bits (byte offset, scale 1) matching `xa-air-h2l-tvec-load-raw`.
% local
xa_air_h2l_emit_packed_set_store(Ek, V, IVar, X, KnownX, Fail, Src, St) ->
    Ty = xa_air_h2l_tvec_ety(Ek),
    Sc0 = xa_air_h2l_tvec_scale(Ek),
    Sc = case (Sc0 =:= 8) of
        true -> 1;
        false -> Sc0
    end,
    case al_truthy(xa_air_h2l_tvec_float_p(Ek)) of
        true ->
            Fr = xa_air_h2l_unbox_f64_chk(X, KnownX, Fail, Src, St),
            Lane = case (Ek =:= f32) of
                true -> xa_air_h2l_emit_fresh("f32", "l.cvt.f32.f64", [[var, al_car(Fr)]], al_cdr(Fr));
                false -> Fr
            end,
            xa_air_h2l_emit_facts(
                nil,
                "l.storex",
                [['imm-type', Ty], V, [var, IVar], ['imm-i', Sc], ['imm-i', 11], [var, al_car(Lane)]],
                nil,
                nil,
                al_cdr(Lane)
            );
        false ->
            S6 = case al_truthy(KnownX) of
                true -> St;
                false -> xa_air_h2l_emit_fix_guard(X, Fail, Src, St)
            end,
            Xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [X], S6),
            Raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Xw)], ['imm-i', 3]], al_cdr(Xw)),
            Lane_1 = case (Ek =:= u8) of
                true -> Ok = xa_air_h2l_guard("l.ule", [[var, al_car(Raw)], ['imm-i', 255]], Fail, Src, al_cdr(Raw)),
                xa_air_h2l_emit_fresh("i8", "l.trunc", [['imm-type', "i8"], [var, al_car(Raw)]], Ok);
                false -> case (Ek =:= i32) of
                    true -> _Th1 = xa_air_h2l_guard("l.ge", [[var, al_car(Raw)], ['imm-i', -2147483648]], Fail, Src, al_cdr(Raw)),
                    _Th2 = xa_air_h2l_guard("l.le", [[var, al_car(Raw)], ['imm-i', 2147483647]], Fail, Src, _Th1),
                    xa_air_h2l_emit_fresh("i32", "l.trunc", [['imm-type', "i32"], [var, al_car(Raw)]], _Th2);
                    false -> Raw
                end
            end,
            xa_air_h2l_emit_facts(
                nil,
                "l.storex",
                [['imm-type', Ty], V, [var, IVar], ['imm-i', Sc], ['imm-i', 11], [var, al_car(Lane_1)]],
                nil,
                nil,
                al_cdr(Lane_1)
            )
    end.

%% Inline certified affine packed vector setters (`rt_fbip_{i64,f64,i32,f32,u8}_vec_set`).
%% Checks sandbox != 2, subtag (skipped if `known-v`), in-place ownership via `rt_w1d_vec_writable` (the nursery or
%% current arena, or old space outside arenas: the exact test the FBIP routines apply, so large vectors stay inline;
%% expanded inline on x86-64, zero privileged TC slot reads in user AIR!), non-negative in-bounds fixnum index, and raw
%% lane value (consuming `f64-unbox-map` directly for f64/f32 so box allocation is elided). For 8-byte lanes (`i64`/`f64`),
%% checks the tagged fixnum bits directly against `len << 3` and stores with scale 1, sharing the exact bounds expression
%% and byte offset with `i64-vec-ref`/`f64-vec-ref`. Cold slow path re-boxes elided f64 if needed and delegates to the
%% full FBIP routine for frozen/sandboxed/negative-index/fixnum-to-f64/error cases.
xa_air_h2l_emit_packed_set(Ek, Args, KnownV, KnownI, KnownX, Dst, St) ->
    V = al_nth(1, Args),
    Idx = al_nth(2, Args),
    X = al_nth(3, Args),
    UvX = case al_truthy(xa_air_h2l_tvec_float_p(Ek)) of
        true -> xa_air_h2l_lookup_unboxed_f64(X, St);
        false -> nil
    end,
    BitsP = xa_air_h2l_tvec_bits_idx_p(Ek),
    Src = xa_air_h2l_st_src(St),
    Slow = xa_air_h2l_fresh_blk(St),
    Fail = al_car(Slow),
    Join = xa_air_h2l_fresh_blk(al_cdr(Slow)),
    Sb = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        [['imm-type', "i64"], ['imm-sym', "sandbox"]],
        al_cdr(Join)
    ),
    S0 = xa_air_h2l_guard("l.ne", [[var, al_car(Sb)], ['imm-i', 2]], Fail, Src, al_cdr(Sb)),
    S1 = case al_truthy(KnownV) of
        true -> S0;
        false -> xa_air_h2l_emit_subtag_guard(V, xa_air_h2l_tvec_subtag(Ek), Fail, Src, S0)
    end,
    Vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [V], S1),
    Obj = xa_air_h2l_emit_fresh("i64", "l.sub", [[var, al_car(Vw)], ['imm-i', 5]], al_cdr(Vw)),
    Owner = xa_air_h2l_emit_fresh(
        "i64",
        "call.rt",
        [['imm-sym', "rt_w1d_vec_writable"], [var, al_car(Obj)]],
        al_cdr(Obj)
    ),
    S3 = xa_air_h2l_guard("l.ne", [[var, al_car(Owner)], ['imm-i', 0]], Fail, Src, al_cdr(Owner)),
    S4 = case al_truthy(KnownI) of
        true -> S3;
        false -> xa_air_h2l_emit_fix_guard(Idx, Fail, Src, S3)
    end,
    Iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [Idx], S4),
    I = case al_truthy(BitsP) of
        true -> Iw;
        false -> xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Iw)], ['imm-i', 3]], al_cdr(Iw))
    end,
    Lenr0 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], V, ['imm-i', 3]], al_cdr(I)),
    Lenr = case al_truthy(BitsP) of
        true -> xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lenr0)], ['imm-i', 3]], al_cdr(Lenr0));
        false -> Lenr0
    end,
    S5 = xa_air_h2l_guard("l.ult", [[var, al_car(I)], [var, al_car(Lenr)]], Fail, Src, al_cdr(Lenr)),
    S7 = xa_air_h2l_emit_packed_set_store(
        Ek,
        V,
        al_car(I),
        X,
        case KnownX of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                (not (UvX =:= nil orelse UvX =:= []))
        end,
        Fail,
        Src,
        S5
    ),
    S8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [xa_air_v_op_arg1(V)], Src), S7),
    S9 = xa_air_h2l_open_blk(Fail, nil, ["cold"], S8),
    Ret = case (not (UvX =:= nil orelse UvX =:= [])) of
        true ->
            Bx = xa_air_h2l_box_f64_to(UvX, nil, nil, nil, S9),
            xa_air_h2l_emit_fresh("val", "call.rt", [al_nth(0, Args), V, Idx, [var, al_car(Bx)]], al_cdr(Bx));
        false -> xa_air_h2l_emit_fresh("val", "call.rt", Args, S9)
    end,
    S10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [al_car(Ret)], Src), al_cdr(Ret)),
    xa_air_h2l_open_blk(al_car(Join), [[Dst, "val", nil]], nil, S10).

%% Drop the entry guards a guard-eliding worker may skip; B calls this where `__air_lam_<name>_f64` is built.
%% The stub drops nothing and returns the function unchanged.
xa_air_l_worker_drop_guards(Fn) ->
    Fn.

%% Module-wide certifier on final AIR-H, run before any chunk split; returns `(fns . data-kinds)`. With no
%% proposals in the module (always, until W13-C) both inputs come back unchanged.
xa_air_wproof_certify_fns(Fns, DataKinds) ->
    al_cons(Fns, DataKinds).

%% AIR-L revalidation of `wproof` call sites at the end of `xa-air-opt-l-fn`; the stub returns the function.
xa_air_wproof_l_check(Lfn) ->
    Lfn.

%% Sound over-approximation of "this module may carry W13-C proof proposals", which keeps chunk-local workers
%% (that never see a certificate table) off such modules. The stub reports none.
xa_air_wproof_module_proposals_p(Cmod) ->
    nil.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

