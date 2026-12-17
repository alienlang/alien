% [Alien pure view (erlang) | 107 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_wide_ty_p/1, xa_be_x64_wide_ops_p/2, xa_be_x64_wide_params_p/1, xa_be_x64_wide_tys_p/1, xa_be_x64_call_op_p/1, xa_be_x64_wide_abi_site/1, xa_be_x64_wide_abi_blks/4, xa_be_x64_wide_abi_insts/4, xa_be_x64_cas64_p/1, xa_be_x64_emit_cas64_core/10, xa_be_x64_lower_inst_op/8, xa_be_x64_sys_num/1, xa_be_x64_lower_inst_op_lr/19, xa_be_x64_lower_inst_op_lb/19, xa_be_x64_lower_inst_op_lc/19, xa_be_x64_lower_inst_op_lf/19, xa_be_x64_lower_inst_op_lm/19, xa_be_x64_lower_inst_op_lx/19, xa_be_x64_lower_inst_op_lz/19, xa_be_x64_lower_inst_op_lu/19, xa_be_x64_emit_divrem_signed/5, xa_be_x64_lower_inst_op_lp/19, xa_be_x64_lower_inst_op_ln/19, xa_be_x64_lower_inst_op_lt/19, xa_be_x64_lower_inst_op_ls/19, xa_be_x64_lower_inst_op_la/19, xa_be_x64_lower_inst_op_ll/19, xa_be_x64_lower_inst_op_v/19, xa_be_x64_lower_inst_op_h/19, xa_be_x64_scrub_unused_mv_regs/4, xa_be_x64_lower_call_op/11, xa_be_x64_lf_prep_mul_cnt/4, xa_be_x64_lf_build_sc32/6, xa_be_x64_st_try_avx512/13, xa_be_x64_bt_test_info/7, xa_be_x64_tail_merge_mov_tramp/1, xa_be_x64_align_backedge_loops/1, xa_be_x64_order_shallow_dag/3, xa_be_x64_fn_has_vol_p/3, xa_be_x64_strip_dead_push_pop/1, xa_be_x64_lower_fused_bt_br/9, xa_be_x64_lower_term_trap_user/7, xa_be_x64_jit_boot_trap_patch/6, xa_be_x64_sv_worklist/2, xa_be_x64_mv_fwd_prescan/4, xa_be_x64_mv_fwd_run/3, xa_be_x64_outline_mvclr_ret_skip/4, xa_be_x64_isr_lbls/3, xa_r4x_macc_u8_ir/0]).

%% Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
xa_be_x64_wide_ty_p(Ty) ->
    (xa_be_x64_v_bytes(Ty) > 16).

%% Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
xa_be_x64_wide_ops_p(Ops, Valtbl) ->
    case (not (is_list(Ops) andalso Ops =/= [])) of
        true -> nil;
        false -> case al_truthy(begin
            Op = al_car(Ops),
            case (is_list(Op) andalso Op =/= []) of
                true ->
                    case case (xa_air_v_op_tag(Op) =:= 'imm-type') of
                        true ->
                            xa_be_x64_wide_ty_p(xa_air_v_op_arg1(Op));
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (xa_air_v_op_tag(Op) =:= var) of
                                true ->
                                    xa_be_x64_wide_ty_p(xa_air_v_op_type(Op, Valtbl));
                                false -> nil
                            end
                    end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_be_x64_wide_ops_p(al_cdr(Ops), Valtbl)
        end
    end.

%% Whether any parameter entry has a 256-bit vector type.
xa_be_x64_wide_params_p(Ps) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_wide_ty_p(xa_air_v_param_type(al_car(Ps)))) of
            true -> true;
            false -> xa_be_x64_wide_params_p(al_cdr(Ps))
        end
    end.

%% Whether any type of a list is a 256-bit vector.
xa_be_x64_wide_tys_p(Ts) ->
    case (not (is_list(Ts) andalso Ts =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_wide_ty_p(al_car(Ts))) of
            true -> true;
            false -> xa_be_x64_wide_tys_p(al_cdr(Ts))
        end
    end.

%% Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
xa_be_x64_call_op_p(Opstr) ->
    ((Opstr =:= "call") orelse
        (Opstr =:= "call.u") orelse
        (Opstr =:= "call.rt") orelse
        (Opstr =:= "call.clo") orelse
        (Opstr =:= "call.ext") orelse
        (Opstr =:= "call.ext.raw") orelse
        (Opstr =:= "h.mv.call")).

%% Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
%% type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
%% overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
%% leaf-local: register-resident inside one function, crossing only block edges).
xa_be_x64_wide_abi_site(AirFn) ->
    Valtbl = xa_air_fn_valtbl(AirFn),
    Blks = xa_air_fn_blocks(AirFn),
    case al_truthy(xa_be_x64_wide_params_p(xa_air_fn_params(AirFn))) of
        true -> "a parameter";
        false -> case al_truthy(xa_be_x64_wide_tys_p(xa_air_fn_rets(AirFn))) of
            true -> "a return value";
            false -> xa_be_x64_wide_abi_blks(Blks, 0, xa_air_v_nblks(Blks), Valtbl)
        end
    end.

%% Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
xa_be_x64_wide_abi_blks(Blks, B, Nb, Valtbl) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = xa_air_v_blk_at(Blks, B),
            Insts = xa_air_blk_insts(Blk),
            Hit = xa_be_x64_wide_abi_insts(Insts, 0, xa_air_v_ninsts(Insts), Valtbl),
            Tm = xa_air_blk_term(Blk),
            Top = case (not (Tm =:= nil orelse Tm =:= [])) of
                true -> al_str(xa_air_term_op(Tm));
                false -> ""
            end,
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> case (((Top =:= "ret") orelse al_truthy(xa_air_v_tailcall_op_p(Top))) andalso
                    al_truthy(xa_be_x64_wide_ops_p(xa_air_term_args(Tm), Valtbl))) of
                    true -> ("a " ++ (Top ++ " operand"));
                    false -> xa_be_x64_wide_abi_blks(Blks, al_wrap((B + 1)), Nb, Valtbl)
                end
            end
    end.

%% Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
xa_be_x64_wide_abi_insts(Insts, I, N, Valtbl) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Opstr = al_str(xa_air_inst_op(Ins)),
            case (al_truthy(xa_be_x64_call_op_p(Opstr)) andalso
                (al_truthy(xa_be_x64_wide_params_p(xa_air_inst_dsts(Ins))) orelse
                    al_truthy(xa_be_x64_wide_ops_p(xa_air_inst_args(Ins), Valtbl)))) of
                true -> ("a " ++ (Opstr ++ " argument or result"));
                false -> xa_be_x64_wide_abi_insts(Insts, al_wrap((I + 1)), N, Valtbl)
            end
    end.

%% Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit).
xa_be_x64_cas64_p(Ins) ->
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Mty = case al_truthy(HasTy) of
        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
        false -> case (is_list(Dsts) andalso Dsts =/= []) of
            true -> al_str(xa_air_v_param_type(al_car(Dsts)));
            false -> "i64"
        end
    end,
    (not ((Mty =:= "b1") orelse
    (Mty =:= "i8") orelse
    (Mty =:= "i16") orelse
    (Mty =:= "i32") orelse
    (Mty =:= "f32"))).

%% Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
%% Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
xa_be_x64_emit_cas64_core(D0Xloc, OpBase, OpOff, OpOld, OpNew, LocMap, Vmap, Fr, DataMap, St) ->
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    OffImm = case ((xa_air_v_op_tag(OpOff) =:= 'imm-i') andalso
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(OpOff)))) of
        true -> xa_air_v_op_arg1(OpOff);
        false -> nil
    end,
    Ng = case (xa_air_v_op_tag(OpNew) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpNew), LocMap, Vmap, Fr));
        false -> -1
    end,
    DirectBaseP = ((Bg >= 0) andalso
        (not (Bg =:= 0)) andalso
        (not (Bg =:= 4)) andalso
        (not (Bg =:= 5)) andalso
        (not (Bg =:= 11)) andalso
        (not (Bg =:= 12)) andalso
        (not (Bg =:= 13)) andalso
        (not (OffImm =:= nil orelse OffImm =:= []))),
    DirectNewP = ((Ng >= 0) andalso (not (Ng =:= 0)) andalso (not (Ng =:= 11))),
    case (al_truthy(DirectBaseP) andalso al_truthy(DirectNewP)) of
        true -> _Th1 = St,
        _Th2 = xa_be_x64_load_op_gpr(OpOld, 0, LocMap, Vmap, Fr, nil, DataMap, _Th1),
        _Th3 = xa_be_x64_emit([74, Bg, OffImm, Ng], _Th2),
        xa_be_x64_store_gpr(D0Xloc, 0, _Th3);
        false -> case al_truthy(DirectBaseP) of
            true -> _Th1_1 = St,
            _Th2_1 = xa_be_x64_load_op_gpr(OpNew, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
            _Th3_1 = xa_be_x64_load_op_gpr(OpOld, 0, LocMap, Vmap, Fr, nil, DataMap, _Th2_1),
            _Th4 = xa_be_x64_emit([74, Bg, OffImm, 11], _Th3_1),
            xa_be_x64_store_gpr(D0Xloc, 0, _Th4);
            false -> case al_truthy(DirectNewP) of
                true -> _Th1_2 = St,
                _Th2_2 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_2),
                _Th3_2 = xa_be_x64_load_op_gpr(OpOld, 0, LocMap, Vmap, Fr, nil, DataMap, _Th2_2),
                _Th4_1 = xa_be_x64_emit([74, 11, 0, Ng], _Th3_2),
                xa_be_x64_store_gpr(D0Xloc, 0, _Th4_1);
                false -> Og = case (xa_air_v_op_tag(OpOld) =:= var) of
                    true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOld), LocMap, Vmap, Fr));
                    false -> -1
                end,
                T0 = xa_be_x64_pick_gpr_temp(
                    case (Og >= 0) of
                        true -> [0, Og];
                        false -> [0]
                    end
                ),
                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                _Th1_3 = St,
                _Th2_3 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_3),
                _Th3_3 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th2_3),
                _Th4_2 = xa_be_x64_load_op_gpr(OpNew, T0, LocMap, Vmap, Fr, nil, DataMap, _Th3_3),
                _Th5 = xa_be_x64_load_op_gpr(OpOld, 0, LocMap, Vmap, Fr, nil, DataMap, _Th4_2),
                _Th6 = xa_be_x64_emit([74, 11, 0, T0], _Th5),
                _Th7 = xa_be_x64_emit([2, T0, 5, Tmp0], _Th6),
                xa_be_x64_store_gpr(D0Xloc, 0, _Th7)
            end
        end
    end.

%% Dispatch on the first opcode byte without re-reading the AIR instruction in the block hot loop.
% -spec xa_be_x64_lower_inst_op(any(), any(), any(), list(), any(), any(), any(), any()) -> any().
xa_be_x64_lower_inst_op(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2) ->
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    DataMap = al_at(Ctx, 1),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    Fr = al_at(Ctx, 4),
    Valtbl = xa_air_fn_valtbl(AirFn),
    HasD0 = (is_list(Dsts) andalso Dsts =/= []),
    D0 = case al_truthy(HasD0) of
        true -> al_car(Dsts);
        false -> nil
    end,
    D0Ty = case al_truthy(HasD0) of
        true -> xa_air_v_param_type(D0);
        false -> "val"
    end,
    D0Xloc = case al_truthy(HasD0) of
        true -> xa_be_x64_vreg_loc(xa_air_v_dst_name(D0), LocMap, Vmap, Fr);
        false -> nil
    end,
    case (C0 =:= 99) of
        true -> xa_be_x64_lower_inst_op_c(
            Ins,
            Ipos,
            AirFn,
            Ctx,
            St,
            Opstr,
            C0,
            C2,
            Args,
            Dsts,
            DataMap,
            LocMap,
            Vmap,
            Fr,
            Valtbl,
            HasD0,
            D0,
            D0Ty,
            D0Xloc
        );
        false -> case (C0 =:= 104) of
            true -> xa_be_x64_lower_inst_op_h(
                Ins,
                Ipos,
                AirFn,
                Ctx,
                St,
                Opstr,
                C0,
                C2,
                Args,
                Dsts,
                DataMap,
                LocMap,
                Vmap,
                Fr,
                Valtbl,
                HasD0,
                D0,
                D0Ty,
                D0Xloc
            );
            false -> case (C0 =:= 118) of
                true -> xa_be_x64_lower_inst_op_v(
                    Ins,
                    Ipos,
                    AirFn,
                    Ctx,
                    St,
                    Opstr,
                    C0,
                    C2,
                    Args,
                    Dsts,
                    DataMap,
                    LocMap,
                    Vmap,
                    Fr,
                    Valtbl,
                    HasD0,
                    D0,
                    D0Ty,
                    D0Xloc
                );
                false -> case (C0 =:= 108) of
                    true -> case C2 of
                        108 -> xa_be_x64_lower_inst_op_ll(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        97 -> xa_be_x64_lower_inst_op_la(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        115 -> xa_be_x64_lower_inst_op_ls(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        118 -> case ((Opstr =:= "l.val.bits") orelse (Opstr =:= "l.val.from.i64")) of
                            true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
                            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                        end;
                        116 -> xa_be_x64_lower_inst_op_lt(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        101 -> case (Opstr =:= "l.eq") of
                            true -> xa_be_x64_emit_cmp_b1("e", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                        end;
                        110 -> xa_be_x64_lower_inst_op_ln(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        112 -> xa_be_x64_lower_inst_op_lp(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        103 -> case (Opstr =:= "l.gt") of
                            true -> xa_be_x64_emit_cmp_b1("g", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                            false -> case (Opstr =:= "l.ge") of
                                true -> xa_be_x64_emit_cmp_b1("ge", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                            end
                        end;
                        117 -> xa_be_x64_lower_inst_op_lu(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        122 -> xa_be_x64_lower_inst_op_lz(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        111 -> case (Opstr =:= "l.or") of
                            true ->
                                xa_be_x64_emit_alu_gpr(
                                    25,
                                    32,
                                    D0Xloc,
                                    al_nth(0, Args),
                                    al_nth(1, Args),
                                    al_str(D0Ty),
                                    LocMap,
                                    Vmap,
                                    Fr,
                                    DataMap,
                                    St
                                );
                            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                        end;
                        120 -> xa_be_x64_lower_inst_op_lx(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        109 -> xa_be_x64_lower_inst_op_lm(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        102 -> xa_be_x64_lower_inst_op_lf(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        99 -> xa_be_x64_lower_inst_op_lc(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        104 -> case (Opstr =:= "l.hp.get") of
                            true -> xa_be_x64_store_gpr(D0Xloc, 12, St);
                            false -> case (Opstr =:= "l.hp.set") of
                                true -> xa_be_x64_load_op_gpr(al_car(Args), 12, LocMap, Vmap, Fr, nil, DataMap, St);
                                false -> case (Opstr =:= "l.hl.get") of
                                    true -> xa_be_x64_store_gpr(D0Xloc, 13, St);
                                    false -> case (Opstr =:= "l.hl.set") of
                                        true -> xa_be_x64_load_op_gpr(al_car(Args), 13, LocMap, Vmap, Fr, nil, DataMap, St);
                                        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                                    end
                                end
                            end
                        end;
                        105 -> case (Opstr =:= "l.i64.to.ptr") of
                            true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
                            false -> case (Opstr =:= "l.icache.flush") of
                                true -> St;
                                false -> case (Opstr =:= "l.isa") of
                                    true -> xa_be_x64_lower_isa(Ins, Dsts, Args, LocMap, Vmap, Fr, DataMap, St);
                                    false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                                end
                            end
                        end;
                        98 -> xa_be_x64_lower_inst_op_lb(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        114 -> xa_be_x64_lower_inst_op_lr(
                            Ins,
                            Ipos,
                            AirFn,
                            Ctx,
                            St,
                            Opstr,
                            C0,
                            C2,
                            Args,
                            Dsts,
                            DataMap,
                            LocMap,
                            Vmap,
                            Fr,
                            Valtbl,
                            HasD0,
                            D0,
                            D0Ty,
                            D0Xloc
                        );
                        _ -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                    end;
                    false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                end
            end
        end
    end.

%% Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
xa_be_x64_sys_num(Sname) ->
    N = xa_kv_uint(
        Sname,
        " read:0 write:1 open:2 close:3 stat:4 fstat:5 lstat:6 poll:7 lseek:8 mmap:9 mprotect:10 munmap:11 madvise:28 mlock:149 brk:12 rt_sigaction:13 ioctl:16 pread64:17 pwrite64:18 pipe:22 sched_yield:24 dup:32 dup2:33 nanosleep:35 getpid:39 socket:41 connect:42 accept:43 sendto:44 recvfrom:45 shutdown:48 bind:49 listen:50 setsockopt:54 getsockopt:55 clone:56 fork:57 execve:59 exit:60 wait4:61 kill:62 fcntl:72 flock:73 fsync:74 fdatasync:75 io_uring_setup:425 io_uring_enter:426 ftruncate:77 fallocate:285 getcwd:79 chdir:80 rename:82 mkdir:83 rmdir:84 unlink:87 readlink:89 chmod:90 fchmod:91 umask:95 getrlimit:97 getuid:102 getgid:104 geteuid:107 getegid:108 setpgid:109 waitid:247 getppid:110 prctl:157 arch_prctl:158 gettid:186 futex:202 getdents64:217 clock_gettime:228 exit_group:231 openat:257 mkdirat:258 newfstatat:262 unlinkat:263 renameat:264 readlinkat:267 fchmodat:268 ppoll:271 accept4:288 dup3:292 pipe2:293 prlimit64:302 renameat2:316 seccomp:317 getrandom:318 statx:332 close_range:436 "
    ),
    case (N < 0) of
        true -> nil;
        false -> N
    end.

%% `l.r*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lr(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.rotr32") of
        true ->
            Dg = xa_be_x64_op_gpr_id(D0Xloc),
            RD = case ((Dg >= 0) andalso (not (Dg =:= 1))) of
                true -> Dg;
                false -> 11
            end,
            Dty = al_str(D0Ty),
            WrapTy = case (Dty =:= "i32") of
                true -> "i32";
                false -> "i64"
            end,
            case (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') of
                true ->
                    Ri = case (Dg >= 0) of
                        true -> Dg;
                        false -> 11
                    end,
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_op_gpr(al_nth(0, Args), Ri, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    _Th3 = xa_be_x64_emit([137, Ri, al_mod(xa_air_v_op_arg1(al_nth(1, Args)), 32)], _Th2),
                    _Th4 = xa_be_x64_wrap_reg_width(Ri, WrapTy, true, _Th3),
                    xa_be_x64_store_gpr(D0Xloc, Ri, _Th4);
                false ->
                    AXloc = case (xa_air_v_op_tag(al_nth(0, Args)) =:= var) of
                        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(al_nth(0, Args)), LocMap, Vmap, Fr);
                        false -> nil
                    end,
                    BXloc = case (xa_air_v_op_tag(al_nth(1, Args)) =:= var) of
                        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(al_nth(1, Args)), LocMap, Vmap, Fr);
                        false -> nil
                    end,
                    Ag = case (AXloc =:= nil orelse AXloc =:= []) of
                        true -> -1;
                        false -> xa_be_x64_op_gpr_id(AXloc)
                    end,
                    Bg = case (BXloc =:= nil orelse BXloc =:= []) of
                        true -> -1;
                        false -> xa_be_x64_op_gpr_id(BXloc)
                    end,
                    F0 = case (Bg >= 0) of
                        true -> [RD, 1, Bg];
                        false -> [RD, 1]
                    end,
                    Forb = case (Ag >= 0) of
                        true -> al_cons(Ag, F0);
                        false -> F0
                    end,
                    T0 = xa_be_x64_pick_gpr_temp(Forb),
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    Tmp1 = xa_be_x64_fr_tmp1(Fr),
                    NeedSaveRcx = (not (Dg =:= 1)),
                    S0 = xa_be_x64_emit([3, 5, Tmp0, T0], St),
                    S1 = case al_truthy(NeedSaveRcx) of
                        true -> xa_be_x64_emit([3, 5, Tmp1, 1], S0);
                        false -> S0
                    end,
                    S2 = begin
                        _Th1_1 = S1,
                        _Th2_1 = xa_be_x64_load_op_gpr(al_nth(0, Args), T0, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                        _Th3_1 = xa_be_x64_emit([56, T0, T0], _Th2_1),
                        _Th4_1 = xa_be_x64_load_op_gpr(al_nth(1, Args), 1, LocMap, Vmap, Fr, nil, DataMap, _Th3_1),
                        _Th5 = xa_be_x64_emit([31, 1, 31], _Th4_1),
                        _Th6 = xa_be_x64_emit([1, RD, T0], _Th5),
                        _Th7 = xa_be_x64_emit([58, RD], _Th6),
                        _Th8 = xa_be_x64_emit([61, 1], _Th7),
                        _Th9 = xa_be_x64_emit([11, 1, 32], _Th8),
                        _Th10 = xa_be_x64_emit([31, 1, 31], _Th9),
                        _Th11 = xa_be_x64_emit([57, T0], _Th10),
                        _Th12 = xa_be_x64_emit([56, T0, T0], _Th11),
                        _Th13 = xa_be_x64_emit([25, RD, T0], _Th12),
                        xa_be_x64_wrap_reg_width(RD, WrapTy, true, _Th13)
                    end,
                    S3 = case al_truthy(NeedSaveRcx) of
                        true -> xa_be_x64_emit([2, 1, 5, Tmp1], S2);
                        false -> S2
                    end,
                    _Th1_2 = S3,
                    _Th2_2 = xa_be_x64_emit([2, T0, 5, Tmp0], _Th1_2),
                    xa_be_x64_store_gpr(D0Xloc, RD, _Th2_2)
            end;
        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
    end.

%% `l.b*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lb(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.bitcast") of
        true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
        SrcOp = case al_truthy(HasTy) of
            true -> al_nth(1, Args);
            false -> al_car(Args)
        end,
        Dty = al_str(D0Ty),
        case ((Dty =:= "f64") andalso
            (xa_be_x64_op_xmm_id(D0Xloc) >= 0) andalso
            ((xa_air_v_op_tag(SrcOp) =:= 'imm-i') orelse (xa_air_v_op_tag(SrcOp) =:= 'imm-f'))) of
            true -> A1 = xa_air_v_op_arg1(SrcOp),
            Bits = case (xa_air_v_op_tag(SrcOp) =:= 'imm-f') of
                true -> xa_be_a64_imm_f_bits(A1);
                false -> A1
            end,
            Dx = xa_be_x64_op_xmm_id(D0Xloc),
            case ((not (Bits =:= 0)) andalso is_map(DataMap) andalso maps:is_key('xa-leaf-clone-ctx', DataMap)) of
                true ->
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([4, 11, Bits], _Th1),
                    xa_be_x64_emit([79, Dx, 11], _Th2);
                false -> xa_be_x64_emit_f64_bits_xmm(Bits, Dx, St)
            end;
            false -> case ((Dty =:= "f32") andalso (xa_air_v_op_tag(SrcOp) =:= 'imm-f')) of
                true -> Dx_1 = xa_be_x64_op_xmm_id(D0Xloc),
                Tx = case (Dx_1 >= 0) of
                    true -> Dx_1;
                    false -> xa_be_x64_pick_xmm_temp(Fr, nil)
                end,
                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                S0 = case (Dx_1 < 0) of
                    true -> xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0, Tx, St);
                    false -> St
                end,
                S1 = begin
                    _Th1_1 = S0,
                    _Th2_1 = xa_be_x64_load_op_xmm_typed(SrcOp, "f32", Tx, LocMap, Vmap, Fr, DataMap, _Th1_1),
                    xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th2_1)
                end,
                case (Dx_1 < 0) of
                    true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tx, 5, Tmp0, S1);
                    false -> S1
                end;
                false -> case (Dty =:= "i32") of
                    true -> S1_1 = xa_be_x64_move_op_to_xloc(D0Xloc, SrcOp, LocMap, Vmap, Fr, nil, DataMap, St),
                    Dg = xa_be_x64_op_gpr_id(D0Xloc),
                    case (Dg >= 0) of
                        true -> xa_be_x64_wrap_reg_width(Dg, "i32", true, S1_1);
                        false ->
                            _Th1_2 = S1_1,
                            _Th2_2 = xa_be_x64_load_gpr(D0Xloc, 11, _Th1_2),
                            _Th3 = xa_be_x64_wrap_reg_width(11, "i32", true, _Th2_2),
                            xa_be_x64_store_gpr(D0Xloc, 11, _Th3)
                    end;
                    false -> xa_be_x64_move_op_to_xloc(D0Xloc, SrcOp, LocMap, Vmap, Fr, nil, DataMap, St)
                end
            end
        end;
        false -> case (Opstr =:= "l.bswap") of
            true -> RD = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                true -> xa_be_x64_op_gpr_id(D0Xloc);
                false -> 11
            end,
            Dty_1 = al_str(D0Ty),
            case (Dty_1 =:= "i8") of
                true -> _Th1_3 = St,
                _Th2_3 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                _Th3_1 = xa_be_x64_wrap_reg_width(RD, "i8", true, _Th2_3),
                xa_be_x64_store_gpr(D0Xloc, RD, _Th3_1);
                false -> case (Dty_1 =:= "i16") of
                    true -> _Th1_4 = St,
                    _Th2_4 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                    _Th3_2 = xa_be_x64_emit([138, RD], _Th2_4),
                    _Th4 = xa_be_x64_emit([35, RD, 16], _Th3_2),
                    _Th5 = xa_be_x64_wrap_reg_width(RD, "i16", true, _Th4),
                    xa_be_x64_store_gpr(D0Xloc, RD, _Th5);
                    false -> case (Dty_1 =:= "i32") of
                        true -> _Th1_5 = St,
                        _Th2_5 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_5),
                        _Th3_3 = xa_be_x64_emit([138, RD], _Th2_5),
                        _Th4_1 = xa_be_x64_wrap_reg_width(RD, "i32", true, _Th3_3),
                        xa_be_x64_store_gpr(D0Xloc, RD, _Th4_1);
                        false -> _Th1_6 = St,
                        _Th2_6 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_6),
                        _Th3_4 = xa_be_x64_emit([207, RD], _Th2_6),
                        xa_be_x64_store_gpr(D0Xloc, RD, _Th3_4)
                    end
                end
            end;
            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
        end
    end.

%% `l.c*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lc(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.clo.self") of
        true -> St;
        false -> case (Opstr =:= "l.ctz") of
            true -> RD = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                true -> xa_be_x64_op_gpr_id(D0Xloc);
                false -> 11
            end,
            OpA = al_car(Args),
            Ag = case (xa_air_v_op_tag(OpA) =:= var) of
                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
                false -> -1
            end,
            SrcR = case (Ag >= 0) of
                true -> Ag;
                false -> 11
            end,
            LzeroR = xa_be_x64_new_lbl(".Lctz0_", St),
            Lzero = al_car(LzeroR),
            LdnR = xa_be_x64_new_lbl(".Lctzd_", al_cdr(LzeroR)),
            Ldn = al_car(LdnR),
            St0 = case (SrcR =:= Ag) of
                true -> al_cdr(LdnR);
                false -> xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, al_cdr(LdnR))
            end,
            case al_truthy(xa_be_x64_nz_ctz_p(Ctx, D0)) of
                true -> _Th1 = case (RD =:= SrcR) of
                    true -> St0;
                    false -> xa_be_x64_emit([163, RD, RD], St0)
                end,
                _Th2 = xa_be_x64_emit([189, RD, SrcR], _Th1),
                xa_be_x64_store_gpr(D0Xloc, RD, _Th2);
                false -> case ((not (RD =:= 11)) andalso (not (SrcR =:= 11))) of
                    true -> _Th1_1 = St0,
                    _Th2_1 = xa_be_x64_emit([4, 11, 64], _Th1_1),
                    _Th3 = xa_be_x64_emit([78, RD, SrcR], _Th2_1),
                    _Th4 = xa_be_x64_emit([76, "e", RD, 11], _Th3),
                    xa_be_x64_store_gpr(D0Xloc, RD, _Th4);
                    false -> case (not (RD =:= 11)) of
                        true -> _Th1_2 = St0,
                        _Th2_2 = xa_be_x64_emit([4, RD, 64], _Th1_2),
                        _Th3_1 = xa_be_x64_emit([78, 11, 11], _Th2_2),
                        _Th4_1 = xa_be_x64_emit([76, "ne", RD, 11], _Th3_1),
                        xa_be_x64_store_gpr(D0Xloc, RD, _Th4_1);
                        false -> _Th1_3 = St0,
                        _Th2_3 = xa_be_x64_emit([28, SrcR, SrcR], _Th1_3),
                        _Th3_2 = xa_be_x64_emit([5, "e", Lzero], _Th2_3),
                        _Th4_2 = xa_be_x64_emit([78, RD, SrcR], _Th3_2),
                        _Th5 = xa_be_x64_emit([7, Ldn], _Th4_2),
                        _Th6 = xa_be_x64_emit([0, Lzero], _Th5),
                        _Th7 = xa_be_x64_emit([4, RD, 64], _Th6),
                        _Th8 = xa_be_x64_emit([0, Ldn], _Th7),
                        xa_be_x64_store_gpr(D0Xloc, RD, _Th8)
                    end
                end
            end;
            false -> case (Opstr =:= "l.clz") of
                true -> xa_be_x64_emit_clz_clean(D0Xloc, al_car(Args), LocMap, Vmap, Fr, DataMap, St);
                false -> case (Opstr =:= "l.cvt.i64.f64") of
                    true -> Dx = xa_be_x64_op_gpr_id(D0Xloc),
                    RD_1 = case (Dx >= 0) of
                        true -> Dx;
                        false -> 11
                    end,
                    Sx = xa_be_x64_v_op_xid(al_car(Args), LocMap, Vmap, Fr),
                    Tx = xa_be_x64_pick_xmm_temp(Fr, nil),
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    S0 = case (Sx >= 0) of
                        true -> xa_be_x64_emit([93, RD_1, Sx], St);
                        false ->
                            _Th1_4 = St,
                            _Th2_4 = xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0, Tx, _Th1_4),
                            _Th3_3 = xa_be_x64_load_op_xmm(al_car(Args), Tx, LocMap, Vmap, Fr, DataMap, _Th2_4),
                            _Th4_3 = xa_be_x64_emit([93, RD_1, Tx], _Th3_3),
                            xa_be_x64_emit_xmm_tmp_rest(Fr, Tx, 5, Tmp0, _Th4_3)
                    end,
                    xa_be_x64_store_gpr(D0Xloc, RD_1, S0);
                    false -> case (Opstr =:= "l.cvt.f64.i64") of
                        true -> Dx_1 = xa_be_x64_op_xmm_id(D0Xloc),
                        Tx_1 = case (Dx_1 >= 0) of
                            true -> Dx_1;
                            false -> xa_be_x64_pick_xmm_temp(Fr, nil)
                        end,
                        Tmp0_1 = xa_be_x64_fr_tmp0(Fr),
                        S0_1 = case (Dx_1 < 0) of
                            true -> xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0_1, Tx_1, St);
                            false -> St
                        end,
                        S1 = begin
                            _Th1_5 = S0_1,
                            _Th2_5 = xa_be_x64_load_op_gpr(al_car(Args), 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_5),
                            _Th3_4 = xa_be_x64_emit([92, Tx_1, 11], _Th2_5),
                            xa_be_x64_store_xmm(D0Xloc, Tx_1, Fr, _Th3_4)
                        end,
                        case (Dx_1 < 0) of
                            true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tx_1, 5, Tmp0_1, S1);
                            false -> S1
                        end;
                        false -> case (Opstr =:= "l.cvt.f32.f64") of
                            true -> Dx_2 = xa_be_x64_op_xmm_id(D0Xloc),
                            Tx_2 = case (Dx_2 >= 0) of
                                true -> Dx_2;
                                false -> xa_be_x64_pick_xmm_temp(Fr, nil)
                            end,
                            Tmp0_2 = xa_be_x64_fr_tmp0(Fr),
                            S0_2 = case (Dx_2 < 0) of
                                true -> xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0_2, Tx_2, St);
                                false -> St
                            end,
                            S1_1 = begin
                                _Th1_6 = S0_2,
                                _Th2_6 = xa_be_x64_load_op_xmm(al_car(Args), Tx_2, LocMap, Vmap, Fr, DataMap, _Th1_6),
                                _Th3_5 = xa_be_x64_emit([117, Tx_2, Tx_2], _Th2_6),
                                xa_be_x64_store_xmm(D0Xloc, Tx_2, Fr, _Th3_5)
                            end,
                            case (Dx_2 < 0) of
                                true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tx_2, 5, Tmp0_2, S1_1);
                                false -> S1_1
                            end;
                            false -> case (Opstr =:= "l.cvt.f64.f32") of
                                true -> Dx_3 = xa_be_x64_op_xmm_id(D0Xloc),
                                Tx_3 = case (Dx_3 >= 0) of
                                    true -> Dx_3;
                                    false -> xa_be_x64_pick_xmm_temp(Fr, nil)
                                end,
                                Tmp0_3 = xa_be_x64_fr_tmp0(Fr),
                                S0_3 = case (Dx_3 < 0) of
                                    true -> xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0_3, Tx_3, St);
                                    false -> St
                                end,
                                S1_2 = begin
                                    _Th1_7 = S0_3,
                                    _Th2_7 = xa_be_x64_load_op_xmm(al_car(Args), Tx_3, LocMap, Vmap, Fr, DataMap, _Th1_7),
                                    _Th3_6 = xa_be_x64_emit([116, Tx_3, Tx_3], _Th2_7),
                                    xa_be_x64_store_xmm(D0Xloc, Tx_3, Fr, _Th3_6)
                                end,
                                case (Dx_3 < 0) of
                                    true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tx_3, 5, Tmp0_3, S1_2);
                                    false -> S1_2
                                end;
                                false -> case (Opstr =:= "l.cas") of
                                    true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                    Mty = case al_truthy(HasTy) of
                                        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                                        false -> al_str(D0Ty)
                                    end,
                                    Rem = case al_truthy(HasTy) of
                                        true -> al_cdr(Args);
                                        false -> Args
                                    end,
                                    case ((Mty =:= "b1") orelse
                                        (Mty =:= "i8") orelse
                                        (Mty =:= "i16") orelse
                                        (Mty =:= "i32") orelse
                                        (Mty =:= "f32")) of
                                        true -> xa_be_x64_emit_sub64_atomic("cas", Mty, Dsts, Rem, LocMap, Vmap, Fr, DataMap, St);
                                        false ->
                                            S1_3 = xa_be_x64_emit_cas64_core(
                                                D0Xloc,
                                                al_nth(0, Rem),
                                                al_nth(1, Rem),
                                                al_nth(2, Rem),
                                                al_nth(3, Rem),
                                                LocMap,
                                                Vmap,
                                                Fr,
                                                DataMap,
                                                St
                                            ),
                                            case (xa_list_len(Dsts) >= 2) of
                                                true ->
                                                    D1Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr),
                                                    D1g = xa_be_x64_op_gpr_id(D1Xloc),
                                                    case (D1g >= 0) of
                                                        true ->
                                                            _Th1_8 = S1_3,
                                                            _Th2_8 = xa_be_x64_emit([140, "e", D1g], _Th1_8),
                                                            xa_be_x64_emit([141, D1g], _Th2_8);
                                                        false ->
                                                            T0 = xa_be_x64_pick_gpr_temp([0]),
                                                            Tmp0_4 = xa_be_x64_fr_tmp0(Fr),
                                                            _Th1_9 = S1_3,
                                                            _Th2_9 = xa_be_x64_emit([3, 5, Tmp0_4, T0], _Th1_9),
                                                            _Th3_7 = xa_be_x64_emit([140, "e", T0], _Th2_9),
                                                            _Th4_4 = xa_be_x64_emit([141, T0], _Th3_7),
                                                            _Th5_1 = xa_be_x64_store_gpr(D1Xloc, T0, _Th4_4),
                                                            xa_be_x64_emit([2, T0, 5, Tmp0_4], _Th5_1)
                                                    end;
                                                false -> S1_3
                                            end
                                    end;
                                    false -> case (Opstr =:= "l.cycles") of
                                        true -> _Th1_10 = St,
                                        _Th2_10 = xa_be_x64_emit([68], _Th1_10),
                                        _Th3_8 = xa_be_x64_emit([34, 2, 32], _Th2_10),
                                        _Th4_5 = xa_be_x64_emit([25, 0, 2], _Th3_8),
                                        xa_be_x64_store_gpr(D0Xloc, 0, _Th4_5);
                                        false -> case (Opstr =:= "l.cpu.has") of
                                            true -> xa_be_x64_emit_cpu_has(D0Xloc, Args, Fr, St);
                                            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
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

%% `l.f*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lf(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.fix.word") of
        true -> case (al_truthy(xa_be_x64_attr_flag_p(xa_air_inst_attrs(Ins), "tag0")) orelse
            al_truthy(xa_be_x64_op_shl3_p(al_car(Args), AirFn))) of
            true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
            false ->
                RD = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                    true -> xa_be_x64_op_gpr_id(D0Xloc);
                    false -> 11
                end,
                _Th1 = St,
                _Th2 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                _Th3 = xa_be_x64_emit([31, RD, -8], _Th2),
                xa_be_x64_store_gpr(D0Xloc, RD, _Th3)
        end;
        false -> case (Opstr =:= "l.fp.get") of
            true -> xa_be_x64_store_gpr(D0Xloc, 5, St);
            false -> case (Opstr =:= "l.fadd") of
                true -> F32P = (al_str(D0Ty) =:= "f32"),
                xa_be_x64_emit_xmm_binop_ex(
                    case al_truthy(F32P) of
                        true -> 118;
                        false -> 86
                    end,
                    D0Xloc,
                    al_nth(0, Args),
                    al_nth(1, Args),
                    LocMap,
                    Vmap,
                    Fr,
                    DataMap,
                    St,
                    case al_truthy(F32P) of
                        true -> "f32";
                        false -> "f64"
                    end,
                    nil,
                    nil
                );
                false -> case (Opstr =:= "l.fsub") of
                    true -> F32P_1 = (al_str(D0Ty) =:= "f32"),
                    xa_be_x64_emit_xmm_binop_ex(
                        87,
                        D0Xloc,
                        al_nth(0, Args),
                        al_nth(1, Args),
                        LocMap,
                        Vmap,
                        Fr,
                        DataMap,
                        St,
                        case al_truthy(F32P_1) of
                            true -> "f32";
                            false -> "f64"
                        end,
                        F32P_1,
                        nil
                    );
                    false -> case (Opstr =:= "l.fmul") of
                        true -> F32P_2 = (al_str(D0Ty) =:= "f32"),
                        xa_be_x64_emit_xmm_binop_ex(
                            case al_truthy(F32P_2) of
                                true -> 119;
                                false -> 88
                            end,
                            D0Xloc,
                            al_nth(0, Args),
                            al_nth(1, Args),
                            LocMap,
                            Vmap,
                            Fr,
                            DataMap,
                            St,
                            case al_truthy(F32P_2) of
                                true -> "f32";
                                false -> "f64"
                            end,
                            nil,
                            nil
                        );
                        false -> case (Opstr =:= "l.fdiv") of
                            true -> F32P_3 = (al_str(D0Ty) =:= "f32"),
                            xa_be_x64_emit_xmm_binop_ex(
                                89,
                                D0Xloc,
                                al_nth(0, Args),
                                al_nth(1, Args),
                                LocMap,
                                Vmap,
                                Fr,
                                DataMap,
                                St,
                                case al_truthy(F32P_3) of
                                    true -> "f32";
                                    false -> "f64"
                                end,
                                F32P_3,
                                nil
                            );
                            false -> case (Opstr =:= "l.fsqrt") of
                                true -> F32P_4 = (al_str(D0Ty) =:= "f32"),
                                Ety = case al_truthy(F32P_4) of
                                    true -> "f32";
                                    false -> "f64"
                                end,
                                Dx = xa_be_x64_op_xmm_id(D0Xloc),
                                Tx = case (Dx >= 0) of
                                    true -> Dx;
                                    false -> xa_be_x64_pick_xmm_temp(Fr, nil)
                                end,
                                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                                S0 = case (Dx < 0) of
                                    true -> xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0, Tx, St);
                                    false -> St
                                end,
                                S1 = xa_be_x64_load_op_xmm_typed(al_car(Args), Ety, Tx, LocMap, Vmap, Fr, DataMap, S0),
                                S2 = case al_truthy(F32P_4) of
                                    true -> xa_be_x64_emit([116, Tx, Tx], S1);
                                    false -> S1
                                end,
                                S3 = xa_be_x64_emit([90, Tx, Tx], S2),
                                S4 = case al_truthy(F32P_4) of
                                    true -> xa_be_x64_emit([117, Tx, Tx], S3);
                                    false -> S3
                                end,
                                S5 = xa_be_x64_store_xmm(D0Xloc, Tx, Fr, S4),
                                case (Dx < 0) of
                                    true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tx, 5, Tmp0, S5);
                                    false -> S5
                                end;
                                false -> case ((Opstr =:= "l.ffloor") orelse (Opstr =:= "l.fceil") orelse (Opstr =:= "l.ftrunc")) of
                                    true -> _Req = xa_be_x64_fpx_require(Ins, "sse41"),
                                    Imm = case (Opstr =:= "l.ffloor") of
                                        true -> 9;
                                        false -> case (Opstr =:= "l.fceil") of
                                            true -> 10;
                                            false -> 11
                                        end
                                    end,
                                    Dx_1 = xa_be_x64_op_xmm_id(D0Xloc),
                                    Tx_1 = case (Dx_1 >= 0) of
                                        true -> Dx_1;
                                        false -> xa_be_x64_pick_xmm_temp(Fr, nil)
                                    end,
                                    Tmp0_1 = xa_be_x64_fr_tmp0(Fr),
                                    S0_1 = case (Dx_1 < 0) of
                                        true -> xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0_1, Tx_1, St);
                                        false -> St
                                    end,
                                    S1_1 = xa_be_x64_load_op_xmm_typed(al_car(Args), "f64", Tx_1, LocMap, Vmap, Fr, DataMap, S0_1),
                                    S2_1 = xa_be_x64_emit([262, Tx_1, Tx_1, Imm], S1_1),
                                    S3_1 = xa_be_x64_store_xmm(D0Xloc, Tx_1, Fr, S2_1),
                                    case (Dx_1 < 0) of
                                        true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tx_1, 5, Tmp0_1, S3_1);
                                        false -> S3_1
                                    end;
                                    false -> case ((Opstr =:= "l.fma") orelse (Opstr =:= "l.fmsub")) of
                                        true -> xa_be_x64_lower_fma_op(Ins, Opstr, Ctx, St);
                                        false -> case ((Opstr =:= "l.f16.widen") orelse (Opstr =:= "l.f16.narrow")) of
                                            true -> xa_be_x64_emit_f16(Ins, D0Xloc, LocMap, Vmap, Fr, DataMap, St);
                                            false -> case (Opstr =:= "l.fcmp") of
                                                true -> xa_be_x64_emit_fcmp(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                false -> case ((Opstr =:= "l.fmin") orelse (Opstr =:= "l.fmax")) of
                                                    true -> xa_be_x64_emit_fminmax(Opstr, D0Xloc, Args, LocMap, Vmap, Fr, DataMap, St);
                                                    false -> case (Opstr =:= "l.fence") of
                                                        true -> xa_be_x64_emit_fence(Ins, Args, Fr, St);
                                                        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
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
            end
        end
    end.

%% `l.m*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lm(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.mul") of
        true -> xa_be_x64_emit_alu_gpr(
            37,
            77,
            D0Xloc,
            al_nth(0, Args),
            al_nth(1, Args),
            al_str(D0Ty),
            LocMap,
            Vmap,
            Fr,
            DataMap,
            St
        );
        false -> case (Opstr =:= "l.mul.ovf") of
            true -> D1Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr),
            xa_be_x64_emit_alu_ovf(
                37,
                "o",
                D0Xloc,
                D1Xloc,
                al_nth(0, Args),
                al_nth(1, Args),
                LocMap,
                Vmap,
                Fr,
                DataMap,
                St
            );
            false -> case (Opstr =:= "l.mulh") of
                true -> xa_be_x64_emit_mul_wide(
                    64,
                    al_nth(0, Args),
                    al_nth(1, Args),
                    nil,
                    D0Xloc,
                    LocMap,
                    Vmap,
                    Fr,
                    DataMap,
                    St
                );
                false -> case (Opstr =:= "l.memcpy") of
                    true -> LenOp = al_nth(2, Args),
                    ImmLenP = (xa_air_v_op_tag(LenOp) =:= 'imm-i'),
                    ImmN = case al_truthy(ImmLenP) of
                        true -> xa_air_v_op_arg1(LenOp);
                        false -> 0
                    end,
                    case (al_truthy(ImmLenP) andalso (ImmN =< 0)) of
                        true -> St;
                        false -> case (al_truthy(ImmLenP) andalso (ImmN =< 64)) of
                            true -> _Th1 = St,
                            _Th2 = xa_be_x64_emit_fixed_args_setup(
                                [al_nth(0, Args), al_nth(1, Args)],
                                nil,
                                Valtbl,
                                LocMap,
                                Vmap,
                                Fr,
                                DataMap,
                                _Th1
                            ),
                            xa_be_x64_emit_memcpy_imm(0, ImmN, _Th2);
                            false -> LqR = xa_be_x64_new_lbl(".Lmcpq_", St),
                            Lq = al_car(LqR),
                            LbR = xa_be_x64_new_lbl(".Lmcpb_", al_cdr(LqR)),
                            Lb = al_car(LbR),
                            LbtR = xa_be_x64_new_lbl(".Lmcpt_", al_cdr(LbR)),
                            Lbt = al_car(LbtR),
                            LrepR = xa_be_x64_new_lbl(".Lmcpr_", al_cdr(LbtR)),
                            Lrep = al_car(LrepR),
                            LdnR = xa_be_x64_new_lbl(".Lmcdn_", al_cdr(LrepR)),
                            Ldn = al_car(LdnR),
                            _Th1_1 = al_cdr(LdnR),
                            _Th2_1 = xa_be_x64_emit_fixed_args_setup(Args, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_1),
                            _Th3 = xa_be_x64_emit([28, 2, 2], _Th2_1),
                            _Th4 = xa_be_x64_emit([5, "le", Ldn], _Th3),
                            _Th5 = xa_be_x64_emit([1, 1, 2], _Th4),
                            _Th6 = xa_be_x64_emit([10, 1, 64], _Th5),
                            _Th7 = xa_be_x64_emit([5, "ae", Lrep], _Th6),
                            _Th8 = xa_be_x64_emit([35, 1, 3], _Th7),
                            _Th9 = xa_be_x64_emit([5, "e", Lbt], _Th8),
                            _Th10 = xa_be_x64_emit([0, Lq], _Th9),
                            _Th11 = xa_be_x64_emit([2, 11, 6, 0], _Th10),
                            _Th12 = xa_be_x64_emit([3, 7, 0, 11], _Th11),
                            _Th13 = xa_be_x64_emit([11, 6, 8], _Th12),
                            _Th14 = xa_be_x64_emit([11, 7, 8], _Th13),
                            _Th15 = xa_be_x64_emit([12, 1, 1], _Th14),
                            _Th16 = xa_be_x64_emit([5, "ne", Lq], _Th15),
                            _Th17 = xa_be_x64_emit([0, Lbt], _Th16),
                            _Th18 = xa_be_x64_emit([31, 2, 7], _Th17),
                            _Th19 = xa_be_x64_emit([5, "e", Ldn], _Th18),
                            _Th20 = xa_be_x64_emit([0, Lb], _Th19),
                            _Th21 = xa_be_x64_emit([38, 11, 6, 0], _Th20),
                            _Th22 = xa_be_x64_emit([39, 7, 0, 11], _Th21),
                            _Th23 = xa_be_x64_emit([11, 6, 1], _Th22),
                            _Th24 = xa_be_x64_emit([11, 7, 1], _Th23),
                            _Th25 = xa_be_x64_emit([12, 2, 1], _Th24),
                            _Th26 = xa_be_x64_emit([5, "ne", Lb], _Th25),
                            _Th27 = xa_be_x64_emit([7, Ldn], _Th26),
                            _Th28 = xa_be_x64_emit([0, Lrep], _Th27),
                            _Th29 = xa_be_x64_emit([35, 1, 3], _Th28),
                            _Th30 = xa_be_x64_emit([55], _Th29),
                            _Th31 = xa_be_x64_emit([31, 2, 7], _Th30),
                            _Th32 = xa_be_x64_emit([5, "e", Ldn], _Th31),
                            _Th33 = xa_be_x64_emit([1, 1, 2], _Th32),
                            _Th34 = xa_be_x64_emit([54], _Th33),
                            xa_be_x64_emit([0, Ldn], _Th34)
                        end
                    end;
                    false -> case (Opstr =:= "l.memset") of
                        true -> LqwR = xa_be_x64_new_lbl(".Lmsqw_", St),
                        Lqw = al_car(LqwR),
                        LtlR = xa_be_x64_new_lbl(".Lmstl_", al_cdr(LqwR)),
                        Ltl = al_car(LtlR),
                        LbR_1 = xa_be_x64_new_lbl(".Lmset_", al_cdr(LtlR)),
                        Lb_1 = al_car(LbR_1),
                        LrepR_1 = xa_be_x64_new_lbl(".Lmsr_", al_cdr(LbR_1)),
                        Lrep_1 = al_car(LrepR_1),
                        LdnR_1 = xa_be_x64_new_lbl(".Lmsdn_", al_cdr(LrepR_1)),
                        Ldn_1 = al_car(LdnR_1),
                        _Th1_2 = al_cdr(LdnR_1),
                        _Th2_2 = xa_be_x64_emit_fixed_args_setup(Args, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_2),
                        _Th3_1 = xa_be_x64_emit([28, 2, 2], _Th2_2),
                        _Th4_1 = xa_be_x64_emit([5, "le", Ldn_1], _Th3_1),
                        _Th5_1 = xa_be_x64_emit([10, 2, 8], _Th4_1),
                        _Th6_1 = xa_be_x64_emit([5, "l", Ltl], _Th5_1),
                        _Th7_1 = xa_be_x64_emit([31, 6, 255], _Th6_1),
                        _Th8_1 = xa_be_x64_emit([4, 0, 72340172838076673], _Th7_1),
                        _Th9_1 = xa_be_x64_emit([37, 0, 6], _Th8_1),
                        _Th10_1 = xa_be_x64_emit([10, 2, 64], _Th9_1),
                        _Th11_1 = xa_be_x64_emit([5, "ae", Lrep_1], _Th10_1),
                        _Th12_1 = xa_be_x64_emit([0, Lqw], _Th11_1),
                        _Th13_1 = xa_be_x64_emit([3, 7, 0, 0], _Th12_1),
                        _Th14_1 = xa_be_x64_emit([11, 7, 8], _Th13_1),
                        _Th15_1 = xa_be_x64_emit([12, 2, 8], _Th14_1),
                        _Th16_1 = xa_be_x64_emit([10, 2, 8], _Th15_1),
                        _Th17_1 = xa_be_x64_emit([5, "ge", Lqw], _Th16_1),
                        _Th18_1 = xa_be_x64_emit([0, Ltl], _Th17_1),
                        _Th19_1 = xa_be_x64_emit([28, 2, 2], _Th18_1),
                        _Th20_1 = xa_be_x64_emit([5, "e", Ldn_1], _Th19_1),
                        _Th21_1 = xa_be_x64_emit([0, Lb_1], _Th20_1),
                        _Th22_1 = xa_be_x64_emit([39, 7, 0, 6], _Th21_1),
                        _Th23_1 = xa_be_x64_emit([11, 7, 1], _Th22_1),
                        _Th24_1 = xa_be_x64_emit([12, 2, 1], _Th23_1),
                        _Th25_1 = xa_be_x64_emit([5, "ne", Lb_1], _Th24_1),
                        _Th26_1 = xa_be_x64_emit([7, Ldn_1], _Th25_1),
                        _Th27_1 = xa_be_x64_emit([0, Lrep_1], _Th26_1),
                        _Th28_1 = xa_be_x64_emit([1, 1, 2], _Th27_1),
                        _Th29_1 = xa_be_x64_emit([35, 1, 3], _Th28_1),
                        _Th30_1 = xa_be_x64_emit([244], _Th29_1),
                        _Th31_1 = xa_be_x64_emit([31, 2, 7], _Th30_1),
                        _Th32_1 = xa_be_x64_emit([5, "e", Ldn_1], _Th31_1),
                        _Th33_1 = xa_be_x64_emit([1, 1, 2], _Th32_1),
                        _Th34_1 = xa_be_x64_emit([243], _Th33_1),
                        xa_be_x64_emit([0, Ldn_1], _Th34_1);
                        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                    end
                end
            end
        end
    end.

%% `l.x*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lx(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.xor") of
        true -> xa_be_x64_emit_alu_gpr(
            27,
            33,
            D0Xloc,
            al_nth(0, Args),
            al_nth(1, Args),
            al_str(D0Ty),
            LocMap,
            Vmap,
            Fr,
            DataMap,
            St
        );
        false -> case ((Opstr =:= "l.xchg") orelse (Opstr =:= "l.xadd")) of
            true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
            Mty = case al_truthy(HasTy) of
                true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                false -> al_str(D0Ty)
            end,
            Rem = case al_truthy(HasTy) of
                true -> al_cdr(Args);
                false -> Args
            end,
            case ((Mty =:= "b1") orelse
                (Mty =:= "i8") orelse
                (Mty =:= "i16") orelse
                (Mty =:= "i32") orelse
                (Mty =:= "f32")) of
                true ->
                    xa_be_x64_emit_sub64_atomic(
                        case (Opstr =:= "l.xchg") of
                            true -> "xchg";
                            false -> "xadd"
                        end,
                        Mty,
                        Dsts,
                        Rem,
                        LocMap,
                        Vmap,
                        Fr,
                        DataMap,
                        St
                    );
                false ->
                    OpBase = al_nth(0, Rem),
                    OpOff = al_nth(1, Rem),
                    OpVal = al_nth(2, Rem),
                    Dg = xa_be_x64_op_gpr_id(D0Xloc),
                    T0 = case (Dg >= 0) of
                        true -> Dg;
                        false -> xa_be_x64_pick_gpr_temp(nil)
                    end,
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    LckOp = case (Opstr =:= "l.xchg") of
                        true -> 73;
                        false -> 72
                    end,
                    S0 = case (Dg < 0) of
                        true -> xa_be_x64_emit([3, 5, Tmp0, T0], St);
                        false -> St
                    end,
                    S1 = begin
                        _Th1 = S0,
                        _Th2 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1),
                        _Th3 = xa_be_x64_load_op_gpr(OpVal, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2),
                        _Th4 = xa_be_x64_emit([LckOp, 11, 0, T0], _Th3),
                        xa_be_x64_store_gpr(D0Xloc, T0, _Th4)
                    end,
                    case (Dg < 0) of
                        true -> xa_be_x64_emit([2, T0, 5, Tmp0], S1);
                        false -> S1
                    end
            end;
            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
        end
    end.

%% `l.z*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lz(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.zext") of
        true ->
            HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
            SrcOp = case al_truthy(HasTy) of
                true -> al_nth(1, Args);
                false -> al_car(Args)
            end,
            Sty = al_str(xa_air_v_op_type(SrcOp, Valtbl)),
            RD = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                true -> xa_be_x64_op_gpr_id(D0Xloc);
                false -> 11
            end,
            St1 = xa_be_x64_load_op_gpr(SrcOp, RD, LocMap, Vmap, Fr, nil, DataMap, St),
            _Th1 = case (not (Sty =:= "b1")) of
                true -> xa_be_x64_wrap_reg_width(RD, Sty, nil, St1);
                false -> case al_truthy(xa_air_opt_l_cmp_result_p(SrcOp, Valtbl)) of
                    true -> St1;
                    false -> xa_be_x64_emit([31, RD, 1], St1)
                end
            end,
            _Th2 = xa_be_x64_wrap_reg_width(RD, al_str(D0Ty), true, _Th1),
            xa_be_x64_store_gpr(D0Xloc, RD, _Th2);
        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
    end.

%% `l.u*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lu(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.ult") of
        true -> xa_be_x64_emit_cmp_b1("b", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
        false -> case (Opstr =:= "l.ule") of
            true -> xa_be_x64_emit_cmp_b1("be", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
            false -> case (Opstr =:= "l.ugt") of
                true -> xa_be_x64_emit_cmp_b1("a", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                false -> case (Opstr =:= "l.uge") of
                    true -> xa_be_x64_emit_cmp_b1("ae", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                    false -> case ((Opstr =:= "l.udiv") orelse (Opstr =:= "l.urem")) of
                        true -> xa_be_x64_leaf_tag_div(
                            DataMap,
                            D0,
                            al_nth(0, Args),
                            al_nth(1, Args),
                            LocMap,
                            Vmap,
                            Fr,
                            St,
                            xa_be_x64_emit_divrem(
                                Opstr,
                                D0Ty,
                                D0Xloc,
                                al_nth(0, Args),
                                al_nth(1, Args),
                                xa_air_inst_attrs(Ins),
                                LocMap,
                                Vmap,
                                Fr,
                                DataMap,
                                St
                            )
                        );
                        false -> case (Opstr =:= "l.umulh") of
                            true -> xa_be_x64_emit_mul_wide(
                                63,
                                al_nth(0, Args),
                                al_nth(1, Args),
                                nil,
                                D0Xloc,
                                LocMap,
                                Vmap,
                                Fr,
                                DataMap,
                                St
                            );
                            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                        end
                    end
                end
            end
        end
    end.

%% Signed x86-64 idiv body with INT64_MIN/-1 guard (skipped only for i64 with a non-INT64_MIN normalized immediate).
xa_be_x64_emit_divrem_signed(RemP, Wty, DstXloc, OpA, St1) ->
    ResR = case al_truthy(RemP) of
        true -> 2;
        false -> 0
    end,
    NoMinOvf = ((Wty =:= "i64") andalso
        (xa_air_v_op_tag(OpA) =:= 'imm-i') andalso
        is_number(xa_air_v_op_arg1(OpA)) andalso
        (not is_float(xa_air_v_op_arg1(OpA))) andalso
        (not (xa_air_opt_kb_wrap(xa_air_v_op_arg1(OpA)) == -9223372036854775808))),
    St2 = case al_truthy(NoMinOvf) of
        true ->
            _Th1 = St1,
            _Th2 = xa_be_x64_emit([52], _Th1),
            _Th3 = xa_be_x64_emit([66, 11], _Th2),
            xa_be_x64_wrap_reg_width(ResR, Wty, true, _Th3);
        false ->
            L1 = xa_be_x64_new_lbl(".Ldivok_", St1),
            Lok = al_car(L1),
            L2 = xa_be_x64_new_lbl(".Ldivdn_", al_cdr(L1)),
            Ldn = al_car(L2),
            _Th1_1 = al_cdr(L2),
            _Th2_1 = xa_be_x64_emit([10, 11, -1], _Th1_1),
            _Th3_1 = xa_be_x64_emit([5, "ne", Lok], _Th2_1),
            _Th4 = xa_be_x64_emit([4, 2, -9223372036854775808], _Th3_1),
            _Th5 = xa_be_x64_emit([22, 0, 2], _Th4),
            _Th6 = xa_be_x64_emit([5, "ne", Lok], _Th5),
            _Th7 = xa_be_x64_emit(
                [
                    4,
                    ResR,
                    case al_truthy(RemP) of
                        true -> 0;
                        false -> -9223372036854775808
                    end
                ],
                _Th6
            ),
            _Th8 = xa_be_x64_emit([7, Ldn], _Th7),
            _Th9 = xa_be_x64_emit([0, Lok], _Th8),
            _Th10 = xa_be_x64_emit([52], _Th9),
            _Th11 = xa_be_x64_emit([66, 11], _Th10),
            _Th12 = xa_be_x64_emit([0, Ldn], _Th11),
            xa_be_x64_wrap_reg_width(ResR, Wty, true, _Th12)
    end,
    xa_be_x64_store_gpr(DstXloc, ResR, St2).

%% `l.p*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lp(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.ptr.add") of
        true -> xa_be_x64_emit_alu_gpr(
            23,
            11,
            D0Xloc,
            al_nth(0, Args),
            al_nth(1, Args),
            "i64",
            LocMap,
            Vmap,
            Fr,
            DataMap,
            St
        );
        false -> case (Opstr =:= "l.ptr.to.i64") of
            true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
            false -> case (Opstr =:= "l.popcnt") of
                true -> RD = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                    true -> xa_be_x64_op_gpr_id(D0Xloc);
                    false -> 11
                end,
                Dty = al_str(D0Ty),
                OpA = al_car(Args),
                Ag = case (al_truthy(xa_be_x64_w64_p(Dty)) andalso (xa_air_v_op_tag(OpA) =:= var)) of
                    true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
                    false -> -1
                end,
                case (Ag >= 0) of
                    true ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_emit([69, RD, Ag], _Th1),
                        xa_be_x64_store_gpr(D0Xloc, RD, _Th2);
                    false ->
                        S0 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, St),
                        S1 = case (Dty =:= "i8") of
                            true -> xa_be_x64_emit([31, 11, 255], S0);
                            false -> case (Dty =:= "i16") of
                                true -> xa_be_x64_emit([31, 11, 65535], S0);
                                false -> case (Dty =:= "i32") of
                                    true -> xa_be_x64_emit([56, 11, 11], S0);
                                    false -> S0
                                end
                            end
                        end,
                        _Th1_1 = S1,
                        _Th2_1 = xa_be_x64_emit([69, RD, 11], _Th1_1),
                        xa_be_x64_store_gpr(D0Xloc, RD, _Th2_1)
                end;
                false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
            end
        end
    end.

%% `l.n*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_ln(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.ne") of
        true -> xa_be_x64_emit_cmp_b1("ne", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
        false -> case (Opstr =:= "l.not") of
            true -> RD = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                true -> xa_be_x64_op_gpr_id(D0Xloc);
                false -> 11
            end,
            _Th1 = St,
            _Th2 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1),
            _Th3 = xa_be_x64_emit([62, RD], _Th2),
            _Th4 = xa_be_x64_wrap_reg_width(RD, al_str(D0Ty), true, _Th3),
            xa_be_x64_store_gpr(D0Xloc, RD, _Th4);
            false -> case (Opstr =:= "l.neg") of
                true -> RD_1 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                    true -> xa_be_x64_op_gpr_id(D0Xloc);
                    false -> 11
                end,
                _Th1_1 = St,
                _Th2_1 = xa_be_x64_load_op_gpr(al_car(Args), RD_1, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                _Th3_1 = xa_be_x64_emit([61, RD_1], _Th2_1),
                _Th4_1 = xa_be_x64_wrap_reg_width(RD_1, al_str(D0Ty), true, _Th3_1),
                xa_be_x64_store_gpr(D0Xloc, RD_1, _Th4_1);
                false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
            end
        end
    end.

%% `l.t*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_lt(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.tag") of
        true -> OpA = al_nth(0, Args),
        Tg = xa_air_v_op_arg1(al_nth(1, Args)),
        Dg = xa_be_x64_op_gpr_id(D0Xloc),
        RD = case (Dg >= 0) of
            true -> Dg;
            false -> 11
        end,
        Ag = case (xa_air_v_op_tag(OpA) =:= var) of
            true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
            false -> -1
        end,
        case (Tg =:= 0) of
            true -> xa_be_x64_move_op_to_xloc(D0Xloc, OpA, LocMap, Vmap, Fr, nil, DataMap, St);
            false -> case ((Ag >= 0) andalso (not (RD =:= Ag)) andalso al_truthy(xa_be_x64_i32_fits(Tg))) of
                true -> _Th1 = St,
                _Th2 = xa_be_x64_emit([14, RD, Ag, Tg], _Th1),
                xa_be_x64_store_gpr(D0Xloc, RD, _Th2);
                false -> _Th1_1 = St,
                _Th2_1 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                _Th3 = xa_be_x64_emit([11, RD, Tg], _Th2_1),
                xa_be_x64_store_gpr(D0Xloc, RD, _Th3)
            end
        end;
        false -> case (Opstr =:= "l.tc.load") of
            true -> xa_be_x64_emit_tc_load(D0Xloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St);
            false -> case (Opstr =:= "l.tc.store") of
                true -> xa_be_x64_emit_tc_store(Args, LocMap, Vmap, Fr, DataMap, St);
                false -> case (Opstr =:= "l.trunc") of
                    true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                    SrcOp = case al_truthy(HasTy) of
                        true -> al_nth(1, Args);
                        false -> al_car(Args)
                    end,
                    RD_1 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                        true -> xa_be_x64_op_gpr_id(D0Xloc);
                        false -> 11
                    end,
                    case (xa_air_v_op_tag(SrcOp) =:= 'imm-i') of
                        true ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_emit([4, RD_1, xa_be_x64_fold_trunc_imm(xa_air_v_op_arg1(SrcOp), al_str(D0Ty))], _Th1_2),
                            xa_be_x64_store_gpr(D0Xloc, RD_1, _Th2_2);
                        false ->
                            _Th1_3 = St,
                            _Th2_3 = xa_be_x64_load_op_gpr(SrcOp, RD_1, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                            _Th3_1 = xa_be_x64_wrap_reg_width(RD_1, al_str(D0Ty), true, _Th2_3),
                            xa_be_x64_store_gpr(D0Xloc, RD_1, _Th3_1)
                    end;
                    false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                end
            end
        end
    end.

%% `l.s*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_ls(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case ((Opstr =:= "l.store") orelse (Opstr =:= "l.store.vol")) of
        true -> xa_be_x64_emit_store(Args, nil, LocMap, Vmap, Fr, DataMap, St);
        false -> case (Opstr =:= "l.sub") of
            true -> xa_be_x64_emit_alu_gpr(
                24,
                12,
                D0Xloc,
                al_nth(0, Args),
                al_nth(1, Args),
                al_str(D0Ty),
                LocMap,
                Vmap,
                Fr,
                DataMap,
                St
            );
            false -> case (Opstr =:= "l.shl") of
                true -> xa_be_x64_emit_shift(
                    34,
                    57,
                    "shl",
                    al_str(D0Ty),
                    D0Xloc,
                    al_nth(0, Args),
                    al_nth(1, Args),
                    LocMap,
                    Vmap,
                    Fr,
                    DataMap,
                    St
                );
                false -> case (Opstr =:= "l.shr") of
                    true -> xa_be_x64_emit_shift(
                        35,
                        58,
                        "shr",
                        al_str(D0Ty),
                        D0Xloc,
                        al_nth(0, Args),
                        al_nth(1, Args),
                        LocMap,
                        Vmap,
                        Fr,
                        DataMap,
                        St
                    );
                    false -> case (Opstr =:= "l.sar") of
                        true -> xa_be_x64_emit_shift(
                            36,
                            67,
                            "sar",
                            al_str(D0Ty),
                            D0Xloc,
                            al_nth(0, Args),
                            al_nth(1, Args),
                            LocMap,
                            Vmap,
                            Fr,
                            DataMap,
                            St
                        );
                        false -> case (Opstr =:= "l.storex") of
                            true -> xa_be_x64_emit_storex(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                            false -> case (Opstr =:= "l.store.wb") of
                                true -> xa_be_x64_emit_store_wb(Args, LocMap, Vmap, Fr, DataMap, St);
                                false -> case (Opstr =:= "l.select") of
                                    true -> xa_be_x64_emit_select(
                                        D0Xloc,
                                        al_nth(0, Args),
                                        al_nth(1, Args),
                                        al_nth(2, Args),
                                        LocMap,
                                        Vmap,
                                        Fr,
                                        DataMap,
                                        St
                                    );
                                    false -> case (Opstr =:= "l.sym.addr") of
                                        true -> Lbl = al_str(xa_air_v_op_arg1(al_nth(0, Args))),
                                        Dg = xa_be_x64_op_gpr_id(D0Xloc),
                                        RD = case (Dg >= 0) of
                                            true -> Dg;
                                            false -> 11
                                        end,
                                        _Th1 = St,
                                        _Th2 = xa_be_x64_emit([15, RD, Lbl], _Th1),
                                        xa_be_x64_store_gpr(D0Xloc, RD, _Th2);
                                        false -> case (Opstr =:= "l.sext") of
                                            true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                            SrcOp = case al_truthy(HasTy) of
                                                true -> al_nth(1, Args);
                                                false -> al_car(Args)
                                            end,
                                            Sty = al_str(xa_air_v_op_type(SrcOp, Valtbl)),
                                            W = case (Sty =:= "i8") of
                                                true -> 8;
                                                false -> case (Sty =:= "i16") of
                                                    true -> 16;
                                                    false -> case (Sty =:= "i32") of
                                                        true -> 32;
                                                        false -> 0
                                                    end
                                                end
                                            end,
                                            Dg_1 = xa_be_x64_op_gpr_id(D0Xloc),
                                            RD_1 = case (Dg_1 >= 0) of
                                                true -> Dg_1;
                                                false -> 11
                                            end,
                                            Sg = case (xa_air_v_op_tag(SrcOp) =:= var) of
                                                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(SrcOp), LocMap, Vmap, Fr));
                                                false -> -1
                                            end,
                                            case (W > 0) of
                                                true ->
                                                    case (Sg >= 0) of
                                                        true ->
                                                            _Th1_1 = St,
                                                            _Th2_1 = xa_be_x64_emit([145, W, RD_1, Sg], _Th1_1),
                                                            xa_be_x64_store_gpr(D0Xloc, RD_1, _Th2_1);
                                                        false ->
                                                            _Th1_2 = St,
                                                            _Th2_2 = xa_be_x64_load_op_gpr(SrcOp, RD_1, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                                                            _Th3 = xa_be_x64_emit([145, W, RD_1, RD_1], _Th2_2),
                                                            xa_be_x64_store_gpr(D0Xloc, RD_1, _Th3)
                                                    end;
                                                false -> xa_be_x64_move_op_to_xloc(D0Xloc, SrcOp, LocMap, Vmap, Fr, nil, DataMap, St)
                                            end;
                                            false -> case ((Opstr =:= "l.sub.ovf") orelse (Opstr =:= "l.sub.c")) of
                                                true -> D1Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr),
                                                xa_be_x64_emit_alu_ovf(
                                                    24,
                                                    case (Opstr =:= "l.sub.c") of
                                                        true -> "b";
                                                        false -> "o"
                                                    end,
                                                    D0Xloc,
                                                    D1Xloc,
                                                    al_nth(0, Args),
                                                    al_nth(1, Args),
                                                    LocMap,
                                                    Vmap,
                                                    Fr,
                                                    DataMap,
                                                    St
                                                );
                                                false -> case ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.srem")) of
                                                    true -> xa_be_x64_leaf_tag_div(
                                                        DataMap,
                                                        D0,
                                                        al_nth(0, Args),
                                                        al_nth(1, Args),
                                                        LocMap,
                                                        Vmap,
                                                        Fr,
                                                        St,
                                                        xa_be_x64_emit_divrem(
                                                            Opstr,
                                                            D0Ty,
                                                            D0Xloc,
                                                            al_nth(0, Args),
                                                            al_nth(1, Args),
                                                            xa_air_inst_attrs(Ins),
                                                            LocMap,
                                                            Vmap,
                                                            Fr,
                                                            DataMap,
                                                            St
                                                        )
                                                    );
                                                    false -> case ((Opstr =:= "l.store.rel") orelse (Opstr =:= "l.store.sc")) of
                                                        true -> HasTy_1 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                        Mty = case al_truthy(HasTy_1) of
                                                            true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                                                            false -> "i64"
                                                        end,
                                                        Rem = case al_truthy(HasTy_1) of
                                                            true -> al_cdr(Args);
                                                            false -> Args
                                                        end,
                                                        case (Mty =:= "i16") of
                                                            true -> xa_be_x64_emit_sub64_atomic("store", "i16", nil, Rem, LocMap, Vmap, Fr, DataMap, St);
                                                            false -> xa_be_x64_emit_store(Args, (Opstr =:= "l.store.sc"), LocMap, Vmap, Fr, DataMap, St)
                                                        end;
                                                        false -> case (Opstr =:= "l.sys") of
                                                            true -> SysRegs = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"],
                                                            A0 = al_car(Args),
                                                            SysArgs = case (xa_air_v_op_tag(A0) =:= 'imm-sym') of
                                                                true ->
                                                                    Sname = string:lowercase(xa_air_v_op_arg1(A0)),
                                                                    Snum = xa_be_x64_sys_num(Sname),
                                                                    case (Snum =:= nil orelse Snum =:= []) of
                                                                        true -> error(("Unknown Linux x86-64 syscall name in l.sys: " ++ Sname));
                                                                        false -> al_cons(['imm-i', Snum], al_cdr(Args))
                                                                    end;
                                                                false -> Args
                                                            end,
                                                            Sp = xa_be_x64_mv_reg_pairs_typed(SysArgs, SysRegs, nil, LocMap, Vmap, nil, nil),
                                                            Movs = case al_null(al_car(Sp)) of
                                                                true -> nil;
                                                                false -> xa_air_ra_resolve_parcopy(al_car(Sp), "r11")
                                                            end,
                                                            _Th1_3 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                                                                true -> error(("Syscall parcopy error: " ++ al_nth(1, Movs)));
                                                                false -> xa_be_x64_emit_parcopy_movs(Movs, Fr, St)
                                                            end,
                                                            _Th2_3 = xa_be_x64_load_imm_typed_args(al_cdr(Sp), LocMap, Vmap, Fr, DataMap, _Th1_3),
                                                            _Th3_1 = xa_be_x64_emit([53], _Th2_3),
                                                            xa_be_x64_store_gpr(D0Xloc, 0, _Th3_1);
                                                            false -> case (Opstr =:= "l.spin-hint") of
                                                                true -> xa_be_x64_emit([75], St);
                                                                false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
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
                    end
                end
            end
        end
    end.

%% `l.a*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_la(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "l.add") of
        true -> xa_be_x64_emit_alu_gpr(
            23,
            11,
            D0Xloc,
            al_nth(0, Args),
            al_nth(1, Args),
            al_str(D0Ty),
            LocMap,
            Vmap,
            Fr,
            DataMap,
            St
        );
        false -> case (Opstr =:= "l.and") of
            true -> xa_be_x64_emit_alu_gpr(
                26,
                31,
                D0Xloc,
                al_nth(0, Args),
                al_nth(1, Args),
                al_str(D0Ty),
                LocMap,
                Vmap,
                Fr,
                DataMap,
                St
            );
            false -> case (Opstr =:= "l.alloc") of
                true -> xa_be_x64_emit_alloc(
                    D0Xloc,
                    Args,
                    xa_air_inst_attrs(Ins),
                    nil,
                    Valtbl,
                    LocMap,
                    Vmap,
                    Fr,
                    DataMap,
                    xa_be_x64_csp_saves(Ctx, Ipos),
                    St
                );
                false -> case (Opstr =:= "l.addr") of
                    true -> RD = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                        true -> xa_be_x64_op_gpr_id(D0Xloc);
                        false -> 11
                    end,
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_op_gpr(al_nth(0, Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    _Th3 = xa_be_x64_emit([31, RD, -8], _Th2),
                    xa_be_x64_store_gpr(D0Xloc, RD, _Th3);
                    false -> case ((Opstr =:= "l.add.ovf") orelse (Opstr =:= "l.add.c")) of
                        true -> D1Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr),
                        xa_be_x64_emit_alu_ovf(
                            23,
                            case (Opstr =:= "l.add.c") of
                                true -> "b";
                                false -> "o"
                            end,
                            D0Xloc,
                            D1Xloc,
                            al_nth(0, Args),
                            al_nth(1, Args),
                            LocMap,
                            Vmap,
                            Fr,
                            DataMap,
                            St
                        );
                        false -> case (Opstr =:= "l.alloc.fill") of
                            true -> xa_be_x64_emit_alloc(
                                D0Xloc,
                                Args,
                                xa_air_inst_attrs(Ins),
                                true,
                                Valtbl,
                                LocMap,
                                Vmap,
                                Fr,
                                DataMap,
                                nil,
                                St
                            );
                            false -> case (Opstr =:= "l.alloca") of
                                true -> Dname = al_str(xa_air_v_dst_name(D0)),
                                Aoff = maps:get(Dname, xa_be_x64_fr_alloca_map(Fr), nil),
                                case (Aoff =:= nil orelse Aoff =:= []) of
                                    true -> error(("Missing alloca frame slot for: " ++ Dname));
                                    false ->
                                        EffOff = (xa_be_x64_fr_alloca_base(Fr) + Aoff),
                                        Dg = xa_be_x64_op_gpr_id(D0Xloc),
                                        RD_1 = case (Dg >= 0) of
                                            true -> Dg;
                                            false -> 11
                                        end,
                                        St1 = case al_truthy(xa_be_x64_i32_fits(EffOff)) of
                                            true -> xa_be_x64_emit([14, RD_1, 5, EffOff], St);
                                            false ->
                                                _Th1_1 = St,
                                                _Th2_1 = xa_be_x64_emit([4, RD_1, EffOff], _Th1_1),
                                                xa_be_x64_emit([23, RD_1, 5], _Th2_1)
                                        end,
                                        xa_be_x64_store_gpr(D0Xloc, RD_1, St1)
                                end;
                                false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                            end
                        end
                    end
                end
            end
        end
    end.

%% `l.l*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
xa_be_x64_lower_inst_op_ll(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case ((Opstr =:= "l.load") orelse (Opstr =:= "l.load.imm")) of
        true -> xa_be_x64_emit_load(D0Xloc, Args, D0Ty, nil, LocMap, Vmap, Fr, DataMap, St);
        false -> case (Opstr =:= "l.loadx") of
            true -> xa_be_x64_emit_loadx(D0Xloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St);
            false -> case (Opstr =:= "l.lt") of
                true -> xa_be_x64_emit_cmp_b1("l", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                false -> case (Opstr =:= "l.le") of
                    true -> xa_be_x64_emit_cmp_b1("le", D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                    false -> case ((Opstr =:= "l.load.vol") orelse (Opstr =:= "l.load.acq") orelse (Opstr =:= "l.load.sc")) of
                        true -> xa_be_x64_emit_load(
                            D0Xloc,
                            Args,
                            D0Ty,
                            ((Opstr =:= "l.load.acq") orelse (Opstr =:= "l.load.sc")),
                            LocMap,
                            Vmap,
                            Fr,
                            DataMap,
                            St
                        );
                        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                    end
                end
            end
        end
    end.

%% `v` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
xa_be_x64_lower_inst_op_v(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    Fast = xa_be_x64_emit_v_fast(Opstr, Args, D0Xloc, D0Ty, Valtbl, LocMap, Vmap, Fr, St),
    case (not (Fast =:= nil orelse Fast =:= [])) of
        true -> Fast;
        false -> case ((Opstr =:= "v.pack") andalso al_truthy(xa_be_x64_wide_ty_p(D0Ty))) of
            true -> Rem = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
                true -> al_cdr(Args);
                false -> Args
            end,
            Dx = xa_be_x64_op_xmm_id(D0Xloc),
            Ax = case (is_list(Rem) andalso Rem =/= []) of
                true -> xa_be_x64_v_op_xid(al_nth(0, Rem), LocMap, Vmap, Fr);
                false -> -1
            end,
            Bx = case ((is_list(Rem) andalso Rem =/= []) andalso al_pairp(al_cdr(Rem))) of
                true -> xa_be_x64_v_op_xid(al_nth(1, Rem), LocMap, Vmap, Fr);
                false -> -1
            end,
            case ((Dx >= 0) andalso (Ax >= 0) andalso (Bx >= 0)) of
                true -> xa_be_x64_emit([257, Dx, Ax, Bx, 1], St);
                false -> error(("x64 SIMD: 256-bit v.pack requires register-resident vectors: dst " ++ format_sexp(D0Xloc)))
            end;
            false -> case ((Opstr =:= "v.extract") andalso
                al_truthy(xa_be_x64_v_wide_inst_p(Opstr, Args, D0Ty, Valtbl)) andalso
                (is_list(D0Ty) andalso D0Ty =/= []) andalso
                (al_car(D0Ty) =:= vec) andalso
                (xa_be_x64_v_bytes(D0Ty) =:= 16) andalso
                al_truthy(begin
                    Rem_1 = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
                        true -> al_cdr(Args);
                        false -> Args
                    end,
                    Sx = case (is_list(Rem_1) andalso Rem_1 =/= []) of
                        true -> xa_be_x64_v_op_xid(al_nth(0, Rem_1), LocMap, Vmap, Fr);
                        false -> -1
                    end,
                    K = case ((is_list(Rem_1) andalso Rem_1 =/= []) andalso al_pairp(al_cdr(Rem_1))) of
                        true -> xa_air_v_op_arg1(al_nth(1, Rem_1));
                        false -> -1
                    end,
                    ((Sx >= 0) andalso ((K =:= 0) orelse (K =:= 1)))
                end)) of
                true -> Rem_2 = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
                    true -> al_cdr(Args);
                    false -> Args
                end,
                Sx_1 = xa_be_x64_v_op_xid(al_nth(0, Rem_2), LocMap, Vmap, Fr),
                K_1 = xa_air_v_op_arg1(al_nth(1, Rem_2)),
                case (K_1 =:= 0) of
                    true -> xa_be_x64_store_xmm(D0Xloc, Sx_1, Fr, St);
                    false ->
                        Tx = xa_be_x64_pick_xmm_temp(Fr, [Sx_1]),
                        Tmp0 = xa_be_x64_fr_tmp0(Fr),
                        _Th1 = St,
                        _Th2 = xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0, Tx, _Th1),
                        _Th3 = xa_be_x64_emit([112, Tx, Sx_1, 1], _Th2),
                        _Th4 = xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th3),
                        xa_be_x64_emit_xmm_tmp_rest(Fr, Tx, 5, Tmp0, _Th4)
                end;
                false -> case al_truthy(xa_be_x64_v_wide_inst_p(Opstr, Args, D0Ty, Valtbl)) of
                    true -> error(("x64 SIMD: 256-bit " ++ (Opstr ++ (" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst " ++ (format_sexp(D0Xloc) ++ (" args " ++ format_sexp(Args)))))));
                    false -> case (Opstr =:= "v.load") of
                        true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                        Rem_3 = case al_truthy(HasTy) of
                            true -> al_cdr(Args);
                            false -> Args
                        end,
                        xa_be_x64_emit_v_load(D0Xloc, D0Ty, Rem_3, LocMap, Vmap, Fr, DataMap, St);
                        false -> case (Opstr =:= "v.store") of
                            true -> HasTy_1 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                            Rem_4 = case al_truthy(HasTy_1) of
                                true -> al_cdr(Args);
                                false -> Args
                            end,
                            Vty = case al_truthy(HasTy_1) of
                                true -> xa_air_v_op_arg1(al_car(Args));
                                false -> xa_air_v_op_type(al_nth(2, Rem_4), Valtbl)
                            end,
                            xa_be_x64_emit_v_store(Vty, Rem_4, LocMap, Vmap, Fr, DataMap, St);
                            false -> case ((Opstr =:= "v.add") orelse
                                (Opstr =:= "v.sub") orelse
                                (Opstr =:= "v.mul") orelse
                                (Opstr =:= "v.min") orelse
                                (Opstr =:= "v.max") orelse
                                (Opstr =:= "v.cmpeq") orelse
                                (Opstr =:= "v.cmpgt") orelse
                                (Opstr =:= "v.div")) of
                                true -> xa_be_x64_emit_v_binop(Opstr, D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                false -> case (Opstr =:= "v.sqrt") of
                                    true -> xa_be_x64_emit_v_sqrt_mem(D0Xloc, al_car(Args), LocMap, Vmap, Fr, DataMap, St);
                                    false -> case (Opstr =:= "v.sdot") of
                                        true -> xa_be_x64_emit_vsdot(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                        false -> case ((Opstr =:= "v.f16.widen") orelse (Opstr =:= "v.f16.narrow")) of
                                            true -> xa_be_x64_emit_f16(Ins, D0Xloc, LocMap, Vmap, Fr, DataMap, St);
                                            false -> case (Opstr =:= "v.fma") of
                                                true -> xa_be_x64_emit_v_fma(Ins, D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                false -> case ((Opstr =:= "v.umulhs") orelse (Opstr =:= "v.shr") orelse (Opstr =:= "v.shl")) of
                                                    true -> xa_be_x64_emit_v_i32_ext(Opstr, D0Xloc, D0Ty, Args, LocMap, Vmap, Fr, DataMap, St);
                                                    false -> case (Opstr =:= "v.movemask") of
                                                        true -> HasTy_2 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                        SrcOp = case al_truthy(HasTy_2) of
                                                            true -> al_nth(1, Args);
                                                            false -> al_car(Args)
                                                        end,
                                                        xa_be_x64_emit_v_movemask(D0Xloc, SrcOp, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                        false -> case ((Opstr =:= "v.pack") orelse (Opstr =:= "v.packh")) of
                                                            true -> Rem_5 = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
                                                                true -> al_cdr(Args);
                                                                false -> Args
                                                            end,
                                                            xa_be_x64_emit_xmm_binop_ex(
                                                                case (Opstr =:= "v.packh") of
                                                                    true -> 102;
                                                                    false -> 101
                                                                end,
                                                                D0Xloc,
                                                                al_nth(0, Rem_5),
                                                                al_nth(1, Rem_5),
                                                                LocMap,
                                                                Vmap,
                                                                Fr,
                                                                DataMap,
                                                                St,
                                                                "f64",
                                                                nil,
                                                                true
                                                            );
                                                            false -> case (Opstr =:= "v.broadcast") of
                                                                true -> HasTy_3 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                SrcOp_1 = case al_truthy(HasTy_3) of
                                                                    true -> al_nth(1, Args);
                                                                    false -> al_car(Args)
                                                                end,
                                                                xa_be_x64_emit_v_broadcast(D0Xloc, D0Ty, SrcOp_1, LocMap, Vmap, Fr, DataMap, St);
                                                                false -> case (Opstr =:= "v.reduce") of
                                                                    true -> xa_be_x64_emit_v_reduce(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                    false -> case ((Opstr =:= "v.or") orelse (Opstr =:= "v.and") orelse (Opstr =:= "v.xor")) of
                                                                        true -> xa_be_x64_emit_xmm_binop_ex(
                                                                            case (Opstr =:= "v.or") of
                                                                                true -> 83;
                                                                                false -> case (Opstr =:= "v.and") of
                                                                                    true -> 195;
                                                                                    false -> 168
                                                                                end
                                                                            end,
                                                                            D0Xloc,
                                                                            al_nth(0, Args),
                                                                            al_nth(1, Args),
                                                                            LocMap,
                                                                            Vmap,
                                                                            Fr,
                                                                            DataMap,
                                                                            St,
                                                                            "i64",
                                                                            nil,
                                                                            true
                                                                        );
                                                                        false -> case (Opstr =:= "v.widen") of
                                                                            true -> HasTy_4 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                            SrcOp_2 = case al_truthy(HasTy_4) of
                                                                                true -> al_nth(1, Args);
                                                                                false -> al_car(Args)
                                                                            end,
                                                                            xa_be_x64_emit_v_widen_mem(SrcOp_2, D0Xloc, D0Ty, LocMap, Vmap, Fr, DataMap, St);
                                                                            false -> case (Opstr =:= "v.extract") of
                                                                                true -> HasTy_5 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                Rem_6 = case al_truthy(HasTy_5) of
                                                                                    true -> al_cdr(Args);
                                                                                    false -> Args
                                                                                end,
                                                                                SrcOp_3 = al_nth(0, Rem_6),
                                                                                K_2 = xa_air_v_op_arg1(al_nth(1, Rem_6)),
                                                                                SXloc = case (xa_air_v_op_tag(SrcOp_3) =:= var) of
                                                                                    true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(SrcOp_3), LocMap, Vmap, Fr);
                                                                                    false -> nil
                                                                                end,
                                                                                Sx_2 = case (SXloc =:= nil orelse SXloc =:= []) of
                                                                                    true -> -1;
                                                                                    false -> xa_be_x64_op_xmm_id(SXloc)
                                                                                end,
                                                                                Dx_1 = xa_be_x64_op_xmm_id(D0Xloc),
                                                                                F64P = ((al_str(D0Ty) =:= "f64") andalso ((K_2 =:= 0) orelse (K_2 =:= 1))),
                                                                                case (al_truthy(F64P) andalso (K_2 =:= 0) andalso (Sx_2 >= 0)) of
                                                                                    true -> xa_be_x64_store_xmm(D0Xloc, Sx_2, Fr, St);
                                                                                    false -> case (al_truthy(F64P) andalso
                                                                                        (is_list(SXloc) andalso SXloc =/= []) andalso
                                                                                        ((al_car(SXloc) =:= mem) orelse (al_car(SXloc) =:= 'mem-simd')) andalso
                                                                                        is_number(al_cdr(SXloc)) andalso
                                                                                        (Dx_1 >= 0)) of
                                                                                        true -> xa_be_x64_emit([95, Dx_1, 5, al_wrap((al_cdr(SXloc) + al_wrap((K_2 * 8))))], St);
                                                                                        false -> case (al_truthy(F64P) andalso
                                                                                            (is_list(SXloc) andalso SXloc =/= []) andalso
                                                                                            ((al_car(SXloc) =:= mem) orelse (al_car(SXloc) =:= 'mem-simd')) andalso
                                                                                            is_number(al_cdr(SXloc)) andalso
                                                                                            al_truthy(xa_be_x64_xmm_free_p(Fr, 15))) of
                                                                                            true -> _Th1_1 = St,
                                                                                            _Th2_1 = xa_be_x64_emit([95, 15, 5, al_wrap((al_cdr(SXloc) + al_wrap((K_2 * 8))))], _Th1_1),
                                                                                            xa_be_x64_store_xmm(D0Xloc, 15, Fr, _Th2_1);
                                                                                            false -> case (al_truthy(F64P) andalso
                                                                                                (K_2 =:= 1) andalso
                                                                                                (Sx_2 >= 0) andalso
                                                                                                (Dx_1 < 0) andalso
                                                                                                al_truthy(xa_be_x64_xmm_free_p(Fr, 15))) of
                                                                                                true -> _Th1_2 = St,
                                                                                                _Th2_2 = xa_be_x64_emit([152, 15, Sx_2], _Th1_2),
                                                                                                _Th3_1 = xa_be_x64_emit([102, 15, 15], _Th2_2),
                                                                                                xa_be_x64_store_xmm(D0Xloc, 15, Fr, _Th3_1);
                                                                                                false -> xa_be_x64_emit_v_extract_mem(SrcOp_3, K_2, D0Xloc, D0Ty, Valtbl, LocMap, Vmap, Fr, DataMap, St)
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end;
                                                                                false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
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
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% `h` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
xa_be_x64_lower_inst_op_h(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    case (Opstr =:= "h.const") of
        true -> xa_be_x64_store_const_xloc(D0Xloc, al_car(Args), true, DataMap, St);
        false -> case (Opstr =:= "h.refine") of
            true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
            false -> case (Opstr =:= "h.clo.new") of
                true -> xa_be_x64_emit_clo_new(D0Xloc, Args, al_at(Ctx, 0), LocMap, Vmap, Fr, DataMap, St);
                false -> case (Opstr =:= "h.mv.call") of
                    true -> xa_be_x64_emit_call_clo(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
                    false -> case (Opstr =:= "h.arena.enter") of
                        true -> xa_be_x64_emit([9, "rt_arena_enter"], St);
                        false -> case (Opstr =:= "h.arena.exit") of
                            true -> xa_be_x64_emit_arena_exit(Dsts, Args, Ipos, al_at(Ctx, 5), LocMap, Vmap, Fr, DataMap, St);
                            false -> case (Opstr =:= "h.catch.enter") of
                                true -> xa_be_x64_emit_catch_enter(Args, al_at(Ctx, 6), al_at(Ctx, 7), St);
                                false -> case (Opstr =:= "h.catch.exit") of
                                    true -> _Th1 = St,
                                    _Th2 = xa_be_x64_emit([70, 11, 208], _Th1),
                                    _Th3 = xa_be_x64_emit([2, 11, 11, 0], _Th2),
                                    _Th4 = xa_be_x64_emit([71, 208, 11], _Th3),
                                    xa_be_x64_emit([163, 11, 11], _Th4);
                                    false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit zero-scrubs for caller-saved MV regs rcx(1)/rdx(2)/r8(8) not holding any live handler param in `xlocs`.
xa_be_x64_scrub_unused_mv_regs(Xlocs, Lives, Mask, St) ->
    case (Xlocs =:= nil orelse Xlocs =:= []) of
        true ->
            St1 = case ((Mask band 2) =:= 0) of
                true -> xa_be_x64_emit([163, 1, 1], St);
                false -> St
            end,
            St2 = case ((Mask band 4) =:= 0) of
                true -> xa_be_x64_emit([163, 2, 2], St1);
                false -> St1
            end,
            case ((Mask band 256) =:= 0) of
                true -> xa_be_x64_emit([163, 8, 8], St2);
                false -> St2
            end;
        false ->
            G = case al_truthy(al_car(Lives)) of
                true -> xa_be_x64_op_gpr_id(al_car(Xlocs));
                false -> -1
            end,
            xa_be_x64_scrub_unused_mv_regs(
                al_cdr(Xlocs),
                al_cdr(Lives),
                case (G >= 0) of
                    true -> (Mask bor al_wrap((1 bsl (G band 63))));
                    false -> Mask
                end,
                St
            )
    end.

%% `c` dispatch arm extracted from `xa-be-x64-lower-inst-op` (argument setup, call, results; see
%% `xa-be-x64-lower-inst-op-c` for the cold-block save plan around it).
xa_be_x64_lower_call_op(Ins, Ctx, St, Opstr, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl) ->
    Rdsts = xa_be_x64_mv_live_dsts(Dsts, al_at(Ctx, 8)),
    case ((Opstr =:= "call") orelse (Opstr =:= "call.u")) of
        true -> Cname = xa_air_v_callee_name(Args),
        Flbl = xa_be_x64_fn_lbl(Cname, al_at(Ctx, 0)),
        ExactP = ((xa_list_len(Rdsts) > 1) andalso
            (not al_null(xa_air_v_get_attr(xa_air_inst_attrs(Ins), "mv-exact")))),
        St0 = case ((xa_list_len(Rdsts) > 1) andalso (not al_truthy(ExactP))) of
            true -> xa_be_x64_emit([150, 224, 0], St);
            false -> St
        end,
        St1 = begin
            _Th1 = St0,
            _Th2 = xa_be_x64_emit_fixed_args_setup(al_cdr(Args), nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1),
            xa_be_x64_emit([9, Flbl], _Th2)
        end,
        case al_truthy(ExactP) of
            true -> xa_be_x64_emit_recv_exact(Rdsts, LocMap, Vmap, Fr, St1);
            false -> xa_be_x64_mv_post_clear(Dsts, Rdsts, xa_be_x64_emit_recv_results(Rdsts, LocMap, Vmap, Fr, St1))
        end;
        false -> case (Opstr =:= "call.rt") of
            true -> Td = case (al_len(Ctx) > 13) of
                true -> al_at(Ctx, 13);
                false -> nil
            end,
            Flm = al_at(Ctx, 0),
            AcrMode = case xa_cmod_acr_preempt_p(al_nth(2, St)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (is_map(Flm) andalso
                        (maps:is_key("__acr_b_self", Flm) orelse maps:is_key("rt_acr_gc_run", Flm)))
            end,
            A1 = case ((Td =:= nil orelse Td =:= []) andalso
                (not al_truthy(AcrMode)) andalso
                (xa_air_v_callee_name(Args) =:= "rt_b_sys_time_ns")) of
                true -> al_cons(['imm-sym', "rt_x64_sys_time_ns"], al_cdr(Args));
                false -> Args
            end,
            xa_be_x64_mv_post_clear(
                Dsts,
                Rdsts,
                xa_be_x64_emit_call_rt(Rdsts, A1, LocMap, Vmap, Fr, Valtbl, DataMap, St)
            );
            false -> case (Opstr =:= "call.ext") of
                true -> Td_1 = case (al_len(Ctx) > 13) of
                    true -> al_at(Ctx, 13);
                    false -> nil
                end,
                xa_be_x64_emit_call_ext_td(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, Td_1, St);
                false -> case (Opstr =:= "call.ext.raw") of
                    true -> Td_2 = case (al_len(Ctx) > 13) of
                        true -> al_at(Ctx, 13);
                        false -> nil
                    end,
                    xa_be_x64_emit_call_ext_raw_td(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, Td_2, St);
                    false -> case (Opstr =:= "call.clo") of
                        true -> xa_be_x64_mv_post_clear(
                            Dsts,
                            Rdsts,
                            case al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(Ins), "raw-direct")) of
                                true -> xa_be_x64_emit_call_clo_raw(Rdsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
                                false -> xa_be_x64_emit_call_clo(Rdsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St)
                            end
                        );
                        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                    end
                end
            end
        end
    end.

%% Count 64-bit integer multiply nodes in Mode-4 prep DAG `tdag` (`0..n-1`).
% -spec xa_be_x64_lf_prep_mul_cnt(any(), integer(), integer(), integer()) -> integer().
xa_be_x64_lf_prep_mul_cnt(Tdag, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Nd = al_at(Tdag, I),
            xa_be_x64_lf_prep_mul_cnt(
                Tdag,
                al_wrap((I + 1)),
                N,
                case ((al_car(Nd) =:= bin) andalso (al_nth(1, Nd) =:= mul)) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Prepend 4 forward scalar lanes loading `[base + u-idx + disp + 8*j]` followed by `lane0` onto reversed `acc`.
% local
% -spec xa_be_x64_lf_sc32_lanes(any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_be_x64_lf_sc32_lanes(Dst, Base, UIdx, Disp, Lane0, J, Acc) ->
    case (J >= 4) of
        true -> Acc;
        false ->
            xa_be_x64_lf_sc32_lanes(
                Dst,
                Base,
                UIdx,
                Disp,
                Lane0,
                al_wrap((J + 1)),
                xa_rev_prepend(Lane0, al_cons([187, Dst, Base, UIdx, (Disp + al_wrap((8 * J)))], Acc))
            )
    end.

%% Build a 4x-unrolled scalar untagged byte-index IV loop for Mode-4 serial-mul folds whose prep DAG has <= 2 muls.
%% Runs at the exact serial fold latency floor without 256-bit cross-domain extract or per-lane `sar` overhead.
xa_be_x64_lf_build_sc32(Lh, Lf, UIdx, ExitLive, OrigRev, Cmod) ->
    Kind = al_nth(0, Lf),
    Cnt = al_nth(1, Lf),
    Lim = al_nth(2, Lf),
    IdxR = al_nth(3, Lf),
    Step = al_nth(4, Lf),
    Base = al_nth(5, Lf),
    Disp = al_nth(6, Lf),
    Dst = al_nth(15, Lf),
    Lane0 = al_nth(16, Lf),
    JlrP = (Kind =:= 'jl-r'),
    Al = xa_be_x64_avx_alloc_lbls(
        case al_truthy(JlrP) of
            true -> 3;
            false -> 1
        end,
        Cmod,
        nil
    ),
    Ls = al_car(Al),
    Cm1 = al_cdr(Al),
    LLp = al_nth(0, Ls),
    LOrig = case al_truthy(JlrP) of
        true -> al_nth(1, Ls);
        false -> nil
    end,
    LDone = case al_truthy(JlrP) of
        true -> al_nth(2, Ls);
        false -> nil
    end,
    P0 = [[0, Lh]],
    P1 = case al_truthy(JlrP) of
        true -> [[5, "o", LOrig] | [[11, UIdx, Step] | al_cons([1, UIdx, Lim], P0)]];
        false -> P0
    end,
    P2 = case (Step =:= 256) of
        true -> [[36, UIdx, 3] | al_cons([1, UIdx, Cnt], P1)];
        false -> al_cons([1, UIdx, Cnt], P1)
    end,
    B0 = [[0, LLp] | al_cons([191], P2)],
    B1 = xa_be_x64_lf_sc32_lanes(Dst, Base, UIdx, Disp, Lane0, 0, B0),
    B2 = [[5, "l", LLp] | [case al_truthy(JlrP) of
    true -> [22, Cnt, Lim];
    false -> [10, Cnt, Lim]
end | [[11, Cnt, Step] | al_cons([11, UIdx, 32], B1)]]],
    E1 = case ((IdxR >= 0) andalso
        (Step =:= 256) andalso
        (not ((ExitLive band al_wrap((1 bsl (IdxR band 63)))) =:= 0))) of
        true -> [[36, IdxR, 3] | al_cons([1, IdxR, Cnt], B2)];
        false -> B2
    end,
    case (not al_truthy(JlrP)) of
        true -> al_cons(lists:reverse(E1), Cm1);
        false ->
            Sc = al_cons([0, LOrig], xa_append_fast(xa_be_x64_avx_retarget_sc(OrigRev, LOrig), [[0, LDone]])),
            al_cons(xa_rev_prepend(al_cons([7, LDone], E1), Sc), Cm1)
    end.

%% Collect extra invariant operands and mask flags (`oy` for `not`, `zy` for `neg`) needed by Mode-5 `fops`.
%% Returns `(list extra-invs need-oy need-zy)` or nil if any op in `fops` is unsupported by 256-bit AVX-512VL+DQ.
% local
xa_be_x64_st_512_scan_fops(Fops, Ex, Oy, Zy) ->
    case (Fops =:= nil orelse Fops =:= []) of
        true -> [lists:reverse(Ex), Oy, Zy];
        false ->
            F = al_car(Fops),
            Op = al_nth(0, F),
            Arg = al_nth(1, F),
            case (Op =:= 'not') of
                true -> xa_be_x64_st_512_scan_fops(al_cdr(Fops), Ex, true, Zy);
                false -> case (Op =:= neg) of
                    true -> xa_be_x64_st_512_scan_fops(al_cdr(Fops), Ex, Oy, true);
                    false -> case ((Op =:= shl) orelse (Op =:= shr) orelse (Op =:= ror)) of
                        true -> case (is_number(Arg) andalso (not is_float(Arg)) andalso (Arg >= 0) andalso (Arg =< 63)) of
                            true -> xa_be_x64_st_512_scan_fops(al_cdr(Fops), Ex, Oy, Zy);
                            false -> nil
                        end;
                        false -> case ((Op =:= add) orelse
                            (Op =:= sub) orelse
                            (Op =:= 'xor') orelse
                            (Op =:= 'and') orelse
                            (Op =:= 'or') orelse
                            (Op =:= mul)) of
                            true -> case (Arg =:= k) of
                                true -> xa_be_x64_st_512_scan_fops(al_cdr(Fops), Ex, Oy, Zy);
                                false -> case ((is_list(Arg) andalso Arg =/= []) andalso ((al_car(Arg) =:= reg) orelse (al_car(Arg) =:= imm))) of
                                    true -> xa_be_x64_st_512_scan_fops(
                                        al_cdr(Fops),
                                        case al_truthy(member(Arg, Ex)) of
                                            true -> Ex;
                                            false -> al_cons(Arg, Ex)
                                        end,
                                        Oy,
                                        Zy
                                    );
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Emit a single 256-bit AVX-512VL+DQ binary op (`add/sub/xor/and/or` or `mul` via `op 264 vpmullq`).
% local
xa_be_x64_st_512_bin(Op, D, S1, S2) ->
    case (Op =:= mul) of
        true -> [264, D, S1, S2];
        false -> xa_be_x64_avx_v256_bin(Op, D, S1, S2)
    end.

%% Decrement remaining use count of `cid` in Mode-5 AVX-512VL+DQ DAG emission, returning `(cons rem1 free1)`.
% local
xa_be_x64_st_512_dec(Cid, KeepY, Tdag, Rem, Loc, Free) ->
    R1 = al_wrap((al_at(Rem, Cid) - 1)),
    Rem1 = i64_vec_set(Rem, Cid, R1),
    Tag = al_car(al_at(Tdag, Cid)),
    case ((not (Tag =:= inv)) andalso
        (not (Tag =:= iv)) andalso
        (not (Tag =:= acc)) andalso
        (R1 =:= 0) andalso
        (not (al_at(Loc, Cid) =:= KeepY))) of
        true -> [Rem1 | al_cons(al_at(Loc, Cid), Free)];
        false -> al_cons(Rem1, Free)
    end.

%% True when DAG node `cid` is a non-pinned temp whose last remaining use is the current op.
% local
xa_be_x64_st_512_dies_p(Cid, Tdag, Rem) ->
    Tag = al_car(al_at(Tdag, Cid)),
    ((not (Tag =:= inv)) andalso
        (not (Tag =:= iv)) andalso
        (not (Tag =:= acc)) andalso
        (al_at(Rem, Cid) =:= 1)).

%% Emit 256-bit AVX-512VL+DQ prep DAG nodes `i..n-1` (`vpmullq` for `mul`, `vprolq` for `ror`), or nil on exhaustion.
% local
% -spec xa_be_x64_st_512_dag(integer(), integer(), any(), any(), any(), any(), integer(), integer(), any(), any()) -> any().
xa_be_x64_st_512_dag(I, N, Tdag, Rem, Loc, InvYs, Oy, Zy, Free, Acc) ->
    case (I >= N) of
        true -> [Loc, Free, Acc];
        false ->
            Nd = al_at(Tdag, I),
            Tag = al_car(Nd),
            case (Tag =:= inv) of
                true -> xa_be_x64_st_512_dag(
                    al_wrap((I + 1)),
                    N,
                    Tdag,
                    Rem,
                    i64_vec_set(Loc, I, al_at(InvYs, al_nth(1, Nd))),
                    InvYs,
                    Oy,
                    Zy,
                    Free,
                    Acc
                );
                false -> case (Tag =:= un) of
                    true -> Op = al_nth(1, Nd),
                    A = al_nth(2, Nd),
                    Ra = al_at(Loc, A),
                    Ru = xa_be_x64_st_512_dies_p(A, Tdag, Rem),
                    case ((not al_truthy(Ru)) andalso (Free =:= nil orelse Free =:= [])) of
                        true -> nil;
                        false ->
                            D = case al_truthy(Ru) of
                                true -> Ra;
                                false -> al_car(Free)
                            end,
                            F1 = case al_truthy(Ru) of
                                true -> Free;
                                false -> al_cdr(Free)
                            end,
                            Ins = case (Op =:= 'not') of
                                true -> [113, D, Ra, Oy];
                                false -> [249, D, Zy, Ra]
                            end,
                            Dr = xa_be_x64_st_512_dec(A, D, Tdag, Rem, Loc, F1),
                            xa_be_x64_st_512_dag(
                                al_wrap((I + 1)),
                                N,
                                Tdag,
                                al_car(Dr),
                                i64_vec_set(Loc, I, D),
                                InvYs,
                                Oy,
                                Zy,
                                al_cdr(Dr),
                                al_cons(Ins, Acc)
                            )
                    end;
                    false -> case (Tag =:= sh) of
                        true -> Op_1 = al_nth(1, Nd),
                        A_1 = al_nth(2, Nd),
                        K = al_nth(3, Nd),
                        Ra_1 = al_at(Loc, A_1),
                        Ru_1 = xa_be_x64_st_512_dies_p(A_1, Tdag, Rem),
                        case ((K < 0) orelse
                            (K > 63) orelse
                            ((not al_truthy(Ru_1)) andalso (Free =:= nil orelse Free =:= []))) of
                            true -> nil;
                            false ->
                                D_1 = case al_truthy(Ru_1) of
                                    true -> Ra_1;
                                    false -> al_car(Free)
                                end,
                                F1_1 = case al_truthy(Ru_1) of
                                    true -> Free;
                                    false -> al_cdr(Free)
                                end,
                                A1 = case ((Op_1 =:= ror) andalso (K =:= 0)) of
                                    true -> case (D_1 =:= Ra_1) of
                                        true -> Acc;
                                        false -> al_cons([174, D_1, Ra_1, Ra_1], Acc)
                                    end;
                                    false -> case (Op_1 =:= ror) of
                                        true -> al_cons([265, D_1, Ra_1, al_wrap((64 - K))], Acc);
                                        false -> case (Op_1 =:= shr) of
                                            true -> al_cons([253, D_1, Ra_1, K], Acc);
                                            false -> al_cons([254, D_1, Ra_1, K], Acc)
                                        end
                                    end
                                end,
                                Dr_1 = xa_be_x64_st_512_dec(A_1, D_1, Tdag, Rem, Loc, F1_1),
                                xa_be_x64_st_512_dag(
                                    al_wrap((I + 1)),
                                    N,
                                    Tdag,
                                    al_car(Dr_1),
                                    i64_vec_set(Loc, I, D_1),
                                    InvYs,
                                    Oy,
                                    Zy,
                                    al_cdr(Dr_1),
                                    A1
                                )
                        end;
                        false -> case (Tag =:= bin) of
                            true -> Op_2 = al_nth(1, Nd),
                            A_2 = al_nth(2, Nd),
                            B = al_nth(3, Nd),
                            Ra_2 = al_at(Loc, A_2),
                            Rb = al_at(Loc, B),
                            RaOk = xa_be_x64_st_512_dies_p(A_2, Tdag, Rem),
                            RbOk = case (not al_truthy(RaOk)) of true -> xa_be_x64_st_512_dies_p(B, Tdag, Rem); false -> nil end,
                            Ru_2 = case RaOk of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> RbOk end,
                            case ((not al_truthy(Ru_2)) andalso (Free =:= nil orelse Free =:= [])) of
                                true -> nil;
                                false ->
                                    D_2 = case al_truthy(RaOk) of
                                        true -> Ra_2;
                                        false -> case al_truthy(RbOk) of
                                            true -> Rb;
                                            false -> al_car(Free)
                                        end
                                    end,
                                    F1_2 = case al_truthy(Ru_2) of
                                        true -> Free;
                                        false -> al_cdr(Free)
                                    end,
                                    A1_1 = al_cons(xa_be_x64_st_512_bin(Op_2, D_2, Ra_2, Rb), Acc),
                                    D1 = xa_be_x64_st_512_dec(A_2, D_2, Tdag, Rem, Loc, F1_2),
                                    D2 = xa_be_x64_st_512_dec(B, D_2, Tdag, al_car(D1), Loc, al_cdr(D1)),
                                    xa_be_x64_st_512_dag(
                                        al_wrap((I + 1)),
                                        N,
                                        Tdag,
                                        al_car(D2),
                                        i64_vec_set(Loc, I, D_2),
                                        InvYs,
                                        Oy,
                                        Zy,
                                        al_cdr(D2),
                                        A1_1
                                    )
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Emit 256-bit AVX-512VL+DQ fold ops `fops` updating 4-lane accumulator `ymm-v` from `res-y`, onto reversed `acc`.
% local
% -spec xa_be_x64_st_512_fops(any(), integer(), integer(), integer(), integer(), any(), any()) -> any().
xa_be_x64_st_512_fops(Fops, YmmV, ResY, Oy, Zy, Fm, Acc) ->
    case (Fops =:= nil orelse Fops =:= []) of
        true -> Acc;
        false ->
            F = al_car(Fops),
            Op = al_nth(0, F),
            Arg = al_nth(1, F),
            A1 = case (Op =:= 'not') of
                true -> al_cons([113, YmmV, YmmV, Oy], Acc);
                false -> case (Op =:= neg) of
                    true -> al_cons([249, YmmV, Zy, YmmV], Acc);
                    false -> case (Op =:= shl) of
                        true -> al_cons([254, YmmV, YmmV, Arg], Acc);
                        false -> case (Op =:= shr) of
                            true -> al_cons([253, YmmV, YmmV, Arg], Acc);
                            false -> case (Op =:= ror) of
                                true -> case (Arg =:= 0) of
                                    true -> Acc;
                                    false -> al_cons([265, YmmV, YmmV, al_wrap((64 - Arg))], Acc)
                                end;
                                false -> case (Arg =:= k) of
                                    true -> al_cons(xa_be_x64_st_512_bin(Op, YmmV, YmmV, ResY), Acc);
                                    false -> al_cons(xa_be_x64_st_512_bin(Op, YmmV, YmmV, maps:get(Arg, Fm, nil)), Acc)
                                end
                            end
                        end
                    end
                end
            end,
            xa_be_x64_st_512_fops(al_cdr(Fops), YmmV, ResY, Oy, Zy, Fm, A1)
    end.

%% Assign sequential YMM registers starting at `y` to `ex` invariants, returning `(list fm-map emit-acc next-y)`.
% local
% -spec xa_be_x64_st_512_bcast_ex(any(), integer(), any(), any(), any()) -> any().
xa_be_x64_st_512_bcast_ex(Ex, Y, Tmp, Fm, Acc) ->
    case (Ex =:= nil orelse Ex =:= []) of
        true -> [Fm, Acc, Y];
        false ->
            Ic = al_car(Ex),
            A1 = case (al_car(Ic) =:= reg) of
                true -> [[256, Y, Y] | al_cons([259, Y, al_cdr(Ic)], Acc)];
                false -> [[256, Y, Y] | [[259, Y, Tmp] | al_cons([4, Tmp, al_cdr(Ic)], Acc)]]
            end,
            xa_be_x64_st_512_bcast_ex(al_cdr(Ex), al_wrap((Y + 1)), Tmp, al_put(Fm, Ic, Y), A1)
    end.

%% Emit `ns` 32-byte stripes of pure 256-bit AVX-512VL+DQ prep + fold onto reversed `acc`.
% local
% -spec xa_be_x64_st_512_stripes(any(), any(), any(), integer(), any(), integer(), integer(), integer(), integer(), any(), any(), any()) -> any().
xa_be_x64_st_512_stripes(Base, UIdx, Disp, Ns, DagRev, YmmV, ResY, Oy, Zy, Fm, Fops, Acc) ->
    A0 = xa_append_fast(DagRev, al_cons([210, 0, Base, UIdx, Disp, 0, 3], Acc)),
    A1 = xa_be_x64_st_512_fops(Fops, YmmV, ResY, Oy, Zy, Fm, A0),
    case (Ns =< 1) of
        true -> A1;
        false ->
            xa_be_x64_st_512_stripes(
                Base,
                UIdx,
                (Disp + 32),
                al_wrap((Ns - 1)),
                DagRev,
                YmmV,
                ResY,
                Oy,
                Zy,
                Fm,
                Fops,
                A1
            )
    end.

%% Wrap an AVX2 Mode-5H result `pp` with an outer `rt_has_avx512vl_dq`-guarded pure 256-bit EVEX 4-lane stripe arm
%% using `op 264` (`vpmullq`) and `op 265` (`vprolq`), keeping `pp` intact as the AVX2/scalar fallback.
xa_be_x64_st_try_avx512(Lh, St, ExitLive, Pp, GTmp, UIdx, Tdag, Invs, Rtid, U1, NeedOy0, NeedZy0, Fops) ->
    Sf = xa_be_x64_st_512_scan_fops(Fops, nil, NeedOy0, NeedZy0),
    case ((Sf =:= nil orelse Sf =:= []) orelse (Pp =:= nil orelse Pp =:= [])) of
        true -> Pp;
        false ->
            Ex = al_nth(0, Sf),
            NeedOy = al_nth(1, Sf),
            NeedZy = al_nth(2, Sf),
            Kind = al_nth(0, St),
            Cnt = al_nth(1, St),
            Lim = al_nth(2, St),
            IdxR = al_nth(3, St),
            CopyR = al_nth(4, St),
            Step = al_nth(5, St),
            Tgd = al_nth(6, St),
            Ns = al_nth(7, St),
            Base = al_nth(8, St),
            Disp = al_nth(9, St),
            Vs = al_nth(10, St),
            LimR = case (Kind =:= 'jl-r') of
                true -> Lim;
                false -> case (Kind =:= 'jl-m') of
                    true -> al_cdr(Lim);
                    false -> -1
                end
            end,
            Ninv = xa_list_len(Invs),
            Nex = xa_list_len(Ex),
            YEx = al_wrap((2 + Ninv)),
            YOy = al_wrap((YEx + Nex)),
            Oy = case al_truthy(NeedOy) of
                true -> YOy;
                false -> -1
            end,
            YZy = case al_truthy(NeedOy) of
                true -> al_wrap((YOy + 1));
                false -> YOy
            end,
            Zy = case al_truthy(NeedZy) of
                true -> YZy;
                false -> -1
            end,
            YmmV = case al_truthy(NeedZy) of
                true -> al_wrap((YZy + 1));
                false -> YZy
            end,
            case ((YmmV > 13) orelse
                (not al_truthy(xa_be_x64_i32_fits((Disp + al_wrap((32 * al_wrap((Ns - 1))))))))) of
                true -> Pp;
                false ->
                    InvYs = xa_air_list_to_vec(xa_be_x64_st_512_seq(2, Ninv, nil)),
                    Fys = al_cdr(xa_be_x64_avx_free_list(al_wrap((YmmV + 1)), nil)),
                    Loc0 = i64_vec_set(al_vec(lists:duplicate(al_len(Tdag), -1)), 0, 0),
                    Dr = xa_be_x64_st_512_dag(1, al_len(Tdag), Tdag, U1, Loc0, InvYs, Oy, Zy, Fys, nil),
                    case (Dr =:= nil orelse Dr =:= []) of
                        true -> Pp;
                        false ->
                            ResY = al_at(al_nth(0, Dr), Rtid),
                            DagRev = al_nth(2, Dr),
                            Al = xa_be_x64_avx_alloc_lbls(3, al_cdr(Pp), nil),
                            Ls = al_car(Al),
                            Cm1 = al_cdr(Al),
                            L512 = al_nth(0, Ls),
                            LAvx2 = al_nth(1, Ls),
                            LDone = al_nth(2, Ls),
                            A0 = [[0, Lh]],
                            A1 = case (Kind =:= 'jl-m') of
                                true -> [[5, "o", LAvx2] | [[11, GTmp, Step] | [[5, "ge", LAvx2] | [[22, Cnt, GTmp] | al_cons([2, GTmp, 5, al_car(Lim)], A0)]]]];
                                false -> case (Kind =:= 'jl-r') of
                                    true -> [[5, "o", LAvx2] | [[11, GTmp, Step] | [[1, GTmp, Lim] | [[5, "ge", LAvx2] | al_cons([22, Cnt, Lim], A0)]]]];
                                    false -> [[5, "ge", LAvx2] | al_cons([10, Cnt, Lim], A0)]
                                end
                            end,
                            A2 = [[5, "l", LAvx2] | [[10, GTmp, al_wrap((4 * Step))] | [[5, "o", LAvx2] | [[24, GTmp, Cnt] | al_cons(case (Kind =:= 'jl-m') of
    true -> [2, GTmp, 5, al_car(Lim)];
    false -> case (Kind =:= 'jl-r') of
        true -> [1, GTmp, Lim];
        false -> [4, GTmp, Lim]
    end
end, A1)]]]],
                            P0 = [[5, "e", LAvx2] | [[28, GTmp, GTmp] | al_cons([16, GTmp, "rt_has_avx512vl_dq"], A2)]],
                            P1 = xa_be_x64_avx_emit_consts(Invs, 0, InvYs, #{}, UIdx, P0),
                            Exr = xa_be_x64_st_512_bcast_ex(Ex, YEx, UIdx, #{}, P1),
                            Fm = al_nth(0, Exr),
                            P2 = xa_be_x64_avx_emit_v256_masks(
                                al_vec([nil, nil, Oy, Zy, nil, nil, nil, nil, nil, nil]),
                                al_nth(1, Exr)
                            ),
                            P3 = [[257, YmmV, YmmV, 0, 1] | [[252, 0, 0, 1] | [[259, 1, al_nth(3, Vs)] | [[259, 0, al_nth(2, Vs)] | [[252, YmmV, YmmV, 0] | [[259, 0, al_nth(1, Vs)] | al_cons([259, YmmV, al_nth(0, Vs)], P2)]]]]]],
                            P4 = case (Kind =:= 'jl-m') of
                                true -> al_cons([2, LimR, 5, al_car(Lim)], P3);
                                false -> P3
                            end,
                            P5 = case al_truthy(Tgd) of
                                true -> [[36, UIdx, 3] | al_cons([1, UIdx, Cnt], P4)];
                                false -> al_cons([1, UIdx, Cnt], P4)
                            end,
                            B0 = [[0, L512] | al_cons([191], P5)],
                            B1 = xa_be_x64_st_512_stripes(Base, UIdx, Disp, Ns, DagRev, YmmV, ResY, Oy, Zy, Fm, Fops, B0),
                            B2 = [[5, "l", L512] | [case (Kind =:= 'jl-i') of
    true -> [10, Cnt, Lim];
    false -> [22, Cnt, LimR]
end | [[11, Cnt, Step] | al_cons([11, UIdx, al_wrap((32 * Ns))], B1)]]],
                            E0 = [[260, al_nth(3, Vs), 1] | [[255, 1, 0, 238] | [[260, al_nth(2, Vs), 0] | [[260, al_nth(1, Vs), 1] | [[255, 1, YmmV, 238] | [[260, al_nth(0, Vs), YmmV] | al_cons([258, 0, YmmV, 1], B2)]]]]]],
                            E1 = al_cons([105], E0),
                            E2 = case ((CopyR >= 0) andalso (not ((ExitLive band al_wrap((1 bsl (CopyR band 63)))) =:= 0))) of
                                true -> al_cons([1, CopyR, Cnt], E1);
                                false -> E1
                            end,
                            E3 = case ((IdxR >= 0) andalso (not ((ExitLive band al_wrap((1 bsl (IdxR band 63)))) =:= 0))) of
                                true -> [[36, IdxR, 3] | al_cons([1, IdxR, Cnt], E2)];
                                false -> E2
                            end,
                            Fb = al_cons([0, LAvx2], xa_append_fast(al_cdr(al_car(Pp)), [[0, LDone]])),
                            al_cons(xa_rev_prepend(al_cons([7, LDone], E3), Fb), Cm1)
                    end
            end
    end.

%% Build sequential integer list `[start, start + cnt)` in forward order.
% local
% -spec xa_be_x64_st_512_seq(integer(), integer(), any()) -> any().
xa_be_x64_st_512_seq(Start, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> lists:reverse(Acc);
        false -> xa_be_x64_st_512_seq(al_wrap((Start + 1)), al_wrap((Cnt - 1)), al_cons(Start, Acc))
    end.

%% Match 3-instruction 64-bit bit-test `(l.shr M idx) + (l.and _ 1) + (l.eq/ne _ 0)` or
%% `(l.shl 1 idx) + (l.and M _) + (l.eq/ne _ 0)` into `(list cc mask-op idx-op)` for `bt r64, r64`, or nil.
xa_be_x64_bt_test_info(Prev2, Prev1, LastIns, UseCntM, LocMap, Vmap, Fr) ->
    Lop = al_str(xa_air_inst_op(LastIns)),
    P1op = al_str(xa_air_inst_op(Prev1)),
    P2op = al_str(xa_air_inst_op(Prev2)),
    case (not (((Lop =:= "l.eq") orelse (Lop =:= "l.ne")) andalso
        (P1op =:= "l.and") andalso
        ((P2op =:= "l.shr") orelse (P2op =:= "l.shl")) andalso
        (not (Fr =:= nil orelse Fr =:= [])))) of
        true -> nil;
        false ->
            La = xa_air_inst_args(LastIns),
            Tname = case ((xa_air_v_op_tag(al_nth(0, La)) =:= var) andalso (al_nth(1, La) =:= ['imm-i', 0])) of
                true -> xa_air_v_op_arg1(al_nth(0, La));
                false -> case ((xa_air_v_op_tag(al_nth(1, La)) =:= var) andalso (al_nth(0, La) =:= ['imm-i', 0])) of
                    true -> xa_air_v_op_arg1(al_nth(1, La));
                    false -> nil
                end
            end,
            P1d = xa_air_inst_dsts(Prev1),
            P2d = xa_air_inst_dsts(Prev2),
            case ((Tname =:= nil orelse Tname =:= []) orelse
                (not (xa_be_x64_use_cnt(UseCntM, Tname) =:= 1)) orelse
                (not ((is_list(P1d) andalso P1d =/= []) andalso
                    al_null(al_cdr(P1d)) andalso
                    (xa_air_v_dst_name(al_car(P1d)) =:= Tname) andalso
                    al_truthy(xa_be_x64_w64_p(al_str(xa_air_v_param_type(al_car(P1d))))))) orelse
                (not ((is_list(P2d) andalso P2d =/= []) andalso
                    al_null(al_cdr(P2d)) andalso
                    al_truthy(xa_be_x64_w64_p(al_str(xa_air_v_param_type(al_car(P2d)))))))) of
                true -> nil;
                false ->
                    Sn = xa_air_v_dst_name(al_car(P2d)),
                    P1a = xa_air_inst_args(Prev1),
                    P2a = xa_air_inst_args(Prev2),
                    Mi = case (not (xa_be_x64_use_cnt(UseCntM, Sn) =:= 1)) of
                        true -> nil;
                        false -> case ((P2op =:= "l.shr") andalso
                            (((xa_air_v_op_tag(al_nth(0, P1a)) =:= var) andalso
                                    (xa_air_v_op_arg1(al_nth(0, P1a)) =:= Sn) andalso
                                    (al_nth(1, P1a) =:= ['imm-i', 1])) orelse
                                ((xa_air_v_op_tag(al_nth(1, P1a)) =:= var) andalso
                                    (xa_air_v_op_arg1(al_nth(1, P1a)) =:= Sn) andalso
                                    (al_nth(0, P1a) =:= ['imm-i', 1])))) of
                            true -> al_cons(al_nth(0, P2a), al_nth(1, P2a));
                            false -> case ((P2op =:= "l.shl") andalso
                                (al_nth(0, P2a) =:= ['imm-i', 1]) andalso
                                (xa_air_v_op_tag(al_nth(0, P1a)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(0, P1a)) =:= Sn)) of
                                true -> al_cons(al_nth(1, P1a), al_nth(1, P2a));
                                false -> case ((P2op =:= "l.shl") andalso
                                    (al_nth(0, P2a) =:= ['imm-i', 1]) andalso
                                    (xa_air_v_op_tag(al_nth(1, P1a)) =:= var) andalso
                                    (xa_air_v_op_arg1(al_nth(1, P1a)) =:= Sn)) of
                                    true -> al_cons(al_nth(0, P1a), al_nth(1, P2a));
                                    false -> nil
                                end
                            end
                        end
                    end,
                    case ((Mi =:= nil orelse Mi =:= []) orelse (not (xa_air_v_op_tag(al_cdr(Mi)) =:= var))) of
                        true -> nil;
                        false ->
                            Mop = al_car(Mi),
                            Iop = al_cdr(Mi),
                            Mg = case (xa_air_v_op_tag(Mop) =:= var) of
                                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Mop), LocMap, Vmap, Fr));
                                false -> -1
                            end,
                            Ig = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Iop), LocMap, Vmap, Fr)),
                            Mok = ((Mg >= 0) andalso (not (Mg =:= 4)) andalso (not (Mg =:= 5)) andalso (not (Mg =:= 11))),
                            Iok = ((Ig >= 0) andalso (not (Ig =:= 4)) andalso (not (Ig =:= 5)) andalso (not (Ig =:= 11))),
                            case (al_truthy(Mok) orelse al_truthy(Iok)) of
                                true ->
                                    [
                                        case (Lop =:= "l.eq") of
                                            true -> "ae";
                                            false -> "b"
                                        end,
                                        Mop,
                                        Iop,
                                        case al_truthy(Mok) of
                                            true -> Mg;
                                            false -> -1
                                        end,
                                        case al_truthy(Iok) of
                                            true -> Ig;
                                            false -> -1
                                        end
                                    ];
                                false -> nil
                            end
                    end
            end
    end.

%% Scan final x86-64 IR for dead callee-saved `push`/`pop` pairs in call-free, `rsp`/`rbp`-free compact leaves.
%% Returns `(cons push-mask used-body-mask)` or nil when the function has calls, frame setup, or `rsp` references.
% local
xa_be_x64_dead_pp_scan(Xs, Pmask, Umask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Pmask, Umask);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 9) orelse (Op =:= 59) orelse (Op =:= 20) orelse (Op =:= 53) orelse (Op =:= 60)) of
                true -> nil;
                false -> case ((Op =:= 18) andalso (al_nth(1, Ins) =:= 5)) of
                    true -> nil;
                    false -> case ((Op =:= 18) orelse (Op =:= 19)) of
                        true -> R = al_nth(1, Ins),
                        case ((R =:= 3) orelse ((R >= 12) andalso (R =< 15))) of
                            true ->
                                xa_be_x64_dead_pp_scan(
                                    al_cdr(Xs),
                                    case (Op =:= 18) of
                                        true -> (Pmask bor al_wrap((1 bsl (R band 63))));
                                        false -> Pmask
                                    end,
                                    Umask
                                );
                            false -> nil
                        end;
                        false -> Rm = xa_be_x64_dead_pp_regs(Ins),
                        case ((Rm < 0) orelse (not ((Rm band 16) =:= 0))) of
                            true -> nil;
                            false -> xa_be_x64_dead_pp_scan(al_cdr(Xs), Pmask, (Umask bor Rm))
                        end
                    end
                end
            end
    end.

%% Conservative bitmask of all GPRs (0..15) touched by non-push/pop instruction `ins` (`-1` if unsafe/unknown).
%% Delegates to audited `xa-be-x64-lv-straight-rw-mask` plus pure control-flow, XMM-only, and CL-shift opcodes.
% local
xa_be_x64_dead_pp_regs(Ins) ->
    Op = al_car(Ins),
    Sm = xa_be_x64_lv_straight_rw_mask(Ins),
    case (Sm >= 0) of
        true -> Sm;
        false ->
            case Op of
                AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 21; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 75; AlCase_1 =:= 105; AlCase_1 =:= 186; AlCase_1 =:= 191; AlCase_1 =:= 267 -> 0;
                17 -> case (al_pairp(al_cdr(al_cdr(Ins))) andalso is_number(al_nth(2, Ins))) of
                    true -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
                    false -> -1
                end;
                AlCase_2 when AlCase_2 =:= 57; AlCase_2 =:= 58; AlCase_2 =:= 67 -> case (al_pairp(al_cdr(Ins)) andalso is_number(al_nth(1, Ins))) of
                    true -> (2 bor al_wrap((1 bsl (al_nth(1, Ins) band 63))));
                    false -> -1
                end;
                AlCase_3 when AlCase_3 =:= 82; AlCase_3 =:= 83; AlCase_3 =:= 85; AlCase_3 =:= 86; AlCase_3 =:= 87; AlCase_3 =:= 88; AlCase_3 =:= 89; AlCase_3 =:= 90; AlCase_3 =:= 91; AlCase_3 =:= 94; AlCase_3 =:= 99; AlCase_3 =:= 100; AlCase_3 =:= 101; AlCase_3 =:= 102; AlCase_3 =:= 108; AlCase_3 =:= 109; AlCase_3 =:= 110; AlCase_3 =:= 112; AlCase_3 =:= 113; AlCase_3 =:= 116; AlCase_3 =:= 117; AlCase_3 =:= 118; AlCase_3 =:= 119; AlCase_3 =:= 123; AlCase_3 =:= 124; AlCase_3 =:= 125; AlCase_3 =:= 129; AlCase_3 =:= 130; AlCase_3 =:= 131; AlCase_3 =:= 133; AlCase_3 =:= 152; AlCase_3 =:= 153; AlCase_3 =:= 154; AlCase_3 =:= 155; AlCase_3 =:= 156; AlCase_3 =:= 157; AlCase_3 =:= 161; AlCase_3 =:= 162; AlCase_3 =:= 164; AlCase_3 =:= 165; AlCase_3 =:= 166; AlCase_3 =:= 167; AlCase_3 =:= 168; AlCase_3 =:= 169; AlCase_3 =:= 170; AlCase_3 =:= 172; AlCase_3 =:= 173; AlCase_3 =:= 174; AlCase_3 =:= 175; AlCase_3 =:= 176; AlCase_3 =:= 179; AlCase_3 =:= 180; AlCase_3 =:= 181; AlCase_3 =:= 184; AlCase_3 =:= 185; AlCase_3 =:= 192; AlCase_3 =:= 193; AlCase_3 =:= 194; AlCase_3 =:= 195; AlCase_3 =:= 198; AlCase_3 =:= 199; AlCase_3 =:= 200; AlCase_3 =:= 201; AlCase_3 =:= 202; AlCase_3 =:= 203; AlCase_3 =:= 204; AlCase_3 =:= 205; AlCase_3 =:= 206; AlCase_3 =:= 212; AlCase_3 =:= 213; AlCase_3 =:= 214; AlCase_3 =:= 215; AlCase_3 =:= 216; AlCase_3 =:= 249; AlCase_3 =:= 250; AlCase_3 =:= 251; AlCase_3 =:= 252; AlCase_3 =:= 253; AlCase_3 =:= 254; AlCase_3 =:= 255; AlCase_3 =:= 256; AlCase_3 =:= 257; AlCase_3 =:= 258; AlCase_3 =:= 264; AlCase_3 =:= 265 -> 0;
                _ -> -1
            end
    end.

%% Filter out `(18 r)` and `(19 r)` instructions whose register bit is set in `dead-mask`.
% local
xa_be_x64_dead_pp_drop(Xs, DeadMask, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 18) orelse (Op =:= 19)) andalso
                (not ((DeadMask band al_wrap((1 bsl (al_nth(1, Ins) band 63)))) =:= 0))) of
                true -> xa_be_x64_dead_pp_drop(al_cdr(Xs), DeadMask, Acc);
                false -> xa_be_x64_dead_pp_drop(al_cdr(Xs), DeadMask, al_cons(Ins, Acc))
            end
    end.

%% Scan IR recording positions of all local labels `(0 L)` and collecting targets of compact conditional backward jumps (`<= 32` insts).
% local
% -spec xa_be_x64_bk_tgt_scan(any(), integer(), any(), any()) -> any().
xa_be_x64_bk_tgt_scan(Xs, Pos, Lpos, BkM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> BkM;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> xa_be_x64_bk_tgt_scan(al_cdr(Xs), al_wrap((Pos + 1)), al_put(Lpos, al_nth(1, Ins), Pos), BkM);
                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                    true -> Tgt = al_nth(2, Ins),
                    Tp = case maps:is_key(Tgt, Lpos) of
                        true -> maps:get(Tgt, Lpos, nil);
                        false -> -1
                    end,
                    xa_be_x64_bk_tgt_scan(
                        al_cdr(Xs),
                        al_wrap((Pos + 1)),
                        Lpos,
                        case ((Tp >= 0) andalso (al_wrap((Pos - Tp)) =< 32)) of
                            true -> al_put(BkM, Tgt, true);
                            false -> BkM
                        end
                    );
                    false -> xa_be_x64_bk_tgt_scan(al_cdr(Xs), al_wrap((Pos + 1)), Lpos, BkM)
                end
            end
    end.

%% Collect single-mov trampoline stubs `(0 L_stub) (1 d s) (7|8 L_join)` preceded by a non-fallthrough terminator
%% (`7|8|21`, never `75` `pause` which falls through) and not self-looping (`L_stub != L_join`).
% local
xa_be_x64_tm_scan(Xs, PrevTerm, M) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs)) orelse al_null(al_cdr(al_cdr(Xs)))) of
        true -> M;
        false -> case (al_truthy(PrevTerm) andalso
            (al_car(al_nth(0, Xs)) =:= 0) andalso
            is_number(al_nth(1, al_nth(0, Xs))) andalso
            (al_car(al_nth(1, Xs)) =:= 1) andalso
            ((al_car(al_nth(2, Xs)) =:= 7) orelse (al_car(al_nth(2, Xs)) =:= 8)) andalso
            is_number(al_nth(1, al_nth(2, Xs))) andalso
            (not (al_nth(1, al_nth(0, Xs)) =:= al_nth(1, al_nth(2, Xs)))) andalso
            (not maps:is_key(al_nth(1, al_nth(2, Xs)), M))) of
            true -> xa_be_x64_tm_scan(
                al_cdr(al_cdr(al_cdr(Xs))),
                true,
                al_put(M, al_nth(1, al_nth(2, Xs)), [al_nth(1, al_nth(0, Xs)), al_nth(1, al_nth(1, Xs)), al_nth(2, al_nth(1, Xs))])
            );
            false -> Op = al_car(al_car(Xs)),
            xa_be_x64_tm_scan(al_cdr(Xs), ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 21)), M)
        end
    end.

%% Find all `(L_stub -> t)` entries in `tm-m` whose target `L_join` is immediately preceded by identical `(1 d s)`,
%% and hoist `(0 L_stub)` right before that `(1 d s)` while dropping the dead stub `(0 L_stub) (1 d s) (7|8 L_join)`.
% local
xa_be_x64_tm_find_hits(Xs, TmM, Hits) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Hits;
        false -> case ((al_car(al_nth(0, Xs)) =:= 1) andalso
            (al_car(al_nth(1, Xs)) =:= 0) andalso
            maps:is_key(al_nth(1, al_nth(1, Xs)), TmM)) of
            true -> E = maps:get(al_nth(1, al_nth(1, Xs)), TmM, nil),
            case ((al_nth(1, al_nth(0, Xs)) =:= al_nth(1, E)) andalso
                (al_nth(2, al_nth(0, Xs)) =:= al_nth(2, E))) of
                true -> xa_be_x64_tm_find_hits(al_cdr(Xs), TmM, al_put(Hits, al_nth(1, al_nth(1, Xs)), al_nth(0, E)));
                false -> xa_be_x64_tm_find_hits(al_cdr(Xs), TmM, Hits)
            end;
            false -> xa_be_x64_tm_find_hits(al_cdr(Xs), TmM, Hits)
        end
    end.

%% Rewrite IR applying `hits` (`{L_join -> L_stub}`): hoist `(0 L_stub)` before `(1 d s) (0 L_join)` and drop the stub.
% local
xa_be_x64_tm_apply(Xs, Hits, DropM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((al_car(al_car(Xs)) =:= 0) andalso
            maps:is_key(al_nth(1, al_car(Xs)), DropM) andalso
            al_pairp(al_cdr(Xs)) andalso
            al_pairp(al_cdr(al_cdr(Xs)))) of
            true -> xa_be_x64_tm_apply(al_cdr(al_cdr(al_cdr(Xs))), Hits, DropM, Acc);
            false -> case ((al_car(al_car(Xs)) =:= 1) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_car(al_cdr(Xs))) =:= 0) andalso
                maps:is_key(al_nth(1, al_car(al_cdr(Xs))), Hits)) of
                true -> xa_be_x64_tm_apply(
                    al_cdr(Xs),
                    Hits,
                    DropM,
                    [al_car(Xs) | al_cons([0, maps:get(al_nth(1, al_car(al_cdr(Xs))), Hits, nil)], Acc)]
                );
                false -> xa_be_x64_tm_apply(al_cdr(Xs), Hits, DropM, al_cons(al_car(Xs), Acc))
            end
        end
    end.

%% Invert `{L_join -> L_stub}` into `{L_stub -> t}` set for stub dropping.
% local
xa_be_x64_tm_drop_set(Ks, Hits, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xa_be_x64_tm_drop_set(al_cdr(Ks), Hits, al_put(M, maps:get(al_car(Ks), Hits, nil), true))
    end.

%% Tail-merge single-copy trampolines `(0 L_stub) (1 d s) (7 L_join)` into identical `(1 d s) (0 L_join)` fallthroughs.
xa_be_x64_tail_merge_mov_tramp(Ir) ->
    TmM = xa_be_x64_tm_scan(Ir, nil, #{}),
    case (al_len(TmM) =:= 0) of
        true -> Ir;
        false ->
            Hits = xa_be_x64_tm_find_hits(Ir, TmM, #{}),
            case (al_len(Hits) =:= 0) of
                true -> Ir;
                false -> xa_be_x64_tm_apply(Ir, Hits, xa_be_x64_tm_drop_set(maps:keys(Hits), Hits, #{}), nil)
            end
    end.

%% Insert `(51)` (`align16`) right before any unaligned compact backward-jump target label in `bk-m`.
% local
xa_be_x64_align_bk_loop(Xs, BkM, PrevAl, Acc, Chg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            IsAl = ((Op =:= 50) orelse (Op =:= 51) orelse (Op =:= 191) orelse (Op =:= 267)),
            case ((Op =:= 0) andalso (not al_truthy(PrevAl)) andalso maps:is_key(al_nth(1, Ins), BkM)) of
                true -> xa_be_x64_align_bk_loop(al_cdr(Xs), BkM, true, [Ins | al_cons([51], Acc)], true);
                false -> xa_be_x64_align_bk_loop(al_cdr(Xs), BkM, IsAl, al_cons(Ins, Acc), Chg)
            end
    end.

%% Extract a compact loop-latch body (`<= 6` non-call insts ending in `(5|6 cc L1) (7|8 L2)`) from `xs`, skipping
%% intermediate local labels `(0 L)` (never copied into duplicated sites), or nil.
% local
% -spec xa_be_x64_tdl_body(any(), integer(), any()) -> any().
xa_be_x64_tdl_body(Xs, Cnt, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Cnt > 6)) of
        true -> nil;
        false -> Ins = al_car(Xs),
        Op = al_car(Ins),
        case ((Op =:= 0) andalso is_number(al_nth(1, Ins))) of
            true -> xa_be_x64_tdl_body(al_cdr(Xs), Cnt, Acc);
            false -> case ((Op =:= 0) orelse
                (Op =:= 20) orelse
                (Op =:= 50) orelse
                (Op =:= 51) orelse
                (Op =:= 191) orelse
                (Op =:= 267) orelse
                (Op =:= 75) orelse
                (Op =:= 21)) of
                true -> nil;
                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                    true -> case (al_pairp(al_cdr(Xs)) andalso
                        ((al_car(al_car(al_cdr(Xs))) =:= 7) orelse (al_car(al_car(al_cdr(Xs))) =:= 8))) of
                        true -> lists:reverse([al_car(al_cdr(Xs)) | al_cons(Ins, Acc)]);
                        false -> nil
                    end;
                    false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                        true -> nil;
                        false -> xa_be_x64_tdl_body(al_cdr(Xs), al_wrap((Cnt + 1)), al_cons(Ins, Acc))
                    end
                end
            end
        end
    end.

%% Collect map `{L_latch -> body-list}` for compact loop latches whose backedge targets an earlier label in `lpos`.
% local
% -spec xa_be_x64_tdl_scan(any(), integer(), any(), any()) -> any().
xa_be_x64_tdl_scan(Xs, Pos, Lpos, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 0) andalso is_number(al_nth(1, Ins))) of
                true ->
                    Lbl = al_nth(1, Ins),
                    Lpos1 = al_put(Lpos, Lbl, Pos),
                    Bd = xa_be_x64_tdl_body(al_cdr(Xs), 0, nil),
                    Ok = case (not (Bd =:= nil orelse Bd =:= [])) of
                        true ->
                            begin
                                Rev = lists:reverse(Bd),
                                Jcc = al_car(al_cdr(Rev)),
                                Tgt = al_nth(2, Jcc),
                                (maps:is_key(Tgt, Lpos1) andalso (maps:get(Tgt, Lpos1, nil) =< Pos))
                            end;
                        false -> nil
                    end,
                    xa_be_x64_tdl_scan(
                        al_cdr(Xs),
                        al_wrap((Pos + 1)),
                        Lpos1,
                        case al_truthy(Ok) of
                            true -> al_put(M, Lbl, Bd);
                            false -> M
                        end
                    );
                false -> xa_be_x64_tdl_scan(al_cdr(Xs), al_wrap((Pos + 1)), Lpos, M)
            end
    end.

%% Count unconditional jumps `(7|8 L)` targeting each latch in `tdl-m`.
% local
xa_be_x64_tdl_jcnt(Xs, TdlM, Cm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cm;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 7) orelse (Op =:= 8)) andalso maps:is_key(al_nth(1, Ins), TdlM)) of
                true ->
                    L = al_nth(1, Ins),
                    xa_be_x64_tdl_jcnt(
                        al_cdr(Xs),
                        TdlM,
                        al_put(Cm, L, al_wrap((case maps:is_key(L, Cm) of
                            true -> maps:get(L, Cm, nil);
                            false -> 0
                        end + 1)))
                    );
                false -> xa_be_x64_tdl_jcnt(al_cdr(Xs), TdlM, Cm)
            end
    end.

%% Replace `(7|8 L)` with the compact latch body whenever `L` has `<= 4` unconditional jump sites.
% local
xa_be_x64_tdl_apply(Xs, TdlM, Cm, Acc, Chg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 7) orelse (Op =:= 8)) andalso
                maps:is_key(al_nth(1, Ins), TdlM) andalso
                (maps:get(al_nth(1, Ins), Cm, nil) =< 4)) of
                true ->
                    xa_be_x64_tdl_apply(
                        al_cdr(Xs),
                        TdlM,
                        Cm,
                        xa_rev_prepend(maps:get(al_nth(1, Ins), TdlM, nil), Acc),
                        true
                    );
                false -> xa_be_x64_tdl_apply(al_cdr(Xs), TdlM, Cm, al_cons(Ins, Acc), Chg)
            end
    end.

%% Tail-duplicate compact loop latches (`<= 6` insts) into unconditional `jmp L_latch` sites (`<= 4` copies per latch).
% local
xa_be_x64_tail_dup_latch(Ir) ->
    TdlM = xa_be_x64_tdl_scan(Ir, 0, #{}, #{}),
    case (al_len(TdlM) =:= 0) of
        true -> Ir;
        false ->
            Cm = xa_be_x64_tdl_jcnt(Ir, TdlM, #{}),
            Out = xa_be_x64_tdl_apply(Ir, TdlM, Cm, nil, nil),
            case (Out =:= nil orelse Out =:= []) of
                true -> Ir;
                false -> Out
            end
    end.

%% Align compact conditional backward-jump loop headers (`<= 32` insts) to 16B and tail-dup compact latches in noguard leaves.
xa_be_x64_align_backedge_loops(Ir0) ->
    Ir = xa_be_x64_tail_dup_latch(Ir0),
    BkM = xa_be_x64_bk_tgt_scan(Ir, 0, #{}, #{}),
    case (al_len(BkM) =:= 0) of
        true -> Ir;
        false ->
            Out = xa_be_x64_align_bk_loop(Ir, BkM, true, nil, nil),
            case (Out =:= nil orelse Out =:= []) of
                true -> Ir;
                false -> Out
            end
    end.

%% True when no block in `blks[i..n)` is a `loop-header`, `handler`, or ends in `switch`.
% local
% -spec xa_be_x64_dag_ok_p(any(), integer(), integer()) -> any().
xa_be_x64_dag_ok_p(Blks, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            At = xa_air_blk_attrs(B),
            Tm = xa_air_blk_term(B),
            case (al_truthy(xa_air_v_has_attr_p(At, "loop-header")) orelse
                al_truthy(xa_air_v_has_attr_p(At, "handler")) orelse
                ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "switch"))) of
                true -> nil;
                false -> xa_be_x64_dag_ok_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% Push immediate CFG successor block IDs of `targs` onto BFS queue `q` with distance `d1`.
% local
% -spec xa_be_x64_bfs_push(any(), any(), integer(), any(), any()) -> any().
xa_be_x64_bfs_push(Targs, Bidx, D1, DistM, Q) ->
    case (Targs =:= nil orelse Targs =:= []) of
        true -> al_cons(DistM, Q);
        false ->
            A = al_car(Targs),
            case ((is_list(A) andalso A =/= []) andalso (xa_air_v_op_tag(A) =:= 'blk-ref')) of
                true ->
                    Sid = maps:get(xa_air_v_op_arg1(A), Bidx, nil),
                    case ((not (Sid =:= nil orelse Sid =:= [])) andalso (not maps:is_key(Sid, DistM))) of
                        true -> xa_be_x64_bfs_push(al_cdr(Targs), Bidx, D1, al_put(DistM, Sid, D1), al_cons(Sid, Q));
                        false -> xa_be_x64_bfs_push(al_cdr(Targs), Bidx, D1, DistM, Q)
                    end;
                false -> xa_be_x64_bfs_push(al_cdr(Targs), Bidx, D1, DistM, Q)
            end
    end.

%% Compute shortest hop distance from entry block 0 for every reachable block in `blks` (two-stack BFS queue).
% local
xa_be_x64_bfs_dist(Blks, Bidx, Front, Back, DistM) ->
    case (Front =:= nil orelse Front =:= []) of
        true -> case (Back =:= nil orelse Back =:= []) of
            true -> DistM;
            false -> xa_be_x64_bfs_dist(Blks, Bidx, lists:reverse(Back), nil, DistM)
        end;
        false -> Bid = al_car(Front),
        D = maps:get(Bid, DistM, nil),
        Tm = xa_air_blk_term(xa_air_v_blk_at(Blks, Bid)),
        R = case (Tm =:= nil orelse Tm =:= []) of
            true -> al_cons(DistM, Back);
            false -> xa_be_x64_bfs_push(xa_air_term_args(Tm), Bidx, al_wrap((D + 1)), DistM, Back)
        end,
        xa_be_x64_bfs_dist(Blks, Bidx, al_cdr(Front), al_cdr(R), al_car(R))
    end.

%% Partition `ord` into shallow (`dist <= 4`), deep (`dist > 4`), and cold blocks for large loop-free classifiers.
% local
xa_be_x64_dag_part(Ord, Blks, DistM, Sh, Dp, Cd) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> xa_append_fast(lists:reverse(Sh), xa_append_fast(lists:reverse(Dp), lists:reverse(Cd)));
        false ->
            Bid = al_car(Ord),
            B = xa_air_v_blk_at(Blks, Bid),
            D = case maps:is_key(Bid, DistM) of
                true -> maps:get(Bid, DistM, nil);
                false -> 99
            end,
            case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B), "cold")) of
                true -> xa_be_x64_dag_part(al_cdr(Ord), Blks, DistM, Sh, Dp, al_cons(Bid, Cd));
                false -> case (D =< 4) of
                    true -> xa_be_x64_dag_part(al_cdr(Ord), Blks, DistM, al_cons(Bid, Sh), Dp, Cd);
                    false -> xa_be_x64_dag_part(al_cdr(Ord), Blks, DistM, Sh, al_cons(Bid, Dp), Cd)
                end
            end
    end.

%% Reorder large loop-free `noguard` DAGs (`nb >= 80`) so shallow fast-path blocks (`dist <= 4`) sit contiguously near entry.
xa_be_x64_order_shallow_dag(Ord, Blks, AirFn) ->
    Nb = xa_air_v_nblks(Blks),
    case ((Nb < 80) orelse
        al_null(xa_air_fn_blkidx(AirFn)) orelse
        (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirFn), "noguard"))) orelse
        (not al_truthy(xa_be_x64_dag_ok_p(Blks, 0, Nb)))) of
        true -> Ord;
        false ->
            Dm = xa_be_x64_bfs_dist(Blks, xa_air_fn_blkidx(AirFn), [0], nil, al_put(#{}, 0, 0)),
            xa_be_x64_dag_part(Ord, Blks, Dm, nil, nil, nil)
    end.

%% True when any instruction in `insts[i..n)` is a volatile memory op (`l.load.vol`, `l.store.vol`, or `"volatile"` attr).
% local
% -spec xa_be_x64_blk_has_vol_p(any(), integer(), integer()) -> any().
xa_be_x64_blk_has_vol_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            case ((Op =:= "l.load.vol") orelse
                (Op =:= "l.store.vol") orelse
                al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(Ins), "volatile"))) of
                true -> true;
                false -> xa_be_x64_blk_has_vol_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% True when any block in `blks[i..n)` contains a volatile MMIO load or store (disables MIR store-to-load forwarding).
% -spec xa_be_x64_fn_has_vol_p(any(), integer(), integer()) -> any().
xa_be_x64_fn_has_vol_p(Blks, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, I)),
            case al_truthy(xa_be_x64_blk_has_vol_p(Insts, 0, xa_air_v_ninsts(Insts))) of
                true -> true;
                false -> xa_be_x64_fn_has_vol_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% Strip dead callee-saved `push`/`pop` pairs left behind after post-compact peephole optimization in call-free leaves.
xa_be_x64_strip_dead_push_pop(Ir) ->
    Sc = xa_be_x64_dead_pp_scan(Ir, 0, 0),
    case (Sc =:= nil orelse Sc =:= []) of
        true -> Ir;
        false ->
            Dead = (al_car(Sc) band (al_cdr(Sc) bxor -1)),
            case (Dead =:= 0) of
                true -> Ir;
                false -> xa_be_x64_dead_pp_drop(Ir, Dead, nil)
            end
    end.

%% Lower a fused 3-instruction 64-bit bit-test + `br` directly into x86-64 `bt r64, r64` + `jb`/`jae`.
xa_be_x64_lower_fused_bt_br(Bid, Prev2, Prev1, LastIns, Term, NextBid, AirFn, Ctx, St) ->
    Targs = xa_air_term_args(Term),
    Cname = xa_air_v_op_arg1(al_car(Targs)),
    Tbref = xa_be_x64_bref_subst(Cname, 1, al_nth(1, Targs)),
    Fbref = xa_be_x64_bref_subst(Cname, 0, al_nth(2, Targs)),
    DataMap = al_at(Ctx, 1),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    Fr = al_at(Ctx, 4),
    Info = xa_be_x64_bt_test_info(Prev2, Prev1, LastIns, al_at(Ctx, 8), LocMap, Vmap, Fr),
    Cc = al_nth(0, Info),
    Mop = al_nth(1, Info),
    Iop = al_nth(2, Info),
    Mg = al_nth(3, Info),
    Ig = al_nth(4, Info),
    St1 = case ((Mg >= 0) andalso (Ig >= 0)) of
        true -> xa_be_x64_emit([263, Mg, Ig], St);
        false -> case (Mg >= 0) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_load_op_gpr(Iop, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
            xa_be_x64_emit([263, Mg, 11], _Th2);
            false -> _Th1_1 = St,
            _Th2_1 = xa_be_x64_load_op_gpr(Mop, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
            xa_be_x64_emit([263, 11, Ig], _Th2_1)
        end
    end,
    xa_be_x64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1).

%% Lower `(trap (sym user) arg...)`: 1-arg calls register-passing `rt_err_val(rdi=v)`, others stage argv for `rt_b_error`.
xa_be_x64_lower_term_trap_user(Targs, AirFn, LocMap, Vmap, Fr, DataMap, St) ->
    Argc = xa_list_len(Targs),
    NilGcP = case (Argc > 0) of
        true ->
            case al_truthy(xa_be_x64_fr_counted_p(Fr)) of
                true ->
                    case al_truthy(xa_cmod_o2_p(al_nth(2, St))) of
                        true ->
                            case (xa_be_x64_fr_n_tot(Fr) =< 50) of
                                true ->
                                    begin
                                        Fblks = xa_air_fn_blocks(AirFn),
                                        (not al_truthy(xa_air_ra_blocks_have_handler_p(Fblks, 0, xa_air_v_nblks(Fblks))))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case (Argc =:= 1) of
        true ->
            St1 = xa_be_x64_load_op_gpr(al_car(Targs), 7, LocMap, Vmap, Fr, true, DataMap, St),
            St2 = case al_truthy(NilGcP) of
                true -> xa_be_x64_emit_nil_gc_range(xa_list_len(xa_be_x64_fr_saved_roots(Fr)), xa_be_x64_fr_n_tot(Fr), St1);
                false -> St1
            end,
            xa_be_x64_emit_trap_call("rt_err_val", Fr, St2);
        false ->
            St1_1 = xa_be_x64_stage_argv_loop(Targs, 0, Argc, Fr, LocMap, Vmap, DataMap, St),
            St2_1 = case al_truthy(NilGcP) of
                true ->
                    xa_be_x64_emit_nil_gc_range(
                        xa_list_len(xa_be_x64_fr_saved_roots(Fr)),
                        xa_be_x64_fr_stage_start(Fr),
                        St1_1
                    );
                false -> St1_1
            end,
            _Th1 = St2_1,
            _Th2 = xa_be_x64_emit([4, 7, Argc], _Th1),
            _Th3 = xa_be_x64_emit(
                case (Argc =:= 0) of
                    true -> [4, 6, 0];
                    false -> [14, 6, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
                end,
                _Th2
            ),
            xa_be_x64_emit_trap_call("rt_b_error", Fr, _Th3)
    end.

%% Build static Alien string object IR `(align8; label lbl; quad-data hdr; quad-data n; ascii s; zero-bytes pad)` for JIT stubs.
% local
xa_be_x64_jit_boot_str_ir(Lbl, S) ->
    N = al_len(S),
    Raw = (17 + N),
    P8 = xa_align8_pad(Raw),
    Hdr = (((Raw + P8) * 256) + 16),
    xa_norm_insts([[align8], [label, Lbl], ['quad-data', Hdr], ['quad-data', N], [ascii, S], ['zero-bytes', (1 + P8)]]).

%% Provide local fallback stubs for Wave S7 trap symbols missing from an older Stage-0 host's `rt_jit_symtab`.
%% Returns `(list top-n udata-n local-lbls ext-tbl)` untouched when the host already exports all needed traps.
xa_be_x64_jit_boot_trap_patch(TopN, UdataN, LocalLbls, Need, ExtTbl, Symalist) ->
    MVal = (maps:is_key("rt_err_val", Need) andalso (not maps:is_key("rt_err_val", ExtTbl))),
    MMa = (maps:is_key("rt_err_match_arity", Need) andalso
        (not maps:is_key("rt_err_match_arity", ExtTbl))),
    MMf = (maps:is_key("rt_err_match_fail", Need) andalso (not maps:is_key("rt_err_match_fail", ExtTbl))),
    case (not (al_truthy(MVal) orelse al_truthy(MMa) orelse al_truthy(MMf))) of
        true -> [TopN, UdataN, LocalLbls, ExtTbl];
        false ->
            ExNeed = begin
                M0 = case al_truthy(MVal) of
                    true -> al_put(#{}, "rt_b_error", true);
                    false -> #{}
                end,
                case (al_truthy(MMa) orelse al_truthy(MMf)) of
                    true -> al_put(M0, "rt_fatal_str", true);
                    false -> M0
                end
            end,
            Ext1 = xa_be_x64_jit_ext_need(Symalist, ExNeed, ExtTbl),
            SVal = case al_truthy(MVal) of
                true -> [[0, "rt_err_val"], [18, 7], [1, 6, 4], [4, 7, 1], [9, "rt_b_error"], [75]];
                false -> nil
            end,
            SMa = case al_truthy(MMa) of
                true -> [[0, "rt_err_match_arity"], [15, 7, ".Ljb_ma"], [11, 7, 2], [7, "rt_fatal_str"]];
                false -> nil
            end,
            SMf = case al_truthy(MMf) of
                true -> [[0, "rt_err_match_fail"], [15, 7, ".Ljb_mf"], [11, 7, 2], [7, "rt_fatal_str"]];
                false -> nil
            end,
            DMa = case al_truthy(MMa) of
                true -> xa_be_x64_jit_boot_str_ir(".Ljb_ma", "Match error: corrupted ADT arity");
                false -> nil
            end,
            DMf = case al_truthy(MMf) of
                true -> xa_be_x64_jit_boot_str_ir(".Ljb_mf", "Match failure");
                false -> nil
            end,
            T1 = case al_truthy(MVal) of
                true -> al_cons(SVal, TopN);
                false -> TopN
            end,
            T2 = case al_truthy(MMa) of
                true -> al_cons(SMa, T1);
                false -> T1
            end,
            T3 = case al_truthy(MMf) of
                true -> al_cons(SMf, T2);
                false -> T2
            end,
            Ud1 = xa_append_fast(UdataN, xa_append_fast(DMa, DMf)),
            Ll1 = case al_truthy(MVal) of
                true -> al_put(LocalLbls, "rt_err_val", true);
                false -> LocalLbls
            end,
            Ll2 = case al_truthy(MMa) of
                true -> al_put(al_put(Ll1, "rt_err_match_arity", true), ".Ljb_ma", true);
                false -> Ll1
            end,
            Ll3 = case al_truthy(MMf) of
                true -> al_put(al_put(Ll2, "rt_err_match_fail", true), ".Ljb_mf", true);
                false -> Ll2
            end,
            [T3, Ud1, Ll3, Ext1]
    end.

%% Insert caller `flbl` onto reverse-edge lists of its tail-callees `cs`; return `(cons rev-m bad-p)` where `bad-p` is
%% true if any callee is already absent from `sv-m`.
% local
xa_be_x64_sv_add_rev(Flbl, Cs, SvM, RevM) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> [RevM];
        false ->
            C = al_car(Cs),
            case (not maps:is_key(C, SvM)) of
                true -> al_cons(RevM, true);
                false ->
                    Prev = maps:get(C, RevM, nil),
                    xa_be_x64_sv_add_rev(Flbl, al_cdr(Cs), SvM, al_put(RevM, C, al_cons(Flbl, Prev)))
            end
    end.

%% Build reverse tail-call graph `rev-m` and initial disqualification worklist `q` in one O(V+E) pass over `deps`.
% local
xa_be_x64_sv_build_rev(Deps, SvM, RevM, Q) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> [SvM, RevM, Q];
        false ->
            Ent = al_car(Deps),
            Flbl = al_car(Ent),
            case (not maps:is_key(Flbl, SvM)) of
                true -> xa_be_x64_sv_build_rev(al_cdr(Deps), SvM, RevM, Q);
                false ->
                    R = xa_be_x64_sv_add_rev(Flbl, al_cdr(Ent), SvM, RevM),
                    case al_truthy(al_cdr(R)) of
                        true -> xa_be_x64_sv_build_rev(al_cdr(Deps), maps:remove(Flbl, SvM), al_car(R), al_cons(Flbl, Q));
                        false -> xa_be_x64_sv_build_rev(al_cdr(Deps), SvM, al_car(R), Q)
                    end
            end
    end.

%% Enqueue all surviving callers `us` of a disqualified callee and remove them from `sv-m`.
% local
xa_be_x64_sv_wl_step(Us, SvM, Q) ->
    case (Us =:= nil orelse Us =:= []) of
        true -> al_cons(SvM, Q);
        false ->
            U = al_car(Us),
            case maps:is_key(U, SvM) of
                true -> xa_be_x64_sv_wl_step(al_cdr(Us), maps:remove(U, SvM), al_cons(U, Q));
                false -> xa_be_x64_sv_wl_step(al_cdr(Us), SvM, Q)
            end
    end.

%% Propagate single-value disqualifications backwards over `rev-m` in strict O(V+E) time.
% local
xa_be_x64_sv_wl(Q, RevM, SvM) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> SvM;
        false ->
            Bad = al_car(Q),
            Us = maps:get(Bad, RevM, nil),
            case (Us =:= nil orelse Us =:= []) of
                true -> xa_be_x64_sv_wl(al_cdr(Q), RevM, SvM);
                false ->
                    R = xa_be_x64_sv_wl_step(Us, SvM, al_cdr(Q)),
                    xa_be_x64_sv_wl(al_cdr(R), RevM, al_car(R))
            end
    end.

%% O(V+E) greatest-fixpoint worklist driver for single-value tail-call analysis.
xa_be_x64_sv_worklist(Deps, SvM) ->
    Br = xa_be_x64_sv_build_rev(Deps, SvM, #{}, nil),
    xa_be_x64_sv_wl(al_nth(2, Br), al_nth(1, Br), al_nth(0, Br)).

%% True when direct call target `tgt` is guaranteed to return with `gs:[224] == 0`.
% local
xa_be_x64_mv_fwd_sv_p(Tgt, SvM) ->
    case is_list(Tgt) of
        true ->
            case xa_be_x64_peep_rt_sv_p(Tgt) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((not (SvM =:= nil orelse SvM =:= [])) andalso
                        (not (SvM =:= true)) andalso
                        maps:is_key(Tgt, SvM))
            end;
        false -> nil
    end.

%% Zero-alloc prescan for forward MV-known-zero elimination: rejects catch-enter `(71 208 _)` and TC-base loads
%% `(70 _ 0)`, and requires at least one `(150 224 0)` clear plus either an SV call or a second clear.
xa_be_x64_mv_fwd_prescan(Xs, SvM, Nclr, HasSv) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case (Nclr >= 1) of
                true ->
                    case HasSv of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Nclr >= 2) end;
                false -> nil
            end;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 71) andalso (al_nth(1, Ins) =:= 208)) orelse
                ((Op =:= 70) andalso (al_nth(2, Ins) =:= 0))) of
                true -> nil;
                false -> case ((Op =:= 150) andalso (al_nth(1, Ins) =:= 224) andalso (al_nth(2, Ins) =:= 0)) of
                    true -> xa_be_x64_mv_fwd_prescan(al_cdr(Xs), SvM, al_wrap((Nclr + 1)), HasSv);
                    false -> case ((Op =:= 9) andalso
                        (not al_truthy(HasSv)) andalso
                        al_truthy(xa_be_x64_mv_fwd_sv_p(al_nth(1, Ins), SvM))) of
                        true -> xa_be_x64_mv_fwd_prescan(al_cdr(Xs), SvM, Nclr, true);
                        false -> xa_be_x64_mv_fwd_prescan(al_cdr(Xs), SvM, Nclr, HasSv)
                    end
                end
            end
    end.

%% Single-pass CFG split for forward MV-known-zero analysis: `(list rev-blks lbl-m bad-m)` with each block
%% `(list bid rev-insns succ-lbl ft-p)`. Non-local labels, `ref0` jump-table labels, and address-taken labels enter `bad-m`.
% local
xa_be_x64_mv_fwd_split(Xs, Bid, CurRev, Nonlbl, LblM, BadM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            Acc1 = case (CurRev =:= nil orelse CurRev =:= []) of
                true -> Acc;
                false -> al_cons([Bid, CurRev, nil, nil], Acc)
            end,
            [Acc1, LblM, BadM];
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> L = al_nth(1, Ins),
                Bm1 = case al_truthy(xa_be_x64_peep_local_lbl_p(L)) of
                    true -> BadM;
                    false -> al_put(BadM, L, true)
                end,
                case al_truthy(Nonlbl) of
                    true ->
                        Nbid = al_wrap((Bid + 1)),
                        xa_be_x64_mv_fwd_split(
                            R1,
                            Nbid,
                            [Ins],
                            nil,
                            al_put(LblM, L, Nbid),
                            Bm1,
                            al_cons([Bid, CurRev, nil, true], Acc)
                        );
                    false -> xa_be_x64_mv_fwd_split(R1, Bid, al_cons(Ins, CurRev), nil, al_put(LblM, L, Bid), Bm1, Acc)
                end;
                AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 8 -> xa_be_x64_mv_fwd_split(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    LblM,
                    BadM,
                    al_cons([Bid, al_cons(Ins, CurRev), al_nth(1, Ins), nil], Acc)
                );
                AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6 -> xa_be_x64_mv_fwd_split(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    LblM,
                    BadM,
                    al_cons([Bid, al_cons(Ins, CurRev), al_nth(2, Ins), true], Acc)
                );
                AlCase_3 when AlCase_3 =:= 21; AlCase_3 =:= 60 -> xa_be_x64_mv_fwd_split(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    LblM,
                    BadM,
                    al_cons([Bid, al_cons(Ins, CurRev), nil, nil], Acc)
                );
                AlCase_4 when AlCase_4 =:= 15; AlCase_4 =:= 16; AlCase_4 =:= 180 -> xa_be_x64_mv_fwd_split(
                    R1,
                    Bid,
                    al_cons(Ins, CurRev),
                    true,
                    LblM,
                    al_put(BadM, al_nth(2, Ins), true),
                    Acc
                );
                AlCase_5 when AlCase_5 =:= 17; AlCase_5 =:= 47 -> xa_be_x64_mv_fwd_split(
                    R1,
                    Bid,
                    al_cons(Ins, CurRev),
                    true,
                    LblM,
                    al_put(BadM, al_nth(1, Ins), true),
                    Acc
                );
                9 -> Tgt = al_nth(1, Ins),
                Bm1_1 = case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt)) of
                    true -> al_put(BadM, Tgt, true);
                    false -> BadM
                end,
                xa_be_x64_mv_fwd_split(R1, Bid, al_cons(Ins, CurRev), true, LblM, Bm1_1, Acc);
                _ -> xa_be_x64_mv_fwd_split(R1, Bid, al_cons(Ins, CurRev), true, LblM, BadM, Acc)
            end
    end.

%% Summarize one reversed block's forward effect on `gs:[224]`: `(list bad-lbl-p eff has-clr)` where `eff` is
%% `2` (always zero at exit), `0` (unknown/clobbered at exit), or `1` (identity: preserves entry `mv-zero`).
% local
xa_be_x64_mv_fwd_rev_sum(Rins, BadM, SvM, Eff, HasClr) ->
    case (Rins =:= nil orelse Rins =:= []) of
        true -> [nil, Eff, HasClr];
        false ->
            Ins = al_car(Rins),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> case maps:is_key(al_nth(1, Ins), BadM) of
                    true -> [true, Eff, HasClr];
                    false -> xa_be_x64_mv_fwd_rev_sum(al_cdr(Rins), BadM, SvM, Eff, HasClr)
                end;
                false -> case ((Op =:= 150) andalso (al_nth(1, Ins) =:= 224)) of
                    true -> Is0 = (al_nth(2, Ins) =:= 0),
                    xa_be_x64_mv_fwd_rev_sum(
                        al_cdr(Rins),
                        BadM,
                        SvM,
                        case (Eff =:= 1) of
                            true ->
                                case al_truthy(Is0) of
                                    true -> 2;
                                    false -> 0
                                end;
                            false -> Eff
                        end,
                        case HasClr of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Is0 end
                    );
                    false -> case (not (Eff =:= 1)) of
                        true -> xa_be_x64_mv_fwd_rev_sum(al_cdr(Rins), BadM, SvM, Eff, HasClr);
                        false -> case ((Op =:= 71) andalso (al_nth(1, Ins) =:= 224)) of
                            true -> xa_be_x64_mv_fwd_rev_sum(al_cdr(Rins), BadM, SvM, 0, HasClr);
                            false -> case (Op =:= 9) of
                                true -> xa_be_x64_mv_fwd_rev_sum(
                                    al_cdr(Rins),
                                    BadM,
                                    SvM,
                                    case al_truthy(xa_be_x64_mv_fwd_sv_p(al_nth(1, Ins), SvM)) of
                                        true -> 2;
                                        false -> 0
                                    end,
                                    HasClr
                                );
                                false -> case ((Op =:= 59) orelse (Op =:= 53) orelse (Op =:= 54) orelse (Op =:= 178)) of
                                    true -> xa_be_x64_mv_fwd_rev_sum(al_cdr(Rins), BadM, SvM, 0, HasClr);
                                    false -> xa_be_x64_mv_fwd_rev_sum(al_cdr(Rins), BadM, SvM, Eff, HasClr)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Populate dense `eff-v`, `in-v`, `has-pred-v` (length `nb + 1`, slot `nb` is a discard sink), `succs-acc`
%% (ascending because `cur` is descending `nb-1..0`), and `clr-m` in one pass over `rev-blks`, then hand
%% ownership of `in-v` directly to the O(B+E) downward worklist solver.
% local
% !unique: EffV: !i64-vec, InV: !i64-vec, HpV: !i64-vec
% -spec xa_be_x64_mv_fwd_prep(any(), any(), any(), any(), any(), any(), list(integer()), list(integer()), list(integer()), any(), any()) -> any().
xa_be_x64_mv_fwd_prep(Cur, RevBlks, Nb, LblM, BadM, SvM, EffV, InV, HpV, SuccsAcc, ClrM) ->
    case (Cur =:= nil orelse Cur =:= []) of
        true -> xa_be_x64_mv_fwd_seed(0, Nb, RevBlks, EffV, InV, HpV, xa_air_list_to_vec(SuccsAcc), ClrM, SvM, nil);
        false ->
            Blk = al_car(Cur),
            Bid = al_nth(0, Blk),
            Rins = al_nth(1, Blk),
            Slbl = al_nth(2, Blk),
            FtP = al_nth(3, Blk),
            Sum = xa_be_x64_mv_fwd_rev_sum(Rins, BadM, SvM, 1, nil),
            Eff = al_nth(1, Sum),
            In0 = case ((Bid =:= 0) orelse al_truthy(al_nth(0, Sum))) of
                true -> 0;
                false -> 1
            end,
            Cm1 = case al_truthy(al_nth(2, Sum)) of
                true -> al_put(ClrM, Bid, true);
                false -> ClrM
            end,
            FtBid = case (al_truthy(FtP) andalso (al_wrap((Bid + 1)) < Nb)) of
                true -> al_wrap((Bid + 1));
                false -> -1
            end,
            Tb0 = case (Slbl =:= nil orelse Slbl =:= []) of
                true -> nil;
                false -> maps:get(Slbl, LblM, nil)
            end,
            Tbid = case (Tb0 =:= nil orelse Tb0 =:= []) of
                true -> -1;
                false -> Tb0
            end,
            S0 = case (FtBid >= 0) of
                true -> [FtBid];
                false -> nil
            end,
            S1 = case ((Tbid >= 0) andalso (not (Tbid =:= FtBid))) of
                true -> al_cons(Tbid, S0);
                false -> S0
            end,
            xa_be_x64_mv_fwd_prep(
                al_cdr(Cur),
                RevBlks,
                Nb,
                LblM,
                BadM,
                SvM,
                i64_vec_set(EffV, Bid, Eff),
                i64_vec_set(InV, Bid, In0),
                i64_vec_set(
                    i64_vec_set(
                        HpV,
                        case (FtBid >= 0) of
                            true -> FtBid;
                            false -> Nb
                        end,
                        1
                    ),
                    case (Tbid >= 0) of
                        true -> Tbid;
                        false -> Nb
                    end,
                    1
                ),
                al_cons(S1, SuccsAcc),
                Cm1
            )
    end.

%% Seed initial O(B+E) downward worklist with every block whose initial `out[bid] == 0`, forcing `in[bid] = 0`
%% on predecessorless blocks, then run the worklist and emit.
% local
% !unique: InV: !i64-vec
% -spec xa_be_x64_mv_fwd_seed(any(), any(), any(), any(), list(integer()), any(), any(), any(), any(), any()) -> any().
xa_be_x64_mv_fwd_seed(I, Nb, RevBlks, EffV, InV, HpV, SuccsV, ClrM, SvM, Wl) ->
    case (I >= Nb) of
        true ->
            InFin = xa_be_x64_mv_fwd_wl(Wl, EffV, InV, SuccsV),
            xa_be_x64_mv_fwd_emit(RevBlks, InFin, ClrM, SvM, nil, nil);
        false ->
            In0 = case (al_at(HpV, I) =:= 0) of
                true -> 0;
                false -> al_at(InV, I)
            end,
            Eff = al_at(EffV, I),
            Out0 = ((Eff =:= 0) orelse ((Eff =:= 1) andalso (In0 =:= 0))),
            xa_be_x64_mv_fwd_seed(
                al_wrap((I + 1)),
                Nb,
                RevBlks,
                EffV,
                i64_vec_set(InV, I, In0),
                HpV,
                SuccsV,
                ClrM,
                SvM,
                case al_truthy(Out0) of
                    true -> al_cons(I, Wl);
                    false -> Wl
                end
            )
    end.

%% Strict O(B+E) monotone downward worklist computing exact GFP `in-v[bid] == 1` iff `gs:[224] == 0` on every path to `bid`.
% local
% !unique: InV: !i64-vec
% -spec xa_be_x64_mv_fwd_wl(any(), any(), list(integer()), any()) -> any().
xa_be_x64_mv_fwd_wl(Wl, EffV, InV, SuccsV) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> InV;
        false -> xa_be_x64_mv_fwd_prop(al_at(SuccsV, al_car(Wl)), al_cdr(Wl), EffV, InV, SuccsV)
    end.

%% Propagate `out[u] == 0` along edges `(u -> v)` in `succs`, tail-continuing into `xa-be-x64-mv-fwd-wl`.
% local
% !unique: InV: !i64-vec
% -spec xa_be_x64_mv_fwd_prop(any(), any(), any(), list(integer()), any()) -> any().
xa_be_x64_mv_fwd_prop(Succs, Wl, EffV, InV, SuccsV) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> xa_be_x64_mv_fwd_wl(Wl, EffV, InV, SuccsV);
        false ->
            V = al_car(Succs),
            case (al_at(InV, V) =:= 0) of
                true -> xa_be_x64_mv_fwd_prop(al_cdr(Succs), Wl, EffV, InV, SuccsV);
                false ->
                    xa_be_x64_mv_fwd_prop(
                        al_cdr(Succs),
                        case (al_at(EffV, V) =:= 1) of
                            true -> al_cons(V, Wl);
                            false -> Wl
                        end,
                        EffV,
                        i64_vec_set(InV, V, 0),
                        SuccsV
                    )
            end
    end.

%% Forward rewrite of one block's forward instructions dropping redundant `(150 224 0)` when `mv` is already true;
%% returns `(cons chg rev-insns)`.
% local
xa_be_x64_mv_fwd_rw_blk(Insns, Mv, SvM, Chg, Acc) ->
    case (Insns =:= nil orelse Insns =:= []) of
        true -> al_cons(Chg, Acc);
        false ->
            Ins = al_car(Insns),
            Op = al_car(Ins),
            case ((Op =:= 150) andalso (al_nth(1, Ins) =:= 224)) of
                true -> case (al_nth(2, Ins) =:= 0) of
                    true ->
                        case al_truthy(Mv) of
                            true -> xa_be_x64_mv_fwd_rw_blk(al_cdr(Insns), true, SvM, true, Acc);
                            false -> xa_be_x64_mv_fwd_rw_blk(al_cdr(Insns), true, SvM, Chg, al_cons(Ins, Acc))
                        end;
                    false -> xa_be_x64_mv_fwd_rw_blk(al_cdr(Insns), nil, SvM, Chg, al_cons(Ins, Acc))
                end;
                false -> case ((Op =:= 71) andalso (al_nth(1, Ins) =:= 224)) of
                    true -> xa_be_x64_mv_fwd_rw_blk(al_cdr(Insns), nil, SvM, Chg, al_cons(Ins, Acc));
                    false -> case (Op =:= 9) of
                        true -> xa_be_x64_mv_fwd_rw_blk(
                            al_cdr(Insns),
                            xa_be_x64_mv_fwd_sv_p(al_nth(1, Ins), SvM),
                            SvM,
                            Chg,
                            al_cons(Ins, Acc)
                        );
                        false -> case ((Op =:= 59) orelse (Op =:= 53) orelse (Op =:= 54) orelse (Op =:= 178)) of
                            true -> xa_be_x64_mv_fwd_rw_blk(al_cdr(Insns), nil, SvM, Chg, al_cons(Ins, Acc));
                            false -> xa_be_x64_mv_fwd_rw_blk(al_cdr(Insns), Mv, SvM, Chg, al_cons(Ins, Acc))
                        end
                    end
                end
            end
    end.

%% Rewrite all blocks in `rev-blks` directly onto forward accumulator `out`, returning `(cons chg out)`.
% local
xa_be_x64_mv_fwd_emit(RevBlks, InV, ClrM, SvM, Chg, Out) ->
    case (RevBlks =:= nil orelse RevBlks =:= []) of
        true -> al_cons(Chg, Out);
        false ->
            Blk = al_car(RevBlks),
            Bid = al_nth(0, Blk),
            Rins = al_nth(1, Blk),
            case (not maps:is_key(Bid, ClrM)) of
                true -> xa_be_x64_mv_fwd_emit(al_cdr(RevBlks), InV, ClrM, SvM, Chg, xa_rev_prepend(Rins, Out));
                false ->
                    Rw = xa_be_x64_mv_fwd_rw_blk(lists:reverse(Rins), (not (al_at(InV, Bid) =:= 0)), SvM, nil, nil),
                    xa_be_x64_mv_fwd_emit(
                        al_cdr(RevBlks),
                        InV,
                        ClrM,
                        SvM,
                        case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_car(Rw) end,
                        xa_rev_prepend(al_cdr(Rw), Out)
                    )
            end
    end.

%% Core O(B+E) forward MV-known-zero elimination driver (returns `ir` eq if no clear was dropped).
xa_be_x64_mv_fwd_run(Ir, Ref0, SvM) ->
    Sp = xa_be_x64_mv_fwd_split(Ir, 0, nil, nil, #{}, Ref0, nil),
    RevBlks = al_nth(0, Sp),
    LblM = al_nth(1, Sp),
    BadM = al_nth(2, Sp),
    case (RevBlks =:= nil orelse RevBlks =:= []) of
        true -> Ir;
        false ->
            Nb = al_wrap((al_nth(0, al_car(RevBlks)) + 1)),
            Em = xa_be_x64_mv_fwd_prep(
                RevBlks,
                RevBlks,
                Nb,
                LblM,
                BadM,
                SvM,
                al_vec(lists:duplicate(Nb, 1)),
                al_vec(lists:duplicate(Nb, 1)),
                al_vec(lists:duplicate(al_wrap((Nb + 1)), 0)),
                nil,
                #{}
            ),
            case al_truthy(al_car(Em)) of
                true -> al_cdr(Em);
                false -> Ir
            end
    end.

%% True when `ins` is a pure x86-64 frame-teardown/callee-saved-restore instruction safe to commute before `(150 224 0)`.
% local
xa_be_x64_mvclr_epi_ins_p(Ins, TcR15P) ->
    Op = al_car(Ins),
    case Op of
        1 -> ((al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) =:= 5));
        11 -> (al_nth(1, Ins) =:= 4);
        19 -> R = al_nth(1, Ins),
        ((not (R =:= 4)) andalso (not (al_truthy(TcR15P) andalso (R =:= 15))));
        2 -> R_1 = al_nth(1, Ins),
        ((al_nth(2, Ins) =:= 5) andalso
            ((R_1 =:= 3) orelse
                (R_1 =:= 5) orelse
                (R_1 =:= 12) orelse
                (R_1 =:= 13) orelse
                (R_1 =:= 14) orelse
                (R_1 =:= 15)) andalso
            (not (al_truthy(TcR15P) andalso (R_1 =:= 15))));
        AlCase_1 when AlCase_1 =:= 106; AlCase_1 =:= 114 -> (al_nth(2, Ins) =:= 5);
        _ -> nil
    end.

%% Match `[0..12 pure epilogue insns]; (21)` right after `(150 224 0)`, returning `(cons epi-rev rest-after-ret)` or nil.
% local
xa_be_x64_mvclr_match_tail(Xs, TcR15P, K, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K > 12)) of
        true -> nil;
        false -> case (al_car(Xs) =:= [21]) of
            true -> al_cons(Acc, al_cdr(Xs));
            false -> case al_truthy(xa_be_x64_mvclr_epi_ins_p(al_car(Xs), TcR15P)) of
                true -> xa_be_x64_mvclr_match_tail(al_cdr(Xs), TcR15P, al_wrap((K + 1)), al_cons(al_car(Xs), Acc));
                false -> nil
            end
        end
    end.

%% Fold `(150 224 0); [epilogue]; (21)` -> `[epilogue]; (7 "__xa_x64_mvclr_ret")` in one IR list; returns `(cons cnt ir2)`.
% local
xa_be_x64_mvclr_fold_ir(Xs, TcR15P, Cnt, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            al_cons(Cnt, case (Cnt > 0) of
    true -> lists:reverse(Acc);
    false -> nil
end);
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case (Ins =:= [150, 224, 0]) of
                true ->
                    Mt = xa_be_x64_mvclr_match_tail(R1, TcR15P, 0, nil),
                    case (Mt =:= nil orelse Mt =:= []) of
                        true -> xa_be_x64_mvclr_fold_ir(R1, TcR15P, Cnt, al_cons(Ins, Acc));
                        false ->
                            xa_be_x64_mvclr_fold_ir(
                                al_cdr(Mt),
                                TcR15P,
                                al_wrap((Cnt + 1)),
                                al_cons([7, "__xa_x64_mvclr_ret"], xa_append_fast(al_car(Mt), Acc))
                            )
                    end;
                false -> xa_be_x64_mvclr_fold_ir(R1, TcR15P, Cnt, al_cons(Ins, Acc))
            end
    end.

%% Fold `(150 224 0); [epilogue]; (21)` across non-ISR `irs`, returning `(cons total-cnt new-irs)`.
% local
xa_be_x64_mvclr_fold_irs(Irs, SkipM, TcR15P, Tot, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> al_cons(Tot, lists:reverse(Acc));
        false ->
            Ir = al_car(Irs),
            Lbl = case ((is_list(Ir) andalso Ir =/= []) andalso
                (al_car(al_car(Ir)) =:= 0) andalso
                is_list(al_nth(1, al_car(Ir)))) of
                true -> al_nth(1, al_car(Ir));
                false -> ""
            end,
            case ((not (SkipM =:= nil orelse SkipM =:= [])) andalso maps:is_key(Lbl, SkipM)) of
                true -> xa_be_x64_mvclr_fold_irs(al_cdr(Irs), SkipM, TcR15P, Tot, al_cons(Ir, Acc));
                false ->
                    R = xa_be_x64_mvclr_fold_ir(Ir, TcR15P, 0, nil),
                    xa_be_x64_mvclr_fold_irs(
                        al_cdr(Irs),
                        SkipM,
                        TcR15P,
                        al_wrap((Tot + al_car(R))),
                        al_cons(case al_null(al_cdr(R)) of
                            true -> Ir;
                            false -> al_cdr(R)
                        end, Acc)
                    )
            end
    end.

%% Under `-Os --lib` (non-`-g`), fold remaining `movq $0, %gs:0xe0; [epilogue]; ret` tails across `(rt-irs, u-irs)`
%% into `jmp __xa_x64_mvclr_ret` when `>= 2` sites qualify; returns `(list rt-irs2 u-irs2 stub-ir)`.
xa_be_x64_outline_mvclr_ret_skip(RtIrs, UIrs, SkipM, TcR15P) ->
    R1 = xa_be_x64_mvclr_fold_irs(RtIrs, SkipM, TcR15P, 0, nil),
    R2 = xa_be_x64_mvclr_fold_irs(UIrs, SkipM, TcR15P, al_car(R1), nil),
    case (al_car(R2) < 2) of
        true -> [RtIrs, UIrs, nil];
        false -> [al_cdr(R1), al_cdr(R2), [[0, "__xa_x64_mvclr_ret"], [150, 224, 0], [21]]]
    end.

%% Collect label map of x86-64 `"isr"` functions so `-Os --lib` tail-outlining never rewrites ISR exits.
xa_be_x64_isr_lbls(Funcs, FnLblMap, M) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> M;
        false ->
            Fn = al_car(Funcs),
            xa_be_x64_isr_lbls(
                al_cdr(Funcs),
                FnLblMap,
                case al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "isr")) of
                    true -> al_put(M, xa_be_x64_fn_lbl(xa_air_fn_name(Fn), FnLblMap), true);
                    false -> M
                end
            )
    end.

%% Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
%% using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4), `xmm11..13` (stride-3), clobbering `rax, xmm3..5`.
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
    Aa = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(A9, label(17)), nil, 2, 11, 0), nil, 3, 11, 16),
        nil,
        4,
        11,
        32
    ),
    Ab = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(Aa, 2, 0, 0, 2, 0, 2, 11, -1), 2, 0, 0, 3, 0, 3, 12, -1),
        2,
        0,
        0,
        4,
        0,
        4,
        13,
        -1
    ),
    xa_asm(
        xa_r4x_vex(xa_r4x_vex(Ab, 1, 0, 0, 2, 235, 2, 3, -1), 1, 0, 0, 2, 235, 2, 4, -1),
        add_ri(11, 48),
        label(18)
    ).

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

%% Emit 16-pixel AVX2 `vpshufb` + `vpmaddwd` + shift/pack/store body for packed RGB24/RGBA (`ymm2`=px0..7, `ymm3`=px8..15).
% local
xa_r4x_macc_rgb_avx_step(Acc, Mrg0, Mb0, Mrg1, Mb1) ->
    A0 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(Acc, 2, 0, 1, 2, 0, 0, Mrg0, -1), 2, 0, 1, 2, 0, 2, Mb0, -1),
            2,
            0,
            1,
            3,
            0,
            1,
            Mrg1,
            -1
        ),
        2,
        0,
        1,
        3,
        0,
        3,
        Mb1,
        -1
    ),
    A1 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(A0, 1, 0, 1, 0, 245, 0, 6, -1), 1, 0, 1, 2, 245, 2, 7, -1),
            1,
            0,
            1,
            1,
            245,
            1,
            6,
            -1
        ),
        1,
        0,
        1,
        3,
        245,
        3,
        7,
        -1
    ),
    A2 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(A1, 1, 0, 1, 0, 254, 0, 2, -1), 1, 0, 1, 1, 254, 1, 3, -1),
            1,
            0,
            1,
            0,
            254,
            0,
            9,
            -1
        ),
        1,
        0,
        1,
        1,
        254,
        1,
        9,
        -1
    ),
    A3 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_r4x_vex(
                    xa_r4x_vex(xa_r4x_vex(A2, 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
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
    xa_r4x_vxmm_mem(A3, true, 0, 7, 0).

%% Emit shared packed RGB24/BGR24 (st==3) & RGBA/BGRA (st==4) narrow-coeff header check (|c_k| <= 32767);
%% leaves base in r8, stride in r10, packed `(c0 | c1<<16)` in r0, `c2&65535` in r11; else jumps to `lfb`.
% local
xa_r4x_macc_rgb_hdr(Acc, L0, L1, L2, Lfb) ->
    xa_asm(
        Acc,
        mov_rm(3, 2, 0),
        cmp_ri(3, 3),
        jcc("ne", Lfb),
        mov_rm(10, 2, 48),
        mov_rm(0, 2, 56),
        cmp_rr(10, 0),
        jcc("ne", Lfb),
        mov_rm(0, 2, 64),
        cmp_rr(10, 0),
        jcc("ne", Lfb),
        cmp_ri(10, 3),
        jcc("e", L0),
        cmp_ri(10, 4),
        jcc("ne", Lfb),
        label(L0),
        mov_rm(8, 6, 0),
        mov_rm(9, 6, 8),
        mov_rm(11, 6, 16),
        mov_rr(0, 8),
        add_ri(0, 1),
        cmp_rr(9, 0),
        jcc("ne", L1),
        add_ri(0, 1),
        cmp_rr(11, 0),
        jcc("ne", Lfb),
        mov_rm(3, 2, 16),
        mov_rm(0, 2, 24),
        mov_rm(11, 2, 32),
        jmp(L2),
        label(L1),
        mov_rr(0, 11),
        add_ri(0, 1),
        cmp_rr(9, 0),
        jcc("ne", Lfb),
        add_ri(0, 1),
        cmp_rr(8, 0),
        jcc("ne", Lfb),
        mov_rr(8, 11),
        mov_rm(3, 2, 32),
        mov_rm(0, 2, 24),
        mov_rm(11, 2, 16),
        label(L2),
        mov_rr(9, 3),
        add_ri(9, 32767),
        cmp_ri(9, 65534),
        jcc("a", Lfb),
        mov_rr(9, 0),
        add_ri(9, 32767),
        cmp_ri(9, 65534),
        jcc("a", Lfb),
        mov_rr(9, 11),
        add_ri(9, 32767),
        cmp_ri(9, 65534),
        jcc("a", Lfb),
        and_ri(0, 65535),
        shl_ri(0, 16),
        and_ri(3, 65535),
        add_rr(0, 3),
        and_ri(11, 65535)
    ).

%% Store RGB24 (st==3, 64 B) or RGBA (st==4, 32 B) deinterleave `pshufb` masks onto `[rsp+0..]`.
% local
xa_r4x_macc_rgb_masks(Acc, St4P) ->
    case al_truthy(St4P) of
        true ->
            xa_r4x_st32s(
                xa_r4x_st32s(Acc, 0, 0, [-2147385344, -2147123196, -2146861048, -2146598900]),
                0,
                16,
                [-2139062270, -2139062266, -2139062262, -2139062258]
            );
        false ->
            xa_r4x_st32s(
                xa_r4x_st32s(
                    xa_r4x_st32s(
                        xa_r4x_st32s(Acc, 0, 0, [-2147385344, -2147188733, -2146992122, -2146795511]),
                        0,
                        16,
                        [-2139062270, -2139062267, -2139062264, -2139062261]
                    ),
                    0,
                    32,
                    [-2147123196, -2146926585, -2146729974, -2146533363]
                ),
                0,
                48,
                [-2139062266, -2139062263, -2139062260, -2139062257]
            )
    end.

%% Emit single-pass packed RGB24 (st==3) & RGBA (st==4) 3-lane narrow-coeff AVX2 fast path (16 px/iter via vpmaddwd).
% local
xa_r4x_macc_avx_rgb(Acc) ->
    A0 = xa_r4x_macc_rgb_hdr(Acc, 40, 47, 41, 59),
    A1 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_r4x_vex(xa_r4x_vmovq_xr(A0, 6, 0), 2, 0, 1, 0, 88, 6, 6, -1), 7, 11),
        2,
        0,
        1,
        0,
        88,
        7,
        7,
        -1
    ),
    A2 = xa_r4x_macc_rgb_masks(xa_asm(A1, cmp_ri(10, 4), jcc("e", 44)), nil),
    A3 = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(A2, nil, 11, 4, 0), nil, 12, 4, 16), nil, 13, 4, 32),
        nil,
        14,
        4,
        48
    ),
    A4 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(A3, 3, 0, 1, 11, 56, 11, 11, 1), 3, 0, 1, 12, 56, 12, 12, 1),
            3,
            0,
            1,
            11,
            56,
            13,
            13,
            1
        ),
        3,
        0,
        1,
        12,
        56,
        14,
        14,
        1
    ),
    A5 = xa_r4x_vex(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(A4, label(42)), nil, 2, 8, 0), nil, 4, 8, 12),
        3,
        0,
        1,
        2,
        56,
        2,
        4,
        1
    ),
    A6 = xa_r4x_vex(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(A5, nil, 3, 8, 24), nil, 5, 8, 32),
        3,
        0,
        1,
        3,
        56,
        3,
        5,
        1
    ),
    A7 = xa_r4x_macc_rgb_masks(
        xa_asm(
            xa_r4x_macc_rgb_avx_step(A6, 11, 12, 13, 14),
            add_ri(8, 48),
            add_ri(7, 16),
            sub_ri(1, 16),
            jcc("ne", 42),
            vzeroupper(),
            jmp(29),
            label(44)
        ),
        true
    ),
    A8 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(A7, nil, 11, 4, 0), nil, 12, 4, 16),
            3,
            0,
            1,
            11,
            56,
            11,
            11,
            1
        ),
        3,
        0,
        1,
        12,
        56,
        12,
        12,
        1
    ),
    A9 = xa_r4x_macc_rgb_avx_step(
        xa_asm(A8, label(45), vmovdqu_ym(2, 8, 0), vmovdqu_ym(3, 8, 32)),
        11,
        12,
        11,
        12
    ),
    xa_asm(
        A9,
        add_ri(8, 64),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 45),
        vzeroupper(),
        jmp(29),
        label(59)
    ).

%% Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0` AVX2 body (mode==2).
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
    As = xa_r4x_macc_avx_rgb(xa_r4x_macc_avx_st1(A3)),
    A0 = xa_r4x_st32s(
        xa_r4x_st32s(
            xa_r4x_st32s(
                xa_r4x_st32s(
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
                0,
                48,
                [151388928, -2139091188, -2139062144, -2139062144]
            ),
            0,
            64,
            [-2139062144, 84050048, -2146563320, -2139062144]
        ),
        0,
        80,
        [-2139062144, -2139062144, 25198720, 218760964]
    ),
    A1 = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(
            xa_r4x_vxmm_mem(
                xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(A0, nil, 6, 4, 0), nil, 7, 4, 16), nil, 8, 4, 32),
                nil,
                11,
                4,
                48
            ),
            nil,
            12,
            4,
            64
        ),
        nil,
        13,
        4,
        80
    ),
    A4 = xa_asm(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_asm(
                    A1,
                    mov_rm(0, 6, 0),
                    mov_mr(4, 96, 0),
                    mov_rm(0, 6, 8),
                    mov_mr(4, 104, 0),
                    mov_rm(0, 6, 16),
                    mov_mr(4, 112, 0),
                    mov_rm(0, 6, 24),
                    mov_mr(4, 120, 0),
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
        mov_rm(11, 0, 96),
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
        mov_mr(0, 96, 11),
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

%% Emit one 4-pixel SSSE3 `pshufb` + `pmaddwd` + shift chunk from `[r8 + off]` into `dst-xmm`.
% local
xa_r4x_macc_sse_q(Acc, DstXmm, Off, Mrg, Mb) ->
    A0 = xa_asm(Acc, movdqu_xm(DstXmm, 8, Off), movdqa_xx(3, DstXmm)),
    A1 = xa_r4x_sse38(xa_r4x_sse38(A0, 0, DstXmm, Mrg), 0, 3, Mb),
    A2 = xa_r4x_sse2(xa_r4x_sse2(A1, 245, DstXmm, 6), 245, 3, 7),
    xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(A2, 254, DstXmm, 3), 254, DstXmm, 9), 226, DstXmm, 10).

%% Emit single-pass packed RGB24 (st==3) & RGBA (st==4) SSSE3 fast path (16 px/iter, mode==1 so |c_k| <= 32767).
% local
xa_r4x_macc_sse_rgb(Acc) ->
    A0 = xa_asm(
        xa_r4x_macc_rgb_hdr(Acc, 60, 67, 61, 69),
        movq_xr(6, 0),
        pshufd_xxi(6, 6, 0),
        movq_xr(7, 11),
        pshufd_xxi(7, 7, 0),
        mov_rm(0, 2, 80),
        movq_xr(9, 0),
        pshufd_xxi(9, 9, 0),
        mov_rm(0, 2, 88),
        movq_xr(10, 0),
        cmp_ri(10, 4),
        jcc("e", 64)
    ),
    A1 = xa_asm(
        xa_r4x_macc_rgb_masks(A0, nil),
        movdqu_xm(11, 4, 0),
        movdqu_xm(12, 4, 16),
        movdqu_xm(13, 4, 32),
        movdqu_xm(14, 4, 48),
        label(62)
    ),
    A2 = xa_r4x_macc_sse_q(
        xa_r4x_macc_sse_q(
            xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(A1, 0, 0, 11, 12), 1, 12, 11, 12),
            4,
            24,
            11,
            12
        ),
        5,
        32,
        13,
        14
    ),
    A3 = xa_asm(
        xa_r4x_macc_rgb_masks(
            xa_asm(
                xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(A2, 107, 0, 1), 107, 4, 5), 103, 0, 4),
                movdqu_mx(7, 0, 0),
                add_ri(8, 48),
                add_ri(7, 16),
                sub_ri(1, 16),
                jcc("ne", 62),
                jmp(29),
                label(64)
            ),
            true
        ),
        movdqu_xm(11, 4, 0),
        movdqu_xm(12, 4, 16),
        label(65)
    ),
    A4 = xa_r4x_macc_sse_q(
        xa_r4x_macc_sse_q(
            xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(A3, 0, 0, 11, 12), 1, 16, 11, 12),
            4,
            32,
            11,
            12
        ),
        5,
        48,
        11,
        12
    ),
    xa_asm(
        xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(A4, 107, 0, 1), 107, 4, 5), 103, 0, 4),
        movdqu_mx(7, 0, 0),
        add_ri(8, 64),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 65),
        jmp(29),
        label(69)
    ).

%% Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter RGB24/RGBA + 8 B/iter generic).
% local
xa_r4x_macc_sse_body(Acc) ->
    A0 = xa_asm(
        xa_r4x_macc_sse_rgb(xa_asm(Acc, label(20))),
        mov_rm(0, 6, 0),
        mov_mr(4, 96, 0),
        mov_rm(0, 6, 8),
        mov_mr(4, 104, 0),
        mov_rm(0, 6, 16),
        mov_mr(4, 112, 0),
        mov_rm(0, 6, 24),
        mov_mr(4, 120, 0),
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
        mov_rm(11, 0, 96),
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
        mov_mr(0, 96, 11),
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
xa_r4x_macc_u8_ir() ->
    A0 = xa_asm(nil, label("rt_r4_macc_u8_hw"), push(3), sub_ri(4, 128), cmp_ri(8, 2), jcc("ne", 20)),
    A1 = xa_r4x_macc_sse_body(xa_r4x_macc_avx_body(A0)),
    lists:reverse(xa_asm(A1, label(29), xor_rr(0, 0), add_ri(4, 128), pop(3), ret())).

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

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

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

