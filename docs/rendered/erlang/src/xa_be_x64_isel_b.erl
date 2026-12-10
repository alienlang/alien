% [Alien pure view (erlang) | 104 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_emit_scrub_list/3, xa_be_x64_find_scrub_locs/2, xa_be_x64_move_stage_to_dsts/7, xa_be_x64_emit_arena_exit/9, xa_be_x64_emit_catch_enter/4, xa_be_x64_emit_clz_clean/7, xa_be_x64_load_op_xmm_typed/8, xa_be_x64_emit_xmm_binop_ex/12, xa_be_x64_emit_fcmp_flags/7, xa_be_x64_emit_fcmp/8, xa_be_x64_emit_cpuid_bit/8, xa_be_x64_emit_cpu_has/4, xa_be_x64_emit_tc_load/8, xa_be_x64_emit_tc_store_direct/7, xa_be_x64_emit_tc_store/6, xa_be_x64_sub64_mask/1, xa_be_x64_emit_sub64_atomic/9, xa_be_x64_vec_info/1, xa_be_x64_emit_v_load/8, xa_be_x64_emit_v_store/7, xa_be_x64_const_bcast_rep64/2, xa_be_x64_emit_v_broadcast/8, xa_be_x64_simd_lane_step/9, xa_be_x64_simd_lane_loop/11, xa_be_x64_emit_v_lane_op/11, xa_be_x64_emit_v_binop/9, xa_be_x64_op_xmm_reg/4, xa_be_x64_emit_hw_fma_ex/12, xa_be_x64_emit_v_fma/9, xa_be_x64_pack_movemask_loop/6, xa_be_x64_emit_v_movemask/8, xa_be_x64_simd_red_float_step/6, xa_be_x64_simd_red_float_loop/9, xa_be_x64_simd_red_int_loop/8, xa_be_x64_emit_v_reduce/8, xa_be_x64_cmp_op_p/1, xa_be_x64_cmp_op_cc/1, xa_be_x64_sel_op_gpr/4, xa_be_x64_sel_arm_ok_p/4, xa_be_x64_const_flags_safe_p/1, xa_be_x64_emit_sel_load_gpr/5, xa_be_x64_emit_sel_cmov/7, xa_be_x64_emit_sel_branch/9, xa_be_x64_emit_select/9, xa_be_x64_emit_memcpy_imm_qwords/3, xa_be_x64_emit_memcpy_imm_bytes/3, xa_be_x64_emit_memcpy_imm/3, xa_be_x64_v_op_xid/4, xa_be_x64_v_bytes/1, xa_be_x64_v_binop_opc/3, xa_be_x64_v_fast_binop/9, xa_be_x64_v_float_p/1, xa_be_x64_v_fast_fma/7, xa_be_x64_v_fast_broadcast/7, xa_be_x64_emit_v_fast/9, xa_be_x64_v_fast_extract/9, xa_be_x64_v_wide_inst_p/4, xa_be_x64_emit_v_extract_mem/10, xa_be_x64_emit_v_widen_mem/8, xa_be_x64_emit_v_widen_lanes/7, xa_be_x64_wide_ty_p/1, xa_be_x64_wide_ops_p/2, xa_be_x64_wide_params_p/1, xa_be_x64_wide_tys_p/1, xa_be_x64_wide_dsts_p/1, xa_be_x64_call_op_p/1, xa_be_x64_wide_abi_site/1, xa_be_x64_wide_abi_blks/4, xa_be_x64_wide_abi_insts/4, xa_be_x64_cas64_p/1, xa_be_x64_emit_cas64_core/10, xa_be_x64_lower_inst/5, xa_be_x64_lower_inst_op/8, xa_be_x64_sys_num/1, xa_be_x64_lower_inst_op_lr/19, xa_be_x64_lower_inst_op_lb/19, xa_be_x64_lower_inst_op_lc/19, xa_be_x64_lower_inst_op_lf/19, xa_be_x64_lower_inst_op_lm/19, xa_be_x64_lower_inst_op_lx/19, xa_be_x64_lower_inst_op_lz/19, xa_be_x64_lower_inst_op_lu/19, xa_be_x64_emit_divrem_signed/5, xa_be_x64_lower_inst_op_lp/19, xa_be_x64_lower_inst_op_ln/19, xa_be_x64_lower_inst_op_lt/19, xa_be_x64_lower_inst_op_ls/19, xa_be_x64_lower_inst_op_la/19, xa_be_x64_lower_inst_op_ll/19, xa_be_x64_lower_inst_op_v/19, xa_be_x64_lower_inst_op_h/19, xa_be_x64_lower_call_op/11]).

%% Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated.
xa_be_x64_emit_scrub_list(Locs, Fr, St) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> St;
        false ->
            Xloc = xa_be_x64_resolve_loc(al_car(Locs), Fr),
            xa_be_x64_emit_scrub_list(
                al_cdr(Locs),
                Fr,
                xa_be_x64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, St)
            )
    end.

%% Look up the list of GC locations to scrub at a given arena-exit instruction position.
xa_be_x64_find_scrub_locs(AePos, Plan) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Plan)) =:= AePos) of
            true -> al_nth(1, al_car(Plan));
            false -> xa_be_x64_find_scrub_locs(AePos, al_cdr(Plan))
        end
    end.

%% Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations.
xa_be_x64_move_stage_to_dsts(Dsts, Idx, Argc, Fr, LocMap, Vmap, St) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> St;
        false ->
            D = al_car(Dsts),
            Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(D), LocMap, Vmap, Fr),
            St1 = case (Idx < Argc) of
                true -> xa_be_x64_mov_xloc(Xloc, al_cons(mem, xa_be_x64_stage_slot_off(Fr, Idx)), Fr, St);
                false -> xa_be_x64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, St)
            end,
            xa_be_x64_move_stage_to_dsts(al_cdr(Dsts), al_wrap((Idx + 1)), Argc, Fr, LocMap, Vmap, St1)
    end.

%% Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi).
xa_be_x64_emit_arena_exit(Dsts, Args, Ipos, RaRes, LocMap, Vmap, Fr, DataMap, St) ->
    Nd = xa_list_len(Dsts),
    Slocs = xa_be_x64_find_scrub_locs(Ipos, xa_air_ra_res_scrub_plan(RaRes)),
    case (Nd =< 1) of
        true ->
            St1 = case (is_list(Args) andalso Args =/= []) of
                true -> xa_be_x64_load_op_gpr(al_car(Args), 7, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> xa_be_x64_emit([4, 7, 7], St)
            end,
            St2 = xa_be_x64_emit_scrub_list(Slocs, Fr, St1),
            St3 = begin
                _Th1 = St2,
                _Th2 = xa_be_x64_emit([4, 11, 0], _Th1),
                _Th3 = xa_be_x64_emit([71, 224, 11], _Th2),
                xa_be_x64_emit([9, "rt_arena_exit"], _Th3)
            end,
            case (Nd =:= 1) of
                true -> xa_be_x64_store_gpr(xa_be_x64_vreg_loc(xa_air_v_dst_name(al_car(Dsts)), LocMap, Vmap, Fr), 0, St3);
                false -> St3
            end;
        false ->
            Argc = xa_list_len(Args),
            _Th1_1 = St,
            _Th2_1 = xa_be_x64_stage_args_loop(Args, 0, xa_be_x64_fr_stage_start(Fr), LocMap, Vmap, Fr, DataMap, _Th1_1),
            _Th3_1 = xa_be_x64_emit_scrub_list(Slocs, Fr, _Th2_1),
            _Th4 = xa_be_x64_emit([9, "rt_arena_exit_mv"], _Th3_1),
            _Th5 = xa_be_x64_move_stage_to_dsts(Dsts, 0, Argc, Fr, LocMap, Vmap, _Th4),
            xa_be_x64_scrub_stage_slots(Argc, Fr, _Th5)
    end.

%% Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
%% thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
xa_be_x64_emit_catch_enter(Args, BlkLblMap, Bmap, St) ->
    Bref = al_car(Args),
    Hbid = maps:get(xa_air_v_op_arg1(Bref), Bmap, nil),
    Hlbl = xa_be_x64_block_label(BlkLblMap, Hbid),
    LzR = xa_be_x64_new_lbl(".Lctz_", St),
    Lzer = al_car(LzR),
    LpR = xa_be_x64_new_lbl(".Lctp_", al_cdr(LzR)),
    Lpush = al_car(LpR),
    LeR = xa_be_x64_new_lbl(".Lcte_", al_cdr(LpR)),
    Lerr = al_car(LeR),
    _Th1 = al_cdr(LeR),
    _Th2 = xa_be_x64_emit([70, 1, 208], _Th1),
    _Th3 = xa_be_x64_emit([10, 1, 0], _Th2),
    _Th4 = xa_be_x64_emit([5, "e", Lzer], _Th3),
    _Th5 = xa_be_x64_emit([14, 2, 1, 32], _Th4),
    _Th6 = xa_be_x64_emit([70, 0, 0], _Th5),
    _Th7 = xa_be_x64_emit([11, 0, 63392], _Th6),
    _Th8 = xa_be_x64_emit([22, 2, 0], _Th7),
    _Th9 = xa_be_x64_emit([5, "ae", Lerr], _Th8),
    _Th10 = xa_be_x64_emit_cold([0, Lerr], _Th9),
    _Th11 = xa_be_x64_emit_cold([9, "rt_err_catch_depth"], _Th10),
    _Th12 = xa_be_x64_emit_cold([75], _Th11),
    _Th13 = xa_be_x64_emit([7, Lpush], _Th12),
    _Th14 = xa_be_x64_emit([0, Lzer], _Th13),
    _Th15 = xa_be_x64_emit([70, 2, 0], _Th14),
    _Th16 = xa_be_x64_emit([11, 2, 8704], _Th15),
    _Th17 = xa_be_x64_emit([0, Lpush], _Th16),
    _Th18 = xa_be_x64_emit([3, 2, 0, 1], _Th17),
    _Th19 = xa_be_x64_emit([3, 2, 8, 5], _Th18),
    _Th20 = xa_be_x64_emit([3, 2, 16, 4], _Th19),
    _Th21 = xa_be_x64_emit([15, 0, Hlbl], _Th20),
    _Th22 = xa_be_x64_emit([3, 2, 24, 0], _Th21),
    xa_be_x64_emit([71, 208, 2], _Th22).

%% Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required).
xa_be_x64_emit_clz_clean(DstXloc, OpA, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> 11
    end,
    Ag = case (xa_air_v_op_tag(OpA) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
        false -> -1
    end,
    SrcR = case ((Ag >= 0) andalso (not (Ag =:= RD))) of
        true -> Ag;
        false -> 11
    end,
    LzeroR = xa_be_x64_new_lbl(".Lclz0_", St),
    Lzero = al_car(LzeroR),
    LdnR = xa_be_x64_new_lbl(".Lclzd_", al_cdr(LzeroR)),
    Ldn = al_car(LdnR),
    St0 = case (SrcR =:= Ag) of
        true -> al_cdr(LdnR);
        false -> xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, al_cdr(LdnR))
    end,
    case ((not (RD =:= 11)) andalso (not (SrcR =:= 11))) of
        true -> _Th1 = St0,
        _Th2 = xa_be_x64_emit([4, 11, 127], _Th1),
        _Th3 = xa_be_x64_emit([139, RD, SrcR], _Th2),
        _Th4 = xa_be_x64_emit([76, "e", RD, 11], _Th3),
        _Th5 = xa_be_x64_emit([33, RD, 63], _Th4),
        xa_be_x64_store_gpr(DstXloc, RD, _Th5);
        false -> case (not (RD =:= 11)) of
            true -> _Th1_1 = St0,
            _Th2_1 = xa_be_x64_emit([4, RD, 127], _Th1_1),
            _Th3_1 = xa_be_x64_emit([139, 11, 11], _Th2_1),
            _Th4_1 = xa_be_x64_emit([76, "ne", RD, 11], _Th3_1),
            _Th5_1 = xa_be_x64_emit([33, RD, 63], _Th4_1),
            xa_be_x64_store_gpr(DstXloc, RD, _Th5_1);
            false -> _Th1_2 = St0,
            _Th2_2 = xa_be_x64_emit([28, SrcR, SrcR], _Th1_2),
            _Th3_2 = xa_be_x64_emit([5, "e", Lzero], _Th2_2),
            _Th4_2 = xa_be_x64_emit([139, RD, SrcR], _Th3_2),
            _Th5_2 = xa_be_x64_emit([33, RD, 63], _Th4_2),
            _Th6 = xa_be_x64_emit([7, Ldn], _Th5_2),
            _Th7 = xa_be_x64_emit([0, Lzero], _Th6),
            _Th8 = xa_be_x64_emit([4, RD, 64], _Th7),
            _Th9 = xa_be_x64_emit([0, Ldn], _Th8),
            xa_be_x64_store_gpr(DstXloc, RD, _Th9)
        end
    end.

%% Load an operand into an XMM register, pooling `imm-f` constants and narrowing to f32 via cvtsd2ss when ety is "f32".
xa_be_x64_load_op_xmm_typed(Op, Ety, Xreg, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_load_op_xmm_pooled(Op, Ety, Xreg, LocMap, Vmap, Fr, DataMap, St).

%% Encode AVX2 `vpcmpgtb ymm_dst, ymm_src1, ymm_src2` (3-byte VEX `C4 b1 b2 64 ModRM`) padded with a 3-byte NOP
%% (`0F 1F 00`) as a positive 56-bit fixnum for opcode 46 (`quad-data`).
% local
xa_be_x64_vpcmpgtb_q64(Dst, Src1, Src2) ->
    Rb = case (Dst >= 8) of
        true -> 0;
        false -> 1
    end,
    Bb = case (Src2 >= 8) of
        true -> 0;
        false -> 1
    end,
    B1 = (al_wrap((Rb bsl 7)) bor (64 bor (al_wrap((Bb bsl 5)) bor 1))),
    B2 = (al_wrap((al_wrap((15 - Src1)) bsl 3)) bor 5),
    Modrm = (192 bor (al_wrap(((Dst band 7) bsl 3)) bor (Src2 band 7))),
    Lo = (196 bor (al_wrap((B1 bsl 8)) bor (al_wrap((B2 bsl 16)) bor al_wrap((100 bsl 24))))),
    Hi = (Modrm bor 2035456),
    (Lo bor al_wrap((Hi bsl 32))).

%% Encode AVX2 `vpcmpgtd ymm_dst, ymm_src1, ymm_src2` (3-byte VEX `C4 b1 b2 66 ModRM` + 3-byte NOP `0F 1F 00`).
% local
xa_be_x64_vpcmpgtd_q64(Dst, Src1, Src2) ->
    Rb = case (Dst >= 8) of
        true -> 0;
        false -> 1
    end,
    Bb = case (Src2 >= 8) of
        true -> 0;
        false -> 1
    end,
    B1 = (al_wrap((Rb bsl 7)) bor (64 bor (al_wrap((Bb bsl 5)) bor 1))),
    B2 = (al_wrap((al_wrap((15 - Src1)) bsl 3)) bor 5),
    Modrm = (192 bor (al_wrap(((Dst band 7) bsl 3)) bor (Src2 band 7))),
    Lo = (196 bor (al_wrap((B1 bsl 8)) bor (al_wrap((B2 bsl 16)) bor al_wrap((102 bsl 24))))),
    Hi = (Modrm bor 2035456),
    (Lo bor al_wrap((Hi bsl 32))).

%% Encode AVX `vmovmskps r32, ymm_src` (3-byte VEX `C4 b1 7C 50 ModRM` + 3-byte NOP `0F 1F 00`).
% local
xa_be_x64_vmovmskps_q64(Dg, Sx) ->
    Rb = case (Dg >= 8) of
        true -> 0;
        false -> 1
    end,
    Bb = case (Sx >= 8) of
        true -> 0;
        false -> 1
    end,
    B1 = (al_wrap((Rb bsl 7)) bor (64 bor (al_wrap((Bb bsl 5)) bor 1))),
    Modrm = (192 bor (al_wrap(((Dg band 7) bsl 3)) bor (Sx band 7))),
    Lo = (196 bor (al_wrap((B1 bsl 8)) bor (al_wrap((124 bsl 16)) bor al_wrap((80 bsl 24))))),
    Hi = (Modrm bor 2035456),
    (Lo bor al_wrap((Hi bsl 32))).

%% Encode AVX `vmovmskpd r32, ymm_src` (3-byte VEX `C4 b1 7D 50 ModRM` + 3-byte NOP `0F 1F 00`).
% local
xa_be_x64_vmovmskpd_q64(Dg, Sx) ->
    Rb = case (Dg >= 8) of
        true -> 0;
        false -> 1
    end,
    Bb = case (Sx >= 8) of
        true -> 0;
        false -> 1
    end,
    B1 = (al_wrap((Rb bsl 7)) bor (64 bor (al_wrap((Bb bsl 5)) bor 1))),
    Modrm = (192 bor (al_wrap(((Dg band 7) bsl 3)) bor (Sx band 7))),
    Lo = (196 bor (al_wrap((B1 bsl 8)) bor (al_wrap((125 bsl 16)) bor al_wrap((80 bsl 24))))),
    Hi = (Modrm bor 2035456),
    (Lo bor al_wrap((Hi bsl 32))).

%% Encode AVX `vcmppd ymm_dst, ymm_src1, ymm_src2, imm` prefixed with canonical 2-byte NOP `66 90`
%% with `imm` in `{0 (EQ_OQ), 1 (LT_OS)}` (< 8, so the 8-byte word fits strictly inside a positive 57-bit fixnum).
% local
xa_be_x64_vcmppd_q64(Dst, Src1, Src2, Imm) ->
    Rb = case (Dst >= 8) of
        true -> 0;
        false -> 1
    end,
    Bb = case (Src2 >= 8) of
        true -> 0;
        false -> 1
    end,
    B1 = (al_wrap((Rb bsl 7)) bor (64 bor (al_wrap((Bb bsl 5)) bor 1))),
    B2 = (al_wrap((al_wrap((15 - Src1)) bsl 3)) bor 5),
    Modrm = (192 bor (al_wrap(((Dst band 7) bsl 3)) bor (Src2 band 7))),
    Lo = (102 bor (al_wrap((144 bsl 8)) bor (al_wrap((196 bsl 16)) bor al_wrap((B1 bsl 24))))),
    Hi = (B2 bor (al_wrap((194 bsl 8)) bor (al_wrap((Modrm bsl 16)) bor al_wrap((Imm bsl 24))))),
    (Lo bor al_wrap((Hi bsl 32))).

%% Float/SIMD binary op helper on XMM (dst = op-a op op-b; preserves operand order for NaN payload parity;
%% `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore).
xa_be_x64_emit_xmm_binop_ex(XxOp, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St, Ety, F32CvtP, Simd16P) ->
    Dx = xa_be_x64_op_xmm_id(DstXloc),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    AXloc = case (xa_air_v_op_tag(OpA) =:= var) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bx = case al_truthy(BVarP) of
        true -> xa_be_x64_op_xmm_id(BXloc);
        false -> -1
    end,
    Ax = case (AXloc =:= nil orelse AXloc =:= []) of
        true -> -1;
        false -> xa_be_x64_op_xmm_id(AXloc)
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    LdOp = case (al_truthy(Simd16P) orelse al_truthy(xa_be_x64_fr_has_simd(Fr))) of
        true -> 97;
        false -> 95
    end,
    StOp = case (al_truthy(Simd16P) orelse al_truthy(xa_be_x64_fr_has_simd(Fr))) of
        true -> 98;
        false -> 96
    end,
    ImmBF32 = ((Ety =:= "f32") andalso (not al_truthy(BVarP))),
    RD = case (Dx >= 0) of
        true -> Dx;
        false ->
            xa_be_x64_pick_xmm_temp(
                case (Bx >= 0) of
                    true -> [Bx];
                    false -> nil
                end
            )
    end,
    St0 = case (Dx < 0) of
        true -> xa_be_x64_emit_xmm_tmp_save_op(Fr, StOp, Tmp0, RD, St);
        false -> St
    end,
    case (al_truthy(F32CvtP) orelse
        al_truthy(ImmBF32) orelse
        ((Bx >= 0) andalso (Bx =:= RD) andalso (not (AXloc =:= BXloc)))) of
        true -> T1 = xa_be_x64_pick_xmm_temp(
            [
                RD,
                case (Ax >= 0) of
                    true -> Ax;
                    false -> -1
                end,
                case (Bx >= 0) of
                    true -> Bx;
                    false -> -1
                end
            ]
        ),
        S1 = begin
            _Th1 = St0,
            _Th2 = xa_be_x64_emit_xmm_tmp_save_op(Fr, StOp, Tmp1, T1, _Th1),
            _Th3 = xa_be_x64_load_op_xmm_typed(OpB, Ety, T1, LocMap, Vmap, Fr, DataMap, _Th2),
            xa_be_x64_load_op_xmm_typed(OpA, Ety, RD, LocMap, Vmap, Fr, DataMap, _Th3)
        end,
        S2 = case al_truthy(F32CvtP) of
            true ->
                _Th1_1 = S1,
                _Th2_1 = xa_be_x64_emit([116, RD, RD], _Th1_1),
                _Th3_1 = xa_be_x64_emit([116, T1, T1], _Th2_1),
                _Th4 = xa_be_x64_emit([XxOp, RD, T1], _Th3_1),
                xa_be_x64_emit([117, RD, RD], _Th4);
            false -> xa_be_x64_emit([XxOp, RD, T1], S1)
        end,
        S3 = begin
            _Th1_2 = S2,
            _Th2_2 = xa_be_x64_emit_xmm_tmp_rest_op(Fr, LdOp, T1, Tmp1, _Th1_2),
            xa_be_x64_store_xmm(DstXloc, RD, Fr, _Th2_2)
        end,
        case (Dx < 0) of
            true -> xa_be_x64_emit_xmm_tmp_rest_op(Fr, LdOp, RD, Tmp0, S3);
            false -> S3
        end;
        false -> St1 = xa_be_x64_load_op_xmm_typed(OpA, Ety, RD, LocMap, Vmap, Fr, DataMap, St0),
        St2 = case (Bx >= 0) of
            true -> xa_be_x64_emit([XxOp, RD, Bx], St1);
            false ->
                T1_1 = xa_be_x64_pick_xmm_temp([RD]),
                _Th1_3 = St1,
                _Th2_3 = xa_be_x64_emit_xmm_tmp_save_op(Fr, StOp, Tmp1, T1_1, _Th1_3),
                _Th3_2 = xa_be_x64_load_op_xmm_typed(OpB, Ety, T1_1, LocMap, Vmap, Fr, DataMap, _Th2_3),
                _Th4_1 = xa_be_x64_emit([XxOp, RD, T1_1], _Th3_2),
                xa_be_x64_emit_xmm_tmp_rest_op(Fr, LdOp, T1_1, Tmp1, _Th4_1)
        end,
        St3 = xa_be_x64_store_xmm(DstXloc, RD, Fr, St2),
        case (Dx < 0) of
            true -> xa_be_x64_emit_xmm_tmp_rest_op(Fr, LdOp, RD, Tmp0, St3);
            false -> St3
        end
    end.

%% Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
%% without clobbering live XMM vregs, returning the normalized predicate.
xa_be_x64_emit_fcmp_flags(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    HasPred = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')),
    Pred0 = case al_truthy(HasPred) of
        true -> string:lowercase(xa_air_v_op_arg1(al_car(Args)));
        false -> "eq"
    end,
    Pred = case (Pred0 =:= "==") of
        true -> "eq";
        false -> case (Pred0 =:= "!=") of
            true -> "une";
            false -> case (Pred0 =:= "<") of
                true -> "olt";
                false -> case (Pred0 =:= "<=") of
                    true -> "ole";
                    false -> case (Pred0 =:= ">") of
                        true -> "ogt";
                        false -> case (Pred0 =:= ">=") of
                            true -> "oge";
                            false -> Pred0
                        end
                    end
                end
            end
        end
    end,
    Rem = case al_truthy(HasPred) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpA = al_nth(0, Rem),
    OpB = al_nth(1, Rem),
    F32P = case xa_air_v_type_is_p(xa_air_v_op_type(OpA, Valtbl), "f32") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_v_type_is_p(xa_air_v_op_type(OpB, Valtbl), "f32")
    end,
    SwapP = ((Pred =:= "olt") orelse
        (Pred =:= "lt") orelse
        (Pred =:= "ole") orelse
        (Pred =:= "le") orelse
        (Pred =:= "ugt") orelse
        (Pred =:= "uge")),
    Lhs = case al_truthy(SwapP) of
        true -> OpB;
        false -> OpA
    end,
    Rhs = case al_truthy(SwapP) of
        true -> OpA;
        false -> OpB
    end,
    Lx = case (xa_air_v_op_tag(Lhs) =:= var) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Lhs), LocMap, Vmap, Fr));
        false -> -1
    end,
    Rx = case (xa_air_v_op_tag(Rhs) =:= var) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Rhs), LocMap, Vmap, Fr));
        false -> -1
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    NeedTl = case F32P of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (Lx < 0) end,
    NeedTr = case F32P of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> (Rx < 0) end,
    Tl = case (not al_truthy(NeedTl)) of
        true -> Lx;
        false ->
            xa_be_x64_pick_xmm_temp(
                case (Rx >= 0) of
                    true -> [Rx];
                    false -> nil
                end
            )
    end,
    Tr = case (not al_truthy(NeedTr)) of
        true -> Rx;
        false ->
            xa_be_x64_pick_xmm_temp(
                [
                    Tl,
                    case (Lx >= 0) of
                        true -> Lx;
                        false -> -1
                    end
                ]
            )
    end,
    S0 = case al_truthy(NeedTl) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0, Tl, _Th1),
            xa_be_x64_load_op_xmm_typed(
                Lhs,
                case al_truthy(F32P) of
                    true -> "f32";
                    false -> "f64"
                end,
                Tl,
                LocMap,
                Vmap,
                Fr,
                DataMap,
                _Th2
            );
        false -> St
    end,
    S0b = case al_truthy(F32P) of
        true -> xa_be_x64_emit([116, Tl, Tl], S0);
        false -> S0
    end,
    S1 = case al_truthy(NeedTr) of
        true ->
            _Th1_1 = S0b,
            _Th2_1 = xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp1, Tr, _Th1_1),
            xa_be_x64_load_op_xmm_typed(
                Rhs,
                case al_truthy(F32P) of
                    true -> "f32";
                    false -> "f64"
                end,
                Tr,
                LocMap,
                Vmap,
                Fr,
                DataMap,
                _Th2_1
            );
        false -> S0b
    end,
    S1b = case al_truthy(F32P) of
        true -> xa_be_x64_emit([116, Tr, Tr], S1);
        false -> S1
    end,
    S2 = xa_be_x64_emit([91, Tl, Tr], S1b),
    S3 = case al_truthy(NeedTr) of
        true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tr, 5, Tmp1, S2);
        false -> S2
    end,
    S4 = case al_truthy(NeedTl) of
        true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tl, 5, Tmp0, S3);
        false -> S3
    end,
    al_cons(Pred, S4).

%% Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR.
xa_be_x64_emit_fcmp(DstXloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Res = xa_be_x64_emit_fcmp_flags(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St),
    Pred = al_car(Res),
    S4 = al_cdr(Res),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    T0 = case (Dg < 0) of
        true -> xa_be_x64_pick_gpr_temp(nil);
        false -> -1
    end,
    Rd2 = case (Dg >= 0) of
        true -> Dg;
        false -> T0
    end,
    S5 = case (Dg < 0) of
        true -> xa_be_x64_emit([3, 5, Tmp0, Rd2], S4);
        false -> S4
    end,
    S6 = case ((Pred =:= "oeq") orelse (Pred =:= "eq")) of
        true -> _Th1 = S5,
        _Th2 = xa_be_x64_emit([140, "e", Rd2], _Th1),
        _Th3 = xa_be_x64_emit([141, Rd2], _Th2),
        _Th4 = xa_be_x64_emit([4, 11, 0], _Th3),
        xa_be_x64_emit([76, "b", Rd2, 11], _Th4);
        false -> case (Pred =:= "ueq") of
            true -> _Th1_1 = S5,
            _Th2_1 = xa_be_x64_emit([140, "e", Rd2], _Th1_1),
            xa_be_x64_emit([141, Rd2], _Th2_1);
            false -> case (Pred =:= "one") of
                true -> _Th1_2 = S5,
                _Th2_2 = xa_be_x64_emit([140, "ne", Rd2], _Th1_2),
                xa_be_x64_emit([141, Rd2], _Th2_2);
                false -> case ((Pred =:= "une") orelse (Pred =:= "ne")) of
                    true -> _Th1_3 = S5,
                    _Th2_3 = xa_be_x64_emit([140, "ne", Rd2], _Th1_3),
                    _Th3_1 = xa_be_x64_emit([141, Rd2], _Th2_3),
                    _Th4_1 = xa_be_x64_emit([4, 11, 1], _Th3_1),
                    xa_be_x64_emit([76, "b", Rd2, 11], _Th4_1);
                    false -> case ((Pred =:= "ult") orelse (Pred =:= "ugt")) of
                        true -> _Th1_4 = S5,
                        _Th2_4 = xa_be_x64_emit([140, "b", Rd2], _Th1_4),
                        xa_be_x64_emit([141, Rd2], _Th2_4);
                        false -> case ((Pred =:= "ule") orelse (Pred =:= "uge")) of
                            true -> _Th1_5 = S5,
                            _Th2_5 = xa_be_x64_emit([140, "be", Rd2], _Th1_5),
                            xa_be_x64_emit([141, Rd2], _Th2_5);
                            false -> case (Pred =:= "ord") of
                                true -> _Th1_6 = S5,
                                _Th2_6 = xa_be_x64_emit([140, "ae", Rd2], _Th1_6),
                                _Th3_2 = xa_be_x64_emit([141, Rd2], _Th2_6),
                                _Th4_2 = xa_be_x64_emit([4, 11, 1], _Th3_2),
                                xa_be_x64_emit([76, "ne", Rd2, 11], _Th4_2);
                                false -> case (Pred =:= "uno") of
                                    true -> _Th1_7 = S5,
                                    _Th2_7 = xa_be_x64_emit([140, "b", Rd2], _Th1_7),
                                    _Th3_3 = xa_be_x64_emit([141, Rd2], _Th2_7),
                                    _Th4_3 = xa_be_x64_emit([4, 11, 0], _Th3_3),
                                    xa_be_x64_emit([76, "ne", Rd2, 11], _Th4_3);
                                    false -> Cc = case ((Pred =:= "ole") orelse (Pred =:= "le") orelse (Pred =:= "oge") orelse (Pred =:= "ge")) of
                                        true -> "ae";
                                        false -> "a"
                                    end,
                                    _Th1_8 = S5,
                                    _Th2_8 = xa_be_x64_emit([140, Cc, Rd2], _Th1_8),
                                    xa_be_x64_emit([141, Rd2], _Th2_8)
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    case (Dg >= 0) of
        true -> S6;
        false ->
            _Th1_9 = S6,
            _Th2_9 = xa_be_x64_store_gpr(DstXloc, Rd2, _Th1_9),
            xa_be_x64_emit([2, Rd2, 5, Tmp0], _Th2_9)
    end.

%% Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
%% OSXSAVE/XGETBV YMM state) returning 0/1.
xa_be_x64_emit_cpuid_bit(Leaf, Subleaf, RegId, Mask, NeedXgetbv, D0Xloc, Fr, St) ->
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    LfailR = xa_be_x64_new_lbl(".Lcpf_", St),
    Lfail = al_car(LfailR),
    LdoneR = xa_be_x64_new_lbl(".Lcpd_", al_cdr(LfailR)),
    Ldone = al_car(LdoneR),
    IsExt = (Leaf >= 2147483648),
    St1 = begin
        _Th1 = al_cdr(LdoneR),
        _Th2 = xa_be_x64_emit([3, 5, Tmp0, 3], _Th1),
        _Th3 = xa_be_x64_emit(
            [
                4,
                0,
                case al_truthy(IsExt) of
                    true -> 2147483648;
                    false -> 0
                end
            ],
            _Th2
        ),
        _Th4 = xa_be_x64_emit([103], _Th3),
        _Th5 = xa_be_x64_emit([4, 11, Leaf], _Th4),
        _Th6 = xa_be_x64_emit([22, 0, 11], _Th5),
        xa_be_x64_emit([5, "b", Lfail], _Th6)
    end,
    St2 = case al_truthy(NeedXgetbv) of
        true ->
            _Th1_1 = St1,
            _Th2_1 = xa_be_x64_emit([4, 0, 1], _Th1_1),
            _Th3_1 = xa_be_x64_emit([103], _Th2_1),
            _Th4_1 = xa_be_x64_emit([31, 1, 402653184], _Th3_1),
            _Th5_1 = xa_be_x64_emit([10, 1, 402653184], _Th4_1),
            _Th6_1 = xa_be_x64_emit([5, "ne", Lfail], _Th5_1),
            _Th7 = xa_be_x64_emit([27, 1, 1], _Th6_1),
            _Th8 = xa_be_x64_emit([104], _Th7),
            _Th9 = xa_be_x64_emit([31, 0, 6], _Th8),
            _Th10 = xa_be_x64_emit([10, 0, 6], _Th9),
            xa_be_x64_emit([5, "ne", Lfail], _Th10);
        false -> St1
    end,
    St3 = begin
        _Th1_2 = St2,
        _Th2_2 = xa_be_x64_emit([4, 0, Leaf], _Th1_2),
        _Th3_2 = xa_be_x64_emit([4, 1, Subleaf], _Th2_2),
        _Th4_2 = xa_be_x64_emit([103], _Th3_2),
        _Th5_2 = xa_be_x64_emit([4, 11, Mask], _Th4_2),
        _Th6_2 = xa_be_x64_emit([28, RegId, 11], _Th5_2),
        _Th7_1 = xa_be_x64_emit([5, "e", Lfail], _Th6_2),
        _Th8_1 = xa_be_x64_emit([4, 11, 1], _Th7_1),
        _Th9_1 = xa_be_x64_emit([7, Ldone], _Th8_1),
        _Th10_1 = xa_be_x64_emit([0, Lfail], _Th9_1),
        _Th11 = xa_be_x64_emit([4, 11, 0], _Th10_1),
        _Th12 = xa_be_x64_emit([0, Ldone], _Th11),
        xa_be_x64_emit([2, 3, 5, Tmp0], _Th12)
    end,
    xa_be_x64_store_gpr(D0Xloc, 11, St3).

%% Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt) by CPUID,
%% and `avx2-fma` (the vectorizer's 256-bit arm select) as one load of the cached startup flag `rt_has_avx2_fma` (AVX2 +
%% FMA + OS-enabled YMM state, see m4b_detect_cpu_features), which clobbers no register beyond the destination.
xa_be_x64_emit_cpu_has(D0Xloc, Args, Fr, St) ->
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_car(Args);
        false -> nil
    end,
    Raw = case ((not (A0 =:= nil orelse A0 =:= [])) andalso is_list(xa_air_v_op_arg1(A0))) of
        true -> string:lowercase(xa_air_v_op_arg1(A0));
        false -> ""
    end,
    Dg = xa_be_x64_op_gpr_id(D0Xloc),
    case ((Raw =:= "avx2-fma") orelse (Raw =:= "f16c")) of
        true -> Label = case (Raw =:= "f16c") of
            true -> "rt_has_f16c";
            false -> "rt_has_avx2_fma"
        end,
        case (Dg >= 0) of
            true -> xa_be_x64_emit([16, Dg, Label], St);
            false ->
                _Th1 = St,
                _Th2 = xa_be_x64_emit([16, 11, Label], _Th1),
                xa_be_x64_store_gpr(D0Xloc, 11, _Th2)
        end;
        false -> case (Raw =:= "sse2") of
            true -> xa_be_x64_emit_cpuid_bit(1, 0, 2, 67108864, nil, D0Xloc, Fr, St);
            false -> case (Raw =:= "sse4.2") of
                true -> xa_be_x64_emit_cpuid_bit(1, 0, 1, 1048576, nil, D0Xloc, Fr, St);
                false -> case (Raw =:= "popcnt") of
                    true -> xa_be_x64_emit_cpuid_bit(1, 0, 1, 8388608, nil, D0Xloc, Fr, St);
                    false -> case (Raw =:= "fma") of
                        true -> xa_be_x64_emit_cpuid_bit(1, 0, 1, 4096, true, D0Xloc, Fr, St);
                        false -> case (Raw =:= "avx2") of
                            true -> xa_be_x64_emit_cpuid_bit(7, 0, 3, 32, true, D0Xloc, Fr, St);
                            false -> case ((Raw =:= "bmi1") orelse (Raw =:= "tzcnt")) of
                                true -> xa_be_x64_emit_cpuid_bit(7, 0, 3, 8, nil, D0Xloc, Fr, St);
                                false -> case (Raw =:= "bmi2") of
                                    true -> xa_be_x64_emit_cpuid_bit(7, 0, 3, 256, nil, D0Xloc, Fr, St);
                                    false -> case (Raw =:= "lzcnt") of
                                        true -> xa_be_x64_emit_cpuid_bit(2147483649, 0, 1, 32, nil, D0Xloc, Fr, St);
                                        false -> xa_be_x64_store_const_xloc(D0Xloc, ['imm-i', 0], nil, nil, St)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`).
xa_be_x64_emit_tc_load(DstXloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    Sname = xa_air_v_tc_slot_name(al_car(Rem)),
    Sinfo = xa_air_tc_slot_info(Sname),
    Off = al_nth(0, Sinfo),
    HasIdx = (xa_list_len(Rem) >= 2),
    OpIdx = case al_truthy(HasIdx) of
        true -> al_nth(1, Rem);
        false -> nil
    end,
    IdxImm = case al_truthy(HasIdx) of
        true ->
            case (xa_air_v_op_tag(OpIdx) =:= 'imm-i') of
                true ->
                    xa_be_x64_i32_fits((Off + (8 * xa_air_v_op_arg1(OpIdx))));
                false -> nil
            end;
        false -> nil
    end,
    EffOff = case al_truthy(IdxImm) of
        true -> (Off + (8 * xa_air_v_op_arg1(OpIdx)));
        false -> Off
    end,
    case ((not al_truthy(HasIdx)) orelse al_truthy(IdxImm)) of
        true ->
            case al_truthy(xa_air_v_float_type_p(D0Ty)) of
                true ->
                    Dx = xa_be_x64_op_xmm_id(DstXloc),
                    case (Dx >= 0) of
                        true ->
                            _Th1 = St,
                            _Th2 = xa_be_x64_emit([70, 11, EffOff], _Th1),
                            xa_be_x64_emit([79, Dx, 11], _Th2);
                        false ->
                            _Th1_1 = St,
                            _Th2_1 = xa_be_x64_emit([70, 11, EffOff], _Th1_1),
                            xa_be_x64_store_gpr(DstXloc, 11, _Th2_1)
                    end;
                false ->
                    Dg = xa_be_x64_op_gpr_id(DstXloc),
                    case (Dg >= 0) of
                        true -> xa_be_x64_emit([70, Dg, EffOff], St);
                        false ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_emit([70, 11, EffOff], _Th1_2),
                            xa_be_x64_store_gpr(DstXloc, 11, _Th2_2)
                    end
            end;
        false ->
            Dg_1 = xa_be_x64_op_gpr_id(DstXloc),
            Areg = xa_be_x64_pick_gpr_temp(
                case (Dg_1 >= 0) of
                    true -> [Dg_1];
                    false -> nil
                end
            ),
            T0 = xa_be_x64_pick_gpr_temp(
                case (Dg_1 >= 0) of
                    true -> [Dg_1, Areg];
                    false -> [Areg]
                end
            ),
            Tmp0 = xa_be_x64_fr_tmp0(Fr),
            Tmp1 = xa_be_x64_fr_tmp1(Fr),
            Mty = case al_truthy(xa_air_v_float_type_p(D0Ty)) of
                true -> "f64";
                false -> "i64"
            end,
            _Th1_3 = St,
            _Th2_3 = xa_be_x64_emit([3, 5, Tmp0, Areg], _Th1_3),
            _Th3 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th2_3),
            _Th4 = xa_be_x64_load_op_gpr(OpIdx, Areg, LocMap, Vmap, Fr, nil, DataMap, _Th3),
            _Th5 = xa_be_x64_emit([34, Areg, 3], _Th4),
            _Th6 = xa_be_x64_emit([70, T0, 0], _Th5),
            _Th7 = xa_be_x64_emit([23, Areg, T0], _Th6),
            _Th8 = xa_be_x64_emit([2, T0, 5, Tmp1], _Th7),
            _Th9 = xa_be_x64_load_from_mem(DstXloc, Mty, Areg, Off, Fr, _Th8),
            xa_be_x64_emit([2, Areg, 5, Tmp0], _Th9)
    end.

%% Emit a direct store into thread-context slot `[gs:off]` from a GPR, XMM register, i32 immediate, or materialized operand.
xa_be_x64_emit_tc_store_direct(Off, OpV, LocMap, Vmap, Fr, DataMap, St) ->
    VVarP = (xa_air_v_op_tag(OpV) =:= var),
    Vxloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpV), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(Vxloc);
        false -> -1
    end,
    Vx = case al_truthy(VVarP) of
        true -> xa_be_x64_op_xmm_id(Vxloc);
        false -> -1
    end,
    case (Vg >= 0) of
        true -> xa_be_x64_emit([71, Off, Vg], St);
        false -> case (Vx >= 0) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_emit([80, 11, Vx], _Th1),
            xa_be_x64_emit([71, Off, 11], _Th2);
            false -> Imm32 = xa_be_x64_const_i32_if_ok(OpV, nil, DataMap),
            case (not (Imm32 =:= nil orelse Imm32 =:= [])) of
                true -> xa_be_x64_emit([150, Off, Imm32], St);
                false ->
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpV, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_x64_emit([71, Off, 11], _Th2_1)
            end
        end
    end.

%% Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed).
xa_be_x64_emit_tc_store(Args, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    Sname = xa_air_v_tc_slot_name(al_car(Rem)),
    Sinfo = xa_air_tc_slot_info(Sname),
    Off = al_nth(0, Sinfo),
    Nrem = xa_list_len(Rem),
    case (Nrem =:= 2) of
        true -> xa_be_x64_emit_tc_store_direct(Off, al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, St);
        false ->
            OpIdx = al_nth(1, Rem),
            OpV = al_nth(2, Rem),
            IdxImm = case (xa_air_v_op_tag(OpIdx) =:= 'imm-i') of
                true ->
                    xa_be_x64_i32_fits((Off + (8 * xa_air_v_op_arg1(OpIdx))));
                false -> nil
            end,
            Vg = case (xa_air_v_op_tag(OpV) =:= var) of
                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpV), LocMap, Vmap, Fr));
                false -> -1
            end,
            Mty = case al_truthy(HasTy) of
                true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                false -> "i64"
            end,
            case al_truthy(IdxImm) of
                true ->
                    xa_be_x64_emit_tc_store_direct(
                        (Off + (8 * xa_air_v_op_arg1(OpIdx))),
                        OpV,
                        LocMap,
                        Vmap,
                        Fr,
                        DataMap,
                        St
                    );
                false ->
                    Areg = xa_be_x64_pick_gpr_temp(
                        case (Vg >= 0) of
                            true -> [Vg];
                            false -> nil
                        end
                    ),
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([3, 5, Tmp0, Areg], _Th1),
                    _Th3 = xa_be_x64_load_op_gpr(OpIdx, Areg, LocMap, Vmap, Fr, nil, DataMap, _Th2),
                    _Th4 = xa_be_x64_emit([34, Areg, 3], _Th3),
                    _Th5 = xa_be_x64_emit([70, 11, 0], _Th4),
                    _Th6 = xa_be_x64_emit([23, Areg, 11], _Th5),
                    _Th7 = xa_be_x64_store_to_mem(Mty, Areg, Off, OpV, nil, LocMap, Vmap, Fr, DataMap, _Th6),
                    xa_be_x64_emit([2, Areg, 5, Tmp0], _Th7)
            end
    end.

%% Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation.
xa_be_x64_sub64_mask(Mty) ->
    case ((Mty =:= "b1") orelse (Mty =:= "i8")) of
        true -> 255;
        false -> case (Mty =:= "i16") of
            true -> 65535;
            false -> 4294967295
        end
    end.

%% Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword
xa_be_x64_emit_sub64_atomic(Kind, Mty, Dsts, Args, LocMap, Vmap, Fr, DataMap, St) ->
    OpBase = al_nth(0, Args),
    OpOff = al_nth(1, Args),
    IsCas = (Kind =:= "cas"),
    IsXadd = (Kind =:= "xadd"),
    IsStore = (Kind =:= "store"),
    OpOld = case al_truthy(IsCas) of
        true -> al_nth(2, Args);
        false -> nil
    end,
    OpVal = case al_truthy(IsCas) of
        true -> al_nth(3, Args);
        false -> al_nth(2, Args)
    end,
    Mask = xa_be_x64_sub64_mask(Mty),
    D0Xloc = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(0, Dsts)), LocMap, Vmap, Fr);
        false -> nil
    end,
    D1Xloc = case (al_truthy(IsCas) andalso (xa_list_len(Dsts) >= 2)) of
        true -> xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr);
        false -> nil
    end,
    D0g = case (D0Xloc =:= nil orelse D0Xloc =:= []) of
        true -> -1;
        false -> xa_be_x64_op_gpr_id(D0Xloc)
    end,
    D1g = case (D1Xloc =:= nil orelse D1Xloc =:= []) of
        true -> -1;
        false -> xa_be_x64_op_gpr_id(D1Xloc)
    end,
    SaveRax = ((not (D0g =:= 0)) andalso (not (D1g =:= 0))),
    T0 = xa_be_x64_pick_gpr_temp([0, 1]),
    T1 = xa_be_x64_pick_gpr_temp([0, 1, T0]),
    T2 = xa_be_x64_pick_gpr_temp([0, 1, T0, T1]),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp2 = xa_be_x64_fr_tmp2(Fr),
    Tmp3 = xa_be_x64_fr_tmp3(Fr),
    LloopR = xa_be_x64_new_lbl(".Ls64lp_", St),
    Lloop = al_car(LloopR),
    LfailR = xa_be_x64_new_lbl(".Ls64fl_", al_cdr(LloopR)),
    Lfail = al_car(LfailR),
    LdoneR = xa_be_x64_new_lbl(".Ls64dn_", al_cdr(LfailR)),
    Ldone = al_car(LdoneR),
    S0 = begin
        _Th1 = al_cdr(LdoneR),
        _Th2 = xa_be_x64_emit([18, 1], _Th1),
        _Th3 = xa_be_x64_emit([18, T0], _Th2),
        _Th4 = xa_be_x64_emit([18, T1], _Th3),
        xa_be_x64_emit([18, T2], _Th4)
    end,
    S0b = case al_truthy(SaveRax) of
        true -> xa_be_x64_emit([18, 0], S0);
        false -> S0
    end,
    S1 = begin
        _Th1_1 = S0b,
        _Th2_1 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
        xa_be_x64_emit([3, 5, Tmp1, 11], _Th2_1)
    end,
    S1b = case al_truthy(IsCas) of
        true ->
            _Th1_2 = S1,
            _Th2_2 = xa_be_x64_load_op_gpr(OpOld, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
            xa_be_x64_emit([3, 5, Tmp3, 11], _Th2_2);
        false -> S1
    end,
    S2 = begin
        _Th1_3 = S1b,
        _Th2_3 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_3),
        _Th3_1 = xa_be_x64_emit([1, 1, 11], _Th2_3),
        _Th4_1 = xa_be_x64_emit([31, 1, 7], _Th3_1),
        _Th5 = xa_be_x64_emit([34, 1, 3], _Th4_1),
        _Th6 = xa_be_x64_emit([1, T0, 11], _Th5),
        _Th7 = xa_be_x64_emit([31, T0, -8], _Th6),
        _Th8 = xa_be_x64_emit([4, 11, Mask], _Th7),
        _Th9 = xa_be_x64_emit([57, 11], _Th8),
        _Th10 = xa_be_x64_emit([62, 11], _Th9),
        _Th11 = xa_be_x64_emit([3, 5, Tmp0, 11], _Th10),
        xa_be_x64_emit([2, T1, 5, Tmp1], _Th11)
    end,
    S2b = case (Mty =:= "b1") of
        true -> _Th1_4 = S2,
        _Th2_4 = xa_be_x64_emit([28, T1, T1], _Th1_4),
        _Th3_2 = xa_be_x64_emit([140, "ne", T1], _Th2_4),
        xa_be_x64_emit([141, T1], _Th3_2);
        false -> case (Mty =:= "i8") of
            true -> xa_be_x64_emit([31, T1, 255], S2);
            false -> case (Mty =:= "i16") of
                true -> xa_be_x64_emit([31, T1, 65535], S2);
                false -> xa_be_x64_emit([56, T1, T1], S2)
            end
        end
    end,
    S3 = case al_truthy(IsCas) of
        true ->
            StO = xa_be_x64_emit([2, T2, 5, Tmp3], S2b),
            case (Mty =:= "b1") of
                true -> _Th1_5 = StO,
                _Th2_5 = xa_be_x64_emit([28, T2, T2], _Th1_5),
                _Th3_3 = xa_be_x64_emit([140, "ne", T2], _Th2_5),
                xa_be_x64_emit([141, T2], _Th3_3);
                false -> case (Mty =:= "i8") of
                    true -> xa_be_x64_emit([31, T2, 255], StO);
                    false -> case (Mty =:= "i16") of
                        true -> xa_be_x64_emit([31, T2, 65535], StO);
                        false -> xa_be_x64_emit([56, T2, T2], StO)
                    end
                end
            end;
        false -> S2b
    end,
    S4 = begin
        _Th1_6 = S3,
        _Th2_6 = xa_be_x64_emit([2, 0, T0, 0], _Th1_6),
        _Th3_4 = xa_be_x64_emit([0, Lloop], _Th2_6),
        _Th4_2 = xa_be_x64_emit([3, 5, Tmp1, 0], _Th3_4),
        xa_be_x64_emit([58, 0], _Th4_2)
    end,
    S4b = case (Mty =:= "b1") of
        true -> _Th1_7 = S4,
        _Th2_7 = xa_be_x64_emit([31, 0, 255], _Th1_7),
        _Th3_5 = xa_be_x64_emit([28, 0, 0], _Th2_7),
        _Th4_3 = xa_be_x64_emit([140, "ne", 0], _Th3_5),
        xa_be_x64_emit([141, 0], _Th4_3);
        false -> case (Mty =:= "i8") of
            true -> xa_be_x64_emit([31, 0, 255], S4);
            false -> case (Mty =:= "i16") of
                true -> xa_be_x64_emit([31, 0, 65535], S4);
                false -> xa_be_x64_emit([56, 0, 0], S4)
            end
        end
    end,
    S4c = xa_be_x64_emit([3, 5, Tmp2, 0], S4b),
    S5 = case al_truthy(IsCas) of
        true -> _Th1_8 = S4c,
        _Th2_8 = xa_be_x64_emit([22, 0, T2], _Th1_8),
        _Th3_6 = xa_be_x64_emit([5, "ne", Lfail], _Th2_8),
        xa_be_x64_emit([1, 0, T1], _Th3_6);
        false -> case al_truthy(IsXadd) of
            true -> _Th1_9 = S4c,
            xa_be_x64_emit([23, 0, T1], _Th1_9);
            false -> _Th1_10 = S4c,
            xa_be_x64_emit([1, 0, T1], _Th1_10)
        end
    end,
    S5b = case (Mty =:= "b1") of
        true -> xa_be_x64_emit([31, 0, 1], S5);
        false -> case (Mty =:= "i8") of
            true -> xa_be_x64_emit([31, 0, 255], S5);
            false -> case (Mty =:= "i16") of
                true -> xa_be_x64_emit([31, 0, 65535], S5);
                false -> xa_be_x64_emit([56, 0, 0], S5)
            end
        end
    end,
    S6 = begin
        _Th1_11 = S5b,
        _Th2_9 = xa_be_x64_emit([57, 0], _Th1_11),
        _Th3_7 = xa_be_x64_emit([2, 11, 5, Tmp1], _Th2_9),
        _Th4_4 = xa_be_x64_emit([18, 0], _Th3_7),
        _Th5_1 = xa_be_x64_emit([2, 0, 5, Tmp0], _Th4_4),
        _Th6_1 = xa_be_x64_emit([26, 11, 0], _Th5_1),
        _Th7_1 = xa_be_x64_emit([19, 0], _Th6_1),
        _Th8_1 = xa_be_x64_emit([25, 11, 0], _Th7_1),
        _Th9_1 = xa_be_x64_emit([2, 0, 5, Tmp1], _Th8_1),
        _Th10_1 = xa_be_x64_emit([74, T0, 0, 11], _Th9_1),
        _Th11_1 = xa_be_x64_emit([5, "ne", Lloop], _Th10_1),
        _Th12 = xa_be_x64_emit([4, 11, 1], _Th11_1),
        _Th13 = xa_be_x64_emit([3, 5, Tmp3, 11], _Th12),
        _Th14 = xa_be_x64_emit([7, Ldone], _Th13),
        _Th15 = xa_be_x64_emit([0, Lfail], _Th14),
        _Th16 = xa_be_x64_emit([4, 11, 0], _Th15),
        _Th17 = xa_be_x64_emit([3, 5, Tmp3, 11], _Th16),
        xa_be_x64_emit([0, Ldone], _Th17)
    end,
    S9 = case al_truthy(SaveRax) of
        true -> xa_be_x64_emit([19, 0], S6);
        false -> S6
    end,
    S10 = begin
        _Th1_12 = S9,
        _Th2_10 = xa_be_x64_emit([19, T2], _Th1_12),
        _Th3_8 = xa_be_x64_emit([19, T1], _Th2_10),
        _Th4_5 = xa_be_x64_emit([19, T0], _Th3_8),
        xa_be_x64_emit([19, 1], _Th4_5)
    end,
    S11 = case (D0Xloc =:= nil orelse D0Xloc =:= []) of
        true -> S10;
        false ->
            _Th1_13 = S10,
            _Th2_11 = xa_be_x64_emit([2, 11, 5, Tmp2], _Th1_13),
            _Th3_9 = xa_be_x64_wrap_reg_width(11, Mty, true, _Th2_11),
            xa_be_x64_store_gpr(D0Xloc, 11, _Th3_9)
    end,
    case (not (D1Xloc =:= nil orelse D1Xloc =:= [])) of
        true ->
            _Th1_14 = S11,
            _Th2_12 = xa_be_x64_emit([2, 11, 5, Tmp3], _Th1_14),
            xa_be_x64_store_gpr(D1Xloc, 11, _Th2_12);
        false -> S11
    end.

%% SIMD type helper: (list ety lanes eb tot-bytes)
xa_be_x64_vec_info(Vty) ->
    case ((is_list(Vty) andalso Vty =/= []) andalso (al_car(Vty) =:= vec)) of
        true ->
            Ety = al_str(al_nth(1, Vty)),
            Lanes = al_nth(2, Vty),
            Eb = xa_air_scalar_type_bytes(Ety),
            [Ety, Lanes, Eb, al_wrap((Lanes * Eb))];
        false -> ["f64", 2, 8, 16]
    end.

%% Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot (a folded
%% displacement, xa-be-x64-vsib-fold-fn, rides on the final load).
xa_be_x64_emit_v_load(D0Xloc, D0Ty, Rem, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(D0Ty),
    Tb = al_nth(3, Vi),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Tx = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    Areg = xa_be_x64_pick_gpr_temp(nil),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    D = xa_be_x64_v_ext_disp(al_cdr(al_cdr(Rem))),
    S0 = case (Dx < 0) of
        true -> xa_be_x64_emit([98, 5, Tmp0, Tx], St);
        false -> St
    end,
    S1 = begin
        _Th1 = S0,
        _Th2 = xa_be_x64_emit([3, 5, Tmp1, Areg], _Th1),
        _Th3 = xa_be_x64_emit_addr_add(Areg, al_nth(0, Rem), al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, _Th2),
        _Th4 = xa_be_x64_emit(
            case (Tb =< 4) of
                true -> [114, Tx, Areg, D];
                false -> case (Tb =< 8) of
                    true -> [95, Tx, Areg, D];
                    false -> [97, Tx, Areg, D]
                end
            end,
            _Th3
        ),
        _Th5 = xa_be_x64_emit([2, Areg, 5, Tmp1], _Th4),
        xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th5)
    end,
    case (Dx < 0) of
        true -> xa_be_x64_emit([97, Tx, 5, Tmp0], S1);
        false -> S1
    end.

%% Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand (with any folded displacement).
xa_be_x64_emit_v_store(Vty, Rem, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(Vty),
    Tb = al_nth(3, Vi),
    Tx = xa_be_x64_pick_xmm_temp(nil),
    Areg = xa_be_x64_pick_gpr_temp(nil),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    D = xa_be_x64_v_ext_disp(al_cdr(al_cdr(al_cdr(Rem)))),
    _Th1 = St,
    _Th2 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th1),
    _Th3 = xa_be_x64_emit([3, 5, Tmp1, Areg], _Th2),
    _Th4 = xa_be_x64_emit_addr_add(Areg, al_nth(0, Rem), al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, _Th3),
    _Th5 = xa_be_x64_load_op_xmm(al_nth(2, Rem), Tx, LocMap, Vmap, Fr, DataMap, _Th4),
    _Th6 = xa_be_x64_emit(
        case (Tb =< 4) of
            true -> [115, Areg, D, Tx];
            false -> case (Tb =< 8) of
                true -> [96, Areg, D, Tx];
                false -> [98, Areg, D, Tx]
            end
        end,
        _Th5
    ),
    _Th7 = xa_be_x64_emit([2, Areg, 5, Tmp1], _Th6),
    xa_be_x64_emit([97, Tx, 5, Tmp0], _Th7).

%% Precompute the 64-bit replicated lane pattern for a compile-time integer v.broadcast constant (i8/i16/i32/i64).
%% Returns a signed two's-complement i64 suitable for opcode 4 (mov-ri / movabs), or nil for non-integer lanes.
xa_be_x64_const_bcast_rep64(Ety, Imm) ->
    case (Ety =:= "i8") of
        true -> C = al_mod(Imm, 256),
        case (C =:= 0) of
            true -> 0;
            false -> xa_be_x64_u64_to_i64((C * 72340172838076673))
        end;
        false -> case (Ety =:= "i16") of
            true -> C_1 = al_mod(Imm, 65536),
            case (C_1 =:= 0) of
                true -> 0;
                false -> xa_be_x64_u64_to_i64((C_1 * 281479271743489))
            end;
            false -> case (Ety =:= "i32") of
                true -> C_2 = al_mod(Imm, 4294967296),
                case (C_2 == 0) of
                    true -> 0;
                    false -> xa_be_x64_u64_to_i64((C_2 * 4294967297))
                end;
                false -> case (Ety =:= "i64") of
                    true -> C_3 = al_mod(Imm, 18446744073709551616),
                    case (C_3 == 0) of
                        true -> 0;
                        false -> xa_be_x64_u64_to_i64(C_3)
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Emit a deduplicated 16-byte static data constant and load it into `tx` via single-instruction RIP-relative `movdqu`,
%% avoiding `lea r11`, `r11` clobber, 10-byte `movabsq`, GPR->XMM crossing, and `punpcklqdq`.
% local
xa_be_x64_emit_const_v16_load(Rep64, Tx, St) ->
    xa_be_x64_emit_pool_v16_load(Rep64, Rep64, "xbx_vb16_", Tx, St).

%% Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply).
xa_be_x64_emit_v_broadcast(D0Xloc, D0Ty, SrcOp, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(D0Ty),
    Ety = al_nth(0, Vi),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Tx = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    ConstRep = case (xa_air_v_op_tag(SrcOp) =:= 'imm-i') of
        true -> xa_be_x64_const_bcast_rep64(Ety, xa_air_v_op_arg1(SrcOp));
        false -> nil
    end,
    S0 = case (Dx < 0) of
        true -> xa_be_x64_emit([98, 5, Tmp0, Tx], St);
        false -> St
    end,
    S1 = case (Ety =:= "f64") of
        true -> _Th1 = S0,
        _Th2 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th1),
        xa_be_x64_emit([101, Tx, Tx], _Th2);
        false -> case (Ety =:= "f32") of
            true -> T0 = xa_be_x64_pick_gpr_temp(nil),
            _Th1_1 = S0,
            _Th2_1 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th1_1),
            _Th3 = xa_be_x64_load_op_xmm_typed(SrcOp, "f32", Tx, LocMap, Vmap, Fr, DataMap, _Th2_1),
            _Th4 = xa_be_x64_emit([80, 11, Tx], _Th3),
            _Th5 = xa_be_x64_emit([56, 11, 11], _Th4),
            _Th6 = xa_be_x64_emit([1, T0, 11], _Th5),
            _Th7 = xa_be_x64_emit([34, T0, 32], _Th6),
            _Th8 = xa_be_x64_emit([25, 11, T0], _Th7),
            _Th9 = xa_be_x64_emit([79, Tx, 11], _Th8),
            _Th10 = xa_be_x64_emit([85, Tx, Tx], _Th9),
            xa_be_x64_emit([2, T0, 5, Tmp1], _Th10);
            false -> case (not (ConstRep =:= nil orelse ConstRep =:= [])) of
                true -> case (ConstRep == 0) of
                    true -> xa_be_x64_emit([168, Tx, Tx], S0);
                    false -> xa_be_x64_emit_const_v16_load(ConstRep, Tx, S0)
                end;
                false -> case (Ety =:= "i64") of
                    true -> _Th1_2 = S0,
                    _Th2_2 = xa_be_x64_load_op_gpr(SrcOp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                    _Th3_1 = xa_be_x64_emit([79, Tx, 11], _Th2_2),
                    xa_be_x64_emit([85, Tx, Tx], _Th3_1);
                    false -> case (Ety =:= "i32") of
                        true -> T0_1 = xa_be_x64_pick_gpr_temp(nil),
                        _Th1_3 = S0,
                        _Th2_3 = xa_be_x64_emit([3, 5, Tmp1, T0_1], _Th1_3),
                        _Th3_2 = xa_be_x64_load_op_gpr(SrcOp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th2_3),
                        _Th4_1 = xa_be_x64_emit([56, 11, 11], _Th3_2),
                        _Th5_1 = xa_be_x64_emit([1, T0_1, 11], _Th4_1),
                        _Th6_1 = xa_be_x64_emit([34, T0_1, 32], _Th5_1),
                        _Th7_1 = xa_be_x64_emit([25, 11, T0_1], _Th6_1),
                        _Th8_1 = xa_be_x64_emit([79, Tx, 11], _Th7_1),
                        _Th9_1 = xa_be_x64_emit([85, Tx, Tx], _Th8_1),
                        xa_be_x64_emit([2, T0_1, 5, Tmp1], _Th9_1);
                        false -> T0_2 = xa_be_x64_pick_gpr_temp(nil),
                        Mask = case (Ety =:= "i16") of
                            true -> 65535;
                            false -> 255
                        end,
                        MulK = case (Ety =:= "i16") of
                            true -> 281479271743489;
                            false -> 72340172838076673
                        end,
                        _Th1_4 = S0,
                        _Th2_4 = xa_be_x64_emit([3, 5, Tmp1, T0_2], _Th1_4),
                        _Th3_3 = xa_be_x64_load_op_gpr(SrcOp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th2_4),
                        _Th4_2 = xa_be_x64_emit([31, 11, Mask], _Th3_3),
                        _Th5_2 = xa_be_x64_emit([4, T0_2, MulK], _Th4_2),
                        _Th6_2 = xa_be_x64_emit([37, 11, T0_2], _Th5_2),
                        _Th7_2 = xa_be_x64_emit([79, Tx, 11], _Th6_2),
                        _Th8_2 = xa_be_x64_emit([85, Tx, Tx], _Th7_2),
                        xa_be_x64_emit([2, T0_2, 5, Tmp1], _Th8_2)
                    end
                end
            end
        end
    end,
    S2 = xa_be_x64_store_xmm(D0Xloc, Tx, Fr, S1),
    case (Dx < 0) of
        true -> xa_be_x64_emit([97, Tx, 5, Tmp0], S2);
        false -> S2
    end.

%% Sign-extend rax (0) and r11 (11) to lane width `ety` and compute signed `rax > r11` as -1 / 0 in rax.
% local
xa_be_x64_simd_int_cmpgt(Ety, St) ->
    Sh = case (Ety =:= "i8") of
        true -> 56;
        false -> case (Ety =:= "i16") of
            true -> 48;
            false -> case (Ety =:= "i32") of
                true -> 32;
                false -> 0
            end
        end
    end,
    S0 = case (Sh > 0) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([34, 0, Sh], _Th1),
            _Th3 = xa_be_x64_emit([36, 0, Sh], _Th2),
            _Th4 = xa_be_x64_emit([34, 11, Sh], _Th3),
            xa_be_x64_emit([36, 11, Sh], _Th4);
        false -> St
    end,
    _Th1_1 = S0,
    _Th2_1 = xa_be_x64_emit([22, 0, 11], _Th1_1),
    _Th3_1 = xa_be_x64_emit([4, 0, 0], _Th2_1),
    _Th4_1 = xa_be_x64_emit([4, 11, -1], _Th3_1),
    xa_be_x64_emit([76, "g", 0, 11], _Th4_1).

%% Emit scalar emulation for one SIMD lane (f32, f64 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2; an op
%% the lane type has no emulation for fails closed instead of falling into another op's sequence.
xa_be_x64_simd_lane_step(Opstr, Ety, Off, Tmp0, Tmp1, Tmp2, Tx, T2, St) ->
    DA = al_wrap((Tmp0 + Off)),
    DB = al_wrap((Tmp1 + Off)),
    DC = al_wrap((Tmp2 + Off)),
    Fopc = xa_be_x64_simd_flt_lane_opc(Opstr, Ety),
    case (not (Fopc =:= nil orelse Fopc =:= [])) of
        true -> xa_be_x64_simd_flt_lane_binop(Fopc, Ety, DA, DB, Tx, T2, St);
        false -> case (Ety =:= "f64") of
            true -> error(("x64 SIMD: no f64 lane emulation for " ++ Opstr));
            false -> case (Ety =:= "f32") of
                true -> case (Opstr =:= "v.fma") of
                    true -> _Th1 = St,
                    _Th2 = xa_be_x64_emit([114, Tx, 5, DA], _Th1),
                    _Th3 = xa_be_x64_emit([114, T2, 5, DB], _Th2),
                    _Th4 = xa_be_x64_emit([116, Tx, Tx], _Th3),
                    _Th5 = xa_be_x64_emit([116, T2, T2], _Th4),
                    _Th6 = xa_be_x64_emit([88, Tx, T2], _Th5),
                    _Th7 = xa_be_x64_emit([114, T2, 5, DC], _Th6),
                    _Th8 = xa_be_x64_emit([116, T2, T2], _Th7),
                    _Th9 = xa_be_x64_emit([86, Tx, T2], _Th8),
                    _Th10 = xa_be_x64_emit([117, Tx, Tx], _Th9),
                    xa_be_x64_emit([115, 5, DA, Tx], _Th10);
                    false -> case ((Opstr =:= "v.cmpeq") orelse (Opstr =:= "v.cmpgt")) of
                        true -> LfR = xa_be_x64_new_lbl(".Lvf32cf_", St),
                        Lf = al_car(LfR),
                        LdnR = xa_be_x64_new_lbl(".Lvf32cd_", al_cdr(LfR)),
                        Ldn = al_car(LdnR),
                        S0 = begin
                            _Th1_1 = al_cdr(LdnR),
                            _Th2_1 = xa_be_x64_emit([114, Tx, 5, DA], _Th1_1),
                            _Th3_1 = xa_be_x64_emit([114, T2, 5, DB], _Th2_1),
                            _Th4_1 = xa_be_x64_emit([116, Tx, Tx], _Th3_1),
                            _Th5_1 = xa_be_x64_emit([116, T2, T2], _Th4_1),
                            xa_be_x64_emit([91, Tx, T2], _Th5_1)
                        end,
                        S1 = case (Opstr =:= "v.cmpgt") of
                            true -> xa_be_x64_emit([5, "be", Lf], S0);
                            false ->
                                _Th1_2 = S0,
                                _Th2_2 = xa_be_x64_emit([5, "b", Lf], _Th1_2),
                                xa_be_x64_emit([5, "ne", Lf], _Th2_2)
                        end,
                        _Th1_3 = S1,
                        _Th2_3 = xa_be_x64_emit([4, 11, -1], _Th1_3),
                        _Th3_2 = xa_be_x64_emit([7, Ldn], _Th2_3),
                        _Th4_2 = xa_be_x64_emit([0, Lf], _Th3_2),
                        _Th5_2 = xa_be_x64_emit([4, 11, 0], _Th4_2),
                        _Th6_1 = xa_be_x64_emit([0, Ldn], _Th5_2),
                        xa_be_x64_emit([136, 5, DA, 11], _Th6_1);
                        false -> error(("x64 SIMD: no f32 lane emulation for " ++ Opstr))
                    end
                end;
                false -> LdIns = case (Ety =:= "i8") of
                    true -> 38;
                    false -> case (Ety =:= "i32") of
                        true -> 135;
                        false -> 2
                    end
                end,
                S1_1 = case (Ety =:= "i16") of
                    true ->
                        _Th1_4 = St,
                        _Th2_4 = xa_be_x64_emit([38, 0, 5, DA], _Th1_4),
                        _Th3_3 = xa_be_x64_emit([38, 11, 5, al_wrap((DA + 1))], _Th2_4),
                        _Th4_3 = xa_be_x64_emit([34, 11, 8], _Th3_3),
                        xa_be_x64_emit([25, 0, 11], _Th4_3);
                    false -> xa_be_x64_emit([LdIns, 0, 5, DA], St)
                end,
                S2 = case (Ety =:= "i16") of
                    true ->
                        _Th1_5 = S1_1,
                        _Th2_5 = xa_be_x64_emit([38, 11, 5, DB], _Th1_5),
                        _Th3_4 = xa_be_x64_emit([18, 0], _Th2_5),
                        _Th4_4 = xa_be_x64_emit([38, 0, 5, al_wrap((DB + 1))], _Th3_4),
                        _Th5_3 = xa_be_x64_emit([34, 0, 8], _Th4_4),
                        _Th6_2 = xa_be_x64_emit([25, 11, 0], _Th5_3),
                        xa_be_x64_emit([19, 0], _Th6_2);
                    false -> xa_be_x64_emit([LdIns, 11, 5, DB], S1_1)
                end,
                S3 = case (Opstr =:= "v.add") of
                    true -> xa_be_x64_emit([23, 0, 11], S2);
                    false -> case (Opstr =:= "v.sub") of
                        true -> xa_be_x64_emit([24, 0, 11], S2);
                        false -> case (Opstr =:= "v.mul") of
                            true -> xa_be_x64_emit([37, 0, 11], S2);
                            false -> case (Opstr =:= "v.fma") of
                                true -> S3a = xa_be_x64_emit([37, 0, 11], S2),
                                case (Ety =:= "i16") of
                                    true ->
                                        _Th1_6 = S3a,
                                        _Th2_6 = xa_be_x64_emit([38, 11, 5, DC], _Th1_6),
                                        _Th3_5 = xa_be_x64_emit([23, 0, 11], _Th2_6),
                                        _Th4_5 = xa_be_x64_emit([38, 11, 5, al_wrap((DC + 1))], _Th3_5),
                                        _Th5_4 = xa_be_x64_emit([34, 11, 8], _Th4_5),
                                        xa_be_x64_emit([23, 0, 11], _Th5_4);
                                    false ->
                                        _Th1_7 = S3a,
                                        _Th2_7 = xa_be_x64_emit([LdIns, 11, 5, DC], _Th1_7),
                                        xa_be_x64_emit([23, 0, 11], _Th2_7)
                                end;
                                false -> case (Opstr =:= "v.cmpgt") of
                                    true -> xa_be_x64_simd_int_cmpgt(Ety, S2);
                                    false -> case ((Opstr =:= "v.min") orelse (Opstr =:= "v.max")) of
                                        true -> xa_be_x64_simd_int_minmax(Opstr, Ety, S2);
                                        false -> case (Opstr =:= "v.cmpeq") of
                                            true -> _Th1_8 = S2,
                                            _Th2_8 = xa_be_x64_emit([22, 0, 11], _Th1_8),
                                            _Th3_6 = xa_be_x64_emit([4, 0, 0], _Th2_8),
                                            _Th4_6 = xa_be_x64_emit([4, 11, -1], _Th3_6),
                                            xa_be_x64_emit([76, "e", 0, 11], _Th4_6);
                                            false -> error(("x64 SIMD: no integer lane emulation for " ++ Opstr))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end,
                case (Ety =:= "i8") of
                    true -> xa_be_x64_emit([39, 5, DA, 0], S3);
                    false -> case (Ety =:= "i16") of
                        true -> _Th1_9 = S3,
                        _Th2_9 = xa_be_x64_emit([39, 5, DA, 0], _Th1_9),
                        _Th3_7 = xa_be_x64_emit([35, 0, 8], _Th2_9),
                        xa_be_x64_emit([39, 5, al_wrap((DA + 1)), 0], _Th3_7);
                        false -> case (Ety =:= "i32") of
                            true -> xa_be_x64_emit([136, 5, DA, 0], S3);
                            false -> xa_be_x64_emit([3, 5, DA, 0], S3)
                        end
                    end
                end
            end
        end
    end.

%% Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops).
xa_be_x64_simd_lane_loop(Opstr, Ety, Idx, Lanes, Eb, Tmp0, Tmp1, Tmp2, Tx, T2, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            Off = al_wrap((Idx * Eb)),
            St1 = case ((Ety =:= "f64") andalso ((Opstr =:= "v.cmpeq") orelse (Opstr =:= "v.cmpgt"))) of
                true ->
                    LfR = xa_be_x64_new_lbl(".Lvf64cf_", St),
                    Lf = al_car(LfR),
                    LdnR = xa_be_x64_new_lbl(".Lvf64cd_", al_cdr(LfR)),
                    Ldn = al_car(LdnR),
                    S0 = begin
                        _Th1 = al_cdr(LdnR),
                        _Th2 = xa_be_x64_emit([95, Tx, 5, al_wrap((Tmp0 + Off))], _Th1),
                        _Th3 = xa_be_x64_emit([95, T2, 5, al_wrap((Tmp1 + Off))], _Th2),
                        xa_be_x64_emit([91, Tx, T2], _Th3)
                    end,
                    S1 = case (Opstr =:= "v.cmpgt") of
                        true -> xa_be_x64_emit([5, "be", Lf], S0);
                        false ->
                            _Th1_1 = S0,
                            _Th2_1 = xa_be_x64_emit([5, "b", Lf], _Th1_1),
                            xa_be_x64_emit([5, "ne", Lf], _Th2_1)
                    end,
                    _Th1_2 = S1,
                    _Th2_2 = xa_be_x64_emit([4, 11, -1], _Th1_2),
                    _Th3_1 = xa_be_x64_emit([7, Ldn], _Th2_2),
                    _Th4 = xa_be_x64_emit([0, Lf], _Th3_1),
                    _Th5 = xa_be_x64_emit([4, 11, 0], _Th4),
                    _Th6 = xa_be_x64_emit([0, Ldn], _Th5),
                    xa_be_x64_emit([3, 5, al_wrap((Tmp0 + Off)), 11], _Th6);
                false -> xa_be_x64_simd_lane_step(Opstr, Ety, Off, Tmp0, Tmp1, Tmp2, Tx, T2, St)
            end,
            xa_be_x64_simd_lane_loop(Opstr, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, Tmp1, Tmp2, Tx, T2, St1)
    end.

%% Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result.
xa_be_x64_emit_v_lane_op(Opstr, D0Xloc, Vty, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp2 = xa_be_x64_fr_tmp2(Fr),
    Bx = case ((not (OpB =:= nil orelse OpB =:= [])) andalso (xa_air_v_op_tag(OpB) =:= var)) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr));
        false -> -1
    end,
    Cx = case ((not (OpC =:= nil orelse OpC =:= [])) andalso (xa_air_v_op_tag(OpC) =:= var)) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpC), LocMap, Vmap, Fr));
        false -> -1
    end,
    Tx = xa_be_x64_pick_xmm_temp([Bx, Cx]),
    T2 = xa_be_x64_pick_xmm_temp([Tx, Bx, Cx]),
    IsFl = ((Ety =:= "f64") orelse (Ety =:= "f32")),
    S0 = begin
        _Th1 = St,
        _Th2 = xa_be_x64_emit([12, 4, 32], _Th1),
        _Th3 = xa_be_x64_emit([98, 4, 0, Tx], _Th2),
        xa_be_x64_emit([98, 4, 16, T2], _Th3)
    end,
    S1 = case al_truthy(IsFl) of
        true -> S0;
        false -> xa_be_x64_emit([18, 0], S0)
    end,
    S2 = begin
        _Th1_1 = S1,
        _Th2_1 = xa_be_x64_load_op_xmm(OpA, Tx, LocMap, Vmap, Fr, DataMap, _Th1_1),
        _Th3_1 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th2_1),
        _Th4 = xa_be_x64_load_op_xmm(OpB, Tx, LocMap, Vmap, Fr, DataMap, _Th3_1),
        xa_be_x64_emit([98, 5, Tmp1, Tx], _Th4)
    end,
    S3 = case (OpC =:= nil orelse OpC =:= []) of
        true -> S2;
        false ->
            _Th1_2 = S2,
            _Th2_2 = xa_be_x64_load_op_xmm(OpC, Tx, LocMap, Vmap, Fr, DataMap, _Th1_2),
            xa_be_x64_emit([98, 5, Tmp2, Tx], _Th2_2)
    end,
    S4 = xa_be_x64_simd_lane_loop(Opstr, Ety, 0, Lanes, Eb, Tmp0, Tmp1, Tmp2, Tx, T2, S3),
    S5 = case al_truthy(IsFl) of
        true -> S4;
        false -> xa_be_x64_emit([19, 0], S4)
    end,
    S6 = begin
        _Th1_3 = S5,
        _Th2_3 = xa_be_x64_emit([97, T2, 4, 16], _Th1_3),
        _Th3_2 = xa_be_x64_emit([97, Tx, 4, 0], _Th2_3),
        xa_be_x64_emit([11, 4, 32], _Th3_2)
    end,
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    case (Dx >= 0) of
        true -> xa_be_x64_emit([97, Dx, 5, Tmp0], S6);
        false -> xa_be_x64_mov_xloc(D0Xloc, al_cons('mem-simd', Tmp0), Fr, S6)
    end.

%% Lower v.add, v.sub, v.mul, v.min, v.max, v.cmpeq, v.cmpgt using native SSE2 when available, else lane emulation.
xa_be_x64_emit_v_binop(Opstr, D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    OpA = al_nth(0, Args),
    OpB = al_nth(1, Args),
    Vty = xa_air_v_op_type(OpA, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Tb = al_nth(3, Vi),
    Opc = case (Tb =:= 16) of
        true -> xa_be_x64_v_binop_opc_16(Opstr, Ety);
        false -> nil
    end,
    case (not (Opc =:= nil orelse Opc =:= [])) of
        true ->
            xa_be_x64_emit_xmm_binop_ex(
                Opc,
                D0Xloc,
                OpA,
                OpB,
                LocMap,
                Vmap,
                Fr,
                DataMap,
                St,
                case al_truthy(xa_be_x64_v_float_p(Ety)) of
                    true -> Ety;
                    false -> "i64"
                end,
                nil,
                true
            );
        false -> xa_be_x64_emit_v_lane_op(Opstr, D0Xloc, Vty, OpA, OpB, nil, LocMap, Vmap, Fr, DataMap, St)
    end.

%% Find an allocated XMM operand, or report that it needs materialization.
xa_be_x64_op_xmm_reg(Op, LocMap, Vmap, Fr) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr));
        false -> -1
    end.

%% Preserve borrowed XMM/YMM temporaries around VEX ops, using 8-byte movsd when the function has no SIMD.
% local
xa_be_x64_fpx_save(Xs, Off, Save, Fr, St) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> St;
        false ->
            Simd = xa_be_x64_fr_has_simd(Fr),
            Step = case al_truthy(Simd) of
                true -> 32;
                false -> 16
            end,
            Ins = case al_truthy(Simd) of
                true -> case al_truthy(Save) of
                    true -> [128, 4, Off, al_car(Xs)];
                    false -> [127, al_car(Xs), 4, Off]
                end;
                false -> case al_truthy(Save) of
                    true -> [96, 4, Off, al_car(Xs)];
                    false -> [95, al_car(Xs), 4, Off]
                end
            end,
            xa_be_x64_fpx_save(al_cdr(Xs), al_wrap((Off + Step)), Save, Fr, xa_be_x64_emit(Ins, St))
    end.

%% F16C widens the low four half lanes; a legacy shuffle selects lanes 4..7 without modifying the input.
% local
xa_be_x64_f16_widen(VecP, Dst, A, Hi, Lm, Vm, Fr, Dm, St) ->
    Dx = xa_be_x64_op_xmm_id(Dst),
    R = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    Saved = case ((Dx < 0) andalso (not al_truthy(xa_be_x64_xmm_free_p(Fr, R)))) of
        true -> [R];
        false -> nil
    end,
    Nb = case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
        true -> 32;
        false -> 16
    end,
    S = case al_truthy(Saved) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([12, 4, Nb], _Th1),
            xa_be_x64_fpx_save(Saved, 0, true, Fr, _Th2);
        false -> St
    end,
    V = case al_truthy(VecP) of
        true -> xa_be_x64_load_op_xmm(A, R, Lm, Vm, Fr, Dm, S);
        false ->
            _Th1_1 = S,
            _Th2_1 = xa_be_x64_load_op_gpr(A, 11, Lm, Vm, Fr, nil, Dm, _Th1_1),
            _Th3 = xa_be_x64_emit([31, 11, 65535], _Th2_1),
            xa_be_x64_emit([79, R, 11], _Th3)
    end,
    O = begin
        _Th1_2 = case al_truthy(Hi) of
            true -> xa_be_x64_emit([155, R, R, 238], V);
            false -> V
        end,
        _Th2_2 = xa_be_x64_emit([225, R, R], _Th1_2),
        xa_be_x64_store_xmm(Dst, R, Fr, _Th2_2)
    end,
    case al_truthy(Saved) of
        true ->
            _Th1_3 = O,
            _Th2_3 = xa_be_x64_fpx_save(Saved, 0, nil, Fr, _Th1_3),
            xa_be_x64_emit([11, 4, Nb], _Th2_3);
        false -> O
    end.

%% Narrow one lane and canonicalize every half NaN in the integer domain, ignoring the converted NaN's sign/payload.
% local
xa_be_x64_f16_narrow_s(Dst, X, Lm, Vm, Fr, Dm, St) ->
    R = xa_be_x64_pick_xmm_temp(nil),
    Saved = case al_truthy(xa_be_x64_xmm_free_p(Fr, R)) of
        true -> nil;
        false -> [R]
    end,
    Nb = case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
        true -> 32;
        false -> 16
    end,
    Nan = xa_be_x64_new_lbl(".Lf16nan_", St),
    Done = xa_be_x64_new_lbl(".Lf16ok_", al_cdr(Nan)),
    S0 = case al_truthy(Saved) of
        true ->
            _Th1 = al_cdr(Done),
            _Th2 = xa_be_x64_emit([12, 4, Nb], _Th1),
            xa_be_x64_fpx_save(Saved, 0, true, Fr, _Th2);
        false -> al_cdr(Done)
    end,
    S1 = begin
        _Th1_1 = S0,
        _Th2_1 = xa_be_x64_load_op_xmm_typed(X, "f32", R, Lm, Vm, Fr, Dm, _Th1_1),
        _Th3 = xa_be_x64_emit([80, 11, R], _Th2_1),
        _Th4 = xa_be_x64_emit([56, 11, 11], _Th3),
        _Th5 = xa_be_x64_emit([79, R, 11], _Th4),
        _Th6 = xa_be_x64_emit([226, R, R, 0], _Th5),
        _Th7 = xa_be_x64_emit([80, 11, R], _Th6),
        _Th8 = xa_be_x64_emit([31, 11, 65535], _Th7),
        _Th9 = xa_be_x64_emit([10, 11, 64512], _Th8),
        _Th10 = xa_be_x64_emit([5, "a", al_car(Nan)], _Th9),
        _Th11 = xa_be_x64_emit([10, 11, 32768], _Th10),
        _Th12 = xa_be_x64_emit([5, "ae", al_car(Done)], _Th11),
        _Th13 = xa_be_x64_emit([10, 11, 31744], _Th12),
        _Th14 = xa_be_x64_emit([5, "be", al_car(Done)], _Th13),
        _Th15 = xa_be_x64_emit([0, al_car(Nan)], _Th14),
        _Th16 = xa_be_x64_emit([4, 11, 32256], _Th15),
        _Th17 = xa_be_x64_emit([0, al_car(Done)], _Th16),
        xa_be_x64_store_gpr(Dst, 11, _Th17)
    end,
    case al_truthy(Saved) of
        true ->
            _Th1_2 = S1,
            _Th2_2 = xa_be_x64_fpx_save(Saved, 0, nil, Fr, _Th1_2),
            xa_be_x64_emit([11, 4, Nb], _Th2_2);
        false -> S1
    end.

%% Convert the two halves with RNE and blend in the positive canonical NaN using packed unordered masks.
% local
xa_be_x64_f16_narrow_v(Dst, Lo, Hi, Lm, Vm, Fr, Dm, St) ->
    Avoid = [xa_be_x64_op_xmm_id(Dst), xa_be_x64_v_op_xid(Lo, Lm, Vm, Fr), xa_be_x64_v_op_xid(Hi, Lm, Vm, Fr)],
    A = xa_be_x64_sdot_temp(Avoid),
    B = xa_be_x64_sdot_temp(al_cons(A, Avoid)),
    M = xa_be_x64_sdot_temp([B | al_cons(A, Avoid)]),
    N = xa_be_x64_sdot_temp([M | [B | al_cons(A, Avoid)]]),
    Xs = [A, B, M, N],
    _Th1 = St,
    _Th2 = xa_be_x64_emit([12, 4, 128], _Th1),
    _Th3 = xa_be_x64_fpx_save(Xs, 0, true, Fr, _Th2),
    _Th4 = xa_be_x64_load_op_xmm(Lo, M, Lm, Vm, Fr, Dm, _Th3),
    _Th5 = xa_be_x64_load_op_xmm(Hi, N, Lm, Vm, Fr, Dm, _Th4),
    _Th6 = xa_be_x64_emit([226, A, M, 0], _Th5),
    _Th7 = xa_be_x64_emit([226, B, N, 0], _Th6),
    _Th8 = xa_be_x64_emit([85, A, B], _Th7),
    _Th9 = xa_be_x64_emit([223, M, M, 3], _Th8),
    _Th10 = xa_be_x64_emit([223, N, N, 3], _Th9),
    _Th11 = xa_be_x64_emit([222, M, N], _Th10),
    _Th12 = xa_be_x64_emit([4, 11, 9079395389357981184], _Th11),
    _Th13 = xa_be_x64_emit([79, B, 11], _Th12),
    _Th14 = xa_be_x64_emit([85, B, B], _Th13),
    _Th15 = xa_be_x64_emit([195, B, M], _Th14),
    _Th16 = xa_be_x64_emit([224, M, A], _Th15),
    _Th17 = xa_be_x64_emit([83, M, B], _Th16),
    _Th18 = xa_be_x64_store_xmm(Dst, M, Fr, _Th17),
    _Th19 = xa_be_x64_fpx_save(Xs, 0, nil, Fr, _Th18),
    xa_be_x64_emit([11, 4, 128], _Th19).

%% Select only the hot, feature-marked FP16 forms; the other arm has already become an ordinary runtime call.
% local
xa_be_x64_emit_f16(Ins, Dst, Lm, Vm, Fr, Dm, St) ->
    Op = xa_air_inst_op(Ins),
    Args = xa_air_inst_args(Ins),
    xa_be_x64_fpx_require(Ins, "f16c"),
    case (Op =:= "l.f16.widen") of
        true -> xa_be_x64_f16_widen(nil, Dst, al_car(Args), nil, Lm, Vm, Fr, Dm, St);
        false -> case (Op =:= "l.f16.narrow") of
            true -> xa_be_x64_f16_narrow_s(Dst, al_car(Args), Lm, Vm, Fr, Dm, St);
            false -> case (Op =:= "v.f16.widen") of
                true -> xa_be_x64_f16_widen(true, Dst, al_car(Args), (al_nth(1, Args) =:= ['imm-i', 1]), Lm, Vm, Fr, Dm, St);
                false -> xa_be_x64_f16_narrow_v(Dst, al_car(Args), al_nth(1, Args), Lm, Vm, Fr, Dm, St)
            end
        end
    end.

%% Use a negated-product FMA for scalar subtraction so input NaN signs are not changed before propagation.
xa_be_x64_emit_hw_fma_ex(PackedP, SubP, Ety, Dst, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    Dx = xa_be_x64_op_xmm_id(Dst),
    Ax = xa_be_x64_op_xmm_reg(OpA, LocMap, Vmap, Fr),
    Bx = xa_be_x64_op_xmm_reg(OpB, LocMap, Vmap, Fr),
    Cx = xa_be_x64_op_xmm_reg(OpC, LocMap, Vmap, Fr),
    Rd = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp([Ax, Bx, Cx])
    end,
    Forbid = [Rd, Ax, Bx, Cx],
    SaveA = ((Ax < 0) orelse ((Ax =:= Rd) andalso (not (Cx =:= Rd)))),
    Ra = case al_truthy(SaveA) of
        true -> xa_be_x64_pick_xmm_temp(Forbid);
        false -> Ax
    end,
    SameAb = case al_truthy(SaveA) of true -> (OpA =:= OpB); false -> nil end,
    SaveB = ((not al_truthy(SameAb)) andalso ((Bx < 0) orelse ((Bx =:= Rd) andalso (not (Cx =:= Rd))))),
    Rb = case al_truthy(SameAb) of
        true -> Ra;
        false -> case al_truthy(SaveB) of
            true -> xa_be_x64_pick_xmm_temp(al_cons(Ra, Forbid));
            false -> Bx
        end
    end,
    Saved = xa_append_fast(
        case ((Dx < 0) andalso (not al_truthy(xa_be_x64_xmm_free_p(Fr, Rd)))) of
            true -> [Rd];
            false -> nil
        end,
        xa_append_fast(
            case (al_truthy(SaveA) andalso (not al_truthy(xa_be_x64_xmm_free_p(Fr, Ra)))) of
                true -> [Ra];
                false -> nil
            end,
            case (al_truthy(SaveB) andalso (not al_truthy(xa_be_x64_xmm_free_p(Fr, Rb)))) of
                true -> [Rb];
                false -> nil
            end
        )
    ),
    Nb = al_wrap((xa_list_len(Saved) * case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
    true -> 32;
    false -> 16
end)),
    S0 = case al_truthy(Saved) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([12, 4, Nb], _Th1),
            xa_be_x64_fpx_save(Saved, 0, true, Fr, _Th2);
        false -> St
    end,
    S1 = case al_truthy(SaveA) of
        true -> xa_be_x64_load_op_xmm_typed(OpA, Ety, Ra, LocMap, Vmap, Fr, DataMap, S0);
        false -> S0
    end,
    S2 = case al_truthy(SaveB) of
        true -> xa_be_x64_load_op_xmm_typed(OpB, Ety, Rb, LocMap, Vmap, Fr, DataMap, S1);
        false -> S1
    end,
    Opc = case al_truthy(PackedP) of
        true -> case (Ety =:= "f32") of
            true -> 125;
            false -> 110
        end;
        false -> case al_truthy(SubP) of
            true -> case (Ety =:= "f32") of
                true -> 216;
                false -> 215
            end;
            false -> case (Ety =:= "f32") of
                true -> 162;
                false -> 161
            end
        end
    end,
    S3 = begin
        _Th1_1 = S2,
        _Th2_1 = xa_be_x64_load_op_xmm_typed(OpC, Ety, Rd, LocMap, Vmap, Fr, DataMap, _Th1_1),
        xa_be_x64_emit(
            case al_truthy(PackedP) of
                true -> [Opc, Rd, Ra, Rb, 0];
                false -> [Opc, Rd, Ra, Rb]
            end,
            _Th2_1
        )
    end,
    S4 = xa_be_x64_store_xmm(Dst, Rd, Fr, S3),
    case al_truthy(Saved) of
        true ->
            _Th1_2 = S4,
            _Th2_2 = xa_be_x64_fpx_save(Saved, 0, nil, Fr, _Th1_2),
            xa_be_x64_emit([11, 4, Nb], _Th2_2);
        false -> S4
    end.

%% Select the feature-marked 128-bit FP FMA or the unchanged integer lane emulation.
xa_be_x64_emit_v_fma(Ins, D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    OpA = al_nth(0, Args),
    OpB = al_nth(1, Args),
    OpC = al_nth(2, Args),
    Vty = xa_air_v_op_type(OpA, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    case (((Ety =:= "f64") andalso (Lanes =:= 2)) orelse ((Ety =:= "f32") andalso (Lanes =:= 4))) of
        true -> xa_be_x64_fpx_require(Ins, "fma3"),
        xa_be_x64_emit_hw_fma_ex(true, nil, Ety, D0Xloc, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St);
        false -> case al_truthy(xa_air_v_float_type_p(Ety)) of
            true -> error("x64 FP v.fma has no legal native lowering");
            false -> xa_be_x64_emit_v_lane_op("v.fma", D0Xloc, Vty, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St)
        end
    end.

%% Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits.
xa_be_x64_pack_movemask_loop(Idx, Lanes, Eb, Rd, Tmp0, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            St1 = begin
                _Th1 = St,
                _Th2 = xa_be_x64_emit([2, 11, 5, Tmp0], _Th1),
                _Th3 = xa_be_x64_emit([35, 11, al_wrap((al_wrap((Idx * Eb)) + al_wrap((Eb - 1))))], _Th2),
                xa_be_x64_emit([31, 11, 1], _Th3)
            end,
            xa_be_x64_pack_movemask_loop(
                al_wrap((Idx + 1)),
                Lanes,
                Eb,
                Rd,
                Tmp0,
                case (Idx =:= 0) of
                    true -> xa_be_x64_emit([25, Rd, 11], St1);
                    false ->
                        _Th1_1 = St1,
                        _Th2_1 = xa_be_x64_emit([34, 11, Idx], _Th1_1),
                        xa_be_x64_emit([25, Rd, 11], _Th2_1)
                end
            )
    end.

%% Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits.
xa_be_x64_emit_v_movemask(D0Xloc, SrcOp, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Vty = xa_air_v_op_type(SrcOp, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    Dg = xa_be_x64_op_gpr_id(D0Xloc),
    T0 = case (Dg >= 0) of
        true -> Dg;
        false -> xa_be_x64_pick_gpr_temp(nil)
    end,
    Tx = xa_be_x64_pick_xmm_temp(nil),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    S0 = case (Dg < 0) of
        true -> xa_be_x64_emit([3, 5, Tmp1, T0], St);
        false -> St
    end,
    S1 = begin
        _Th1 = S0,
        _Th2 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th1),
        _Th3 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th2),
        _Th4 = xa_be_x64_emit([84, T0, Tx], _Th3),
        xa_be_x64_emit([97, Tx, 5, Tmp0], _Th4)
    end,
    S2 = case (Eb =:= 1) of
        true ->
            Lmask = al_wrap((al_wrap((1 bsl (Lanes band 63))) - 1)),
            case (Lanes < 16) of
                true -> xa_be_x64_emit([31, T0, Lmask], S1);
                false -> S1
            end;
        false ->
            _Th1_1 = S1,
            _Th2_1 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_1),
            _Th3_1 = xa_be_x64_emit([4, T0, 0], _Th2_1),
            xa_be_x64_pack_movemask_loop(0, Lanes, Eb, T0, Tmp0, _Th3_1)
    end,
    S3 = xa_be_x64_store_gpr(D0Xloc, T0, S2),
    case (Dg < 0) of
        true -> xa_be_x64_emit([2, T0, 5, Tmp1], S3);
        false -> S3
    end.

%% Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators.
xa_be_x64_simd_red_float_step(Rop, Ety, DX, Tx, T2, St) ->
    S0 = case (Ety =:= "f32") of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([114, T2, 5, DX], _Th1),
            xa_be_x64_emit([116, T2, T2], _Th2);
        false -> xa_be_x64_emit([95, T2, 5, DX], St)
    end,
    case (Rop =:= "mul") of
        true -> xa_be_x64_emit([88, Tx, T2], S0);
        false -> case ((Rop =:= "min") orelse (Rop =:= "max")) of
            true -> LskR = xa_be_x64_new_lbl(".Lvrfs_", S0),
            Lsk = al_car(LskR),
            LcpR = xa_be_x64_new_lbl(".Lvrfc_", al_cdr(LskR)),
            Lcp = al_car(LcpR),
            Cc = case (Rop =:= "min") of
                true -> "ae";
                false -> "be"
            end,
            _Th1_1 = al_cdr(LcpR),
            _Th2_1 = xa_be_x64_emit([91, Tx, Tx], _Th1_1),
            _Th3 = xa_be_x64_emit([5, "b", Lsk], _Th2_1),
            _Th4 = xa_be_x64_emit([91, T2, T2], _Th3),
            _Th5 = xa_be_x64_emit([5, "b", Lcp], _Th4),
            _Th6 = xa_be_x64_emit([91, T2, Tx], _Th5),
            _Th7 = xa_be_x64_emit([5, Cc, Lsk], _Th6),
            _Th8 = xa_be_x64_emit([0, Lcp], _Th7),
            _Th9 = xa_be_x64_emit([94, Tx, T2], _Th8),
            xa_be_x64_emit([0, Lsk], _Th9);
            false -> xa_be_x64_emit([86, Tx, T2], S0)
        end
    end.

%% Unroll horizontal floating-point vector reduction across lanes 1..N-1.
xa_be_x64_simd_red_float_loop(Rop, Ety, Idx, Lanes, Eb, Tmp0, Tx, T2, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            xa_be_x64_simd_red_float_loop(
                Rop,
                Ety,
                al_wrap((Idx + 1)),
                Lanes,
                Eb,
                Tmp0,
                Tx,
                T2,
                xa_be_x64_simd_red_float_step(Rop, Ety, al_wrap((Tmp0 + al_wrap((Idx * Eb)))), Tx, T2, St)
            )
    end.

%% Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1.
xa_be_x64_simd_red_int_loop(Rop, Ety, Idx, Lanes, Eb, Tmp0, RAcc, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            DX = al_wrap((Tmp0 + al_wrap((Idx * Eb)))),
            S1 = case (Ety =:= "i8") of
                true -> xa_be_x64_emit([38, 11, 5, DX], St);
                false -> case (Ety =:= "i16") of
                    true -> _Th1 = St,
                    _Th2 = xa_be_x64_emit([38, 11, 5, DX], _Th1),
                    _Th3 = xa_be_x64_emit([18, RAcc], _Th2),
                    _Th4 = xa_be_x64_emit([38, RAcc, 5, al_wrap((DX + 1))], _Th3),
                    _Th5 = xa_be_x64_emit([34, RAcc, 8], _Th4),
                    _Th6 = xa_be_x64_emit([25, 11, RAcc], _Th5),
                    xa_be_x64_emit([19, RAcc], _Th6);
                    false -> case (Ety =:= "i32") of
                        true -> xa_be_x64_emit([135, 11, 5, DX], St);
                        false -> xa_be_x64_emit([2, 11, 5, DX], St)
                    end
                end
            end,
            Sh = case (Ety =:= "i8") of
                true -> 56;
                false -> case (Ety =:= "i16") of
                    true -> 48;
                    false -> case (Ety =:= "i32") of
                        true -> 32;
                        false -> 0
                    end
                end
            end,
            S2 = case (((Rop =:= "min") orelse (Rop =:= "max")) andalso (Sh > 0)) of
                true ->
                    _Th1_1 = S1,
                    _Th2_1 = xa_be_x64_emit([34, 11, Sh], _Th1_1),
                    xa_be_x64_emit([36, 11, Sh], _Th2_1);
                false -> S1
            end,
            S3 = case (Rop =:= "mul") of
                true -> xa_be_x64_emit([37, RAcc, 11], S2);
                false -> case (Rop =:= "and") of
                    true -> xa_be_x64_emit([26, RAcc, 11], S2);
                    false -> case (Rop =:= "or") of
                        true -> xa_be_x64_emit([25, RAcc, 11], S2);
                        false -> case (Rop =:= "xor") of
                            true -> xa_be_x64_emit([27, RAcc, 11], S2);
                            false -> case (Rop =:= "min") of
                                true -> _Th1_2 = S2,
                                _Th2_2 = xa_be_x64_emit([22, 11, RAcc], _Th1_2),
                                xa_be_x64_emit([76, "l", RAcc, 11], _Th2_2);
                                false -> case (Rop =:= "max") of
                                    true -> _Th1_3 = S2,
                                    _Th2_3 = xa_be_x64_emit([22, 11, RAcc], _Th1_3),
                                    xa_be_x64_emit([76, "g", RAcc, 11], _Th2_3);
                                    false -> xa_be_x64_emit([23, RAcc, 11], S2)
                                end
                            end
                        end
                    end
                end
            end,
            xa_be_x64_simd_red_int_loop(Rop, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, RAcc, S3)
    end.

%% Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result.
xa_be_x64_emit_v_reduce(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    A0 = al_car(Args),
    HasRop = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(A0) =:= 'imm-sym')),
    Rop = case al_truthy(HasRop) of
        true -> string:lowercase(xa_air_v_op_arg1(A0));
        false -> "add"
    end,
    Rem = case al_truthy(HasRop) of
        true -> al_cdr(Args);
        false -> Args
    end,
    HasTy = ((is_list(Rem) andalso Rem =/= []) andalso (xa_air_v_op_tag(al_car(Rem)) =:= 'imm-type')),
    SrcOp = case al_truthy(HasTy) of
        true -> al_nth(1, Rem);
        false -> al_car(Rem)
    end,
    Vty = xa_air_v_op_type(SrcOp, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    IsFl = ((Ety =:= "f64") orelse (Ety =:= "f32")),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tx = case (xa_be_x64_op_xmm_id(D0Xloc) >= 0) of
        true -> xa_be_x64_op_xmm_id(D0Xloc);
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    case al_truthy(IsFl) of
        true ->
            Dx = xa_be_x64_op_xmm_id(D0Xloc),
            T2 = xa_be_x64_pick_xmm_temp([Tx]),
            S0 = case (Dx < 0) of
                true -> xa_be_x64_emit([98, 5, Tmp1, Tx], St);
                false -> St
            end,
            S1 = begin
                _Th1 = S0,
                _Th2 = xa_be_x64_emit([12, 4, 16], _Th1),
                _Th3 = xa_be_x64_emit([98, 4, 0, T2], _Th2),
                _Th4 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th3),
                xa_be_x64_emit([98, 5, Tmp0, Tx], _Th4)
            end,
            S2 = case (Ety =:= "f32") of
                true ->
                    _Th1_1 = S1,
                    xa_be_x64_emit([116, Tx, Tx], _Th1_1);
                false -> S1
            end,
            S3 = xa_be_x64_simd_red_float_loop(Rop, Ety, 1, Lanes, Eb, Tmp0, Tx, T2, S2),
            S4 = case (Ety =:= "f32") of
                true -> xa_be_x64_emit([117, Tx, Tx], S3);
                false -> S3
            end,
            S5 = begin
                _Th1_2 = S4,
                _Th2_1 = xa_be_x64_emit([97, T2, 4, 0], _Th1_2),
                _Th3_1 = xa_be_x64_emit([11, 4, 16], _Th2_1),
                xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th3_1)
            end,
            case (Dx < 0) of
                true -> xa_be_x64_emit([97, Tx, 5, Tmp1], S5);
                false -> S5
            end;
        false ->
            Dg = xa_be_x64_op_gpr_id(D0Xloc),
            Rd = case (Dg >= 0) of
                true -> Dg;
                false -> xa_be_x64_pick_gpr_temp(nil)
            end,
            S0_1 = case (Dg < 0) of
                true -> xa_be_x64_emit([3, 5, Tmp1, Rd], St);
                false -> St
            end,
            S1_1 = begin
                _Th1_3 = S0_1,
                _Th2_2 = xa_be_x64_emit([12, 4, 16], _Th1_3),
                _Th3_2 = xa_be_x64_emit([98, 4, 0, Tx], _Th2_2),
                _Th4_1 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th3_2),
                _Th5 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th4_1),
                _Th6 = xa_be_x64_emit([97, Tx, 4, 0], _Th5),
                xa_be_x64_emit([11, 4, 16], _Th6)
            end,
            S2_1 = case (Ety =:= "i8") of
                true -> xa_be_x64_emit([38, Rd, 5, Tmp0], S1_1);
                false -> case (Ety =:= "i16") of
                    true -> _Th1_4 = S1_1,
                    _Th2_3 = xa_be_x64_emit([38, Rd, 5, Tmp0], _Th1_4),
                    _Th3_3 = xa_be_x64_emit([38, 11, 5, al_wrap((Tmp0 + 1))], _Th2_3),
                    _Th4_2 = xa_be_x64_emit([34, 11, 8], _Th3_3),
                    xa_be_x64_emit([25, Rd, 11], _Th4_2);
                    false -> case (Ety =:= "i32") of
                        true -> xa_be_x64_emit([135, Rd, 5, Tmp0], S1_1);
                        false -> xa_be_x64_emit([2, Rd, 5, Tmp0], S1_1)
                    end
                end
            end,
            Sh = case (Ety =:= "i8") of
                true -> 56;
                false -> case (Ety =:= "i16") of
                    true -> 48;
                    false -> case (Ety =:= "i32") of
                        true -> 32;
                        false -> 0
                    end
                end
            end,
            S2b = case (((Rop =:= "min") orelse (Rop =:= "max")) andalso (Sh > 0)) of
                true ->
                    _Th1_5 = S2_1,
                    _Th2_4 = xa_be_x64_emit([34, Rd, Sh], _Th1_5),
                    xa_be_x64_emit([36, Rd, Sh], _Th2_4);
                false -> S2_1
            end,
            S3_1 = xa_be_x64_simd_red_int_loop(Rop, Ety, 1, Lanes, Eb, Tmp0, Rd, S2b),
            S4_1 = xa_be_x64_wrap_reg_width(Rd, Ety, true, S3_1),
            S5_1 = xa_be_x64_store_gpr(D0Xloc, Rd, S4_1),
            case (Dg < 0) of
                true -> xa_be_x64_emit([2, Rd, 5, Tmp1], S5_1);
                false -> S5_1
            end
    end.

%% Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge).
xa_be_x64_cmp_op_p(Opstr) ->
    N = al_len(Opstr),
    case ((N < 4) orelse (N > 5) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            case al_at(Opstr, 2) of
                101 -> (Opstr =:= "l.eq");
                110 -> (Opstr =:= "l.ne");
                108 -> ((Opstr =:= "l.lt") orelse (Opstr =:= "l.le"));
                103 -> ((Opstr =:= "l.gt") orelse (Opstr =:= "l.ge"));
                117 -> ((Opstr =:= "l.ult") orelse
                    (Opstr =:= "l.ule") orelse
                    (Opstr =:= "l.ugt") orelse
                    (Opstr =:= "l.uge"));
                _ -> nil
            end
    end.

%% Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae).
xa_be_x64_cmp_op_cc(Opstr) ->
    case (Opstr =:= "l.eq") of
        true -> "e";
        false -> case (Opstr =:= "l.ne") of
            true -> "ne";
            false -> case (Opstr =:= "l.lt") of
                true -> "l";
                false -> case (Opstr =:= "l.le") of
                    true -> "le";
                    false -> case (Opstr =:= "l.gt") of
                        true -> "g";
                        false -> case (Opstr =:= "l.ge") of
                            true -> "ge";
                            false -> case (Opstr =:= "l.ult") of
                                true -> "b";
                                false -> case (Opstr =:= "l.ule") of
                                    true -> "be";
                                    false -> case (Opstr =:= "l.ugt") of
                                        true -> "a";
                                        false -> "ae"
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1.
xa_be_x64_sel_op_gpr(Op, LocMap, Vmap, Fr) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr));
        false -> -1
    end.

%% Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg).
xa_be_x64_sel_arm_ok_p(Op, LocMap, Vmap, Fr) ->
    ((not (xa_air_v_op_tag(Op) =:= var)) orelse (xa_be_x64_sel_op_gpr(Op, LocMap, Vmap, Fr) >= 0)).

%% Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags).
xa_be_x64_const_flags_safe_p(Op) ->
    Tag = xa_air_v_op_tag(Op),
    ((Tag =:= 'imm-nil') orelse
        (Tag =:= 'imm-t') orelse
        (Tag =:= 'imm-i') orelse
        (Tag =:= 'imm-sym') orelse
        ((Tag =:= 'imm-str') andalso (al_len(xa_air_v_op_arg1(Op)) =:= 0))).

%% Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup.
xa_be_x64_emit_sel_load_gpr(Op, Reg, GprId, DataMap, St) ->
    case (GprId >= 0) of
        true ->
            case (Reg =:= GprId) of
                true -> St;
                false -> xa_be_x64_emit([1, Reg, GprId], St)
            end;
        false -> xa_be_x64_load_const_reg(Op, Reg, nil, DataMap, St)
    end.

%% Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info.
xa_be_x64_emit_sel_cmov(Dg, OpT, Tg, OpF, Fg, DataMap, St) ->
    case ((Dg =:= Tg) andalso (Dg =:= Fg)) of
        true -> St;
        false -> case (Dg =:= Tg) of
            true -> St1 = case (Fg >= 0) of
                true -> St;
                false -> xa_be_x64_load_const_reg(OpF, 11, nil, DataMap, St)
            end,
            xa_be_x64_emit(
                [
                    76,
                    "e",
                    Dg,
                    case (Fg >= 0) of
                        true -> Fg;
                        false -> 11
                    end
                ],
                St1
            );
            false -> case (Dg =:= Fg) of
                true -> St1_1 = case (Tg >= 0) of
                    true -> St;
                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St)
                end,
                xa_be_x64_emit(
                    [
                        76,
                        "ne",
                        Dg,
                        case (Tg >= 0) of
                            true -> Tg;
                            false -> 11
                        end
                    ],
                    St1_1
                );
                false -> St1_2 = xa_be_x64_emit_sel_load_gpr(OpF, Dg, Fg, DataMap, St),
                St2 = case (Tg >= 0) of
                    true -> St1_2;
                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St1_2)
                end,
                xa_be_x64_emit(
                    [
                        76,
                        "ne",
                        Dg,
                        case (Tg >= 0) of
                            true -> Tg;
                            false -> 11
                        end
                    ],
                    St2
                )
            end
        end
    end.

%% Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering.
xa_be_x64_emit_sel_branch(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St) ->
    LfR = xa_be_x64_new_lbl(".Lself_", St),
    Lf = al_car(LfR),
    LdnR = xa_be_x64_new_lbl(".Lseldn_", al_cdr(LfR)),
    Ldn = al_car(LdnR),
    _Th1 = al_cdr(LdnR),
    _Th2 = xa_be_x64_load_op_gpr(OpC, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    _Th3 = xa_be_x64_emit([28, 11, 11], _Th2),
    _Th4 = xa_be_x64_emit([5, "e", Lf], _Th3),
    _Th5 = xa_be_x64_move_op_to_xloc(D0Xloc, OpT, LocMap, Vmap, Fr, nil, DataMap, _Th4),
    _Th6 = xa_be_x64_emit([7, Ldn], _Th5),
    _Th7 = xa_be_x64_emit([0, Lf], _Th6),
    _Th8 = xa_be_x64_move_op_to_xloc(D0Xloc, OpF, LocMap, Vmap, Fr, nil, DataMap, _Th7),
    xa_be_x64_emit([0, Ldn], _Th8).

%% Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch.
xa_be_x64_emit_select(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(D0Xloc),
    case (not ((Dg >= 0) andalso
        al_truthy(xa_be_x64_sel_arm_ok_p(OpT, LocMap, Vmap, Fr)) andalso
        al_truthy(xa_be_x64_sel_arm_ok_p(OpF, LocMap, Vmap, Fr)))) of
        true -> xa_be_x64_emit_sel_branch(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St);
        false ->
            Tg = xa_be_x64_sel_op_gpr(OpT, LocMap, Vmap, Fr),
            Fg = xa_be_x64_sel_op_gpr(OpF, LocMap, Vmap, Fr),
            Cg = xa_be_x64_sel_op_gpr(OpC, LocMap, Vmap, Fr),
            SafeT = case (Tg >= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_be_x64_const_flags_safe_p(OpT)
            end,
            SafeF = case (Fg >= 0) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_be_x64_const_flags_safe_p(OpF)
            end,
            case (al_truthy(SafeT) andalso al_truthy(SafeF)) of
                true -> St1 = case (Cg >= 0) of
                    true -> xa_be_x64_emit([28, Cg, Cg], St);
                    false ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_load_op_gpr(OpC, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                        xa_be_x64_emit([28, 11, 11], _Th2)
                end,
                xa_be_x64_emit_sel_cmov(Dg, OpT, Tg, OpF, Fg, DataMap, St1);
                false -> case ((Cg >= 0) andalso (not (Cg =:= Dg))) of
                    true -> case ((Dg =:= Tg) andalso (Dg =:= Fg)) of
                        true -> St;
                        false -> case (Dg =:= Tg) of
                            true -> St1_1 = case (Fg >= 0) of
                                true -> St;
                                false -> xa_be_x64_load_const_reg(OpF, 11, nil, DataMap, St)
                            end,
                            _Th1_1 = St1_1,
                            _Th2_1 = xa_be_x64_emit([28, Cg, Cg], _Th1_1),
                            xa_be_x64_emit(
                                [
                                    76,
                                    "e",
                                    Dg,
                                    case (Fg >= 0) of
                                        true -> Fg;
                                        false -> 11
                                    end
                                ],
                                _Th2_1
                            );
                            false -> case (Dg =:= Fg) of
                                true -> St1_2 = case (Tg >= 0) of
                                    true -> St;
                                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St)
                                end,
                                _Th1_2 = St1_2,
                                _Th2_2 = xa_be_x64_emit([28, Cg, Cg], _Th1_2),
                                xa_be_x64_emit(
                                    [
                                        76,
                                        "ne",
                                        Dg,
                                        case (Tg >= 0) of
                                            true -> Tg;
                                            false -> 11
                                        end
                                    ],
                                    _Th2_2
                                );
                                false -> St1_3 = xa_be_x64_emit_sel_load_gpr(OpF, Dg, Fg, DataMap, St),
                                St2 = case (Tg >= 0) of
                                    true -> St1_3;
                                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St1_3)
                                end,
                                _Th1_3 = St2,
                                _Th2_3 = xa_be_x64_emit([28, Cg, Cg], _Th1_3),
                                xa_be_x64_emit(
                                    [
                                        76,
                                        "ne",
                                        Dg,
                                        case (Tg >= 0) of
                                            true -> Tg;
                                            false -> 11
                                        end
                                    ],
                                    _Th2_3
                                )
                            end
                        end
                    end;
                    false -> xa_be_x64_emit_sel_branch(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St)
                end
            end
    end.

%% Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy.
xa_be_x64_emit_memcpy_imm_qwords(Off, Rem, St) ->
    case (Rem < 8) of
        true -> al_cons(Off, St);
        false ->
            xa_be_x64_emit_memcpy_imm_qwords(
                al_wrap((Off + 8)),
                al_wrap((Rem - 8)),
                begin
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([2, 11, 6, Off], _Th1),
                    xa_be_x64_emit([3, 7, Off, 11], _Th2)
                end
            )
    end.

%% Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy.
xa_be_x64_emit_memcpy_imm_bytes(Off, Rem, St) ->
    case (Rem =< 0) of
        true -> St;
        false ->
            xa_be_x64_emit_memcpy_imm_bytes(
                al_wrap((Off + 1)),
                al_wrap((Rem - 1)),
                begin
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([38, 11, 6, Off], _Th1),
                    xa_be_x64_emit([39, 7, Off, 11], _Th2)
                end
            )
    end.

%% Emit a load-all-before-store copy for constant l.memcpy <= 32B (using only rdi/rsi/rdx/rcx/r11 already
%% clobbered by l.memcpy for overlap consistency), and unrolled 8B/4B/1B chunks for 33..64B.
xa_be_x64_emit_memcpy_imm(Off, Rem, St) ->
    case (Rem =< 0) of
        true -> St;
        false -> case (Rem =:= 1) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_emit([38, 11, 6, Off], _Th1),
            xa_be_x64_emit([39, 7, Off, 11], _Th2);
            false -> case (Rem =< 3) of
                true -> S1 = begin
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([38, 11, 6, Off], _Th1_1),
                    xa_be_x64_emit([38, 1, 6, al_wrap((Off + 1))], _Th2_1)
                end,
                case (Rem =:= 2) of
                    true ->
                        _Th1_2 = S1,
                        _Th2_2 = xa_be_x64_emit([39, 7, Off, 11], _Th1_2),
                        xa_be_x64_emit([39, 7, al_wrap((Off + 1)), 1], _Th2_2);
                    false ->
                        _Th1_3 = S1,
                        _Th2_3 = xa_be_x64_emit([38, 2, 6, al_wrap((Off + 2))], _Th1_3),
                        _Th3 = xa_be_x64_emit([39, 7, Off, 11], _Th2_3),
                        _Th4 = xa_be_x64_emit([39, 7, al_wrap((Off + 1)), 1], _Th3),
                        xa_be_x64_emit([39, 7, al_wrap((Off + 2)), 2], _Th4)
                end;
                false -> case (Rem =:= 4) of
                    true -> _Th1_4 = St,
                    _Th2_4 = xa_be_x64_emit([135, 11, 6, Off], _Th1_4),
                    xa_be_x64_emit([136, 7, Off, 11], _Th2_4);
                    false -> case (Rem =< 7) of
                        true -> T4 = al_wrap((Off + al_wrap((Rem - 4)))),
                        _Th1_5 = St,
                        _Th2_5 = xa_be_x64_emit([135, 11, 6, Off], _Th1_5),
                        _Th3_1 = xa_be_x64_emit([135, 1, 6, T4], _Th2_5),
                        _Th4_1 = xa_be_x64_emit([136, 7, Off, 11], _Th3_1),
                        xa_be_x64_emit([136, 7, T4, 1], _Th4_1);
                        false -> case (Rem =:= 8) of
                            true -> _Th1_6 = St,
                            _Th2_6 = xa_be_x64_emit([2, 11, 6, Off], _Th1_6),
                            xa_be_x64_emit([3, 7, Off, 11], _Th2_6);
                            false -> case (Rem =< 16) of
                                true -> T8 = al_wrap((Off + al_wrap((Rem - 8)))),
                                _Th1_7 = St,
                                _Th2_7 = xa_be_x64_emit([2, 11, 6, Off], _Th1_7),
                                _Th3_2 = xa_be_x64_emit([2, 1, 6, T8], _Th2_7),
                                _Th4_2 = xa_be_x64_emit([3, 7, Off, 11], _Th3_2),
                                xa_be_x64_emit([3, 7, T8, 1], _Th4_2);
                                false -> case (Rem =< 24) of
                                    true -> T8_1 = al_wrap((Off + al_wrap((Rem - 8)))),
                                    _Th1_8 = St,
                                    _Th2_8 = xa_be_x64_emit([2, 11, 6, Off], _Th1_8),
                                    _Th3_3 = xa_be_x64_emit([2, 1, 6, al_wrap((Off + 8))], _Th2_8),
                                    _Th4_3 = xa_be_x64_emit([2, 2, 6, T8_1], _Th3_3),
                                    _Th5 = xa_be_x64_emit([3, 7, Off, 11], _Th4_3),
                                    _Th6 = xa_be_x64_emit([3, 7, al_wrap((Off + 8)), 1], _Th5),
                                    xa_be_x64_emit([3, 7, T8_1, 2], _Th6);
                                    false -> case (Rem =< 32) of
                                        true -> T8_2 = al_wrap((Off + al_wrap((Rem - 8)))),
                                        _Th1_9 = St,
                                        _Th2_9 = xa_be_x64_emit([2, 11, 6, Off], _Th1_9),
                                        _Th3_4 = xa_be_x64_emit([2, 1, 6, al_wrap((Off + 8))], _Th2_9),
                                        _Th4_4 = xa_be_x64_emit([2, 2, 6, al_wrap((Off + 16))], _Th3_4),
                                        _Th5_1 = xa_be_x64_emit([2, 6, 6, T8_2], _Th4_4),
                                        _Th6_1 = xa_be_x64_emit([3, 7, Off, 11], _Th5_1),
                                        _Th7 = xa_be_x64_emit([3, 7, al_wrap((Off + 8)), 1], _Th6_1),
                                        _Th8 = xa_be_x64_emit([3, 7, al_wrap((Off + 16)), 2], _Th7),
                                        xa_be_x64_emit([3, 7, T8_2, 6], _Th8);
                                        false -> Qr = xa_be_x64_emit_memcpy_imm_qwords(Off, Rem, St),
                                        Off1 = al_car(Qr),
                                        St1 = al_cdr(Qr),
                                        Rem1 = (Rem band 7),
                                        Has4 = (Rem1 >= 4),
                                        St2 = case al_truthy(Has4) of
                                            true ->
                                                _Th1_10 = St1,
                                                _Th2_10 = xa_be_x64_emit([135, 11, 6, Off1], _Th1_10),
                                                xa_be_x64_emit([136, 7, Off1, 11], _Th2_10);
                                            false -> St1
                                        end,
                                        xa_be_x64_emit_memcpy_imm_bytes(
                                            case al_truthy(Has4) of
                                                true -> al_wrap((Off1 + 4));
                                                false -> Off1
                                            end,
                                            case al_truthy(Has4) of
                                                true -> al_wrap((Rem1 - 4));
                                                false -> Rem1
                                            end,
                                            St2
                                        )
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% XMM register id of a vector var operand, or -1 (a spilled vreg or a constant).
xa_be_x64_v_op_xid(Op, LocMap, Vmap, Fr) ->
    case ((is_list(Op) andalso Op =/= []) andalso (xa_air_v_op_tag(Op) =:= var)) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr));
        false -> -1
    end.

%% Byte width of an AIR vector type, or 0 for a non-vector type.
xa_be_x64_v_bytes(Vty) ->
    case ((is_list(Vty) andalso Vty =/= []) andalso (al_car(Vty) =:= vec)) of
        true -> al_nth(3, xa_be_x64_vec_info(Vty));
        false -> 0
    end.

%% Opcode of a register-resident vector binop: 3-operand VEX for 32-byte vectors (AVX/AVX2; the bitwise `v.or` /
%% integer-lane `v.xor` are vpor / vpxor for every lane width) and 2-address SSE2/SSE for 16-byte vectors; nil for a
%% lane type without a native form (the lane-emulation lowering handles it).
xa_be_x64_v_binop_opc(Opstr, Ety, Tb) ->
    case (Tb =:= 32) of
        true -> case (Opstr =:= "v.add") of
            true -> case (Ety =:= "f64") of
                true -> 108;
                false -> case (Ety =:= "f32") of
                    true -> 123;
                    false -> case (Ety =:= "i32") of
                        true -> 129;
                        false -> case (Ety =:= "i64") of
                            true -> 172;
                            false -> nil
                        end
                    end
                end
            end;
            false -> case (Opstr =:= "v.sub") of
                true -> case (Ety =:= "f64") of
                    true -> 212;
                    false -> nil
                end;
                false -> case (Opstr =:= "v.mul") of
                    true -> case (Ety =:= "f64") of
                        true -> 109;
                        false -> case (Ety =:= "f32") of
                            true -> 124;
                            false -> case (Ety =:= "i32") of
                                true -> 130;
                                false -> nil
                            end
                        end
                    end;
                    false -> case (Opstr =:= "v.div") of
                        true -> case (Ety =:= "f64") of
                            true -> 213;
                            false -> nil
                        end;
                        false -> case (Opstr =:= "v.cmpeq") of
                            true -> case (Ety =:= "i8") of
                                true -> 131;
                                false -> case (Ety =:= "f64") of
                                    true -> vcmpeqpd;
                                    false -> nil
                                end
                            end;
                            false -> case (Opstr =:= "v.cmpgt") of
                                true -> case (Ety =:= "i8") of
                                    true -> vpcmpgtb;
                                    false -> case (Ety =:= "i32") of
                                        true -> vpcmpgtd;
                                        false -> case (Ety =:= "f64") of
                                            true -> vcmpgtpd;
                                            false -> nil
                                        end
                                    end
                                end;
                                false -> case (Opstr =:= "v.or") of
                                    true -> 174;
                                    false -> case (Opstr =:= "v.xor") of
                                        true -> case al_truthy(xa_be_x64_v_float_p(Ety)) of
                                            true -> nil;
                                            false -> 113
                                        end;
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end;
        false -> case (Tb =:= 16) of
            true -> xa_be_x64_v_binop_opc_16(Opstr, Ety);
            false -> nil
        end
    end.

%% Register-resident vector binop: 32-byte forms are 3-operand VEX; 16-byte forms are 2-address SSE, computing
%% `a op b` in place when dst = a, after a register copy when dst is distinct, and commuted for integer lanes or the
%% bitwise `v.or` when dst = b (float arithmetic keeps the `a op b` operand order, so NaN-payload selection matches
%% the scalar path).
xa_be_x64_v_fast_binop(Opstr, Args, D0Xloc, D0Ty, Valtbl, LocMap, Vmap, Fr, St) ->
    OpA = al_nth(0, Args),
    OpB = al_nth(1, Args),
    Vty = xa_air_v_op_type(OpA, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Tb = xa_be_x64_v_bytes(Vty),
    Opc = xa_be_x64_v_binop_opc(Opstr, Ety, Tb),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Ax = xa_be_x64_v_op_xid(OpA, LocMap, Vmap, Fr),
    Bx = xa_be_x64_v_op_xid(OpB, LocMap, Vmap, Fr),
    case ((Dx < 0) orelse (Ax < 0) orelse (Bx < 0)) of
        true -> nil;
        false -> case ((Tb =:= 16) andalso (Ety =:= "i32") andalso (Opstr =:= "v.mul")) of
            true -> xa_be_x64_v_fast_i32_mul(Dx, Ax, Bx, Fr, St);
            false -> case ((Tb =:= 16) andalso (Ety =:= "i32") andalso ((Opstr =:= "v.min") orelse (Opstr =:= "v.max"))) of
                true -> xa_be_x64_v_fast_i32_minmax((Opstr =:= "v.min"), Dx, Ax, Bx, Fr, St);
                false -> case (Opc =:= nil orelse Opc =:= []) of
                    true -> nil;
                    false -> case (Tb =:= 32) of
                        true -> case (Opc =:= vpcmpgtb) of
                            true -> xa_be_x64_emit([46, xa_be_x64_vpcmpgtb_q64(Dx, Ax, Bx)], St);
                            false -> case (Opc =:= vpcmpgtd) of
                                true -> xa_be_x64_emit([46, xa_be_x64_vpcmpgtd_q64(Dx, Ax, Bx)], St);
                                false -> case (Opc =:= vcmpeqpd) of
                                    true -> xa_be_x64_emit([46, xa_be_x64_vcmppd_q64(Dx, Ax, Bx, 0)], St);
                                    false -> case (Opc =:= vcmpgtpd) of
                                        true -> xa_be_x64_emit([46, xa_be_x64_vcmppd_q64(Dx, Bx, Ax, 1)], St);
                                        false -> xa_be_x64_emit([Opc, Dx, Ax, Bx], St)
                                    end
                                end
                            end
                        end;
                        false -> case (Dx =:= Ax) of
                            true -> xa_be_x64_emit([Opc, Dx, Bx], St);
                            false -> case (not (Dx =:= Bx)) of
                                true -> _Th1 = St,
                                _Th2 = xa_be_x64_emit([152, Dx, Ax], _Th1),
                                xa_be_x64_emit([Opc, Dx, Bx], _Th2);
                                false -> case ((Opstr =:= "v.cmpgt") orelse
                                    (Opstr =:= "v.sub") orelse
                                    (Opstr =:= "v.min") orelse
                                    (Opstr =:= "v.max") orelse
                                    (al_truthy(xa_be_x64_v_float_p(Ety)) andalso
                                        (not ((Opstr =:= "v.or") orelse (Opstr =:= "v.and") orelse (Opstr =:= "v.xor"))))) of
                                    true -> nil;
                                    false -> xa_be_x64_emit([Opc, Dx, Ax], St)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Whether a vector lane element type is floating point.
xa_be_x64_v_float_p(Ety) ->
    ((Ety =:= "f64") orelse (Ety =:= "f32")).

%% Register-resident 32-byte `v.fma` (dst = a*b + c) as `vfmadd231` accumulating into the addend's register: the RA
%% ties dst to c, otherwise c is first copied into a distinct dst. The 231 form keeps the operand order of the
%% reference kernels (and of their NaN-payload selection). When the RA gives dst a dying multiplicand's register
%% instead (c stays live), `vfmadd213` computes the same single-rounding a*b + c in place.
xa_be_x64_v_fast_fma(Args, D0Xloc, D0Ty, LocMap, Vmap, Fr, St) ->
    Vi = xa_be_x64_vec_info(D0Ty),
    Ety = al_nth(0, Vi),
    Tb = al_nth(3, Vi),
    Opc = case (Tb =:= 32) of
        true ->
            case (Ety =:= "f64") of
                true -> 110;
                false -> case (Ety =:= "f32") of
                    true -> 125;
                    false -> nil
                end
            end;
        false -> nil
    end,
    Opc213 = case (Ety =:= "f64") of
        true -> 175;
        false -> 176
    end,
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Ax = xa_be_x64_v_op_xid(al_nth(0, Args), LocMap, Vmap, Fr),
    Bx = xa_be_x64_v_op_xid(al_nth(1, Args), LocMap, Vmap, Fr),
    Cx = xa_be_x64_v_op_xid(al_nth(2, Args), LocMap, Vmap, Fr),
    case ((Opc =:= nil orelse Opc =:= []) orelse
        (Dx < 0) orelse
        (Ax < 0) orelse
        (Bx < 0) orelse
        (Cx < 0)) of
        true -> nil;
        false -> case (Dx =:= Cx) of
            true -> xa_be_x64_emit([Opc, Dx, Ax, Bx], St);
            false -> case (Dx =:= Ax) of
                true -> xa_be_x64_emit([Opc213, Dx, Bx, Cx], St);
                false -> case (Dx =:= Bx) of
                    true -> xa_be_x64_emit([Opc213, Dx, Ax, Cx], St);
                    false -> _Th1 = St,
                    _Th2 = xa_be_x64_emit([164, Dx, Cx], _Th1),
                    xa_be_x64_emit([Opc, Dx, Ax, Bx], _Th2)
                end
            end
        end
    end.

%% Register-resident `v.broadcast`: a zero splat is the xor idiom; 32-byte f64/f32/i8 splats are AVX2
%% vbroadcastsd/vbroadcastss/vpbroadcastb from a register (a spilled f64/f32 scalar is first loaded into the
%% destination register itself) and 32-byte i32/i64 splats `movq xmm, gpr` (a spilled scalar or literal through r11)
%% then vbroadcastss/vbroadcastsd, which copy the low lane bits unchanged; a 16-byte i8 splat multiplies the low byte by
%% 0x01010101 in r11 and pshufd-replicates the dword; a 16-byte f64 splat is unpcklpd. Other forms return nil
%% (xa-be-x64-wide-bcast-bad-p mirrors the 32-byte cases).
xa_be_x64_v_fast_broadcast(SrcOp, D0Xloc, D0Ty, LocMap, Vmap, Fr, St) ->
    Vi = xa_be_x64_vec_info(D0Ty),
    Ety = al_nth(0, Vi),
    Tb = al_nth(3, Vi),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Tag = xa_air_v_op_tag(SrcOp),
    ZeroP = (((Tag =:= 'imm-i') andalso (xa_air_v_op_arg1(SrcOp) =:= 0)) orelse
        ((Tag =:= 'imm-f') andalso (xa_air_v_op_arg1(SrcOp) =:= "0.0"))),
    case (Dx < 0) of
        true -> nil;
        false -> case al_truthy(ZeroP) of
            true -> case (Tb =:= 32) of
                true -> xa_be_x64_emit([113, Dx, Dx, Dx], St);
                false -> case (Tb =:= 16) of
                    true -> xa_be_x64_emit([168, Dx, Dx], St);
                    false -> nil
                end
            end;
            false -> case ((Tb =:= 32) andalso ((Ety =:= "f64") orelse (Ety =:= "f32"))) of
                true -> Sx = xa_be_x64_v_op_xid(SrcOp, LocMap, Vmap, Fr),
                Opc = case (Ety =:= "f64") of
                    true -> 165;
                    false -> 166
                end,
                Sl = case (Tag =:= var) of
                    true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(SrcOp), LocMap, Vmap, Fr);
                    false -> nil
                end,
                case (Sx >= 0) of
                    true -> xa_be_x64_emit([Opc, Dx, Sx], St);
                    false -> case ((Ety =:= "f64") andalso (is_list(Sl) andalso Sl =/= []) andalso (al_car(Sl) =:= mem)) of
                        true -> xa_be_x64_emit([111, Dx, 5, al_cdr(Sl)], St);
                        false -> case (Tag =:= var) of
                            true -> _Th1 = St,
                            _Th2 = xa_be_x64_load_op_xmm(SrcOp, Dx, LocMap, Vmap, Fr, nil, _Th1),
                            xa_be_x64_emit([Opc, Dx, Dx], _Th2);
                            false -> case ((Ety =:= "f64") andalso (Tag =:= 'imm-f')) of
                                true -> _Th1_1 = St,
                                _Th2_1 = xa_be_x64_load_op_xmm(SrcOp, Dx, LocMap, Vmap, Fr, nil, _Th1_1),
                                xa_be_x64_emit([Opc, Dx, Dx], _Th2_1);
                                false -> nil
                            end
                        end
                    end
                end;
                false -> case ((Tb =:= 32) andalso (Ety =:= "i8")) of
                    true -> Sg = xa_be_x64_sel_op_gpr(SrcOp, LocMap, Vmap, Fr),
                    case (Sg < 0) of
                        true -> nil;
                        false ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_emit([79, Dx, Sg], _Th1_2),
                            xa_be_x64_emit([133, Dx, Dx], _Th2_2)
                    end;
                    false -> case ((Tb =:= 32) andalso ((Ety =:= "i32") orelse (Ety =:= "i64"))) of
                        true -> Sg_1 = xa_be_x64_sel_op_gpr(SrcOp, LocMap, Vmap, Fr),
                        Bop = case (Ety =:= "i32") of
                            true -> 166;
                            false -> 165
                        end,
                        case (Sg_1 >= 0) of
                            true -> _Th1_3 = St,
                            _Th2_3 = xa_be_x64_emit([79, Dx, Sg_1], _Th1_3),
                            xa_be_x64_emit([Bop, Dx, Dx], _Th2_3);
                            false -> case ((Tag =:= var) orelse (Tag =:= 'imm-i')) of
                                true -> _Th1_4 = St,
                                _Th2_4 = xa_be_x64_load_op_gpr(SrcOp, 11, LocMap, Vmap, Fr, nil, nil, _Th1_4),
                                _Th3 = xa_be_x64_emit([79, Dx, 11], _Th2_4),
                                xa_be_x64_emit([Bop, Dx, Dx], _Th3);
                                false -> nil
                            end
                        end;
                        false -> case (Tb =:= 16) of
                            true -> xa_be_x64_v_fast_broadcast_16(Ety, SrcOp, Dx, LocMap, Vmap, Fr, St);
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Register-resident SIMD lowering (the hot path of the runtime vector kernels): vector operands in XMM/YMM
%% registers and addresses as a base GPR plus an i32 immediate or a GPR offset, so each v.* op is one or two
%% instructions with no stack staging. Returns nil when an operand is spilled or a form has no native encoding;
%% the caller then uses the memory-staged 128-bit lowering, and fails closed for 256-bit vectors.
xa_be_x64_emit_v_fast(Opstr, Args, D0Xloc, D0Ty, Valtbl, LocMap, Vmap, Fr, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    case (Opstr =:= "v.load") of
        true -> Vi = xa_be_x64_vec_info(D0Ty),
        Fl = xa_be_x64_v_float_p(al_nth(0, Vi)),
        Tb = al_nth(3, Vi),
        Dx = xa_be_x64_op_xmm_id(D0Xloc),
        Opc = case (Tb =:= 32) of
            true -> case al_truthy(Fl) of
                true -> 106;
                false -> 127
            end;
            false -> case (Tb =:= 16) of
                true -> case al_truthy(Fl) of
                    true -> 97;
                    false -> 81
                end;
                false -> nil
            end
        end,
        case ((Opc =:= nil orelse Opc =:= []) orelse (Dx < 0)) of
            true -> nil;
            false ->
                Ad = xa_be_x64_v_mem_addr(al_nth(0, Rem), al_nth(1, Rem), al_cdr(al_cdr(Rem)), LocMap, Vmap, Fr, St),
                xa_be_x64_v_mem_emit(Ad, Opc, Dx, xa_be_x64_v_kind(Tb, Fl), nil)
        end;
        false -> case (Opstr =:= "v.store") of
            true -> Vty = case al_truthy(HasTy) of
                true -> xa_air_v_op_arg1(al_car(Args));
                false -> xa_air_v_op_type(al_nth(2, Rem), Valtbl)
            end,
            Vi_1 = xa_be_x64_vec_info(Vty),
            Fl_1 = xa_be_x64_v_float_p(al_nth(0, Vi_1)),
            Tb_1 = xa_be_x64_v_bytes(Vty),
            Sx = xa_be_x64_v_op_xid(al_nth(2, Rem), LocMap, Vmap, Fr),
            Opc_1 = case (Tb_1 =:= 32) of
                true -> case al_truthy(Fl_1) of
                    true -> 107;
                    false -> 128
                end;
                false -> case (Tb_1 =:= 16) of
                    true -> case al_truthy(Fl_1) of
                        true -> 98;
                        false -> 151
                    end;
                    false -> nil
                end
            end,
            case ((Opc_1 =:= nil orelse Opc_1 =:= []) orelse (Sx < 0)) of
                true -> nil;
                false ->
                    Ad_1 = xa_be_x64_v_mem_addr(
                        al_nth(0, Rem),
                        al_nth(1, Rem),
                        al_cdr(al_cdr(al_cdr(Rem))),
                        LocMap,
                        Vmap,
                        Fr,
                        St
                    ),
                    xa_be_x64_v_mem_emit(Ad_1, Opc_1, Sx, xa_be_x64_v_kind(Tb_1, Fl_1), true)
            end;
            false -> case ((Opstr =:= "v.add") orelse
                (Opstr =:= "v.sub") orelse
                (Opstr =:= "v.mul") orelse
                (Opstr =:= "v.min") orelse
                (Opstr =:= "v.max") orelse
                (Opstr =:= "v.cmpeq") orelse
                (Opstr =:= "v.cmpgt") orelse
                (Opstr =:= "v.or") orelse
                (Opstr =:= "v.and") orelse
                (Opstr =:= "v.xor") orelse
                (Opstr =:= "v.div")) of
                true -> xa_be_x64_v_fast_binop(Opstr, Args, D0Xloc, D0Ty, Valtbl, LocMap, Vmap, Fr, St);
                false -> case (Opstr =:= "v.sqrt") of
                    true -> xa_be_x64_v_fast_sqrt(al_car(Rem), D0Xloc, D0Ty, LocMap, Vmap, Fr, St);
                    false -> case (Opstr =:= "v.fma") of
                        true -> xa_be_x64_v_fast_fma(Args, D0Xloc, D0Ty, LocMap, Vmap, Fr, St);
                        false -> case (Opstr =:= "v.broadcast") of
                            true -> xa_be_x64_v_fast_broadcast(al_car(Rem), D0Xloc, D0Ty, LocMap, Vmap, Fr, St);
                            false -> case (Opstr =:= "v.movemask") of
                                true -> SrcOp = al_car(Rem),
                                Sty = xa_air_v_op_type(SrcOp, Valtbl),
                                Ety = al_nth(0, xa_be_x64_vec_info(Sty)),
                                Tb_2 = xa_be_x64_v_bytes(Sty),
                                Sx_1 = xa_be_x64_v_op_xid(SrcOp, LocMap, Vmap, Fr),
                                Opc_2 = case ((Ety =:= "i8") andalso (Tb_2 =:= 32)) of
                                    true -> 132;
                                    false -> case ((Ety =:= "i8") andalso (Tb_2 =:= 16)) of
                                        true -> 84;
                                        false -> case ((Ety =:= "i32") andalso (Tb_2 =:= 32)) of
                                            true -> vmovmskps;
                                            false -> case ((Ety =:= "f64") andalso (Tb_2 =:= 32)) of
                                                true -> vmovmskpd;
                                                false -> nil
                                            end
                                        end
                                    end
                                end,
                                Dg = xa_be_x64_op_gpr_id(D0Xloc),
                                case ((Opc_2 =:= nil orelse Opc_2 =:= []) orelse (Sx_1 < 0)) of
                                    true -> nil;
                                    false -> case (Opc_2 =:= vmovmskps) of
                                        true -> case (Dg >= 0) of
                                            true -> xa_be_x64_emit([46, xa_be_x64_vmovmskps_q64(Dg, Sx_1)], St);
                                            false ->
                                                _Th1 = St,
                                                _Th2 = xa_be_x64_emit([46, xa_be_x64_vmovmskps_q64(11, Sx_1)], _Th1),
                                                xa_be_x64_store_gpr(D0Xloc, 11, _Th2)
                                        end;
                                        false -> case (Opc_2 =:= vmovmskpd) of
                                            true -> case (Dg >= 0) of
                                                true -> xa_be_x64_emit([46, xa_be_x64_vmovmskpd_q64(Dg, Sx_1)], St);
                                                false ->
                                                    _Th1_1 = St,
                                                    _Th2_1 = xa_be_x64_emit([46, xa_be_x64_vmovmskpd_q64(11, Sx_1)], _Th1_1),
                                                    xa_be_x64_store_gpr(D0Xloc, 11, _Th2_1)
                                            end;
                                            false -> case (Dg >= 0) of
                                                true -> xa_be_x64_emit([Opc_2, Dg, Sx_1], St);
                                                false -> _Th1_2 = St,
                                                _Th2_2 = xa_be_x64_emit([Opc_2, 11, Sx_1], _Th1_2),
                                                xa_be_x64_store_gpr(D0Xloc, 11, _Th2_2)
                                            end
                                        end
                                    end
                                end;
                                false -> case (Opstr =:= "v.widen") of
                                    true -> Tb_3 = xa_be_x64_v_bytes(D0Ty),
                                    Ety_1 = al_nth(0, xa_be_x64_vec_info(D0Ty)),
                                    Dx_1 = xa_be_x64_op_xmm_id(D0Xloc),
                                    Sx_2 = xa_be_x64_v_op_xid(al_car(Rem), LocMap, Vmap, Fr),
                                    case ((Tb_3 =:= 32) andalso (Dx_1 >= 0) andalso (Sx_2 >= 0)) of
                                        true ->
                                            xa_be_x64_emit(
                                                [
                                                    case (Ety_1 =:= "f64") of
                                                        true -> 167;
                                                        false -> 173
                                                    end,
                                                    Dx_1,
                                                    Sx_2
                                                ],
                                                St
                                            );
                                        false -> nil
                                    end;
                                    false -> case (Opstr =:= "v.zeroupper") of
                                        true -> xa_be_x64_emit([105], St);
                                        false -> case (Opstr =:= "v.extract") of
                                            true -> xa_be_x64_v_fast_extract(
                                                al_car(Rem),
                                                xa_air_v_op_arg1(al_nth(1, Rem)),
                                                D0Xloc,
                                                D0Ty,
                                                Valtbl,
                                                LocMap,
                                                Vmap,
                                                Fr,
                                                St
                                            );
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
    end.

%% Register-resident `v.extract`: the high 16-byte half of a 32-byte vector is vextractf128 (the low half is the
%% register itself, copied with a VEX move); f64 lane k is half k/2 then unpckhpd for odd k; f32 lane k is half k/4
%% then pshufd. Copies of 16-byte sources stay legacy-SSE (valid on SSE2-only hosts). Other forms return nil.
xa_be_x64_v_fast_extract(SrcOp, K, D0Xloc, D0Ty, Valtbl, LocMap, Vmap, Fr, St) ->
    Sty = xa_air_v_op_type(SrcOp, Valtbl),
    Sb = xa_be_x64_v_bytes(Sty),
    Ety = al_nth(0, xa_be_x64_vec_info(Sty)),
    Sx = xa_be_x64_v_op_xid(SrcOp, LocMap, Vmap, Fr),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    CopyOp = case (Sb =:= 32) of
        true -> 164;
        false -> 152
    end,
    case ((Sx < 0) orelse (Dx < 0) orelse (not is_number(K))) of
        true -> nil;
        false -> case ((is_list(D0Ty) andalso D0Ty =/= []) andalso (al_car(D0Ty) =:= vec)) of
            true -> case (not ((xa_be_x64_v_bytes(D0Ty) =:= 16) andalso (Sb =:= 32))) of
                true -> nil;
                false -> case (K =:= 0) of
                    true -> case (Dx =:= Sx) of
                        true -> St;
                        false -> xa_be_x64_emit([164, Dx, Sx], St)
                    end;
                    false -> case (K =:= 1) of
                        true -> xa_be_x64_emit([112, Dx, Sx, 1], St);
                        false -> nil
                    end
                end
            end;
            false -> case (Ety =:= "f64") of
                true -> HiP = ((Sb =:= 32) andalso (K >= 2)),
                S1 = case al_truthy(HiP) of
                    true -> xa_be_x64_emit([112, Dx, Sx, 1], St);
                    false -> case (Dx =:= Sx) of
                        true -> St;
                        false -> xa_be_x64_emit([CopyOp, Dx, Sx], St)
                    end
                end,
                case ((K band 1) =:= 1) of
                    true -> xa_be_x64_emit([102, Dx, Dx], S1);
                    false -> S1
                end;
                false -> case (Ety =:= "f32") of
                    true -> HiP_1 = ((Sb =:= 32) andalso (K >= 4)),
                    S1_1 = case al_truthy(HiP_1) of
                        true -> xa_be_x64_emit([112, Dx, Sx, 1], St);
                        false -> St
                    end,
                    Src = case al_truthy(HiP_1) of
                        true -> Dx;
                        false -> Sx
                    end,
                    Kk = (K band 3),
                    case (not (Kk =:= 0)) of
                        true -> xa_be_x64_emit([155, Dx, Src, Kk], S1_1);
                        false -> case (Dx =:= Src) of
                            true -> S1_1;
                            false -> xa_be_x64_emit([CopyOp, Dx, Src], S1_1)
                        end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Whether a SIMD instruction touches a 32-byte vector (its result, stored value or movemask source), whose only
%% lowering is the register-resident fast path: the 16-byte memory-staged paths would silently truncate it.
xa_be_x64_v_wide_inst_p(Opstr, Args, D0Ty, Valtbl) ->
    case xa_be_x64_wide_ty_p(D0Ty) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_be_x64_wide_ops_p(Args, Valtbl)
    end.

%% Memory-staged `v.extract` from a source of at most 16 bytes in any location (spilled vector, integer lane, 16-byte
%% sub-vector): the source is staged into tmp0 through a saved XMM temp; a float lane or a 4/8/16-byte sub-vector is
%% loaded from tmp0 into the destination through that temp, an integer lane loads 8 bytes into r11 and is
%% sign-extended from its width (the AArch64 lowering's convention). 256-bit sources never get here (fail closed).
xa_be_x64_emit_v_extract_mem(SrcOp, K, D0Xloc, D0Ty, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Sty = xa_air_v_op_type(SrcOp, Valtbl),
    Svi = xa_be_x64_vec_info(Sty),
    Ety = al_nth(0, Svi),
    Eb = al_nth(2, Svi),
    VecP = ((is_list(D0Ty) andalso D0Ty =/= []) andalso (al_car(D0Ty) =:= vec)),
    Db = case al_truthy(VecP) of
        true -> xa_be_x64_v_bytes(D0Ty);
        false -> Eb
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Off = al_wrap((Tmp0 + al_wrap((K * Db)))),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Tx = xa_be_x64_pick_xmm_temp(
        case (Dx >= 0) of
            true -> [Dx];
            false -> nil
        end
    ),
    S0 = begin
        _Th1 = St,
        _Th2 = xa_be_x64_emit([12, 4, 16], _Th1),
        _Th3 = xa_be_x64_emit([98, 4, 0, Tx], _Th2),
        _Th4 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th3),
        xa_be_x64_emit([98, 5, Tmp0, Tx], _Th4)
    end,
    S1 = case (al_truthy(VecP) orelse al_truthy(xa_be_x64_v_float_p(Ety))) of
        true ->
            Ld = case (Db =:= 16) of
                true -> 97;
                false -> case (Db =:= 8) of
                    true -> 95;
                    false -> case (Db =:= 4) of
                        true -> 114;
                        false -> error(("x64 SIMD: v.extract of a " ++ (al_str(Db) ++ "-byte part is unsupported")))
                    end
                end
            end,
            _Th1_1 = S0,
            _Th2_1 = xa_be_x64_emit([Ld, Tx, 5, Off], _Th1_1),
            xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th2_1);
        false ->
            Sh = al_wrap((64 - al_wrap((8 * Eb)))),
            S2 = xa_be_x64_emit([2, 11, 5, Off], S0),
            S3 = case (Sh > 0) of
                true ->
                    _Th1_2 = S2,
                    _Th2_2 = xa_be_x64_emit([34, 11, Sh], _Th1_2),
                    xa_be_x64_emit([36, 11, Sh], _Th2_2);
                false -> S2
            end,
            xa_be_x64_store_gpr(D0Xloc, 11, S3)
    end,
    _Th1_3 = S1,
    _Th2_3 = xa_be_x64_emit([97, Tx, 4, 0], _Th1_3),
    xa_be_x64_emit([11, 4, 16], _Th2_3).

%% Memory-staged `v.widen` into a destination of at most 16 bytes (f32 lanes to f64, i32 lanes to i64, sign-extended)
%% for operands in any location: the source is staged into tmp0 through a saved XMM temp, each low lane is
%% converted into tmp1 (cvtss2sd, or an r11 shl/sar sign extension), and tmp1 is stored to the destination.
xa_be_x64_emit_v_widen_mem(SrcOp, D0Xloc, D0Ty, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(D0Ty),
    Lanes = al_nth(1, Vi),
    FlP = (al_nth(0, Vi) =:= "f64"),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Tx = xa_be_x64_pick_xmm_temp(
        case (Dx >= 0) of
            true -> [Dx];
            false -> nil
        end
    ),
    _Th1_1 = begin
        _Th1 = St,
        _Th2 = xa_be_x64_emit([12, 4, 16], _Th1),
        _Th3 = xa_be_x64_emit([98, 4, 0, Tx], _Th2),
        _Th4 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th3),
        xa_be_x64_emit([98, 5, Tmp0, Tx], _Th4)
    end,
    _Th2_1 = xa_be_x64_emit_v_widen_lanes(0, Lanes, FlP, Tmp0, Tmp1, Tx, _Th1_1),
    _Th3_1 = xa_be_x64_emit([97, Tx, 5, Tmp1], _Th2_1),
    _Th4_1 = xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th3_1),
    _Th5 = xa_be_x64_emit([97, Tx, 4, 0], _Th4_1),
    xa_be_x64_emit([11, 4, 16], _Th5).

%% Converts staged lanes k..lanes-1 of `xa-be-x64-emit-v-widen-mem` (4-byte sources in tmp0, 8-byte results in tmp1).
xa_be_x64_emit_v_widen_lanes(K, Lanes, FlP, Tmp0, Tmp1, Tx, St) ->
    case (K >= Lanes) of
        true -> St;
        false ->
            xa_be_x64_emit_v_widen_lanes(
                al_wrap((K + 1)),
                Lanes,
                FlP,
                Tmp0,
                Tmp1,
                Tx,
                case al_truthy(FlP) of
                    true ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_emit([114, Tx, 5, al_wrap((Tmp0 + al_wrap((4 * K))))], _Th1),
                        _Th3 = xa_be_x64_emit([116, Tx, Tx], _Th2),
                        xa_be_x64_emit([96, 5, al_wrap((Tmp1 + al_wrap((8 * K)))), Tx], _Th3);
                    false ->
                        _Th1_1 = St,
                        _Th2_1 = xa_be_x64_emit([2, 11, 5, al_wrap((Tmp0 + al_wrap((4 * K))))], _Th1_1),
                        _Th3_1 = xa_be_x64_emit([34, 11, 32], _Th2_1),
                        _Th4 = xa_be_x64_emit([36, 11, 32], _Th3_1),
                        xa_be_x64_emit([3, 5, al_wrap((Tmp1 + al_wrap((8 * K)))), 11], _Th4)
                end
            )
    end.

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

%% Whether any (name type) destination has a 256-bit vector type.
xa_be_x64_wide_dsts_p(Ds) ->
    case (not (is_list(Ds) andalso Ds =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_wide_ty_p(xa_air_v_dst_type(al_car(Ds)))) of
            true -> true;
            false -> xa_be_x64_wide_dsts_p(al_cdr(Ds))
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
                (al_truthy(xa_be_x64_wide_dsts_p(xa_air_inst_dsts(Ins))) orelse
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
            true -> al_str(xa_air_v_dst_type(al_car(Dsts)));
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

%% Lower a single instruction for callers that do not already have its decoded opcode.
xa_be_x64_lower_inst(Ins, Ipos, AirFn, Ctx, St) ->
    Op0 = xa_air_inst_op(Ins),
    Opstr = case is_list(Op0) of
        true -> Op0;
        false -> al_str(Op0)
    end,
    N = al_len(Opstr),
    C0 = case (N > 0) of
        true -> al_at(Opstr, 0);
        false -> 0
    end,
    C2 = case (N > 2) of
        true -> al_at(Opstr, 2);
        false -> 0
    end,
    xa_be_x64_lower_inst_op(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2).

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
        true -> xa_air_v_dst_type(D0);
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
    case (Sname =:= "read") of
        true -> 0;
        false -> case (Sname =:= "write") of
            true -> 1;
            false -> case (Sname =:= "open") of
                true -> 2;
                false -> case (Sname =:= "close") of
                    true -> 3;
                    false -> case (Sname =:= "stat") of
                        true -> 4;
                        false -> case (Sname =:= "fstat") of
                            true -> 5;
                            false -> case (Sname =:= "lstat") of
                                true -> 6;
                                false -> case (Sname =:= "poll") of
                                    true -> 7;
                                    false -> case (Sname =:= "lseek") of
                                        true -> 8;
                                        false -> case (Sname =:= "mmap") of
                                            true -> 9;
                                            false -> case (Sname =:= "mprotect") of
                                                true -> 10;
                                                false -> case (Sname =:= "munmap") of
                                                    true -> 11;
                                                    false -> case (Sname =:= "madvise") of
                                                        true -> 28;
                                                        false -> case (Sname =:= "mlock") of
                                                            true -> 149;
                                                            false -> case (Sname =:= "brk") of
                                                                true -> 12;
                                                                false -> case (Sname =:= "rt_sigaction") of
                                                                    true -> 13;
                                                                    false -> case (Sname =:= "ioctl") of
                                                                        true -> 16;
                                                                        false -> case (Sname =:= "pread64") of
                                                                            true -> 17;
                                                                            false -> case (Sname =:= "pwrite64") of
                                                                                true -> 18;
                                                                                false -> case (Sname =:= "pipe") of
                                                                                    true -> 22;
                                                                                    false -> case (Sname =:= "sched_yield") of
                                                                                        true -> 24;
                                                                                        false -> case (Sname =:= "dup") of
                                                                                            true -> 32;
                                                                                            false -> case (Sname =:= "dup2") of
                                                                                                true -> 33;
                                                                                                false -> case (Sname =:= "nanosleep") of
                                                                                                    true -> 35;
                                                                                                    false -> case (Sname =:= "getpid") of
                                                                                                        true -> 39;
                                                                                                        false -> case (Sname =:= "socket") of
                                                                                                            true -> 41;
                                                                                                            false -> case (Sname =:= "connect") of
                                                                                                                true -> 42;
                                                                                                                false -> case (Sname =:= "accept") of
                                                                                                                    true -> 43;
                                                                                                                    false -> case (Sname =:= "sendto") of
                                                                                                                        true -> 44;
                                                                                                                        false -> case (Sname =:= "recvfrom") of
                                                                                                                            true -> 45;
                                                                                                                            false -> case (Sname =:= "shutdown") of
                                                                                                                                true -> 48;
                                                                                                                                false -> case (Sname =:= "bind") of
                                                                                                                                    true -> 49;
                                                                                                                                    false -> case (Sname =:= "listen") of
                                                                                                                                        true -> 50;
                                                                                                                                        false -> case (Sname =:= "setsockopt") of
                                                                                                                                            true -> 54;
                                                                                                                                            false -> case (Sname =:= "getsockopt") of
                                                                                                                                                true -> 55;
                                                                                                                                                false -> case (Sname =:= "clone") of
                                                                                                                                                    true -> 56;
                                                                                                                                                    false -> case (Sname =:= "fork") of
                                                                                                                                                        true -> 57;
                                                                                                                                                        false -> case (Sname =:= "execve") of
                                                                                                                                                            true -> 59;
                                                                                                                                                            false -> case (Sname =:= "exit") of
                                                                                                                                                                true -> 60;
                                                                                                                                                                false -> case (Sname =:= "wait4") of
                                                                                                                                                                    true -> 61;
                                                                                                                                                                    false -> case (Sname =:= "kill") of
                                                                                                                                                                        true -> 62;
                                                                                                                                                                        false -> case (Sname =:= "fcntl") of
                                                                                                                                                                            true -> 72;
                                                                                                                                                                            false -> case (Sname =:= "flock") of
                                                                                                                                                                                true -> 73;
                                                                                                                                                                                false -> case (Sname =:= "fsync") of
                                                                                                                                                                                    true -> 74;
                                                                                                                                                                                    false -> case (Sname =:= "fdatasync") of
                                                                                                                                                                                        true -> 75;
                                                                                                                                                                                        false -> case (Sname =:= "io_uring_setup") of
                                                                                                                                                                                            true -> 425;
                                                                                                                                                                                            false -> case (Sname =:= "io_uring_enter") of
                                                                                                                                                                                                true -> 426;
                                                                                                                                                                                                false -> case (Sname =:= "ftruncate") of
                                                                                                                                                                                                    true -> 77;
                                                                                                                                                                                                    false -> case (Sname =:= "fallocate") of
                                                                                                                                                                                                        true -> 285;
                                                                                                                                                                                                        false -> case (Sname =:= "getcwd") of
                                                                                                                                                                                                            true -> 79;
                                                                                                                                                                                                            false -> case (Sname =:= "chdir") of
                                                                                                                                                                                                                true -> 80;
                                                                                                                                                                                                                false -> case (Sname =:= "rename") of
                                                                                                                                                                                                                    true -> 82;
                                                                                                                                                                                                                    false -> case (Sname =:= "mkdir") of
                                                                                                                                                                                                                        true -> 83;
                                                                                                                                                                                                                        false -> case (Sname =:= "rmdir") of
                                                                                                                                                                                                                            true -> 84;
                                                                                                                                                                                                                            false -> case (Sname =:= "unlink") of
                                                                                                                                                                                                                                true -> 87;
                                                                                                                                                                                                                                false -> case (Sname =:= "readlink") of
                                                                                                                                                                                                                                    true -> 89;
                                                                                                                                                                                                                                    false -> case (Sname =:= "chmod") of
                                                                                                                                                                                                                                        true -> 90;
                                                                                                                                                                                                                                        false -> case (Sname =:= "fchmod") of
                                                                                                                                                                                                                                            true -> 91;
                                                                                                                                                                                                                                            false -> case (Sname =:= "umask") of
                                                                                                                                                                                                                                                true -> 95;
                                                                                                                                                                                                                                                false -> case (Sname =:= "getrlimit") of
                                                                                                                                                                                                                                                    true -> 97;
                                                                                                                                                                                                                                                    false -> case (Sname =:= "getuid") of
                                                                                                                                                                                                                                                        true -> 102;
                                                                                                                                                                                                                                                        false -> case (Sname =:= "getgid") of
                                                                                                                                                                                                                                                            true -> 104;
                                                                                                                                                                                                                                                            false -> case (Sname =:= "geteuid") of
                                                                                                                                                                                                                                                                true -> 107;
                                                                                                                                                                                                                                                                false -> case (Sname =:= "getegid") of
                                                                                                                                                                                                                                                                    true -> 108;
                                                                                                                                                                                                                                                                    false -> case (Sname =:= "setpgid") of
                                                                                                                                                                                                                                                                        true -> 109;
                                                                                                                                                                                                                                                                        false -> case (Sname =:= "waitid") of
                                                                                                                                                                                                                                                                            true -> 247;
                                                                                                                                                                                                                                                                            false -> case (Sname =:= "getppid") of
                                                                                                                                                                                                                                                                                true -> 110;
                                                                                                                                                                                                                                                                                false -> case (Sname =:= "prctl") of
                                                                                                                                                                                                                                                                                    true -> 157;
                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "arch_prctl") of
                                                                                                                                                                                                                                                                                        true -> 158;
                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "gettid") of
                                                                                                                                                                                                                                                                                            true -> 186;
                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "futex") of
                                                                                                                                                                                                                                                                                                true -> 202;
                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "getdents64") of
                                                                                                                                                                                                                                                                                                    true -> 217;
                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "clock_gettime") of
                                                                                                                                                                                                                                                                                                        true -> 228;
                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "exit_group") of
                                                                                                                                                                                                                                                                                                            true -> 231;
                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "openat") of
                                                                                                                                                                                                                                                                                                                true -> 257;
                                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "mkdirat") of
                                                                                                                                                                                                                                                                                                                    true -> 258;
                                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "newfstatat") of
                                                                                                                                                                                                                                                                                                                        true -> 262;
                                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "unlinkat") of
                                                                                                                                                                                                                                                                                                                            true -> 263;
                                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "renameat") of
                                                                                                                                                                                                                                                                                                                                true -> 264;
                                                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "readlinkat") of
                                                                                                                                                                                                                                                                                                                                    true -> 267;
                                                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "fchmodat") of
                                                                                                                                                                                                                                                                                                                                        true -> 268;
                                                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "ppoll") of
                                                                                                                                                                                                                                                                                                                                            true -> 271;
                                                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "accept4") of
                                                                                                                                                                                                                                                                                                                                                true -> 288;
                                                                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "dup3") of
                                                                                                                                                                                                                                                                                                                                                    true -> 292;
                                                                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "pipe2") of
                                                                                                                                                                                                                                                                                                                                                        true -> 293;
                                                                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "prlimit64") of
                                                                                                                                                                                                                                                                                                                                                            true -> 302;
                                                                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "renameat2") of
                                                                                                                                                                                                                                                                                                                                                                true -> 316;
                                                                                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "seccomp") of
                                                                                                                                                                                                                                                                                                                                                                    true -> 317;
                                                                                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "getrandom") of
                                                                                                                                                                                                                                                                                                                                                                        true -> 318;
                                                                                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "statx") of
                                                                                                                                                                                                                                                                                                                                                                            true -> 332;
                                                                                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "close_range") of
                                                                                                                                                                                                                                                                                                                                                                                true -> 436;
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
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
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
            xa_be_x64_emit_f64_bits_xmm(Bits, xa_be_x64_op_xmm_id(D0Xloc), St);
            false -> case ((Dty =:= "f32") andalso (xa_air_v_op_tag(SrcOp) =:= 'imm-f')) of
                true -> Dx = xa_be_x64_op_xmm_id(D0Xloc),
                Tx = case (Dx >= 0) of
                    true -> Dx;
                    false -> xa_be_x64_pick_xmm_temp(nil)
                end,
                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                S0 = case (Dx < 0) of
                    true -> xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp0, Tx, St);
                    false -> St
                end,
                S1 = begin
                    _Th1 = S0,
                    _Th2 = xa_be_x64_load_op_xmm_typed(SrcOp, "f32", Tx, LocMap, Vmap, Fr, DataMap, _Th1),
                    xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th2)
                end,
                case (Dx < 0) of
                    true -> xa_be_x64_emit_xmm_tmp_rest(Fr, Tx, 5, Tmp0, S1);
                    false -> S1
                end;
                false -> case (Dty =:= "i32") of
                    true -> S1_1 = xa_be_x64_move_op_to_xloc(D0Xloc, SrcOp, LocMap, Vmap, Fr, nil, DataMap, St),
                    Dg = xa_be_x64_op_gpr_id(D0Xloc),
                    case (Dg >= 0) of
                        true -> xa_be_x64_wrap_reg_width(Dg, "i32", true, S1_1);
                        false ->
                            _Th1_1 = S1_1,
                            _Th2_1 = xa_be_x64_load_gpr(D0Xloc, 11, _Th1_1),
                            _Th3 = xa_be_x64_wrap_reg_width(11, "i32", true, _Th2_1),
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
                true -> _Th1_2 = St,
                _Th2_2 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                _Th3_1 = xa_be_x64_wrap_reg_width(RD, "i8", true, _Th2_2),
                xa_be_x64_store_gpr(D0Xloc, RD, _Th3_1);
                false -> case (Dty_1 =:= "i16") of
                    true -> _Th1_3 = St,
                    _Th2_3 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                    _Th3_2 = xa_be_x64_emit([138, RD], _Th2_3),
                    _Th4 = xa_be_x64_emit([35, RD, 16], _Th3_2),
                    _Th5 = xa_be_x64_wrap_reg_width(RD, "i16", true, _Th4),
                    xa_be_x64_store_gpr(D0Xloc, RD, _Th5);
                    false -> case (Dty_1 =:= "i32") of
                        true -> _Th1_4 = St,
                        _Th2_4 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                        _Th3_3 = xa_be_x64_emit([138, RD], _Th2_4),
                        _Th4_1 = xa_be_x64_wrap_reg_width(RD, "i32", true, _Th3_3),
                        xa_be_x64_store_gpr(D0Xloc, RD, _Th4_1);
                        false -> _Th1_5 = St,
                        _Th2_5 = xa_be_x64_load_op_gpr(al_car(Args), RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_5),
                        _Th3_4 = xa_be_x64_emit([207, RD], _Th2_5),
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
                    Tx = xa_be_x64_pick_xmm_temp(nil),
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
                            false -> xa_be_x64_pick_xmm_temp(nil)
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
                                false -> xa_be_x64_pick_xmm_temp(nil)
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
                                    false -> xa_be_x64_pick_xmm_temp(nil)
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
                                    false -> xa_be_x64_pick_xmm_temp(nil)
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
                        true -> xa_be_x64_emit_divrem(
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
                                                    true -> xa_be_x64_emit_divrem(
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
        false -> case al_truthy(xa_be_x64_v_wide_inst_p(Opstr, Args, D0Ty, Valtbl)) of
            true -> error(("x64 SIMD: 256-bit " ++ (Opstr ++ (" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst " ++ (format_sexp(D0Xloc) ++ (" args " ++ format_sexp(Args)))))));
            false -> case (Opstr =:= "v.load") of
                true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                Rem = case al_truthy(HasTy) of
                    true -> al_cdr(Args);
                    false -> Args
                end,
                xa_be_x64_emit_v_load(D0Xloc, D0Ty, Rem, LocMap, Vmap, Fr, DataMap, St);
                false -> case (Opstr =:= "v.store") of
                    true -> HasTy_1 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                    Rem_1 = case al_truthy(HasTy_1) of
                        true -> al_cdr(Args);
                        false -> Args
                    end,
                    Vty = case al_truthy(HasTy_1) of
                        true -> xa_air_v_op_arg1(al_car(Args));
                        false -> xa_air_v_op_type(al_nth(2, Rem_1), Valtbl)
                    end,
                    xa_be_x64_emit_v_store(Vty, Rem_1, LocMap, Vmap, Fr, DataMap, St);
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
                                        false -> case (Opstr =:= "v.movemask") of
                                            true -> HasTy_2 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                            SrcOp = case al_truthy(HasTy_2) of
                                                true -> al_nth(1, Args);
                                                false -> al_car(Args)
                                            end,
                                            xa_be_x64_emit_v_movemask(D0Xloc, SrcOp, Valtbl, LocMap, Vmap, Fr, DataMap, St);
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
                                                                Rem_2 = case al_truthy(HasTy_5) of
                                                                    true -> al_cdr(Args);
                                                                    false -> Args
                                                                end,
                                                                xa_be_x64_emit_v_extract_mem(
                                                                    al_nth(0, Rem_2),
                                                                    xa_air_v_op_arg1(al_nth(1, Rem_2)),
                                                                    D0Xloc,
                                                                    D0Ty,
                                                                    Valtbl,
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
                                    xa_be_x64_emit([71, 208, 11], _Th3);
                                    false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                                end
                            end
                        end
                    end
                end
            end
        end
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
            true -> xa_be_x64_mv_post_clear(
                Dsts,
                Rdsts,
                xa_be_x64_emit_call_rt(Rdsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St)
            );
            false -> case (Opstr =:= "call.ext") of
                true -> Td = case (al_len(Ctx) > 13) of
                    true -> al_at(Ctx, 13);
                    false -> nil
                end,
                xa_be_x64_emit_call_ext_td(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, Td, St);
                false -> case (Opstr =:= "call.ext.raw") of
                    true -> Td_1 = case (al_len(Ctx) > 13) of
                        true -> al_at(Ctx, 13);
                        false -> nil
                    end,
                    xa_be_x64_emit_call_ext_raw_td(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, Td_1, St);
                    false -> case (Opstr =:= "call.clo") of
                        true -> xa_be_x64_mv_post_clear(
                            Dsts,
                            Rdsts,
                            xa_be_x64_emit_call_clo(Rdsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St)
                        );
                        false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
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

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

