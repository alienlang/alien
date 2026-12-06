% [Alien pure view (erlang) | 72 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_pwf_rt_kind/1, xa_air_pwf_subtag/1, xa_air_pwf_op/1, xa_air_pwf_dst/1, xa_air_pwf_var/1, xa_air_pwf_imm_p/2, xa_air_pwf_safe_op_p/1, xa_air_pwf_safe_inst_p/1, xa_air_pwf_bump/2, xa_air_pwf_use_stk/2, xa_air_pwf_use_insts/4, xa_air_pwf_uses/4, xa_air_pwf_defs/6, xa_air_pwf_def_of/3, xa_air_pwf_irr_stk/3, xa_air_pwf_edges/3, xa_air_pwf_add_preds/3, xa_air_pwf_cfg/6, xa_air_pwf_irr_insts/5, xa_air_pwf_sole_pred/2, xa_air_pwf_br_cond/2, xa_air_pwf_sb_check_p/3, xa_air_pwf_guard_p/6, xa_air_pwf_fail_kind/4, xa_air_pwf_skip_op_p/1, xa_air_pwf_skip_insts_ok_p/5, xa_air_pwf_local_uses/3, xa_air_pwf_skip_ok_p/4, xa_air_pwf_site_h/9, xa_air_pwf_site/6, xa_air_pwf_sites/8, xa_air_pwf_any_probe_p/3, xa_air_pwf_xfer/4, xa_air_pwf_edge_st/3, xa_air_pwf_edge_sts/4, xa_air_pwf_all_same_p/3, xa_air_pwf_meet_keys/4, xa_air_pwf_arg_proof/3, xa_air_pwf_param_mode/6, xa_air_pwf_flag_args/5, xa_air_pwf_ekey/2, xa_air_pwf_fresh/2, xa_air_pwf_join_params/7, xa_air_pwf_new_flag/6, xa_air_pwf_join_vals/6, xa_air_pwf_cand_keys/3, xa_air_pwf_cand_add/3, xa_air_pwf_join/6, xa_air_pwf_retreat_p/3, xa_air_pwf_barrier_p/5, xa_air_pwf_walk/8, xa_air_pwf_decide/3, xa_air_pwf_wsite/2, xa_air_pwf_flag_map/2, xa_air_pwf_dec_flags/2, xa_air_pwf_arg_flags/2, xa_air_pwf_need/3, xa_air_pwf_bflags/3, xa_air_pwf_assoc/2, xa_air_pwf_rec_args/3, xa_air_pwf_ref_args/5, xa_air_pwf_rw_block/4, xa_air_pwf_flag_params/2, xa_air_pwf_rw_blocks/6, xa_air_pwf_take/5, xa_air_pwf_sb_tail/3, xa_air_pwf_rw_site/5, xa_air_pwf_rw_sites/7, xa_air_pwf_assemble/6, xa_air_pwf_run/3, xa_air_pwf_any_elim_p/1, xa_air_opt_pwf_fn/1]).

%% Container kind of an inline FBIP slow-path routine (the cold callee of a fused update site), else nil.
xa_air_pwf_rt_kind(Rtn) ->
    case (not is_list(Rtn)) of
        true -> nil;
        false -> case (Rtn =:= "rt_fbip_i64_vec_set") of
            true -> i64;
            false -> case (Rtn =:= "rt_fbip_f64_vec_set") of
                true -> f64;
                false -> case (Rtn =:= "rt_fbip_i32_vec_set") of
                    true -> i32;
                    false -> case (Rtn =:= "rt_fbip_f32_vec_set") of
                        true -> f32;
                        false -> case (Rtn =:= "rt_fbip_u8_vec_set") of
                            true -> u8;
                            false -> case al_truthy(string_eq_at(Rtn, 0, "rt_fbip_strbuf_push_")) of
                                true -> strbuf;
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Header subtag (`header & 248`) of a container kind.
xa_air_pwf_subtag(K) ->
    case (K =:= f64) of
        true -> 56;
        false -> case (K =:= f32) of
            true -> 88;
            false -> case (K =:= i64) of
                true -> 136;
                false -> case (K =:= i32) of
                    true -> 184;
                    false -> case (K =:= u8) of
                        true -> 248;
                        false -> case (K =:= strbuf) of
                            true -> 208;
                            false -> -1
                        end
                    end
                end
            end
        end
    end.

%% Opcode string of an instruction (ops may be strings or symbols).
xa_air_pwf_op(Ins) ->
    O = xa_air_inst_op(Ins),
    case is_list(O) of
        true -> O;
        false -> al_str(O)
    end.

%% Single destination name of an instruction, else nil.
xa_air_pwf_dst(Ins) ->
    Ds = xa_air_inst_dsts(Ins),
    case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
        true -> xa_air_v_dst_name(al_car(Ds));
        false -> nil
    end.

%% SSA name of a `var` operand, else nil.
xa_air_pwf_var(Op) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_air_v_op_arg1(Op);
        false -> nil
    end.

%% True when operand `op` is the immediate integer `k`.
xa_air_pwf_imm_p(Op, K) ->
    ((xa_air_v_op_tag(Op) =:= 'imm-i') andalso (xa_air_v_op_arg1(Op) =:= K)).

%% Instructions that leave every proof intact: pure value computation, loads (including thread-context reads),
%% plain stores and the inline ownership probes. Nothing here calls, allocates, reaches a GC safepoint, changes the
%% thread context or an arena, or returns abnormally except by a noreturn trap.
xa_air_pwf_safe_op_p(Op) ->
    ((Op =:= "h.const") orelse
        (Op =:= "h.refine") orelse
        (Op =:= "l.add") orelse
        (Op =:= "l.sub") orelse
        (Op =:= "l.mul") orelse
        (Op =:= "l.and") orelse
        (Op =:= "l.or") orelse
        (Op =:= "l.xor") orelse
        (Op =:= "l.shl") orelse
        (Op =:= "l.shr") orelse
        (Op =:= "l.sar") orelse
        (Op =:= "l.neg") orelse
        (Op =:= "l.not") orelse
        (Op =:= "l.add.ovf") orelse
        (Op =:= "l.sub.ovf") orelse
        (Op =:= "l.mul.ovf") orelse
        (Op =:= "l.add.c") orelse
        (Op =:= "l.sub.c") orelse
        (Op =:= "l.mulh") orelse
        (Op =:= "l.umulh") orelse
        (Op =:= "l.sdiv") orelse
        (Op =:= "l.srem") orelse
        (Op =:= "l.udiv") orelse
        (Op =:= "l.urem") orelse
        (Op =:= "l.eq") orelse
        (Op =:= "l.ne") orelse
        (Op =:= "l.lt") orelse
        (Op =:= "l.le") orelse
        (Op =:= "l.gt") orelse
        (Op =:= "l.ge") orelse
        (Op =:= "l.ult") orelse
        (Op =:= "l.ule") orelse
        (Op =:= "l.ugt") orelse
        (Op =:= "l.uge") orelse
        (Op =:= "l.select") orelse
        (Op =:= "l.copy") orelse
        (Op =:= "l.load") orelse
        (Op =:= "l.loadx") orelse
        (Op =:= "l.load.imm") orelse
        (Op =:= "l.tc.load") orelse
        (Op =:= "l.store") orelse
        (Op =:= "l.storex") orelse
        (Op =:= "l.fix.word") orelse
        (Op =:= "l.val.bits") orelse
        (Op =:= "l.tag") orelse
        (Op =:= "l.untag") orelse
        (Op =:= "l.i64.to.ptr") orelse
        (Op =:= "l.ptr.to.i64") orelse
        (Op =:= "l.ptr.add") orelse
        (Op =:= "l.trunc") orelse
        (Op =:= "l.zext") orelse
        (Op =:= "l.sext") orelse
        (Op =:= "l.fadd") orelse
        (Op =:= "l.fsub") orelse
        (Op =:= "l.fmul") orelse
        (Op =:= "l.fdiv") orelse
        (Op =:= "l.fsqrt") orelse
        (Op =:= "l.fma") orelse
        (Op =:= "l.fmsub") orelse
        (Op =:= "l.fcmp") orelse
        (Op =:= "l.cvt.i64.f64") orelse
        (Op =:= "l.cvt.f64.i64") orelse
        (Op =:= "l.cvt.f32.f64") orelse
        (Op =:= "l.cvt.f64.f32") orelse
        (Op =:= "l.bitcast") orelse
        (Op =:= "l.bits.f64") orelse
        (Op =:= "l.f64.bits") orelse
        (Op =:= "l.clz") orelse
        (Op =:= "l.ctz") orelse
        (Op =:= "l.popcnt") orelse
        (Op =:= "l.bswap") orelse
        (Op =:= "l.rotr32") orelse
        (Op =:= "l.nop")).

%% True when instruction `ins` keeps every proof: an allowlisted op, or one of the inline TC-window probes.
xa_air_pwf_safe_inst_p(Ins) ->
    Op = xa_air_pwf_op(Ins),
    case (Op =:= "call.rt") of
        true ->
            Rtn = xa_air_v_callee_name(xa_air_inst_args(Ins)),
            ((xa_list_len(xa_air_inst_args(Ins)) =:= 2) andalso
                ((Rtn =:= "rt_w1d_vec_writable") orelse (Rtn =:= "rt_w1d_in_nursery")));
        false -> xa_air_pwf_safe_op_p(Op)
    end.

%% Increment the use count of SSA name `n` in map `m`.
xa_air_pwf_bump(M, N) ->
    C = maps:get(N, M, nil),
    al_put(M, N, case (C =:= nil orelse C =:= []) of
    true -> 1;
    false -> al_wrap((C + 1))
end).

%% Count every `var` use in an operand worklist `stk` into map `m` (nested block-reference arguments, switch arms
%% and any other list form included, so a count is never low).
xa_air_pwf_use_stk(Stk, M) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> M;
        false ->
            O = al_car(Stk),
            case (not (is_list(O) andalso O =/= [])) of
                true -> xa_air_pwf_use_stk(al_cdr(Stk), M);
                false -> case ((al_car(O) =:= var) andalso al_pairp(al_cdr(O))) of
                    true -> xa_air_pwf_use_stk(al_cdr(Stk), xa_air_pwf_bump(M, al_nth(1, O)));
                    false -> xa_air_pwf_use_stk(xa_append_fast(O, al_cdr(Stk)), M)
                end
            end
    end.

%% Use counts of the instructions `i..n-1` of one block into map `m`.
xa_air_pwf_use_insts(Insts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_air_pwf_use_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_pwf_use_stk(xa_air_inst_args(xa_air_v_inst_at(Insts, I)), M)
            )
    end.

%% Use counts (instruction and terminator operands) of the blocks `b..nb-1` into map `m`.
xa_air_pwf_uses(Blocks, B, Nb, M) ->
    case (B >= Nb) of
        true -> M;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_air_pwf_use_insts(Insts, 0, xa_air_v_ninsts(Insts), M),
            Term = xa_air_blk_term(Blk),
            xa_air_pwf_uses(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                case (Term =:= nil orelse Term =:= []) of
                    true -> M1;
                    false -> xa_air_pwf_use_stk(xa_air_term_args(Term), M1)
                end
            )
    end.

%% Map every instruction destination of the blocks `b..nb-1` to `(block-index . instruction)`.
xa_air_pwf_defs(Blocks, B, Nb, Insts, I, M) ->
    case (I < xa_air_v_ninsts(Insts)) of
        true -> Ins = xa_air_v_inst_at(Insts, I),
        D = xa_air_pwf_dst(Ins),
        xa_air_pwf_defs(
            Blocks,
            B,
            Nb,
            Insts,
            al_wrap((I + 1)),
            case (D =:= nil orelse D =:= []) of
                true -> M;
                false -> al_put(M, D, al_cons(al_wrap((B - 1)), Ins))
            end
        );
        false -> case (B >= Nb) of
            true -> M;
            false -> xa_air_pwf_defs(Blocks, al_wrap((B + 1)), Nb, xa_air_blk_insts(al_at(Blocks, B)), 0, M)
        end
    end.

%% Defining instruction of the SSA name in operand `op` when its opcode is `want`, else nil.
xa_air_pwf_def_of(Op, Want, Defs) ->
    N = xa_air_pwf_var(Op),
    D = case (N =:= nil orelse N =:= []) of
        true -> nil;
        false -> maps:get(N, Defs, nil)
    end,
    case ((is_list(D) andalso D =/= []) andalso (xa_air_pwf_op(al_cdr(D)) =:= Want)) of
        true -> al_cdr(D);
        false -> nil
    end.

%% Record every `blk-ref` target named anywhere in operand worklist `stk` as irregular (reached by a transfer this
%% pass does not model, so it never carries a proof).
xa_air_pwf_irr_stk(Stk, Blkidx, M) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> M;
        false ->
            O = al_car(Stk),
            case (not (is_list(O) andalso O =/= [])) of
                true -> xa_air_pwf_irr_stk(al_cdr(Stk), Blkidx, M);
                false -> case (al_car(O) =:= 'blk-ref') of
                    true -> T0 = maps:get(xa_air_v_op_arg1(O), Blkidx, nil),
                    xa_air_pwf_irr_stk(
                        al_cons(al_nth(2, O), al_cdr(Stk)),
                        Blkidx,
                        case (T0 =:= nil orelse T0 =:= []) of
                            true -> M;
                            false -> al_put(M, T0, true)
                        end
                    );
                    false -> xa_air_pwf_irr_stk(xa_append_fast(O, al_cdr(Stk)), Blkidx, M)
                end
            end
    end.

%% Regular `jump`/`br` edges of block `b` as `(target-index arm args)` (arm 0 = jump, 1/2 = br true/false), or nil.
xa_air_pwf_edges(Term, B, Blkidx) ->
    Top = case (Term =:= nil orelse Term =:= []) of
        true -> "";
        false -> al_str(xa_air_term_op(Term))
    end,
    Targs = case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false -> xa_air_term_args(Term)
    end,
    case ((Top =:= "jump") andalso
        (is_list(Targs) andalso Targs =/= []) andalso
        al_null(al_cdr(Targs)) andalso
        (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref')) of
        true -> [[maps:get(xa_air_v_op_arg1(al_car(Targs)), Blkidx, nil), 0, xa_air_v_op_arg2(al_car(Targs))]];
        false -> case ((Top =:= "br") andalso
            (xa_list_len(Targs) =:= 3) andalso
            (xa_air_v_op_tag(al_nth(1, Targs)) =:= 'blk-ref') andalso
            (xa_air_v_op_tag(al_nth(2, Targs)) =:= 'blk-ref')) of
            true -> [
                [maps:get(xa_air_v_op_arg1(al_nth(1, Targs)), Blkidx, nil), 1, xa_air_v_op_arg2(al_nth(1, Targs))],
                [maps:get(xa_air_v_op_arg1(al_nth(2, Targs)), Blkidx, nil), 2, xa_air_v_op_arg2(al_nth(2, Targs))]
            ];
            false -> nil
        end
    end.

%% Add the regular in-edges of block `b` (`edges`) to predecessor map `pm` (target -> list of `(pred arm args)`).
xa_air_pwf_add_preds(Edges, B, Pm) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> Pm;
        false ->
            E = al_car(Edges),
            Tg = al_nth(0, E),
            Old = maps:get(Tg, Pm, nil),
            xa_air_pwf_add_preds(
                al_cdr(Edges),
                B,
                case (Tg =:= nil orelse Tg =:= []) of
                    true -> Pm;
                    false ->
                        al_put(Pm, Tg, al_cons([B, al_nth(1, E), al_nth(2, E)], case (Old =:= nil orelse Old =:= []) of
                    true -> nil;
                    false -> Old
                end))
                end
            )
    end.

%% Predecessor map and irregular-target set of the blocks `b..nb-1`: `(preds . irregular)`. Instruction operands that
%% name blocks (case dispatch, catch entry) and terminators other than `jump`/`br` make their targets irregular.
xa_air_pwf_cfg(Blocks, B, Nb, Blkidx, Pm, Irr) ->
    case (B >= Nb) of
        true -> al_cons(Pm, Irr);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Edges = xa_air_pwf_edges(Term, B, Blkidx),
            Irr1 = xa_air_pwf_irr_insts(Insts, 0, xa_air_v_ninsts(Insts), Blkidx, Irr),
            Irr2 = case ((Term =:= nil orelse Term =:= []) orelse (is_list(Edges) andalso Edges =/= [])) of
                true -> Irr1;
                false -> xa_air_pwf_irr_stk(xa_air_term_args(Term), Blkidx, Irr1)
            end,
            xa_air_pwf_cfg(Blocks, al_wrap((B + 1)), Nb, Blkidx, xa_air_pwf_add_preds(Edges, B, Pm), Irr2)
    end.

%% Irregular targets named by the instruction operands `i..n-1` of one block.
xa_air_pwf_irr_insts(Insts, I, N, Blkidx, Irr) ->
    case (I >= N) of
        true -> Irr;
        false ->
            xa_air_pwf_irr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Blkidx,
                xa_air_pwf_irr_stk(xa_air_inst_args(xa_air_v_inst_at(Insts, I)), Blkidx, Irr)
            )
    end.

%% The only `(pred arm args)` in-edge of block `b`, else nil.
xa_air_pwf_sole_pred(Preds, B) ->
    Ps = maps:get(B, Preds, nil),
    case ((is_list(Ps) andalso Ps =/= []) andalso al_null(al_cdr(Ps))) of
        true -> al_car(Ps);
        false -> nil
    end.

%% Condition SSA name of block `blk`'s `br` when its true arm and its false arm (to block `fname`) carry no
%% arguments, else nil.
xa_air_pwf_br_cond(Blk, Fname) ->
    Term = xa_air_blk_term(Blk),
    Targs = case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false -> xa_air_term_args(Term)
    end,
    case ((not (Term =:= nil orelse Term =:= [])) andalso
        (al_str(xa_air_term_op(Term)) =:= "br") andalso
        (xa_list_len(Targs) =:= 3) andalso
        (xa_air_v_op_tag(al_nth(1, Targs)) =:= 'blk-ref') andalso
        (xa_air_v_op_tag(al_nth(2, Targs)) =:= 'blk-ref') andalso
        al_null(xa_air_v_op_arg2(al_nth(1, Targs))) andalso
        al_null(xa_air_v_op_arg2(al_nth(2, Targs))) andalso
        (xa_air_v_op_arg1(al_nth(2, Targs)) =:= Fname)) of
        true -> xa_air_pwf_var(al_nth(0, Targs));
        false -> nil
    end.

%% True when block `blk` ends in the update's `sandbox != 2` check: `br (l.ne (l.tc.load sandbox) 2) _ FAIL`.
xa_air_pwf_sb_check_p(Blk, Fname, Defs) ->
    C = xa_air_pwf_br_cond(Blk, Fname),
    Ne = case (C =:= nil orelse C =:= []) of
        true -> nil;
        false -> xa_air_pwf_def_of([var, C], "l.ne", Defs)
    end,
    Nargs = case (Ne =:= nil orelse Ne =:= []) of
        true -> nil;
        false -> xa_air_inst_args(Ne)
    end,
    Ld = case ((xa_list_len(Nargs) =:= 2) andalso al_truthy(xa_air_pwf_imm_p(al_nth(1, Nargs), 2))) of
        true -> xa_air_pwf_def_of(al_nth(0, Nargs), "l.tc.load", Defs);
        false -> nil
    end,
    Largs = case (Ld =:= nil orelse Ld =:= []) of
        true -> nil;
        false -> xa_air_inst_args(Ld)
    end,
    ((xa_list_len(Largs) =:= 2) andalso
        (xa_air_v_op_tag(al_nth(0, Largs)) =:= 'imm-type') andalso
        (al_str(xa_air_v_op_arg1(al_nth(0, Largs))) =:= "i64") andalso
        (xa_air_v_op_tag(al_nth(1, Largs)) =:= 'imm-sym') andalso
        (al_str(xa_air_v_op_arg1(al_nth(1, Largs))) =:= "sandbox")).

%% True when block `blk` is one of the two subtag guards on `v` of `xa-air-h2l-emit-subtag-guard`, branching to FAIL
%% otherwise: `which` 'tag is `((l.val.bits v) & 7) == 5`, 'sub is `((l.load i64 v -5) & 248) == want`.
xa_air_pwf_guard_p(Blk, Fname, V, Which, Want, Defs) ->
    C = xa_air_pwf_br_cond(Blk, Fname),
    EqIns = case (C =:= nil orelse C =:= []) of
        true -> nil;
        false -> xa_air_pwf_def_of([var, C], "l.eq", Defs)
    end,
    Eargs = case (EqIns =:= nil orelse EqIns =:= []) of
        true -> nil;
        false -> xa_air_inst_args(EqIns)
    end,
    AndIns = case ((xa_list_len(Eargs) =:= 2) andalso al_truthy(xa_air_pwf_imm_p(al_nth(1, Eargs), Want))) of
        true -> xa_air_pwf_def_of(al_nth(0, Eargs), "l.and", Defs);
        false -> nil
    end,
    Aargs = case (AndIns =:= nil orelse AndIns =:= []) of
        true -> nil;
        false -> xa_air_inst_args(AndIns)
    end,
    Src = case ((xa_list_len(Aargs) =:= 2) andalso
        al_truthy(xa_air_pwf_imm_p(
            al_nth(1, Aargs),
            case (Which =:= tag) of
                true -> 7;
                false -> 248
            end
        ))) of
        true ->
            xa_air_pwf_def_of(
                al_nth(0, Aargs),
                case (Which =:= tag) of
                    true -> "l.val.bits";
                    false -> "l.load"
                end,
                Defs
            );
        false -> nil
    end,
    Sargs = case (Src =:= nil orelse Src =:= []) of
        true -> nil;
        false -> xa_air_inst_args(Src)
    end,
    case (Src =:= nil orelse Src =:= []) of
        true -> nil;
        false -> case (Which =:= tag) of
            true -> (xa_air_pwf_var(al_nth(0, Sargs)) =:= V);
            false -> case (xa_list_len(Sargs) =:= 3) of
                true ->
                    case (xa_air_pwf_var(al_nth(1, Sargs)) =:= V) of
                        true ->
                            xa_air_pwf_imm_p(al_nth(2, Sargs), -5);
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Container kind of the update whose cold block `blk` calls an inline FBIP routine on `v`, else nil.
xa_air_pwf_fail_kind(Insts, I, N, V) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Args = xa_air_inst_args(Ins),
            K = case (xa_air_pwf_op(Ins) =:= "call.rt") of
                true -> xa_air_pwf_rt_kind(xa_air_v_callee_name(Args));
                false -> nil
            end,
            case ((not (K =:= nil orelse K =:= [])) andalso
                al_pairp(al_cdr(Args)) andalso
                (xa_air_pwf_var(al_nth(1, Args)) =:= V)) of
                true -> K;
                false -> xa_air_pwf_fail_kind(Insts, al_wrap((I + 1)), N, V)
            end
    end.

%% Pure guard computations the rewrite may skip (it never skips a store, call or trapping op).
xa_air_pwf_skip_op_p(Ins) ->
    Op = xa_air_pwf_op(Ins),
    ((Op =:= "l.val.bits") orelse
        (Op =:= "l.and") orelse
        (Op =:= "l.eq") orelse
        (Op =:= "l.ne") orelse
        (Op =:= "l.load") orelse
        (Op =:= "l.sub") orelse
        (Op =:= "h.const") orelse
        ((Op =:= "call.rt") andalso
            (xa_air_v_callee_name(xa_air_inst_args(Ins)) =:= "rt_w1d_vec_writable"))).

%% True when every instruction `i..n-1` of a skipped block is a pure guard computation whose value is used only
%% inside the skipped blocks (`uses` counts the whole function, `lu` the skipped blocks).
xa_air_pwf_skip_insts_ok_p(Insts, I, N, Uses, Lu) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            D = xa_air_pwf_dst(Ins),
            case al_truthy(xa_air_pwf_skip_op_p(Ins)) of
                true ->
                    case (not (D =:= nil orelse D =:= [])) of
                        true ->
                            case (maps:get(D, Uses, nil) =:= maps:get(D, Lu, nil)) of
                                true ->
                                    xa_air_pwf_skip_insts_ok_p(Insts, al_wrap((I + 1)), N, Uses, Lu);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Use counts restricted to the blocks `bs` (instructions and terminators).
xa_air_pwf_local_uses(Blocks, Bs, M) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> M;
        false ->
            Blk = al_at(Blocks, al_car(Bs)),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_air_pwf_use_insts(Insts, 0, xa_air_v_ninsts(Insts), M),
            xa_air_pwf_local_uses(
                Blocks,
                al_cdr(Bs),
                xa_air_pwf_use_stk(xa_air_term_args(xa_air_blk_term(Blk)), M1)
            )
    end.

%% True when every block of `bs` passes `xa-air-pwf-skip-insts-ok-p`.
xa_air_pwf_skip_ok_p(Blocks, Bs, Uses, Lu) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> true;
        false -> case al_truthy(begin
            Insts = xa_air_blk_insts(al_at(Blocks, al_car(Bs))),
            xa_air_pwf_skip_insts_ok_p(Insts, 0, xa_air_v_ninsts(Insts), Uses, Lu)
        end) of
            true -> xa_air_pwf_skip_ok_p(Blocks, al_cdr(Bs), Uses, Lu);
            false -> nil
        end
    end.

%% Walk back from the probe block W through its subtag guards on `v` (when present) to the block H whose `br` checks
%% `sandbox != 2`: every hop is a sole in-edge on a guard's true arm and every false arm reaches FAIL. Returns the
%% site `(h w p f v kind guards)` when the skipped blocks are clean, else nil.
xa_air_pwf_site_h(Blocks, W, P, F, V, Kind, Preds, Defs, Uses) ->
    Fname = xa_air_blk_name(al_at(Blocks, F)),
    E1 = xa_air_pwf_sole_pred(Preds, W),
    X = case ((is_list(E1) andalso E1 =/= []) andalso (al_nth(1, E1) =:= 1)) of
        true -> al_nth(0, E1);
        false -> nil
    end,
    SubP = case (not (X =:= nil orelse X =:= [])) of
        true ->
            xa_air_pwf_guard_p(al_at(Blocks, X), Fname, V, sub, xa_air_pwf_subtag(Kind), Defs);
        false -> nil
    end,
    E2 = case al_truthy(SubP) of
        true -> xa_air_pwf_sole_pred(Preds, X);
        false -> nil
    end,
    G1 = case ((is_list(E2) andalso E2 =/= []) andalso
        (al_nth(1, E2) =:= 1) andalso
        al_truthy(xa_air_pwf_guard_p(al_at(Blocks, al_nth(0, E2)), Fname, V, tag, 5, Defs))) of
        true -> al_nth(0, E2);
        false -> nil
    end,
    E3 = case (G1 =:= nil orelse G1 =:= []) of
        true -> nil;
        false -> xa_air_pwf_sole_pred(Preds, G1)
    end,
    H = case (X =:= nil orelse X =:= []) of
        true -> nil;
        false -> case (not al_truthy(SubP)) of
            true -> case al_truthy(xa_air_pwf_sb_check_p(al_at(Blocks, X), Fname, Defs)) of
                true -> X;
                false -> nil
            end;
            false -> case ((is_list(E3) andalso E3 =/= []) andalso
                (al_nth(1, E3) =:= 1) andalso
                al_truthy(xa_air_pwf_sb_check_p(al_at(Blocks, al_nth(0, E3)), Fname, Defs))) of
                true -> al_nth(0, E3);
                false -> nil
            end
        end
    end,
    Guards = case al_truthy(SubP) of
        true -> [G1, X];
        false -> nil
    end,
    Skip = al_cons(W, Guards),
    case ((not (H =:= nil orelse H =:= [])) andalso
        (not (H =:= W)) andalso
        (not (H =:= P)) andalso
        al_truthy(xa_air_pwf_skip_ok_p(Blocks, Skip, Uses, xa_air_pwf_local_uses(Blocks, Skip, #{})))) of
        true -> [H, W, P, F, V, Kind, Guards];
        false -> nil
    end.

%% Update site whose ownership probe ends block `w`: its last two instructions are `own = rt_w1d_vec_writable(obj)`,
%% `c = own != 0` and its `br c P FAIL` reaches the in-place block P (W its sole predecessor) and the cold FAIL block
%% that calls the update's FBIP routine on the same container. Returns the site record, else nil.
xa_air_pwf_site(Blocks, W, Preds, Defs, Uses, Blkidx) ->
    Blk = al_at(Blocks, W),
    Insts = xa_air_blk_insts(Blk),
    Ni = xa_air_v_ninsts(Insts),
    Term = xa_air_blk_term(Blk),
    Targs = case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false -> xa_air_term_args(Term)
    end,
    BrP = ((Ni >= 2) andalso
        (al_str(xa_air_term_op(Term)) =:= "br") andalso
        (xa_list_len(Targs) =:= 3) andalso
        (xa_air_v_op_tag(al_nth(1, Targs)) =:= 'blk-ref') andalso
        (xa_air_v_op_tag(al_nth(2, Targs)) =:= 'blk-ref')),
    OwnIns = case al_truthy(BrP) of
        true -> xa_air_v_inst_at(Insts, al_wrap((Ni - 2)));
        false -> nil
    end,
    TstIns = case al_truthy(BrP) of
        true -> xa_air_v_inst_at(Insts, al_wrap((Ni - 1)));
        false -> nil
    end,
    Oargs = case al_truthy(BrP) of
        true -> xa_air_inst_args(OwnIns);
        false -> nil
    end,
    Targs2 = case al_truthy(BrP) of
        true -> xa_air_inst_args(TstIns);
        false -> nil
    end,
    ProbeP = case al_truthy(BrP) of
        true ->
            case (xa_air_pwf_op(OwnIns) =:= "call.rt") of
                true ->
                    case (xa_list_len(Oargs) =:= 2) of
                        true ->
                            case (xa_air_v_callee_name(Oargs) =:= "rt_w1d_vec_writable") of
                                true ->
                                    case (xa_air_pwf_op(TstIns) =:= "l.ne") of
                                        true ->
                                            case (xa_list_len(Targs2) =:= 2) of
                                                true ->
                                                    case (xa_air_pwf_var(al_nth(0, Targs2)) =:= xa_air_pwf_dst(OwnIns)) of
                                                        true ->
                                                            case al_truthy(xa_air_pwf_imm_p(al_nth(1, Targs2), 0)) of
                                                                true ->
                                                                    (xa_air_pwf_var(al_nth(0, Targs)) =:= xa_air_pwf_dst(TstIns));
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
                    end;
                false -> nil
            end;
        false -> nil
    end,
    SubIns = case al_truthy(ProbeP) of
        true -> xa_air_pwf_def_of(al_nth(1, Oargs), "l.sub", Defs);
        false -> nil
    end,
    Sargs = case (SubIns =:= nil orelse SubIns =:= []) of
        true -> nil;
        false -> xa_air_inst_args(SubIns)
    end,
    VbIns = case ((xa_list_len(Sargs) =:= 2) andalso al_truthy(xa_air_pwf_imm_p(al_nth(1, Sargs), 5))) of
        true -> xa_air_pwf_def_of(al_nth(0, Sargs), "l.val.bits", Defs);
        false -> nil
    end,
    V = case (VbIns =:= nil orelse VbIns =:= []) of
        true -> nil;
        false -> xa_air_pwf_var(al_car(xa_air_inst_args(VbIns)))
    end,
    P = case (V =:= nil orelse V =:= []) of
        true -> nil;
        false -> maps:get(xa_air_v_op_arg1(al_nth(1, Targs)), Blkidx, nil)
    end,
    F = case (V =:= nil orelse V =:= []) of
        true -> nil;
        false -> maps:get(xa_air_v_op_arg1(al_nth(2, Targs)), Blkidx, nil)
    end,
    Fins = case (F =:= nil orelse F =:= []) of
        true -> nil;
        false -> xa_air_blk_insts(al_at(Blocks, F))
    end,
    Kind = case (F =:= nil orelse F =:= []) of
        true -> nil;
        false -> xa_air_pwf_fail_kind(Fins, 0, xa_air_v_ninsts(Fins), V)
    end,
    Pe = case (Kind =:= nil orelse Kind =:= []) of
        true -> nil;
        false -> xa_air_pwf_sole_pred(Preds, P)
    end,
    case ((is_list(Pe) andalso Pe =/= []) andalso
        (al_nth(0, Pe) =:= W) andalso
        (not (P =:= F)) andalso
        al_null(xa_air_v_op_arg2(al_nth(1, Targs))) andalso
        al_null(xa_air_v_op_arg2(al_nth(2, Targs))) andalso
        al_null(xa_air_blk_params(al_at(Blocks, P)))) of
        true -> xa_air_pwf_site_h(Blocks, W, P, F, V, Kind, Preds, Defs, Uses);
        false -> nil
    end.

%% Update sites of the blocks `b..nb-1` (see `xa-air-pwf-site`).
xa_air_pwf_sites(Blocks, B, Nb, Preds, Defs, Uses, Blkidx, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            S = xa_air_pwf_site(Blocks, B, Preds, Defs, Uses, Blkidx),
            xa_air_pwf_sites(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Preds,
                Defs,
                Uses,
                Blkidx,
                case (S =:= nil orelse S =:= []) of
                    true -> Acc;
                    false -> al_cons(S, Acc)
                end
            )
    end.

%% True when some block of `b..nb-1` ends with an ownership probe and its test (the cheap pre-screen).
xa_air_pwf_any_probe_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            N = xa_air_v_ninsts(Insts),
            Ins = case (N >= 2) of
                true -> xa_air_v_inst_at(Insts, al_wrap((N - 2)));
                false -> nil
            end,
            case ((not (Ins =:= nil orelse Ins =:= [])) andalso
                (xa_air_pwf_op(Ins) =:= "call.rt") andalso
                (xa_air_v_callee_name(xa_air_inst_args(Ins)) =:= "rt_w1d_vec_writable")) of
                true -> true;
                false -> xa_air_pwf_any_probe_p(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% Exit proofs of a block from its entry proofs: any instruction outside the allowlist drops them all (proofs are only
%% ever added on edges, so the walk can stop there).
xa_air_pwf_xfer(Insts, I, N, St) ->
    case (I >= N) of
        true -> St;
        false -> case al_truthy(xa_air_pwf_safe_inst_p(xa_air_v_inst_at(Insts, I))) of
            true -> xa_air_pwf_xfer(Insts, al_wrap((I + 1)), N, St);
            false -> #{}
        end
    end.

%% Proofs on the in-edge `(pred arm args)`: the predecessor's exit proofs, plus the site container proven of its kind
%% on the in-place (true) arm of a site's probe block.
xa_air_pwf_edge_st(E, Exits, Wsite) ->
    P = al_nth(0, E),
    St = maps:get(P, Exits, nil),
    Site = maps:get(P, Wsite, nil),
    case (St =:= nil orelse St =:= []) of
        true -> #{};
        false -> case ((is_list(Site) andalso Site =/= []) andalso (al_nth(1, E) =:= 1)) of
            true -> al_put(St, al_nth(4, Site), al_cons(al_nth(5, Site), true));
            false -> St
        end
    end.

%% Edge states of the in-edges `es`, in order.
xa_air_pwf_edge_sts(Es, Exits, Wsite, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_pwf_edge_sts(
                al_cdr(Es),
                Exits,
                Wsite,
                al_cons(xa_air_pwf_edge_st(al_car(Es), Exits, Wsite), Acc)
            )
    end.

%% True when every edge state of `sts` maps key `k` to proof `pv`.
xa_air_pwf_all_same_p(Sts, K, Pv) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> true;
        false -> case (maps:get(K, al_car(Sts), nil) =:= Pv) of
            true -> xa_air_pwf_all_same_p(al_cdr(Sts), K, Pv);
            false -> nil
        end
    end.

%% Keys of `ks` whose proof in `st0` is identical in every other edge state `sts`, added to `acc`.
xa_air_pwf_meet_keys(Ks, St0, Sts, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xa_air_pwf_meet_keys(
                al_cdr(Ks),
                St0,
                Sts,
                case al_truthy(xa_air_pwf_all_same_p(Sts, K, maps:get(K, St0, nil))) of
                    true -> al_put(Acc, K, maps:get(K, St0, nil));
                    false -> Acc
                end
            )
    end.

%% Proof on in-edge `e` (edge state `st`) of the join value `j`: argument `j` of the edge for a parameter index (only
%% `var` arguments carry one), the value itself for an SSA name that flows into the join unchanged.
xa_air_pwf_arg_proof(E, J, St) ->
    case is_list(J) of
        true -> maps:get(J, St, nil);
        false ->
            A = al_nth(J, al_nth(2, E)),
            case (xa_air_v_op_tag(A) =:= var) of
                true -> maps:get(xa_air_v_op_arg1(A), St, nil);
                false -> nil
            end
    end.

%% Mode of a join value (`xa-air-pwf-arg-proof`) from its per-edge proofs: `(yes kind)` when proven of one kind on every edge,
%% `(flag kind)` when proven or flagged of one kind on some edges, else nil.
xa_air_pwf_param_mode(Es, Sts, J, Kind, AllYes, Any) ->
    case (Es =:= nil orelse Es =:= []) of
        true ->
            case (al_truthy(Any) andalso al_truthy(AllYes)) of
                true -> [yes, Kind];
                false -> case al_truthy(Any) of
                    true -> [flag, Kind];
                    false -> nil
                end
            end;
        false ->
            Pf = xa_air_pwf_arg_proof(al_car(Es), J, al_car(Sts)),
            case (Pf =:= nil orelse Pf =:= []) of
                true -> xa_air_pwf_param_mode(al_cdr(Es), al_cdr(Sts), J, Kind, nil, Any);
                false -> case (al_truthy(Any) andalso (not (al_car(Pf) =:= Kind))) of
                    true -> nil;
                    false -> xa_air_pwf_param_mode(
                        al_cdr(Es),
                        al_cdr(Sts),
                        J,
                        al_car(Pf),
                        case al_truthy(AllYes) of true -> (al_cdr(Pf) =:= true); false -> nil end,
                        true
                    )
                end
            end
    end.

%% Edge arguments `((edge-key . operand) ...)` of a new flag for join value `j` of kind `kind`: 1 when the edge proves
%% the container, the incoming flag when it flags it, else 0.
xa_air_pwf_flag_args(Es, Sts, J, Kind, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Acc;
        false ->
            E = al_car(Es),
            Pf = xa_air_pwf_arg_proof(E, J, al_car(Sts)),
            Op = case ((Pf =:= nil orelse Pf =:= []) orelse (not (al_car(Pf) =:= Kind))) of
                true -> ['imm-i', 0];
                false -> case (al_cdr(Pf) =:= true) of
                    true -> ['imm-i', 1];
                    false -> [var, al_cdr(Pf)]
                end
            end,
            xa_air_pwf_flag_args(
                al_cdr(Es),
                al_cdr(Sts),
                J,
                Kind,
                al_cons(al_cons(xa_air_pwf_ekey(al_nth(0, E), al_nth(1, E)), Op), Acc)
            )
    end.

%% Edge key of arm `arm` (0 jump, 1/2 br true/false) of block `p`.
xa_air_pwf_ekey(P, Arm) ->
    (al_str(P) ++ (":" ++ al_str(Arm))).

%% Fresh name `pfx<n>` unused by the function's value table and block index; `fl` is `(n flags valtbl blkidx)`.
%% Returns `(name . fl)`.
xa_air_pwf_fresh(Pfx, Fl) ->
    Nm = (Pfx ++ al_str(al_nth(0, Fl))),
    Fl1 = [al_wrap((al_nth(0, Fl) + 1)), al_nth(1, Fl), al_nth(2, Fl), al_nth(3, Fl)],
    case ((not al_null(maps:get(Nm, al_nth(2, Fl), nil))) orelse
        (not al_null(maps:get(Nm, al_nth(3, Fl), nil)))) of
        true -> xa_air_pwf_fresh(Pfx, Fl1);
        false -> al_cons(Nm, Fl1)
    end.

%% Proofs of the parameters `params` (from index `j`) of join `b` added to `st`, creating flags as needed: `(st . fl)`.
xa_air_pwf_join_params(B, Params, J, Es, Sts, St, Fl) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(St, Fl);
        false ->
            Q = al_car(Params),
            Mode = case (al_str(xa_air_v_param_type(Q)) =:= "val") of
                true -> xa_air_pwf_param_mode(Es, Sts, J, nil, true, nil);
                false -> nil
            end,
            case (Mode =:= nil orelse Mode =:= []) of
                true -> xa_air_pwf_join_params(B, al_cdr(Params), al_wrap((J + 1)), Es, Sts, St, Fl);
                false -> case (al_car(Mode) =:= yes) of
                    true -> xa_air_pwf_join_params(
                        B,
                        al_cdr(Params),
                        al_wrap((J + 1)),
                        Es,
                        Sts,
                        al_put(St, xa_air_v_param_name(Q), al_cons(al_nth(1, Mode), true)),
                        Fl
                    );
                    false -> Nf = xa_air_pwf_new_flag(B, J, Mode, Es, Sts, Fl),
                    xa_air_pwf_join_params(
                        B,
                        al_cdr(Params),
                        al_wrap((J + 1)),
                        Es,
                        Sts,
                        al_put(St, xa_air_v_param_name(Q), al_cons(al_nth(1, Mode), al_car(Nf))),
                        al_cdr(Nf)
                    )
                end
            end
    end.

%% New flag for join value `j` (parameter index or SSA name) of block `b` in mode `mode`: `(name . fl)`.
xa_air_pwf_new_flag(B, J, Mode, Es, Sts, Fl) ->
    Nr = xa_air_pwf_fresh("pwf_", Fl),
    Fl1 = al_cdr(Nr),
    Rec = [al_car(Nr), B, al_nth(1, Mode), xa_air_pwf_flag_args(Es, Sts, J, al_nth(1, Mode), nil)],
    [al_car(Nr) | [al_nth(0, Fl1), al_cons(Rec, al_nth(1, Fl1)), al_nth(2, Fl1), al_nth(3, Fl1)]].

%% Proofs of the values `ks` that reach join `b` unchanged but with differing proofs on its edges, added to `st`: a
%% value proven or flagged with one kind on some edges gets a fresh flag. Returns `(st . fl)`.
xa_air_pwf_join_vals(B, Ks, Es, Sts, St, Fl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(St, Fl);
        false ->
            Mode = xa_air_pwf_param_mode(Es, Sts, al_car(Ks), nil, true, nil),
            case ((is_list(Mode) andalso Mode =/= []) andalso (al_car(Mode) =:= flag)) of
                true ->
                    Nf = xa_air_pwf_new_flag(B, al_car(Ks), Mode, Es, Sts, Fl),
                    xa_air_pwf_join_vals(
                        B,
                        al_cdr(Ks),
                        Es,
                        Sts,
                        al_put(St, al_car(Ks), al_cons(al_nth(1, Mode), al_car(Nf))),
                        al_cdr(Nf)
                    );
                false -> xa_air_pwf_join_vals(B, al_cdr(Ks), Es, Sts, St, Fl)
            end
    end.

%% Keys of the edge states `sts` missing from `base` (the values whose proofs differ between the edges).
xa_air_pwf_cand_keys(Sts, Base, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> Acc;
        false -> xa_air_pwf_cand_keys(al_cdr(Sts), Base, xa_air_pwf_cand_add(maps:keys(al_car(Sts)), Base, Acc))
    end.

%% Add the keys of `ks` missing from `base` to the set `acc`.
xa_air_pwf_cand_add(Ks, Base, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> case maps:is_key(al_car(Ks), Base) of
            true -> xa_air_pwf_cand_add(al_cdr(Ks), Base, Acc);
            false -> xa_air_pwf_cand_add(al_cdr(Ks), Base, al_put(Acc, al_car(Ks), true))
        end
    end.

%% Entry proofs of the non-barrier join `b` (in-edges `es`) and the flags it creates: `(st . fl)`. A value proven
%% identically on every edge keeps its proof; one proven or flagged on only some edges, and every container
%% parameter with a proof on some edge, gets a flag instead.
xa_air_pwf_join(B, Params, Es, Exits, Wsite, Fl) ->
    Sts = xa_air_pwf_edge_sts(Es, Exits, Wsite, nil),
    St0 = al_car(Sts),
    Base = xa_air_pwf_meet_keys(maps:keys(St0), St0, al_cdr(Sts), #{}),
    Vr = xa_air_pwf_join_vals(B, maps:keys(xa_air_pwf_cand_keys(Sts, Base, #{})), Es, Sts, Base, Fl),
    xa_air_pwf_join_params(B, Params, 0, Es, Sts, al_car(Vr), al_cdr(Vr)).

%% True when some in-edge of `es` comes from a block that is unreachable or not strictly earlier in reverse
%% post-order than the block of rank `rb` (a retreating edge into a cycle header).
xa_air_pwf_retreat_p(Es, Rb, Rn) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Rp = xa_air_opt_rn_get(Rn, al_nth(0, al_car(Es))),
            ((Rp =:= nil orelse Rp =:= []) orelse (Rb =:= nil orelse Rb =:= []) orelse (Rp >= Rb))
        end) of
            true -> true;
            false -> xa_air_pwf_retreat_p(al_cdr(Es), Rb, Rn)
        end
    end.

%% Barrier blocks start with no proofs: the entry, exception handlers, targets of unmodelled transfers and cycle
%% headers (where the ACR preemption pass later inserts its GC-safepoint poll).
xa_air_pwf_barrier_p(B, Blk, Es, Irr, Rn) ->
    case (B =:= 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Es =:= nil orelse Es =:= []) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case maps:is_key(B, Irr) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xa_air_pwf_retreat_p(Es, xa_air_opt_rn_get(Rn, B), Rn)
                            end
                    end
            end
    end.

%% Forward proof walk over the blocks of `rpo` (reverse post-order): `(exits . fl)`, `exits` mapping each walked
%% block to the proofs at the end of its instructions.
xa_air_pwf_walk(Rpo, Blocks, Preds, Irr, Rn, Wsite, Exits, Fl) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> al_cons(Exits, Fl);
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Es = maps:get(B, Preds, nil),
            Jr = case al_truthy(xa_air_pwf_barrier_p(B, Blk, Es, Irr, Rn)) of
                true -> al_cons(#{}, Fl);
                false -> xa_air_pwf_join(B, xa_air_blk_params(Blk), Es, Exits, Wsite, Fl)
            end,
            Insts = xa_air_blk_insts(Blk),
            St = xa_air_pwf_xfer(Insts, 0, xa_air_v_ninsts(Insts), al_car(Jr)),
            xa_air_pwf_walk(al_cdr(Rpo), Blocks, Preds, Irr, Rn, Wsite, al_put(Exits, B, St), al_cdr(Jr))
    end.

%% Rewrite decisions `(site . proof)` of the sites whose container is proven of the site's kind at the end of their
%% check block H: proof t (H's checks are redundant) or the flag that proves it.
xa_air_pwf_decide(Sites, Exits, Acc) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> Acc;
        false ->
            S = al_car(Sites),
            St = maps:get(al_nth(0, S), Exits, nil),
            Pf = case (St =:= nil orelse St =:= []) of
                true -> nil;
                false -> maps:get(al_nth(4, S), St, nil)
            end,
            xa_air_pwf_decide(
                al_cdr(Sites),
                Exits,
                case ((is_list(Pf) andalso Pf =/= []) andalso (al_car(Pf) =:= al_nth(5, S))) of
                    true -> al_cons(al_cons(S, al_cdr(Pf)), Acc);
                    false -> Acc
                end
            )
    end.

%% Map from probe block index to its site.
xa_air_pwf_wsite(Sites, M) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> M;
        false -> xa_air_pwf_wsite(al_cdr(Sites), al_put(M, al_nth(1, al_car(Sites)), al_car(Sites)))
    end.

%% Map from flag name to its record `(name block kind edge-args)`.
xa_air_pwf_flag_map(Recs, M) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> M;
        false -> xa_air_pwf_flag_map(al_cdr(Recs), al_put(M, al_nth(0, al_car(Recs)), al_car(Recs)))
    end.

%% Flag names the decisions test, consed onto `acc`.
xa_air_pwf_dec_flags(Decs, Acc) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> Acc;
        false -> case is_list(al_cdr(al_car(Decs))) of
            true -> xa_air_pwf_dec_flags(al_cdr(Decs), al_cons(al_cdr(al_car(Decs)), Acc));
            false -> xa_air_pwf_dec_flags(al_cdr(Decs), Acc)
        end
    end.

%% Incoming flags forwarded by the edge arguments `args`, consed onto `acc`.
xa_air_pwf_arg_flags(Args, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false ->
            O = al_cdr(al_car(Args)),
            xa_air_pwf_arg_flags(
                al_cdr(Args),
                case (xa_air_v_op_tag(O) =:= var) of
                    true -> al_cons(xa_air_v_op_arg1(O), Acc);
                    false -> Acc
                end
            )
    end.

%% Close the flags of `work` over the incoming flags their edge arguments forward: map name -> t.
xa_air_pwf_need(Work, Fm, Need) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> Need;
        false -> case maps:is_key(al_car(Work), Need) of
            true -> xa_air_pwf_need(al_cdr(Work), Fm, Need);
            false -> xa_air_pwf_need(
                xa_air_pwf_arg_flags(al_nth(3, maps:get(al_car(Work), Fm, nil)), al_cdr(Work)),
                Fm,
                al_put(Need, al_car(Work), true)
            )
        end
    end.

%% Needed flag records grouped by their join block: map block -> records (one fixed order for params and arguments).
xa_air_pwf_bflags(Recs, Need, M) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> M;
        false -> case maps:is_key(al_nth(0, al_car(Recs)), Need) of
            true -> R = al_car(Recs),
            Old = maps:get(al_nth(1, R), M, nil),
            xa_air_pwf_bflags(
                al_cdr(Recs),
                Need,
                al_put(M, al_nth(1, R), al_cons(R, case (Old =:= nil orelse Old =:= []) of
                    true -> nil;
                    false -> Old
                end))
            );
            false -> xa_air_pwf_bflags(al_cdr(Recs), Need, M)
        end
    end.

%% Value of key `k` in association list `al` as its `(k . v)` cell, else nil.
xa_air_pwf_assoc(K, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= K) of
            true -> al_car(Al);
            false -> xa_air_pwf_assoc(K, al_cdr(Al))
        end
    end.

%% Flag arguments of the records `recs` on the edge `key` (0 when the edge was not recorded).
xa_air_pwf_rec_args(Recs, Key, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = xa_air_pwf_assoc(Key, al_nth(3, al_car(Recs))),
            xa_air_pwf_rec_args(
                al_cdr(Recs),
                Key,
                al_cons(case (A =:= nil orelse A =:= []) of
                    true -> ['imm-i', 0];
                    false -> al_cdr(A)
                end, Acc)
            )
    end.

%% Block reference `ref` (arm `arm` of block `p`) with the flag arguments of its target appended.
xa_air_pwf_ref_args(Ref, P, Arm, Blkidx, Bflags) ->
    Tg = maps:get(xa_air_v_op_arg1(Ref), Blkidx, nil),
    Recs = case (Tg =:= nil orelse Tg =:= []) of
        true -> nil;
        false -> maps:get(Tg, Bflags, nil)
    end,
    case (Recs =:= nil orelse Recs =:= []) of
        true -> Ref;
        false ->
            [
                'blk-ref',
                xa_air_v_op_arg1(Ref),
                xa_append_fast(xa_air_v_op_arg2(Ref), xa_air_pwf_rec_args(Recs, xa_air_pwf_ekey(P, Arm), nil))
            ]
    end.

%% Block `p` with flag arguments on its `jump`/`br` edges and flag parameters for its own needed flags.
xa_air_pwf_rw_block(Blk, P, Blkidx, Bflags) ->
    Term = xa_air_blk_term(Blk),
    Targs = case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false -> xa_air_term_args(Term)
    end,
    Top = case (Term =:= nil orelse Term =:= []) of
        true -> "";
        false -> al_str(xa_air_term_op(Term))
    end,
    RegP = al_pairp(xa_air_pwf_edges(Term, P, Blkidx)),
    Nargs = case (not al_truthy(RegP)) of
        true -> Targs;
        false -> case (Top =:= "jump") of
            true -> [xa_air_pwf_ref_args(al_car(Targs), P, 0, Blkidx, Bflags)];
            false -> [
                al_car(Targs),
                xa_air_pwf_ref_args(al_nth(1, Targs), P, 1, Blkidx, Bflags),
                xa_air_pwf_ref_args(al_nth(2, Targs), P, 2, Blkidx, Bflags)
            ]
        end
    end,
    Recs = maps:get(P, Bflags, nil),
    Params = case (Recs =:= nil orelse Recs =:= []) of
        true -> xa_air_blk_params(Blk);
        false -> xa_append_fast(xa_air_blk_params(Blk), xa_air_pwf_flag_params(Recs, nil))
    end,
    case ((Recs =:= nil orelse Recs =:= []) andalso (Nargs =:= Targs)) of
        true -> Blk;
        false ->
            xa_air_mk_blk(
                xa_air_blk_id(Blk),
                xa_air_blk_name(Blk),
                Params,
                xa_air_blk_insts(Blk),
                case al_truthy(RegP) of
                    true -> xa_air_mk_term(xa_air_term_op(Term), Nargs, xa_air_term_src(Term), xa_air_term_attrs(Term));
                    false -> Term
                end,
                xa_air_blk_attrs(Blk)
            )
    end.

%% i64 flag parameters of the records `recs`.
xa_air_pwf_flag_params(Recs, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_pwf_flag_params(al_cdr(Recs), al_cons([al_nth(0, al_car(Recs)), "i64", nil], Acc))
    end.

%% Rewrite the blocks `b..nb-1` (`xa-air-pwf-rw-block`) into a list.
xa_air_pwf_rw_blocks(Blocks, B, Nb, Blkidx, Bflags, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_pwf_rw_blocks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                Bflags,
                al_cons(xa_air_pwf_rw_block(al_at(Blocks, B), B, Blkidx, Bflags), Acc)
            )
    end.

%% Instructions `i..n-1` of `insts` followed by the list `tail`, as a vector.
xa_air_pwf_take(Insts, I, N, Tail, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(xa_rev_prepend(Acc, Tail));
        false -> xa_air_pwf_take(Insts, al_wrap((I + 1)), N, Tail, al_cons(xa_air_v_inst_at(Insts, I), Acc))
    end.

%% Number of trailing instructions of H that form its single-use sandbox check (`s = tc.load sandbox; c = s != 2`,
%% or just `c`): those move into the check block H2 (or die with H's checks).
xa_air_pwf_sb_tail(Insts, C, Uses) ->
    N = xa_air_v_ninsts(Insts),
    Last = case (N > 0) of
        true -> xa_air_v_inst_at(Insts, al_wrap((N - 1)));
        false -> nil
    end,
    CP = ((not (Last =:= nil orelse Last =:= [])) andalso
        (xa_air_pwf_dst(Last) =:= C) andalso
        (maps:get(C, Uses, nil) =:= 1)),
    Prev = case (al_truthy(CP) andalso (N > 1)) of
        true -> xa_air_v_inst_at(Insts, al_wrap((N - 2)));
        false -> nil
    end,
    S = case (Prev =:= nil orelse Prev =:= []) of
        true -> nil;
        false -> xa_air_pwf_dst(Prev)
    end,
    case (not al_truthy(CP)) of
        true -> 0;
        false -> case ((not (S =:= nil orelse S =:= [])) andalso
            (xa_air_pwf_op(Prev) =:= "l.tc.load") andalso
            (maps:get(S, Uses, nil) =:= 1) andalso
            (xa_air_pwf_var(al_car(xa_air_inst_args(Last))) =:= S)) of
            true -> 2;
            false -> 1
        end
    end.

%% Apply one decision to its check block H (read from the rewritten blocks `bv`): H's checks become
%% `br (flag == 0) H2 P` (P on the false arm, so the proven path is the fall-through) with the new block H2 (block
%% index `nid`) holding H's sandbox check and original terminator, or a plain `jump P` for a proof t. Returns
%% `(fl new-h h2-or-nil)`.
xa_air_pwf_rw_site(Dec, Bv, Uses, Fl, Nid) ->
    S = al_car(Dec),
    H = al_nth(0, S),
    Hb = al_at(Bv, H),
    Insts = xa_air_blk_insts(Hb),
    N = xa_air_v_ninsts(Insts),
    Term = xa_air_blk_term(Hb),
    K = xa_air_pwf_sb_tail(Insts, xa_air_pwf_var(al_car(xa_air_term_args(Term))), Uses),
    Pref = ['blk-ref', xa_air_blk_name(al_at(Bv, al_nth(2, S))), nil],
    case (al_cdr(Dec) =:= true) of
        true ->
            [
                Fl,
                xa_air_mk_blk(
                    H,
                    xa_air_blk_name(Hb),
                    xa_air_blk_params(Hb),
                    xa_air_pwf_take(Insts, 0, al_wrap((N - K)), nil, nil),
                    xa_air_mk_term("jump", [Pref], xa_air_term_src(Term), nil),
                    xa_air_blk_attrs(Hb)
                ),
                nil
            ];
        false ->
            Tr = xa_air_pwf_fresh("pwt_", Fl),
            Br = xa_air_pwf_fresh("pwfb_", al_cdr(Tr)),
            Tst = xa_air_mk_inst([[al_car(Tr), "b1"]], "l.eq", [[var, al_cdr(Dec)], ['imm-i', 0]], nil, nil, nil),
            [
                al_cdr(Br),
                xa_air_mk_blk(
                    H,
                    xa_air_blk_name(Hb),
                    xa_air_blk_params(Hb),
                    xa_air_pwf_take(Insts, 0, al_wrap((N - K)), [Tst], nil),
                    xa_air_mk_term(
                        "br",
                        [[var, al_car(Tr)], ['blk-ref', al_car(Br), nil], Pref],
                        xa_air_term_src(Term),
                        nil
                    ),
                    xa_air_blk_attrs(Hb)
                ),
                xa_air_mk_blk(
                    Nid,
                    al_car(Br),
                    nil,
                    xa_air_pwf_take(Insts, al_wrap((N - K)), N, nil, nil),
                    Term,
                    nil
                )
            ]
    end.

%% Apply every decision: `(fl hmap extra)` with `hmap` mapping each check block index to its new block and `extra`
%% the new H2 blocks (reverse order, indices from `nid`).
xa_air_pwf_rw_sites(Decs, Bv, Uses, Fl, Hmap, Extra, Nid) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> [Fl, Hmap, Extra];
        false ->
            R = xa_air_pwf_rw_site(al_car(Decs), Bv, Uses, Fl, Nid),
            xa_air_pwf_rw_sites(
                al_cdr(Decs),
                Bv,
                Uses,
                al_nth(0, R),
                al_put(Hmap, al_nth(0, al_car(al_car(Decs))), al_nth(1, R)),
                case al_null(al_nth(2, R)) of
                    true -> Extra;
                    false -> al_cons(al_nth(2, R), Extra)
                end,
                case al_null(al_nth(2, R)) of
                    true -> Nid;
                    false -> al_wrap((Nid + 1))
                end
            )
    end.

%% Final block list: each block of `bv` (or its rewritten check block from `hmap`) followed by the new H2 blocks.
xa_air_pwf_assemble(Bv, I, Nb, Hmap, Extra, Acc) ->
    case (I >= Nb) of
        true -> xa_air_list_to_vec(xa_rev_prepend(Acc, lists:reverse(Extra)));
        false ->
            Nbk = maps:get(I, Hmap, nil),
            xa_air_pwf_assemble(
                Bv,
                al_wrap((I + 1)),
                Nb,
                Hmap,
                Extra,
                al_cons(case (Nbk =:= nil orelse Nbk =:= []) of
                    true -> al_at(Bv, I);
                    false -> Nbk
                end, Acc)
            )
    end.

%% Run the pass on a function that has at least one ownership probe: sites, proof walk, decisions, needed flags and
%% the rewrite (followed by the CFG cleanup when a proof made a site's checks unreachable).
xa_air_pwf_run(Fn, Blocks, Nb) ->
    Blkidx = xa_air_fn_blkidx(Fn),
    Cfg = xa_air_pwf_cfg(Blocks, 0, Nb, Blkidx, #{}, #{}),
    Preds = al_car(Cfg),
    Defs = xa_air_pwf_defs(Blocks, 0, Nb, nil, 0, #{}),
    Uses = xa_air_pwf_uses(Blocks, 0, Nb, #{}),
    Sites = xa_air_pwf_sites(Blocks, 0, Nb, Preds, Defs, Uses, Blkidx, nil),
    Rr = case (Sites =:= nil orelse Sites =:= []) of
        true -> nil;
        false -> xa_air_opt_blks_rpo(Blocks, Blkidx)
    end,
    Wr = case (Sites =:= nil orelse Sites =:= []) of
        true -> nil;
        false ->
            xa_air_pwf_walk(
                al_car(Rr),
                Blocks,
                Preds,
                al_cdr(Cfg),
                al_cdr(Rr),
                xa_air_pwf_wsite(Sites, #{}),
                #{},
                [0, nil, xa_air_fn_valtbl(Fn), Blkidx]
            )
    end,
    Decs = case (Wr =:= nil orelse Wr =:= []) of
        true -> nil;
        false -> xa_air_pwf_decide(Sites, al_car(Wr), nil)
    end,
    case (Decs =:= nil orelse Decs =:= []) of
        true -> Fn;
        false ->
            Fl = al_cdr(Wr),
            Need = xa_air_pwf_need(xa_air_pwf_dec_flags(Decs, nil), xa_air_pwf_flag_map(al_nth(1, Fl), #{}), #{}),
            Bv = xa_air_list_to_vec(xa_air_pwf_rw_blocks(Blocks, 0, Nb, Blkidx, xa_air_pwf_bflags(al_nth(1, Fl), Need, #{}), nil)),
            Sr = xa_air_pwf_rw_sites(Decs, Bv, Uses, Fl, #{}, nil, Nb),
            Fn1 = xa_air_opt_rebuild_fn(Fn, xa_air_pwf_assemble(Bv, 0, Nb, al_nth(1, Sr), al_nth(2, Sr), nil)),
            case al_truthy(xa_air_pwf_any_elim_p(Decs)) of
                true -> xa_air_opt_l_cfg_dce(Fn1);
                false -> Fn1
            end
    end.

%% True when some decision is a proof t (a site whose checks the rewrite bypasses entirely).
xa_air_pwf_any_elim_p(Decs) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> nil;
        false -> case (al_cdr(al_car(Decs)) =:= true) of
            true -> true;
            false -> xa_air_pwf_any_elim_p(al_cdr(Decs))
        end
    end.

%% Thread writable-container proofs between the chained inline FBIP updates of AIR-L function `fn` (see the module
%% header). A function without an ownership probe is returned unchanged after one cheap scan.
xa_air_opt_pwf_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    case ((Nb < 4) orelse (not al_truthy(xa_air_pwf_any_probe_p(Blocks, 0, Nb)))) of
        true -> Fn;
        false -> xa_air_pwf_run(Fn, Blocks, Nb)
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

