% [Alien pure view (erlang) | 147 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_ipa_find_def_idx/4, xa_air_ipa_const_sym_of/2, xa_air_ipa_scan_raw_stores/11, xa_air_ipa_slots_list/4, xa_air_ipa_match_raw_ret/5, xa_air_ipa_ops_are_params_p/2, xa_air_ipa_rj_role/3, xa_air_ipa_inc_ops/4, xa_air_ipa_inc_blks/4, xa_air_ipa_inc_insts/3, xa_air_ipa_all_jumps_p/1, xa_air_ipa_rj_cands/6, xa_air_ipa_rj_rooted_p/3, xa_air_ipa_rj_keep/4, xa_air_ipa_ret_sites/6, xa_air_ipa_inc1/4, xa_air_ipa_param_idx/3, xa_air_ipa_def_inst/3, xa_air_ipa_resolve/5, xa_air_ipa_f64_class/2, xa_air_ipa_unboxable_p/1, xa_air_ipa_const_imm/2, xa_air_ipa_site_rec/4, xa_air_ipa_site_recs/5, xa_air_ipa_field_ops/3, xa_air_ipa_all_same_p/2, xa_air_ipa_all_some_p/1, xa_air_ipa_map_const/3, xa_air_ipa_map_f64/3, xa_air_ipa_mix_tags/4, xa_air_ipa_field_cls/6, xa_air_ipa_fields_cls/8, xa_air_ipa_distinct/2, xa_air_ipa_has_mix_p/1, xa_air_ipa_spec_rets/1, xa_air_ipa_mv_rets/2, xa_air_ipa_agg_rets/2, xa_air_ipa_count_lanes/3, xa_air_ipa_lanes_ok_p/1, xa_air_ipa_fix_tags/2, xa_air_ipa_agg_spec/2, xa_air_ipa_mv_cls/5, xa_air_ipa_sites_fresh_p/3, xa_air_ipa_sites_arity_p/2, xa_air_ipa_sites_spec/5, xa_air_ipa_ret_local/2, xa_air_ipa_all_val_p/1, xa_air_ipa_fn_spec/5, xa_air_ipa_fwd_spec/6, xa_air_ipa_called_names/2, xa_air_ipa_called_blks/4, xa_air_ipa_called_insts/4, xa_air_ipa_ret_locals/5, xa_air_ipa_fwd_names/2, xa_air_ipa_spec_round/5, xa_air_ipa_spec_fix/5, xa_air_ipa_spec_settle/2, xa_air_ipa_fresh/3, xa_air_ipa_unbox_lane/5, xa_air_ipa_zero_lane/4, xa_air_ipa_mv_lanes/7, xa_air_ipa_agg_lanes/8, xa_air_ipa_clone_site/7, xa_air_ipa_join_params/5, xa_air_ipa_clone_join/5, xa_air_ipa_by_blk/2, xa_air_ipa_clone_blks/12, xa_air_ipa_ret_clone/6, xa_air_ipa_spec_unbox_p/1, xa_air_ipa_fcls_unbox_p/1, xa_air_ipa_memq_sym/2, xa_air_ipa_drop_inst_idxs/5, xa_air_ipa_clone_closure/5, xa_air_ipa_names_insts/3, xa_air_ipa_alloc_names/4, xa_air_ipa_build_clones/6, xa_air_ipa_get_ret_spec/3, xa_air_ipa_var_escapes_insts_p/4, xa_air_ipa_var_escapes_p/4, xa_air_ipa_fresh_dsts/5, xa_air_ipa_recon_elem/6, xa_air_ipa_recon_elems/8, xa_air_ipa_emit_raw_stores/6, xa_air_ipa_recon_rec/7, xa_air_ipa_mv_dsts/7, xa_air_ipa_site_spec/5, xa_air_ipa_rc_push/2, xa_air_ipa_rc_push_all/2, xa_air_ipa_rc_close/2, xa_air_ipa_fresh_blks/4, xa_air_ipa_rc_arm/9, xa_air_ipa_rc_test/8, xa_air_ipa_rc_chain/12, xa_air_ipa_rc_site/8, xa_air_ipa_take/3, xa_air_ipa_drop/2, xa_air_ipa_agg_site_ok_p/3, xa_air_ipa_rc_insts/11, xa_air_ipa_rc_blks/9, xa_air_ipa_split_ok_p/3, xa_air_ipa_region_insts_p/2, xa_air_ipa_blk_names/4, xa_air_ipa_ret_caller/2, xa_air_ipa_loop_fn_p/3, xa_air_ipa_ret_sroa_loop/5, xa_air_ipa_any_spec_p/2, xa_air_ipa_ret_sroa/2, xa_air_ipa_st_new_fns/2, xa_air_sroa_tt_imm/1, xa_air_sroa_tt_val/3, xa_air_sroa_tt_eq/2, xa_air_sroa_tt_insts/5, xa_air_sroa_tt_args/3, xa_air_sroa_tt_next/2, xa_air_sroa_tt_bind/3, xa_air_sroa_tt_walk/7, xa_air_sroa_tt_defs/3, xa_air_sroa_tt_ops_use_p/2, xa_air_sroa_tt_facts_use_p/2, xa_air_sroa_tt_insts_use_p/4, xa_air_sroa_tt_params_use_p/2, xa_air_sroa_tt_unsafe_p/5, xa_air_sroa_tt_edge/3, xa_air_sroa_tt_term_ops/4, xa_air_sroa_tt_scan/4, xa_air_sroa_tt_loop/6, xa_air_sroa_tt_fn/1, xa_air_sroa_f1_params/5, xa_air_sroa_f1_plan/6, xa_air_sroa_f1_final/3, xa_air_sroa_f1_flatten/3, xa_air_sroa_f1_fn/1, xa_air_sroa_tt_settle/2, xa_air_sroa_tt_clean/1, xa_air_ipa_ret_st_src_a/0, xa_air_ipa_ret_st_src_b/0, xa_air_ipa_ret_st_src_c/0, xa_air_ipa_ret_st_chain_blks/3, xa_air_ipa_ret_st_chain_src/1, xa_air_ipa_ret_st_target/2, xa_air_ipa_ret_st_first_ref/1, xa_air_ipa_ret_st_last_ret/1, xa_air_ipa_ret_selftest_b/1, xa_air_ipa_ret_st_mod/2, xa_air_ipa_ret_st_clone/2, xa_air_ipa_ret_st_rets/2, xa_air_ipa_ret_selftest/0]).

%% Finds the instruction index defining SSA variable `nm` in `insts`, or -1.
% -spec xa_air_ipa_find_def_idx(any(), integer(), integer(), any()) -> any().
xa_air_ipa_find_def_idx(Insts, I, N, Nm) ->
    case (I >= N) of
        true -> -1;
        false -> case (xa_air_sroa_dst1(al_at(Insts, I)) =:= Nm) of
            true -> I;
            false -> xa_air_ipa_find_def_idx(Insts, al_wrap((I + 1)), N, Nm)
        end
    end.

%% Resolves `opnd` to a constant symbol name if defined in `fn` by `(h.const (sym S))`, else nil.
xa_air_ipa_const_sym_of(Opnd, Fn) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Ve = maps:get(xa_air_v_op_arg1(Opnd), xa_air_fn_valtbl(Fn), nil),
            case ((Ve =:= nil orelse Ve =:= []) orelse (not (al_nth(5, Ve) =:= "h.const"))) of
                true -> nil;
                false ->
                    Ins = al_at(xa_air_blk_insts(al_at(xa_air_fn_blocks(Fn), al_nth(3, Ve))), al_nth(4, Ve)),
                    Args = xa_air_inst_args(Ins),
                    case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                        false -> nil
                    end
            end
    end.

%% Scans the instructions between `alloc-idx+1` and `tag-idx-1` for the stores of raw struct `pnm` whose `nf` fields
%% have type `fty`. Returns `(sym-name slots-map del-map store-cnt)` or nil on any other use.
% -spec xa_air_ipa_scan_raw_stores(any(), integer(), integer(), any(), integer(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_ipa_scan_raw_stores(Insts, I, End, Pnm, Nf, Fty, Fn, SymNm, Slots, Dels, Scnt) ->
    case (I >= End) of
        true ->
            case ((not (SymNm =:= nil orelse SymNm =:= [])) andalso
                (al_len(Slots) =:= Nf) andalso
                (Scnt =:= al_wrap((Nf + 1)))) of
                true -> [SymNm, Slots, Dels, Scnt];
                false -> nil
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            PUsed = xa_air_ipa_ops_ref_p(Args, al_put(#{}, Pnm, true)),
            case (not al_truthy(PUsed)) of
                true -> xa_air_ipa_scan_raw_stores(Insts, al_wrap((I + 1)), End, Pnm, Nf, Fty, Fn, SymNm, Slots, Dels, Scnt);
                false -> case (not ((Op =:= "l.store") andalso
                    (xa_list_len(Args) =:= 4) andalso
                    (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                    (xa_air_v_op_arg1(al_nth(1, Args)) =:= Pnm) andalso
                    (not al_truthy(xa_air_ipa_ops_ref_p([al_nth(3, Args)], al_put(#{}, Pnm, true)))))) of
                    true -> nil;
                    false -> Sty = xa_air_sroa_imm_type(al_nth(0, Args)),
                    Off = xa_air_sroa_imm_int(al_nth(2, Args)),
                    ValOp = al_nth(3, Args),
                    case ((Sty =:= "val") andalso
                        (not (Off =:= nil orelse Off =:= [])) andalso
                        (Off =:= 8) andalso
                        (SymNm =:= nil orelse SymNm =:= [])) of
                        true -> Sn = xa_air_ipa_const_sym_of(ValOp, Fn),
                        case (Sn =:= nil orelse Sn =:= []) of
                            true -> nil;
                            false ->
                                xa_air_ipa_scan_raw_stores(
                                    Insts,
                                    al_wrap((I + 1)),
                                    End,
                                    Pnm,
                                    Nf,
                                    Fty,
                                    Fn,
                                    Sn,
                                    Slots,
                                    al_put(Dels, I, true),
                                    al_wrap((Scnt + 1))
                                )
                        end;
                        false -> case ((Sty =:= Fty) andalso
                            (not (Off =:= nil orelse Off =:= [])) andalso
                            (Off >= 16) andalso
                            (al_mod(al_wrap((Off - 16)), 8) =:= 0)) of
                            true -> Slot = al_wrap(al_div(al_wrap((Off - 16)), 8)),
                            case ((Slot < 0) orelse (Slot >= Nf) orelse maps:is_key(Slot, Slots)) of
                                true -> nil;
                                false ->
                                    xa_air_ipa_scan_raw_stores(
                                        Insts,
                                        al_wrap((I + 1)),
                                        End,
                                        Pnm,
                                        Nf,
                                        Fty,
                                        Fn,
                                        SymNm,
                                        al_put(Slots, Slot, ValOp),
                                        al_put(Dels, I, true),
                                        al_wrap((Scnt + 1))
                                    )
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Collects ordered slot operands `0..nf-1` from `slots-map`.
% -spec xa_air_ipa_slots_list(any(), integer(), integer(), any()) -> any().
xa_air_ipa_slots_list(Slots, K, Nf, Acc) ->
    case (K >= Nf) of
        true -> lists:reverse(Acc);
        false -> xa_air_ipa_slots_list(Slots, al_wrap((K + 1)), Nf, al_cons(maps:get(K, Slots, nil), Acc))
    end.

%% Recognizes a fresh raw `i64` (header subtag 152) or `f64` (120) struct of 1..4 fields tagged at `tag-idx` of
%% `insts`, returning the site record `('raw fops fty (size hdr sym) nil dels)` or nil.
% -spec xa_air_ipa_match_raw_ret(any(), integer(), any(), any(), any()) -> any().
xa_air_ipa_match_raw_ret(Insts, TagIdx, TagIns, Fn, UseCnt) ->
    Targs = xa_air_inst_args(TagIns),
    case (not ((xa_list_len(Targs) =:= 2) andalso
        (xa_air_v_op_tag(al_car(Targs)) =:= var) andalso
        (xa_air_sroa_imm_int(al_nth(1, Targs)) =:= 5))) of
        true -> nil;
        false ->
            Pnm = xa_air_v_op_arg1(al_car(Targs)),
            Aidx = xa_air_ipa_find_def_idx(Insts, 0, TagIdx, Pnm),
            case (Aidx < 0) of
                true -> nil;
                false ->
                    Ains = al_at(Insts, Aidx),
                    Aop = al_str(xa_air_inst_op(Ains)),
                    Aargs = xa_air_inst_args(Ains),
                    Sz = case ((Aop =:= "l.alloc") andalso (xa_list_len(Aargs) =:= 2)) of
                        true -> xa_air_sroa_imm_int(al_nth(0, Aargs));
                        false -> nil
                    end,
                    Hdr = case (not (Sz =:= nil orelse Sz =:= [])) of
                        true -> xa_air_sroa_imm_int(al_nth(1, Aargs));
                        false -> nil
                    end,
                    Sub = case (Hdr =:= nil orelse Hdr =:= []) of
                        true -> -1;
                        false -> (Hdr band 255)
                    end,
                    Fty = case (Sub =:= 152) of
                        true -> "i64";
                        false -> case (Sub =:= 120) of
                            true -> "f64";
                            false -> nil
                        end
                    end,
                    Nf = case ((not (Sz =:= nil orelse Sz =:= [])) andalso
                        (Sz >= 24) andalso
                        (al_mod(al_wrap((Sz - 16)), 8) =:= 0)) of
                        true -> al_wrap(al_div(al_wrap((Sz - 16)), 8));
                        false -> -1
                    end,
                    case ((Nf < 1) orelse
                        (Nf > 4) orelse
                        (Fty =:= nil orelse Fty =:= []) orelse
                        (not (xa_air_ipa_get_cnt(UseCnt, Pnm) =:= al_wrap((Nf + 2))))) of
                        true -> nil;
                        false ->
                            Sr = xa_air_ipa_scan_raw_stores(
                                Insts,
                                al_wrap((Aidx + 1)),
                                TagIdx,
                                Pnm,
                                Nf,
                                Fty,
                                Fn,
                                nil,
                                #{},
                                al_put(al_put(#{}, Aidx, true), TagIdx, true),
                                0
                            ),
                            case (Sr =:= nil orelse Sr =:= []) of
                                true -> nil;
                                false ->
                                    [
                                        raw,
                                        xa_air_ipa_slots_list(al_nth(1, Sr), 0, Nf, nil),
                                        Fty,
                                        [Sz, Hdr, al_nth(0, Sr)],
                                        nil,
                                        al_nth(2, Sr)
                                    ]
                            end
                    end
            end
    end.

%% True when `ops` are exactly `(var p)` of the parameters `ps`, in order.
xa_air_ipa_ops_are_params_p(Ops, Ps) ->
    case ((Ops =:= nil orelse Ops =:= []) andalso (Ps =:= nil orelse Ps =:= [])) of
        true -> true;
        false -> case ((Ops =:= nil orelse Ops =:= []) orelse (Ps =:= nil orelse Ps =:= [])) of
            true -> nil;
            false -> case ((xa_air_v_op_tag(al_car(Ops)) =:= var) andalso
                (xa_air_v_op_arg1(al_car(Ops)) =:= xa_air_v_param_name(al_car(Ps)))) of
                true -> xa_air_ipa_ops_are_params_p(al_cdr(Ops), al_cdr(Ps));
                false -> nil
            end
        end
    end.

%% Return-join role of block `b` for `n` return slots: `t` for a root (an instruction-free, non-entry, non-handler block
%% of `n` parameters whose `ret` returns exactly them), the parent block name for an inner join (one that `jump`s
%% exactly its parameters to another block), or nil.
% -spec xa_air_ipa_rj_role(any(), integer(), integer()) -> any().
xa_air_ipa_rj_role(Blk, B, N) ->
    Term = xa_air_blk_term(Blk),
    Op = case (Term =:= nil orelse Term =:= []) of
        true -> "";
        false -> al_str(xa_air_term_op(Term))
    end,
    Ps = xa_air_blk_params(Blk),
    Targs = case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false -> xa_air_term_args(Term)
    end,
    case ((B =:= 0) orelse
        (al_len(xa_air_blk_insts(Blk)) > 0) orelse
        (not (xa_list_len(Ps) =:= N)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"))) of
        true -> nil;
        false -> case (Op =:= "ret") of
            true -> case al_truthy(xa_air_ipa_ops_are_params_p(Targs, Ps)) of
                true -> true;
                false -> nil
            end;
            false -> case ((Op =:= "jump") andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                al_null(al_cdr(Targs)) andalso
                (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref') andalso
                al_truthy(xa_air_ipa_ops_are_params_p(xa_air_v_op_arg2(al_car(Targs)), Ps))) of
                true -> xa_air_v_op_arg1(al_car(Targs));
                false -> nil
            end
        end
    end.

%% Records each block-reference target of the operands `ops` of block `b` in `inc` (name -> list of `(b kind args)`,
%% `kind` 'j for a `jump` and 'o for any other terminator or instruction).
% -spec xa_air_ipa_inc_ops(any(), integer(), any(), any()) -> any().
xa_air_ipa_inc_ops(Ops, B, Kind, Inc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Inc;
        false -> case (xa_air_v_op_tag(al_car(Ops)) =:= 'blk-ref') of
            true -> Nm = xa_air_v_op_arg1(al_car(Ops)),
            xa_air_ipa_inc_ops(
                al_cdr(Ops),
                B,
                Kind,
                al_put(Inc, Nm, al_cons([B, Kind, xa_air_v_op_arg2(al_car(Ops))], maps:get(Nm, Inc, nil)))
            );
            false -> case (xa_air_v_op_tag(al_car(Ops)) =:= 'sw-arm') of
                true -> xa_air_ipa_inc_ops(al_cons(al_nth(2, al_car(Ops)), al_cdr(Ops)), B, Kind, Inc);
                false -> xa_air_ipa_inc_ops(al_cdr(Ops), B, Kind, Inc)
            end
        end
    end.

%% Incoming edges of every block (`xa-air-ipa-inc-ops`); targets of instruction operands (handlers, `h.case` arms) get
%% `(-1 o nil)` edges, so they never count as return joins or single-edge blocks.
% -spec xa_air_ipa_inc_blks(any(), integer(), integer(), any()) -> any().
xa_air_ipa_inc_blks(Blocks, B, Nb, Inc) ->
    case (B >= Nb) of
        true -> Inc;
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            K = case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "jump")) of
                true -> j;
                false -> o
            end,
            Inc1 = case (Term =:= nil orelse Term =:= []) of
                true -> Inc;
                false -> xa_air_ipa_inc_ops(xa_air_term_args(Term), B, K, Inc)
            end,
            xa_air_ipa_inc_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                xa_air_ipa_inc_insts(xa_air_blk_insts(Blk), 0, Inc1)
            )
    end.

%% Records the block-reference targets of instruction operands as `(-1 o nil)` edges.
% -spec xa_air_ipa_inc_insts(any(), integer(), any()) -> any().
xa_air_ipa_inc_insts(Insts, I, Inc) ->
    case (I >= al_len(Insts)) of
        true -> Inc;
        false ->
            xa_air_ipa_inc_insts(
                Insts,
                al_wrap((I + 1)),
                xa_air_ipa_inc_ops(xa_air_inst_args(al_at(Insts, I)), -1, o, Inc)
            )
    end.

%% True when every edge of `es` comes from a `jump` terminator.
xa_air_ipa_all_jumps_p(Es) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case (not (al_nth(1, al_car(Es)) =:= j)) of
            true -> nil;
            false -> xa_air_ipa_all_jumps_p(al_cdr(Es))
        end
    end.

%% Candidate return joins of `blocks` from `b`: block name -> role for each block with a role whose incoming edges are
%% all `jump`s.
% -spec xa_air_ipa_rj_cands(any(), integer(), integer(), integer(), any(), any()) -> any().
xa_air_ipa_rj_cands(Blocks, B, Nb, N, Inc, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Blk = al_at(Blocks, B),
            Role = xa_air_ipa_rj_role(Blk, B, N),
            Es = case (Role =:= nil orelse Role =:= []) of
                true -> nil;
                false -> maps:get(xa_air_blk_name(Blk), Inc, nil)
            end,
            xa_air_ipa_rj_cands(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                N,
                Inc,
                case ((not (Role =:= nil orelse Role =:= [])) andalso
                    (is_list(Es) andalso Es =/= []) andalso
                    al_truthy(xa_air_ipa_all_jumps_p(Es))) of
                    true -> al_put(Acc, xa_air_blk_name(Blk), Role);
                    false -> Acc
                end
            )
    end.

%% True when following the parent roles from join `nm` reaches a root within `fuel` steps.
% -spec xa_air_ipa_rj_rooted_p(any(), any(), integer()) -> any().
xa_air_ipa_rj_rooted_p(Nm, Cands, Fuel) ->
    Role = maps:get(Nm, Cands, nil),
    case (Role =:= true) of
        true -> true;
        false -> case ((Role =:= nil orelse Role =:= []) orelse (Fuel =< 0)) of
            true -> nil;
            false -> xa_air_ipa_rj_rooted_p(Role, Cands, al_wrap((Fuel - 1)))
        end
    end.

%% The candidate joins of `ks` whose parent chain reaches a root.
% -spec xa_air_ipa_rj_keep(any(), any(), integer(), any()) -> any().
xa_air_ipa_rj_keep(Ks, Cands, Fuel, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xa_air_ipa_rj_keep(
                al_cdr(Ks),
                Cands,
                Fuel,
                case al_truthy(xa_air_ipa_rj_rooted_p(al_car(Ks), Cands, Fuel)) of
                    true -> al_put(Acc, al_car(Ks), maps:get(al_car(Ks), Cands, nil));
                    false -> Acc
                end
            )
    end.

%% Return sites of `blocks` from `b`: returns `(sites fwds)` with sites `(b ops)` (the block whose `ret`, or `jump` into
%% a return join of `joins`, supplies the slot operands `ops`) and fwds `(b callee args)` (a plain `tailcall` of a
%% direct callee), or nil when a path ends in any other terminator.
% -spec xa_air_ipa_ret_sites(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_ipa_ret_sites(Blocks, B, Nb, Joins, Sites, Fwds) ->
    case (B >= Nb) of
        true -> [Sites, Fwds];
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Op = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            JP = maps:is_key(xa_air_blk_name(Blk), Joins),
            case ((Op =:= "trap") orelse (Op =:= "unreachable") orelse (Op =:= "br") orelse (Op =:= "switch")) of
                true -> xa_air_ipa_ret_sites(Blocks, al_wrap((B + 1)), Nb, Joins, Sites, Fwds);
                false -> case (Op =:= "jump") of
                    true -> Tgt = xa_air_v_op_arg1(al_car(Targs)),
                    xa_air_ipa_ret_sites(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Joins,
                        case (maps:is_key(Tgt, Joins) andalso (not al_truthy(JP))) of
                            true -> al_cons([B, xa_air_v_op_arg2(al_car(Targs))], Sites);
                            false -> Sites
                        end,
                        Fwds
                    );
                    false -> case (Op =:= "ret") of
                        true -> xa_air_ipa_ret_sites(
                            Blocks,
                            al_wrap((B + 1)),
                            Nb,
                            Joins,
                            case al_truthy(JP) of
                                true -> Sites;
                                false -> al_cons([B, Targs], Sites)
                            end,
                            Fwds
                        );
                        false -> case ((Op =:= "tailcall") andalso
                            al_null(xa_air_term_attrs(Term)) andalso
                            (is_list(Targs) andalso Targs =/= []) andalso
                            (xa_air_v_op_tag(al_car(Targs)) =:= 'imm-sym')) of
                            true -> xa_air_ipa_ret_sites(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Joins,
                                Sites,
                                al_cons([B, al_str(xa_air_v_op_arg1(al_car(Targs))), al_cdr(Targs)], Fwds)
                            );
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Sole incoming argument lists: block name -> arguments, for every non-entry block of `ks` with exactly one incoming
%% terminator edge.
xa_air_ipa_inc1(Ks, Inc, Entry, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Es = maps:get(al_car(Ks), Inc, nil),
            xa_air_ipa_inc1(
                al_cdr(Ks),
                Inc,
                Entry,
                case ((is_list(Es) andalso Es =/= []) andalso
                    al_null(al_cdr(Es)) andalso
                    (al_nth(0, al_car(Es)) >= 0) andalso
                    (not (al_car(Ks) =:= Entry))) of
                    true -> al_put(Acc, al_car(Ks), al_nth(2, al_car(Es)));
                    false -> Acc
                end
            )
    end.

%% Index of parameter `nm` in `ps`, or -1.
% -spec xa_air_ipa_param_idx(any(), any(), integer()) -> any().
xa_air_ipa_param_idx(Ps, Nm, J) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> -1;
        false -> case (xa_air_v_param_name(al_car(Ps)) =:= Nm) of
            true -> J;
            false -> xa_air_ipa_param_idx(al_cdr(Ps), Nm, al_wrap((J + 1)))
        end
    end.

%% Defining instruction of variable `nm` under value table `vt` (nil for a parameter or an unknown name).
xa_air_ipa_def_inst(Nm, Vt, Blocks) ->
    Ve = maps:get(Nm, Vt, nil),
    case ((Ve =:= nil orelse Ve =:= []) orelse
        (not is_number(al_nth(4, Ve))) orelse
        (al_nth(4, Ve) < 0) orelse
        (al_nth(3, Ve) >= al_len(Blocks))) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, al_nth(3, Ve))),
            case (al_nth(4, Ve) >= al_len(Insts)) of
                true -> nil;
                false -> al_at(Insts, al_nth(4, Ve))
            end
    end.

%% Operand whose value `op` carries: walks `h.check` / `h.refine` sources and the parameters of single-edge blocks
%% (`inc1`) for at most `fuel` steps.
% -spec xa_air_ipa_resolve(any(), any(), any(), any(), integer()) -> any().
xa_air_ipa_resolve(Op, Vt, Blocks, Inc1, Fuel) ->
    case ((Fuel =< 0) orelse (not (xa_air_v_op_tag(Op) =:= var))) of
        true -> Op;
        false ->
            Nm = xa_air_v_op_arg1(Op),
            Ve = maps:get(Nm, Vt, nil),
            Dop = case (Ve =:= nil orelse Ve =:= []) of
                true -> "";
                false -> al_nth(5, Ve)
            end,
            case (Dop =:= "param") of
                true -> Blk = al_at(Blocks, al_nth(3, Ve)),
                Args = maps:get(xa_air_blk_name(Blk), Inc1, nil),
                J = case (Args =:= nil orelse Args =:= []) of
                    true -> -1;
                    false -> xa_air_ipa_param_idx(xa_air_blk_params(Blk), Nm, 0)
                end,
                case ((J < 0) orelse (J >= xa_list_len(Args))) of
                    true -> Op;
                    false -> xa_air_ipa_resolve(al_nth(J, Args), Vt, Blocks, Inc1, al_wrap((Fuel - 1)))
                end;
                false -> case ((Dop =:= "h.check") orelse (Dop =:= "h.refine")) of
                    true -> Ins = xa_air_ipa_def_inst(Nm, Vt, Blocks),
                    Args_1 = case (Ins =:= nil orelse Ins =:= []) of
                        true -> nil;
                        false -> xa_air_inst_args(Ins)
                    end,
                    Src = case (Dop =:= "h.check") of
                        true -> al_nth(1, Args_1);
                        false -> al_car(Args_1)
                    end,
                    case (Src =:= nil orelse Src =:= []) of
                        true -> Op;
                        false -> xa_air_ipa_resolve(Src, Vt, Blocks, Inc1, al_wrap((Fuel - 1)))
                    end;
                    false -> Op
                end
            end
    end.

%% Box class of slot operand `op` (`ctx` = `(vt blocks inc1 dk)`): 'fresh for an `h.f64.box` result or an `f64`
%% runtime result that H-to-L boxes (`rt_b_f64*`, `rt_b_f32_vec*`), 'const for an `f64` datum, 'f64 for any other
%% proven `f64` (a parameter or field passed through, whose box already exists), or nil.
xa_air_ipa_f64_class(Op, Ctx) ->
    R = xa_air_ipa_resolve(Op, al_nth(0, Ctx), al_nth(1, Ctx), al_nth(2, Ctx), 16),
    case (not (xa_air_v_op_tag(R) =:= var)) of
        true -> nil;
        false ->
            Nm = xa_air_v_op_arg1(R),
            Ve = maps:get(Nm, al_nth(0, Ctx), nil),
            Ins = xa_air_ipa_def_inst(Nm, al_nth(0, Ctx), al_nth(1, Ctx)),
            case (Ve =:= nil orelse Ve =:= []) of
                true -> nil;
                false -> case (Ins =:= nil orelse Ins =:= []) of
                    true -> case al_truthy(xa_air_opt_h_facts_satisfy_p(al_nth(2, Ve), "f64")) of
                        true -> f64;
                        false -> nil
                    end;
                    false -> Opstr = al_str(xa_air_inst_op(Ins)),
                    Args = xa_air_inst_args(Ins),
                    case (not al_truthy(xa_air_sroa_bx_def_f64_p(Ins, Opstr, Args, al_nth(3, Ctx)))) of
                        true -> nil;
                        false -> case ((Opstr =:= "h.f64.box") orelse
                            ((Opstr =:= "call.rt") andalso al_truthy(xa_air_sroa_bx_raw_def_p(Opstr, Args, true)))) of
                            true -> fresh;
                            false -> case (Opstr =:= "h.const") of
                                true -> const;
                                false -> f64
                            end
                        end
                    end
                end
            end
    end.

%% True when an operand of box class `c` may travel as a raw `f64` lane: a fresh box or an `f64` datum (unboxing a box
%% that already exists and re-boxing it at the call site would add an allocation).
xa_air_ipa_unboxable_p(C) ->
    ((C =:= fresh) orelse (C =:= const)).

%% Constant immediate a field operand stands for (a fixnum, symbol, nil or t immediate, or the `h.const` of one), or nil.
xa_air_ipa_const_imm(Op, Ctx) ->
    Tag = xa_air_v_op_tag(Op),
    case ((Tag =:= 'imm-sym') orelse (Tag =:= 'imm-nil') orelse (Tag =:= 'imm-t')) of
        true -> Op;
        false -> case (Tag =:= 'imm-i') of
            true -> case al_null(xa_air_sroa_imm_int(Op)) of
                true -> nil;
                false -> Op
            end;
            false -> case (Tag =:= var) of
                true -> Ins = xa_air_ipa_def_inst(xa_air_v_op_arg1(Op), al_nth(0, Ctx), al_nth(1, Ctx)),
                case ((not (Ins =:= nil orelse Ins =:= [])) andalso
                    (al_str(xa_air_inst_op(Ins)) =:= "h.const") andalso
                    al_pairp(xa_air_inst_args(Ins)) andalso
                    (not (xa_air_v_op_tag(al_car(xa_air_inst_args(Ins))) =:= var))) of
                    true -> xa_air_ipa_const_imm(al_car(xa_air_inst_args(Ins)), Ctx);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Record a site returns in its single slot: `(kind fops fty rinfo nil dels)` for an `h.cons` (`pair`), an
%% `h.vec.new` of 1..8 elements (`vec`) or a raw struct (`raw`), defined in the site block `b` and used only by the
%% site; `dels` holds the indices of its construction. Nil otherwise.
% -spec xa_air_ipa_site_rec(any(), integer(), any(), any()) -> any().
xa_air_ipa_site_rec(Op, B, Fn, UseCnt) ->
    Nm = case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_air_v_op_arg1(Op);
        false -> nil
    end,
    Ve = case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> maps:get(Nm, xa_air_fn_valtbl(Fn), nil)
    end,
    case ((Ve =:= nil orelse Ve =:= []) orelse
        (not (al_nth(3, Ve) =:= B)) orelse
        (not is_number(al_nth(4, Ve))) orelse
        (al_nth(4, Ve) < 0) orelse
        (not (xa_air_ipa_get_cnt(UseCnt, Nm) =:= 1))) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(xa_air_fn_blocks(Fn), B)),
            Didx = al_nth(4, Ve),
            Ins = al_at(Insts, Didx),
            Opstr = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Na = xa_list_len(Args),
            case ((Opstr =:= "h.cons") andalso (Na =:= 2)) of
                true -> [pair, Args, nil, nil, nil, al_put(#{}, Didx, true)];
                false -> case ((Opstr =:= "h.vec.new") andalso (Na >= 1) andalso (Na =< 8)) of
                    true -> [vec, Args, nil, nil, nil, al_put(#{}, Didx, true)];
                    false -> case (Opstr =:= "l.tag") of
                        true -> xa_air_ipa_match_raw_ret(Insts, Didx, Ins, Fn, UseCnt);
                        false -> nil
                    end
                end
            end
    end.

%% Site records of every site of `sites` (in order), or nil when one site returns no fresh record of the first one's
%% kind, arity and raw layout.
xa_air_ipa_site_recs(Sites, Fn, UseCnt, R0, Acc) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Sites),
            Ops = al_nth(1, S),
            R = case ((is_list(Ops) andalso Ops =/= []) andalso al_null(al_cdr(Ops))) of
                true -> xa_air_ipa_site_rec(al_car(Ops), al_nth(0, S), Fn, UseCnt);
                false -> nil
            end,
            case ((R =:= nil orelse R =:= []) orelse
                ((not (R0 =:= nil orelse R0 =:= [])) andalso
                    (not ((al_nth(0, R) =:= al_nth(0, R0)) andalso
                        (xa_list_len(al_nth(1, R)) =:= xa_list_len(al_nth(1, R0))) andalso
                        (al_nth(2, R) =:= al_nth(2, R0)) andalso
                        (al_nth(3, R) =:= al_nth(3, R0)))))) of
                true -> nil;
                false ->
                    xa_air_ipa_site_recs(
                        al_cdr(Sites),
                        Fn,
                        UseCnt,
                        case (R0 =:= nil orelse R0 =:= []) of
                            true -> R;
                            false -> R0
                        end,
                        al_cons(R, Acc)
                    )
            end
    end.

%% Field operands `k` of every site record of `recs`.
% -spec xa_air_ipa_field_ops(any(), integer(), any()) -> any().
xa_air_ipa_field_ops(Recs, K, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_ipa_field_ops(al_cdr(Recs), K, al_cons(al_nth(K, al_nth(1, al_car(Recs))), Acc))
    end.

%% True when every element of `xs` is non-nil and `equal` to `x0`.
xa_air_ipa_all_same_p(Xs, X0) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (al_null(al_car(Xs)) orelse (not (al_car(Xs) =:= X0))) of
            true -> nil;
            false -> xa_air_ipa_all_same_p(al_cdr(Xs), X0)
        end
    end.

%% True when no element of `xs` is nil.
xa_air_ipa_all_some_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_null(al_car(Xs)) of
            true -> nil;
            false -> xa_air_ipa_all_some_p(al_cdr(Xs))
        end
    end.

%% Mapping over `ops`: the constant immediate of each operand (`xa-air-ipa-const-imm`).
xa_air_ipa_map_const(Ops, Ctx, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_ipa_map_const(al_cdr(Ops), Ctx, al_cons(xa_air_ipa_const_imm(al_car(Ops), Ctx), Acc))
    end.

%% Mapping over `ops`: `t` for each operand that may travel as a raw `f64` lane (`xa-air-ipa-unboxable-p`), else nil.
xa_air_ipa_map_f64(Ops, Ctx, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ipa_map_f64(
                al_cdr(Ops),
                Ctx,
                al_cons(xa_air_ipa_unboxable_p(xa_air_ipa_f64_class(al_car(Ops), Ctx)), Acc)
            )
    end.

%% Tags (`tags`, one per site) whose sites hold an unboxable `f64` (`fs`) when the tags decide the class consistently:
%% returns `(ftags . ok)`.
xa_air_ipa_mix_tags(Tags, Fs, Ftags, Vtags) ->
    case (Tags =:= nil orelse Tags =:= []) of
        true -> al_cons(Ftags, true);
        false -> case (not al_null(al_car(Fs))) of
            true -> case al_truthy(xa_air_v_in_list_p(al_car(Tags), Vtags)) of
                true -> [nil];
                false ->
                    xa_air_ipa_mix_tags(
                        al_cdr(Tags),
                        al_cdr(Fs),
                        case al_truthy(xa_air_v_in_list_p(al_car(Tags), Ftags)) of
                            true -> Ftags;
                            false -> al_cons(al_car(Tags), Ftags)
                        end,
                        Vtags
                    )
            end;
            false -> case al_truthy(xa_air_v_in_list_p(al_car(Tags), Ftags)) of
                true -> [nil];
                false ->
                    xa_air_ipa_mix_tags(
                        al_cdr(Tags),
                        al_cdr(Fs),
                        Ftags,
                        case al_truthy(xa_air_v_in_list_p(al_car(Tags), Vtags)) of
                            true -> Vtags;
                            false -> al_cons(al_car(Tags), Vtags)
                        end
                    )
            end
        end
    end.

%% Class of field `k` of record kind `kind` over the site operands `ops` (`tags` = the per-site constant tags of field
%% 0, or nil when one is not constant).
% -spec xa_air_ipa_field_cls(any(), integer(), any(), any(), any(), any()) -> any().
xa_air_ipa_field_cls(Kind, K, Fty, Ops, Tags, Ctx) ->
    case (Kind =:= raw) of
        true ->
            case (Fty =:= "i64") of
                true -> [i64];
                false -> [rf64]
            end;
        false ->
            Cs = xa_air_ipa_map_const(Ops, Ctx, nil),
            Fs = xa_air_ipa_map_f64(Ops, Ctx, nil),
            case al_truthy(xa_air_ipa_all_same_p(Cs, al_car(Cs))) of
                true -> [const, al_car(Cs)];
                false -> case al_truthy(xa_air_ipa_all_some_p(Fs)) of
                    true -> [f64];
                    false -> case ((Kind =:= vec) andalso
                        (K > 0) andalso
                        al_truthy(xa_air_ipa_all_some_p(Tags)) andalso
                        (not al_truthy(xa_air_ipa_all_same_p(Tags, al_car(Tags))))) of
                        true -> Mt = xa_air_ipa_mix_tags(Tags, Fs, nil, nil),
                        case (al_truthy(al_cdr(Mt)) andalso al_pairp(al_car(Mt))) of
                            true -> [mix, al_car(Mt)];
                            false -> [val]
                        end;
                        false -> [val]
                    end
                end
            end
    end.

%% Classes of fields `k..nf-1` of the site records `recs`.
% -spec xa_air_ipa_fields_cls(any(), any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_ipa_fields_cls(Recs, Kind, K, Nf, Fty, Tags, Ctx, Acc) ->
    case (K >= Nf) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ipa_fields_cls(
                Recs,
                Kind,
                al_wrap((K + 1)),
                Nf,
                Fty,
                Tags,
                Ctx,
                al_cons(xa_air_ipa_field_cls(Kind, K, Fty, xa_air_ipa_field_ops(Recs, K, nil), Tags, Ctx), Acc)
            )
    end.

%% Distinct elements of `xs` in first-seen order.
xa_air_ipa_distinct(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_air_v_in_list_p(al_car(Xs), Acc)) of
            true -> xa_air_ipa_distinct(al_cdr(Xs), Acc);
            false -> xa_air_ipa_distinct(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% True when some field class of `fcls` is `mix`.
xa_air_ipa_has_mix_p(Fcls) ->
    case (Fcls =:= nil orelse Fcls =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Fcls)) =:= mix) of
            true -> true;
            false -> xa_air_ipa_has_mix_p(al_cdr(Fcls))
        end
    end.

%% Return lane types of a spec: one per `val` / `f64` / `i64` / `rf64` lane, two for `mix`, none for `const`.
xa_air_ipa_spec_rets(Sp) ->
    case (al_car(Sp) =:= mv) of
        true -> xa_air_ipa_mv_rets(al_nth(1, Sp), nil);
        false -> xa_air_ipa_agg_rets(al_nth(3, Sp), nil)
    end.

%% Lane types of `mv` slot classes.
xa_air_ipa_mv_rets(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ipa_mv_rets(
                al_cdr(Cls),
                al_cons(case (al_car(Cls) =:= f64) of
                    true -> "f64";
                    false -> "val"
                end, Acc)
            )
    end.

%% Lane types of aggregate field classes.
xa_air_ipa_agg_rets(Fcls, Acc) ->
    case (Fcls =:= nil orelse Fcls =:= []) of
        true -> lists:reverse(Acc);
        false ->
            C = al_car(al_car(Fcls)),
            xa_air_ipa_agg_rets(
                al_cdr(Fcls),
                case (C =:= const) of
                    true -> Acc;
                    false -> case (C =:= mix) of
                        true -> ["f64" | al_cons("val", Acc)];
                        false -> case ((C =:= f64) orelse (C =:= rf64)) of
                            true -> al_cons("f64", Acc);
                            false -> case (C =:= i64) of
                                true -> al_cons("i64", Acc);
                                false -> al_cons("val", Acc)
                            end
                        end
                    end
                end
            )
    end.

%% Number of lanes of type `f64` (`fp` true) or of any other type among `rets`.
% -spec xa_air_ipa_count_lanes(any(), any(), integer()) -> any().
xa_air_ipa_count_lanes(Rets, Fp, N) ->
    case (Rets =:= nil orelse Rets =:= []) of
        true -> N;
        false ->
            xa_air_ipa_count_lanes(
                al_cdr(Rets),
                Fp,
                case ((al_car(Rets) =:= "f64") =:= Fp) of
                    true -> al_wrap((N + 1));
                    false -> N
                end
            )
    end.

%% True when the lanes of spec `sp` fit every target's return registers (1..4 GPR-class and 0..4 `f64` lanes; the
%% x86-64, AArch64 and wasm32 conventions all return up to 4 of each without spilling).
xa_air_ipa_lanes_ok_p(Sp) ->
    Rets = xa_air_ipa_spec_rets(Sp),
    ((is_list(Rets) andalso Rets =/= []) andalso
        (xa_air_ipa_count_lanes(Rets, nil, 0) =< 4) andalso
        (xa_air_ipa_count_lanes(Rets, true, 0) =< 4)).

%% Per-site tags `cs` when every one is a fixnum immediate (an ADT constructor tag, compared by value), else nil, so a
%% `mix` field never has to tell two spellings of one symbol apart.
xa_air_ipa_fix_tags(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not (xa_air_v_op_tag(al_car(Cs)) =:= 'imm-i')) of
            true -> nil;
            false -> xa_air_ipa_fix_tags(al_cdr(Cs), al_cons(al_car(Cs), Acc))
        end
    end.

%% Aggregate spec of the site records `recs`, or nil (more than 4 tags, or no lane to return).
xa_air_ipa_agg_spec(Recs, Ctx) ->
    R0 = al_car(Recs),
    Kind = al_nth(0, R0),
    Nf = xa_list_len(al_nth(1, R0)),
    Tags = case (Kind =:= vec) of
        true -> xa_air_ipa_fix_tags(xa_air_ipa_map_const(xa_air_ipa_field_ops(Recs, 0, nil), Ctx, nil), nil);
        false -> nil
    end,
    Fcls = xa_air_ipa_fields_cls(Recs, Kind, 0, Nf, al_nth(2, R0), Tags, Ctx, nil),
    Dtags = case al_truthy(xa_air_ipa_has_mix_p(Fcls)) of
        true -> xa_air_ipa_distinct(Tags, nil);
        false -> nil
    end,
    Sp = [agg, Kind, Nf, Fcls, al_nth(3, R0), Dtags],
    case ((xa_list_len(Dtags) > 4) orelse (not al_truthy(xa_air_ipa_lanes_ok_p(Sp)))) of
        true -> nil;
        false -> Sp
    end.

%% Slot classes of an `mv` spec over `sites` from slot `j`: 'f64 when every site's operand is a fresh box.
% -spec xa_air_ipa_mv_cls(any(), integer(), integer(), any(), any()) -> any().
xa_air_ipa_mv_cls(Sites, J, N, Ctx, Acc) ->
    case (J >= N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ipa_mv_cls(
                Sites,
                al_wrap((J + 1)),
                N,
                Ctx,
                al_cons(case al_truthy(xa_air_ipa_sites_fresh_p(Sites, J, Ctx)) of
                    true -> f64;
                    false -> val
                end, Acc)
            )
    end.

%% True when slot `j` of every site of `sites` is a fresh `f64` box.
% -spec xa_air_ipa_sites_fresh_p(any(), integer(), any()) -> any().
xa_air_ipa_sites_fresh_p(Sites, J, Ctx) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> true;
        false -> case (not (xa_air_ipa_f64_class(al_nth(J, al_nth(1, al_car(Sites))), Ctx) =:= fresh)) of
            true -> nil;
            false -> xa_air_ipa_sites_fresh_p(al_cdr(Sites), J, Ctx)
        end
    end.

%% True when every site of `sites` supplies exactly `n` operands.
% -spec xa_air_ipa_sites_arity_p(any(), integer()) -> any().
xa_air_ipa_sites_arity_p(Sites, N) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> true;
        false -> case (not (xa_list_len(al_nth(1, al_car(Sites))) =:= N)) of
            true -> nil;
            false -> xa_air_ipa_sites_arity_p(al_cdr(Sites), N)
        end
    end.

%% Spec of the local return sites `sites` of a function with `n` slots: an aggregate spec when `n` = 1 and every site
%% returns a fresh record, else an `mv` spec when some slot unboxes; nil otherwise.
% -spec xa_air_ipa_sites_spec(any(), integer(), any(), any(), any()) -> any().
xa_air_ipa_sites_spec(Sites, N, Fn, UseCnt, Ctx) ->
    case (not al_truthy(xa_air_ipa_sites_arity_p(Sites, N))) of
        true -> nil;
        false ->
            Recs = case (N =:= 1) of
                true -> xa_air_ipa_site_recs(Sites, Fn, UseCnt, nil, nil);
                false -> nil
            end,
            case (is_list(Recs) andalso Recs =/= []) of
                true -> xa_air_ipa_agg_spec(Recs, Ctx);
                false ->
                    Cls = xa_air_ipa_mv_cls(Sites, 0, N, Ctx, nil),
                    Sp = [mv, Cls],
                    case (al_truthy(xa_air_v_in_list_p(f64, Cls)) andalso al_truthy(xa_air_ipa_lanes_ok_p(Sp))) of
                        true -> Sp;
                        false -> nil
                    end
            end
    end.

%% Local return analysis of `fn`: `(sites fwds joins spec ctx use-cnt)` (`spec` from the local sites alone, nil when they
%% do not agree on one), or nil when `fn` returns a non-`val` slot, holds a handler, exceeds 600 instructions or ends a
%% path in an unsupported terminator.
xa_air_ipa_ret_local(Fn, Dk) ->
    Rets = xa_air_fn_rets(Fn),
    case ((Rets =:= nil orelse Rets =:= []) orelse
        (not al_truthy(xa_air_ipa_all_val_p(Rets))) orelse
        (xa_list_len(Rets) > 4) orelse
        (not al_truthy(xa_air_ipa_callee_ok_p(Fn, 600)))) of
        true -> nil;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            N = xa_list_len(Rets),
            Inc = xa_air_ipa_inc_blks(Blocks, 0, Nb, #{}),
            Rc = xa_air_ipa_rj_cands(Blocks, 0, Nb, N, Inc, #{}),
            Joins = xa_air_ipa_rj_keep(maps:keys(Rc), Rc, al_wrap((al_len(Rc) + 1)), #{}),
            Sf = xa_air_ipa_ret_sites(Blocks, 0, Nb, Joins, nil, nil),
            case ((Sf =:= nil orelse Sf =:= []) orelse (al_null(al_nth(0, Sf)) andalso al_null(al_nth(1, Sf)))) of
                true -> nil;
                false ->
                    Vt = xa_air_fn_valtbl(Fn),
                    UseCnt = xa_air_opt_count_uses_blks(Blocks, 0, Nb, #{}),
                    Ctx = [Vt, Blocks, xa_air_ipa_inc1(maps:keys(Inc), Inc, xa_air_blk_name(al_at(Blocks, 0)), #{}), Dk],
                    Sp = case al_null(al_nth(0, Sf)) of
                        true -> nil;
                        false -> xa_air_ipa_sites_spec(al_nth(0, Sf), N, Fn, UseCnt, Ctx)
                    end,
                    [al_nth(0, Sf), al_nth(1, Sf), Joins, Sp, Ctx, UseCnt]
            end
    end.

%% True when every type of `tys` is `val`.
xa_air_ipa_all_val_p(Tys) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> true;
        false -> case (not (al_str(al_car(Tys)) =:= "val")) of
            true -> nil;
            false -> xa_air_ipa_all_val_p(al_cdr(Tys))
        end
    end.

%% Spec of a function from its local analysis `lc` and the specs `specs` known so far: 'pending while a forwarding
%% target is unresolved, 'none when no spec exists, else the spec its own sites and every target agree on.
xa_air_ipa_fn_spec(Nm, Lc, Specs, Fm, Lcs) ->
    Fw = xa_air_ipa_fwd_spec(al_nth(1, Lc), Nm, Specs, Fm, Lcs, nil),
    Own = al_nth(3, Lc),
    case (Fw =:= none) of
        true -> none;
        false -> case (Fw =:= pending) of
            true -> pending;
            false -> case (Fw =:= nil orelse Fw =:= []) of
                true -> case (Own =:= nil orelse Own =:= []) of
                    true -> none;
                    false -> Own
                end;
                false -> case al_null(al_nth(0, Lc)) of
                    true -> Fw;
                    false -> case (Own =:= Fw) of
                        true -> Fw;
                        false -> none
                    end
                end
            end
        end
    end.

%% Common spec of the forwarding sites `fwds` of function `nm` (self-forwards skipped): nil without other targets,
%% 'pending while one is unknown, 'none when one disagrees or is ineligible, else the spec.
xa_air_ipa_fwd_spec(Fwds, Nm, Specs, Fm, Lcs, Acc) ->
    case (Fwds =:= nil orelse Fwds =:= []) of
        true -> Acc;
        false ->
            G = al_nth(1, al_car(Fwds)),
            Gs = maps:get(G, Specs, nil),
            Gfn = maps:get(G, Fm, nil),
            case (G =:= Nm) of
                true -> xa_air_ipa_fwd_spec(al_cdr(Fwds), Nm, Specs, Fm, Lcs, Acc);
                false -> case ((Gfn =:= nil orelse Gfn =:= []) orelse
                    al_null(maps:get(G, Lcs, nil)) orelse
                    (Gs =:= none) orelse
                    (not (xa_air_fn_rets(Gfn) =:= xa_air_fn_rets(maps:get(Nm, Fm, nil)))) orelse
                    (not al_truthy(xa_air_opt_h_inline_args_match_p(
                        al_nth(2, al_car(Fwds)),
                        xa_air_fn_params(Gfn),
                        xa_air_fn_valtbl(maps:get(Nm, Fm, nil))
                    )))) of
                    true -> none;
                    false -> case ((Gs =:= nil orelse Gs =:= []) orelse (Gs =:= pending)) of
                        true -> pending;
                        false -> case ((not (Acc =:= nil orelse Acc =:= [])) andalso (not (Acc =:= Gs))) of
                            true -> none;
                            false -> xa_air_ipa_fwd_spec(al_cdr(Fwds), Nm, Specs, Fm, Lcs, Gs)
                        end
                    end
                end
            end
    end.

%% Direct callees named by `call` instructions of the `loop-opt` functions of `fs` (the only sites Pass B rewrites).
xa_air_ipa_called_names(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Fs),
            xa_air_ipa_called_names(
                al_cdr(Fs),
                case al_truthy(xa_air_ipa_loop_opt_p(Fn)) of
                    true -> xa_air_ipa_called_blks(xa_air_fn_blocks(Fn), 0, al_len(xa_air_fn_blocks(Fn)), Acc);
                    false -> Acc
                end
            )
    end.

%% Adds the direct `call` callees of `blocks` from `b` to the set `acc`.
% -spec xa_air_ipa_called_blks(any(), integer(), integer(), any()) -> any().
xa_air_ipa_called_blks(Blocks, B, Nb, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_ipa_called_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                xa_air_ipa_called_insts(Insts, 0, al_len(Insts), Acc)
            )
    end.

%% Adds the direct `call` callees of `insts` from `i` to the set `acc`.
% -spec xa_air_ipa_called_insts(any(), integer(), integer(), any()) -> any().
xa_air_ipa_called_insts(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            Args = xa_air_inst_args(Ins),
            xa_air_ipa_called_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                case ((al_str(xa_air_inst_op(Ins)) =:= "call") andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                    true -> al_put(Acc, al_str(xa_air_v_op_arg1(al_car(Args))), true);
                    false -> Acc
                end
            )
    end.

%% Local analyses of the functions named in `work` and, transitively, of their forwarding targets: name -> analysis
%% (absent when ineligible). `seen` bounds the walk.
xa_air_ipa_ret_locals(Work, Fm, Dk, Seen, Acc) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> Acc;
        false -> case maps:is_key(al_car(Work), Seen) of
            true -> xa_air_ipa_ret_locals(al_cdr(Work), Fm, Dk, Seen, Acc);
            false -> Nm = al_car(Work),
            Fn = maps:get(Nm, Fm, nil),
            Lc = case (Fn =:= nil orelse Fn =:= []) of
                true -> nil;
                false -> xa_air_ipa_ret_local(Fn, Dk)
            end,
            xa_air_ipa_ret_locals(
                case (Lc =:= nil orelse Lc =:= []) of
                    true -> al_cdr(Work);
                    false -> xa_air_ipa_fwd_names(al_nth(1, Lc), al_cdr(Work))
                end,
                Fm,
                Dk,
                al_put(Seen, Nm, true),
                case (Lc =:= nil orelse Lc =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, Nm, Lc)
                end
            )
        end
    end.

%% Pushes the forwarding target names of `fwds` onto `work`.
xa_air_ipa_fwd_names(Fwds, Work) ->
    case (Fwds =:= nil orelse Fwds =:= []) of
        true -> Work;
        false -> xa_air_ipa_fwd_names(al_cdr(Fwds), al_cons(al_nth(1, al_car(Fwds)), Work))
    end.

%% One resolution round over `ks`: records every spec or 'none that can now be decided. Returns `(specs . changed)`.
xa_air_ipa_spec_round(Ks, Lcs, Specs, Fm, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Specs, Chg);
        false ->
            Nm = al_car(Ks),
            Cur = maps:get(Nm, Specs, nil),
            case ((not (Cur =:= nil orelse Cur =:= [])) andalso (not (Cur =:= pending))) of
                true -> xa_air_ipa_spec_round(al_cdr(Ks), Lcs, Specs, Fm, Chg);
                false ->
                    Sp = xa_air_ipa_fn_spec(Nm, maps:get(Nm, Lcs, nil), Specs, Fm, Lcs),
                    xa_air_ipa_spec_round(
                        al_cdr(Ks),
                        Lcs,
                        al_put(Specs, Nm, Sp),
                        Fm,
                        case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Sp =:= Cur)) end
                    )
            end
    end.

%% Specs of every analyzed function: rounds until stable (bounded by `fuel`); a still-pending forwarder gets 'none.
% -spec xa_air_ipa_spec_fix(any(), any(), any(), any(), integer()) -> any().
xa_air_ipa_spec_fix(Ks, Lcs, Specs, Fm, Fuel) ->
    R = xa_air_ipa_spec_round(Ks, Lcs, Specs, Fm, nil),
    case (al_truthy(al_cdr(R)) andalso (Fuel > 0)) of
        true -> xa_air_ipa_spec_fix(Ks, Lcs, al_car(R), Fm, al_wrap((Fuel - 1)));
        false -> xa_air_ipa_spec_settle(Ks, al_car(R))
    end.

%% Replaces every 'pending spec of `ks` by 'none.
xa_air_ipa_spec_settle(Ks, Specs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Specs;
        false -> case (maps:get(al_car(Ks), Specs, nil) =:= pending) of
            true -> xa_air_ipa_spec_settle(al_cdr(Ks), al_put(Specs, al_car(Ks), none));
            false -> xa_air_ipa_spec_settle(al_cdr(Ks), Specs)
        end
    end.

%% Fresh SSA name `base` + n in neither `vt` nor `taken`; returns `(name . taken2)`.
xa_air_ipa_fresh(Base, Vt, Taken) ->
    Nm = xa_air_opt_licm_fresh(Base, "", 0, Vt, Taken),
    al_cons(Nm, al_put(Taken, Nm, true)).

%% Unboxes operand `op` into a fresh `f64` lane. Returns `(lane-op insts-rev taken)`.
xa_air_ipa_unbox_lane(Op, Src, Vt, Taken, Acc) ->
    Fr = xa_air_ipa_fresh("ipa_u", Vt, Taken),
    [
        [var, al_car(Fr)],
        al_cons(xa_air_mk_inst([[al_car(Fr), "f64"]], "h.f64.unbox", [Op], nil, Src, nil), Acc),
        al_cdr(Fr)
    ].

%% Materializes a raw `0.0` lane (the unused `f64` lane of a `mix` field holding a `val`). Returns `(lane-op insts-rev
%% taken)`.
xa_air_ipa_zero_lane(Src, Vt, Taken, Acc) ->
    Fr = xa_air_ipa_fresh("ipa_z", Vt, Taken),
    [
        [var, al_car(Fr)],
        al_cons(xa_air_mk_inst(
            [[al_car(Fr), "f64"]],
            "l.bitcast",
            [['imm-type', "f64"], ['imm-i', 0]],
            nil,
            Src,
            nil
        ), Acc),
        al_cdr(Fr)
    ].

%% Lanes of an `mv` site: slot operands `ops` under classes `cls`. Returns `(lanes-rev insts-rev taken)`.
xa_air_ipa_mv_lanes(Cls, Ops, Src, Vt, Taken, Lanes, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Lanes, Acc, Taken];
        false -> case (al_car(Cls) =:= f64) of
            true -> U = xa_air_ipa_unbox_lane(al_car(Ops), Src, Vt, Taken, Acc),
            xa_air_ipa_mv_lanes(
                al_cdr(Cls),
                al_cdr(Ops),
                Src,
                Vt,
                al_nth(2, U),
                al_cons(al_nth(0, U), Lanes),
                al_nth(1, U)
            );
            false -> xa_air_ipa_mv_lanes(al_cdr(Cls), al_cdr(Ops), Src, Vt, Taken, al_cons(al_car(Ops), Lanes), Acc)
        end
    end.

%% Lanes of an aggregate site: the field operands `fops` under the field classes `fcls` (`ctx` decides each `mix`
%% operand's lane). Returns `(lanes-rev insts-rev taken)`.
xa_air_ipa_agg_lanes(Fcls, Fops, Ctx, Src, Vt, Taken, Lanes, Acc) ->
    case (Fcls =:= nil orelse Fcls =:= []) of
        true -> [Lanes, Acc, Taken];
        false ->
            C = al_car(al_car(Fcls)),
            O = al_car(Fops),
            case (C =:= const) of
                true -> xa_air_ipa_agg_lanes(al_cdr(Fcls), al_cdr(Fops), Ctx, Src, Vt, Taken, Lanes, Acc);
                false -> case (C =:= f64) of
                    true -> U = xa_air_ipa_unbox_lane(O, Src, Vt, Taken, Acc),
                    xa_air_ipa_agg_lanes(
                        al_cdr(Fcls),
                        al_cdr(Fops),
                        Ctx,
                        Src,
                        Vt,
                        al_nth(2, U),
                        al_cons(al_nth(0, U), Lanes),
                        al_nth(1, U)
                    );
                    false -> case (C =:= mix) of
                        true -> case (not al_truthy(xa_air_ipa_unboxable_p(xa_air_ipa_f64_class(O, Ctx)))) of
                            true ->
                                Z = xa_air_ipa_zero_lane(Src, Vt, Taken, Acc),
                                xa_air_ipa_agg_lanes(
                                    al_cdr(Fcls),
                                    al_cdr(Fops),
                                    Ctx,
                                    Src,
                                    Vt,
                                    al_nth(2, Z),
                                    [al_nth(0, Z) | al_cons(O, Lanes)],
                                    al_nth(1, Z)
                                );
                            false ->
                                U_1 = xa_air_ipa_unbox_lane(O, Src, Vt, Taken, Acc),
                                xa_air_ipa_agg_lanes(
                                    al_cdr(Fcls),
                                    al_cdr(Fops),
                                    Ctx,
                                    Src,
                                    Vt,
                                    al_nth(2, U_1),
                                    [al_nth(0, U_1) | al_cons(['imm-nil'], Lanes)],
                                    al_nth(1, U_1)
                                )
                        end;
                        false -> xa_air_ipa_agg_lanes(al_cdr(Fcls), al_cdr(Fops), Ctx, Src, Vt, Taken, al_cons(O, Lanes), Acc)
                    end
                end
            end
    end.

%% Rewrites site block `blk` (index `b`, slot operands `ops`) of the clone: the record construction is dropped and its
%% terminator returns or forwards the lanes of spec `sp`. Returns `(block . taken)`.
% -spec xa_air_ipa_clone_site(any(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_ipa_clone_site(Blk, B, Ops, Sp, Lc, Fn, Taken) ->
    Vt = xa_air_fn_valtbl(Fn),
    Term = xa_air_blk_term(Blk),
    Src = xa_air_term_src(Term),
    AggP = (al_car(Sp) =:= agg),
    Rec = case al_truthy(AggP) of
        true -> xa_air_ipa_site_rec(al_car(Ops), B, Fn, al_nth(5, Lc));
        false -> nil
    end,
    Lr = case al_truthy(AggP) of
        true -> xa_air_ipa_agg_lanes(al_nth(3, Sp), al_nth(1, Rec), al_nth(4, Lc), Src, Vt, Taken, nil, nil);
        false -> xa_air_ipa_mv_lanes(al_nth(1, Sp), Ops, Src, Vt, Taken, nil, nil)
    end,
    Insts = xa_air_blk_insts(Blk),
    Kept = case al_truthy(AggP) of
        true -> xa_air_ipa_drop_inst_idxs(Insts, 0, al_len(Insts), al_nth(5, Rec), nil);
        false -> Insts
    end,
    Ninsts = xa_air_list_to_vec(
        xa_append_fast(
            xa_air_opt_licm_vec_to_list(Kept, al_wrap((al_len(Kept) - 1)), nil),
            lists:reverse(al_nth(1, Lr))
        )
    ),
    Lanes = lists:reverse(al_nth(0, Lr)),
    Targs = xa_air_term_args(Term),
    Nterm = case (al_str(xa_air_term_op(Term)) =:= "ret") of
        true -> xa_air_mk_term("ret", Lanes, Src, nil);
        false -> xa_air_mk_term("jump", [['blk-ref', xa_air_v_op_arg1(al_car(Targs)), Lanes]], Src, nil)
    end,
    al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ninsts,
    Nterm,
    xa_air_blk_attrs(Blk)
), al_nth(2, Lr)).

%% Fresh return-join parameters for the lane types `tys`. Returns `(params vars taken)`.
xa_air_ipa_join_params(Tys, Vt, Taken, Ps, Vs) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> [lists:reverse(Ps), lists:reverse(Vs), Taken];
        false ->
            Fr = xa_air_ipa_fresh("ipa_j", Vt, Taken),
            xa_air_ipa_join_params(
                al_cdr(Tys),
                Vt,
                al_cdr(Fr),
                al_cons([al_car(Fr), al_car(Tys)], Ps),
                al_cons([var, al_car(Fr)], Vs)
            )
    end.

%% Rewrites return join `blk` (role `role`) of the clone to carry the lanes `tys`. Returns `(block . taken)`.
xa_air_ipa_clone_join(Blk, Role, Tys, Vt, Taken) ->
    Jp = xa_air_ipa_join_params(Tys, Vt, Taken, nil, nil),
    Src = xa_air_term_src(xa_air_blk_term(Blk)),
    Nterm = case (Role =:= true) of
        true -> xa_air_mk_term("ret", al_nth(1, Jp), Src, nil);
        false -> xa_air_mk_term("jump", [['blk-ref', Role, al_nth(1, Jp)]], Src, nil)
    end,
    al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    al_nth(0, Jp),
    xa_air_blk_insts(Blk),
    Nterm,
    xa_air_blk_attrs(Blk)
), al_nth(2, Jp)).

%% Map of the blocks of `xs` (`(b ...)` records) by block index.
xa_air_ipa_by_blk(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_air_ipa_by_blk(al_cdr(Xs), al_put(Acc, al_nth(0, al_car(Xs)), al_car(Xs)))
    end.

%% Rewrites every block of `fn` from `b` for its clone: sites (`sm`), return joins (`joins`) and forwarding tail calls
%% (`fwm`, retargeted through `names`). Returns the block list (reversed in `acc`).
% -spec xa_air_ipa_clone_blks(any(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_ipa_clone_blks(Blocks, B, Nb, Fn, Sp, Lc, Sm, Fwm, Names, Tys, Taken, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Site = maps:get(B, Sm, nil),
            Fwd = maps:get(B, Fwm, nil),
            Role = maps:get(xa_air_blk_name(Blk), al_nth(2, Lc), nil),
            R = case (not (Site =:= nil orelse Site =:= [])) of
                true -> xa_air_ipa_clone_site(Blk, B, al_nth(1, Site), Sp, Lc, Fn, Taken);
                false -> case (not (Role =:= nil orelse Role =:= [])) of
                    true -> xa_air_ipa_clone_join(Blk, Role, Tys, xa_air_fn_valtbl(Fn), Taken);
                    false -> case (not (Fwd =:= nil orelse Fwd =:= [])) of
                        true -> T0 = xa_air_blk_term(Blk),
                        al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    xa_air_blk_insts(Blk),
    xa_air_mk_term(
        "tailcall",
        al_cons(['imm-sym', maps:get(al_nth(1, Fwd), Names, nil)], al_nth(2, Fwd)),
        xa_air_term_src(T0),
        nil
    ),
    xa_air_blk_attrs(Blk)
), Taken);
                        false -> al_cons(Blk, Taken)
                    end
                end
            end,
            xa_air_ipa_clone_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Fn,
                Sp,
                Lc,
                Sm,
                Fwm,
                Names,
                Tys,
                al_cdr(R),
                al_cons(al_car(R), Acc)
            )
    end.

%% Clones `fn` (local analysis `lc`, spec `sp`) into `new-name` returning the lanes of `sp`; forwarding tail calls
%% target the clones named in `names` (original name -> clone name).
xa_air_ipa_ret_clone(Fn, NewName, Sp, Lc, Names, CallerAttrs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Tys = xa_air_ipa_spec_rets(Sp),
    Nblks = xa_air_ipa_clone_blks(
        Blocks,
        0,
        al_len(Blocks),
        Fn,
        Sp,
        Lc,
        xa_air_ipa_by_blk(al_nth(0, Lc), #{}),
        xa_air_ipa_by_blk(al_nth(1, Lc), #{}),
        Names,
        Tys,
        #{},
        nil
    ),
    Nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(Fn), CallerAttrs, xa_air_ipa_origin_name(Fn)),
    xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            NewName,
            xa_air_fn_params(Fn),
            Tys,
            case al_truthy(xa_air_ipa_spec_unbox_p(Sp)) of
                true -> (xa_air_fn_effects(Fn) bor xa_air_eff_bit("trap"));
                false -> xa_air_fn_effects(Fn)
            end,
            xa_air_fn_caps(Fn),
            Nblks,
            #{},
            nil,
            #{},
            Nattrs
        ),
        Nblks
    ).

%% True when a clone under spec `sp` unboxes a site value into an `f64` lane (`h.f64.unbox`, which carries the trap
%% effect): an `f64` slot of an `mv` spec, or an `f64` or `mix` field of an aggregate one.
xa_air_ipa_spec_unbox_p(Sp) ->
    case (al_car(Sp) =:= mv) of
        true -> (not al_null(xa_air_ipa_memq_sym(f64, al_nth(1, Sp))));
        false -> xa_air_ipa_fcls_unbox_p(al_nth(3, Sp))
    end.

%% True when a field class of `fcls` is `f64` or `mix`.
xa_air_ipa_fcls_unbox_p(Fcls) ->
    case (Fcls =:= nil orelse Fcls =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Fcls)) =:= f64) orelse (al_car(al_car(Fcls)) =:= mix)) of
            true -> true;
            false -> xa_air_ipa_fcls_unbox_p(al_cdr(Fcls))
        end
    end.

%% Tail of `xs` starting at the symbol `x`, or nil.
xa_air_ipa_memq_sym(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> Xs;
            false -> xa_air_ipa_memq_sym(X, al_cdr(Xs))
        end
    end.

%% Drops instruction indices in `dels` from `insts`.
% -spec xa_air_ipa_drop_inst_idxs(any(), integer(), integer(), any(), any()) -> any().
xa_air_ipa_drop_inst_idxs(Insts, I, N, Dels, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ipa_drop_inst_idxs(
                Insts,
                al_wrap((I + 1)),
                N,
                Dels,
                case maps:is_key(I, Dels) of
                    true -> Acc;
                    false -> al_cons(al_at(Insts, I), Acc)
                end
            )
    end.

%% Names of `fs` not yet cloned (`rc`) plus, transitively, their forwarding targets, in discovery order.
xa_air_ipa_clone_closure(Work, Lcs, Rc, Seen, Acc) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> lists:reverse(Acc);
        false -> case (maps:is_key(al_car(Work), Seen) orelse maps:is_key(al_car(Work), Rc)) of
            true -> xa_air_ipa_clone_closure(al_cdr(Work), Lcs, Rc, Seen, Acc);
            false -> Lc = maps:get(al_car(Work), Lcs, nil),
            xa_air_ipa_clone_closure(
                xa_air_ipa_fwd_names(al_nth(1, Lc), al_cdr(Work)),
                Lcs,
                Rc,
                al_put(Seen, al_car(Work), true),
                al_cons(al_car(Work), Acc)
            )
        end
    end.

%% Total instruction count of the functions named by `ns`.
% -spec xa_air_ipa_names_insts(any(), any(), integer()) -> any().
xa_air_ipa_names_insts(Ns, Fm, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Acc;
        false ->
            Blks = xa_air_fn_blocks(maps:get(al_car(Ns), Fm, nil)),
            xa_air_ipa_names_insts(
                al_cdr(Ns),
                Fm,
                al_wrap((Acc + xa_air_opt_h_inline_count_insts_blks(Blks, 0, al_len(Blks), 0)))
            )
    end.

%% Allocates a fresh clone name for each of `ns`. Returns `(names . next-id)`.
% -spec xa_air_ipa_alloc_names(any(), any(), any(), integer()) -> any().
xa_air_ipa_alloc_names(Ns, Fm, Names, Id) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> al_cons(Names, Id);
        false ->
            Fr = xa_air_ipa_fresh_name("ret", Id, Fm),
            xa_air_ipa_alloc_names(
                al_cdr(Ns),
                al_put(Fm, al_car(Fr), true),
                al_put(Names, al_car(Ns), al_car(Fr)),
                al_cdr(Fr)
            )
    end.

%% Builds the clones of `ns` under `names`, adding them to `fm` and `new-fns`. Returns `(fm . new-fns)`.
xa_air_ipa_build_clones(Ns, St, Names, CallerAttrs, Fm, NewFns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> al_cons(Fm, NewFns);
        false ->
            Nm = al_car(Ns),
            Cf = xa_air_ipa_ret_clone(
                maps:get(Nm, al_nth(0, St), nil),
                maps:get(Nm, Names, nil),
                maps:get(Nm, al_nth(1, St), nil),
                maps:get(Nm, al_nth(7, St), nil),
                Names,
                CallerAttrs
            ),
            xa_air_ipa_build_clones(
                al_cdr(Ns),
                St,
                Names,
                CallerAttrs,
                al_put(Fm, xa_air_fn_name(Cf), Cf),
                al_cons(Cf, NewFns)
            )
    end.

%% Obtains or builds the unboxed clone of `hname` (and of the forwarding targets it reaches) in state
%% `st = (fm specs rcache nclones ninsts next-id new-fns lcs)`, within 64 clones and 24000 cloned instructions per module.
%% Returns `(clone-name . st2)` or nil.
xa_air_ipa_get_ret_spec(Hname, CallerAttrs, St) ->
    Hit = maps:get(Hname, al_nth(2, St), nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, St);
        false ->
            Ns = xa_air_ipa_clone_closure([Hname], al_nth(7, St), al_nth(2, St), #{}, nil),
            Ni = xa_air_ipa_names_insts(Ns, al_nth(0, St), 0),
            case ((al_wrap((al_nth(3, St) + xa_list_len(Ns))) > 64) orelse
                (al_wrap((al_nth(4, St) + Ni)) > 24000)) of
                true -> nil;
                false ->
                    An = xa_air_ipa_alloc_names(Ns, al_nth(0, St), al_nth(2, St), al_nth(5, St)),
                    Bc = xa_air_ipa_build_clones(Ns, St, al_car(An), CallerAttrs, al_nth(0, St), al_nth(6, St)),
                    [maps:get(Hname, al_car(An), nil) | [
    al_car(Bc),
    al_nth(1, St),
    al_car(An),
    al_wrap((al_nth(3, St) + xa_list_len(Ns))),
    al_wrap((al_nth(4, St) + Ni)),
    al_cdr(An),
    al_cdr(Bc),
    al_nth(7, St)
]]
            end
    end.

%% True when `nm` immediately escapes in `insts` (passed to any call or compared by `h.eq`).
% -spec xa_air_ipa_var_escapes_insts_p(any(), integer(), integer(), any()) -> any().
xa_air_ipa_var_escapes_insts_p(Insts, I, N, Vset) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            case (((Op =:= "call") orelse
                    (Op =:= "call.u") orelse
                    (Op =:= "call.rt") orelse
                    (Op =:= "call.clo") orelse
                    (Op =:= "h.mv.call") orelse
                    (Op =:= "h.eq")) andalso
                al_truthy(xa_air_ipa_ops_ref_p(xa_air_inst_args(Ins), Vset))) of
                true -> true;
                false -> xa_air_ipa_var_escapes_insts_p(Insts, al_wrap((I + 1)), N, Vset)
            end
    end.

%% True when `nm` immediately escapes in non-cold `blocks` (direct `ret`, `tailcall*`, call arg, or `h.eq`).
% -spec xa_air_ipa_var_escapes_p(any(), integer(), integer(), any()) -> any().
xa_air_ipa_var_escapes_p(Blocks, B, Nb, Vset) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            ColdP = xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold"),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Top = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            case ((not al_truthy(ColdP)) andalso
                (al_truthy(xa_air_ipa_var_escapes_insts_p(Insts, 0, al_len(Insts), Vset)) orelse
                    (((Top =:= "ret") orelse
                            (Top =:= "tailcall") orelse
                            (Top =:= "tailcall.u") orelse
                            (Top =:= "tailcall.clo")) andalso
                        al_truthy(xa_air_ipa_ops_ref_p(xa_air_term_args(Term), Vset))))) of
                true -> true;
                false -> xa_air_ipa_var_escapes_p(Blocks, al_wrap((B + 1)), Nb, Vset)
            end
    end.

%% Allocates fresh SSA destination specs `(name ty)` for each lane type in `ftys`.
% -spec xa_air_ipa_fresh_dsts(any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_fresh_dsts(Ftys, Used, Cnt, Dsts, Vars) ->
    case (Ftys =:= nil orelse Ftys =:= []) of
        true -> [lists:reverse(Dsts), lists:reverse(Vars), Used, Cnt];
        false ->
            Fr = xa_air_opt_fresh_var("ipa_f", Cnt, Used),
            Nm = al_car(Fr),
            Ncnt = al_cdr(Fr),
            xa_air_ipa_fresh_dsts(
                al_cdr(Ftys),
                al_put(Used, Nm, true),
                Ncnt,
                al_cons([Nm, al_car(Ftys)], Dsts),
                al_cons([var, Nm], Vars)
            )
    end.

%% Element of field class `c` rebuilt from `lanes`: a fresh `h.const` for `const`, a fresh box for `f64`, else the lane.
%% Returns `(elem lanes-rest insts-rev used cnt)`.
% -spec xa_air_ipa_recon_elem(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_ipa_recon_elem(C, Lanes, Src, Used, Cnt, Acc) ->
    K = al_car(C),
    case (K =:= const) of
        true -> Fr = xa_air_opt_fresh_var("ipa_s", Cnt, Used),
        [
            [var, al_car(Fr)],
            Lanes,
            al_cons(xa_air_mk_inst([[al_car(Fr), "val"]], "h.const", [al_nth(1, C)], nil, Src, nil), Acc),
            al_put(Used, al_car(Fr), true),
            al_cdr(Fr)
        ];
        false -> case (K =:= f64) of
            true -> Fr_1 = xa_air_opt_fresh_var("ipa_b", Cnt, Used),
            [
                [var, al_car(Fr_1)],
                al_cdr(Lanes),
                al_cons(xa_air_mk_inst([[al_car(Fr_1), "val"]], "h.f64.box", [al_car(Lanes)], [["kind", "f64"]], Src, nil), Acc),
                al_put(Used, al_car(Fr_1), true),
                al_cdr(Fr_1)
            ];
            false -> [al_car(Lanes), al_cdr(Lanes), Acc, Used, Cnt]
        end
    end.

%% Elements of a record rebuilt from `lanes` under the field classes `fcls`; the constant `tag` of a dispatch arm (or
%% nil) decides each `mix` field. Returns `(elems insts-rev used cnt)`.
% -spec xa_air_ipa_recon_elems(any(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_recon_elems(Fcls, Lanes, Tag, Src, Used, Cnt, Elems, Acc) ->
    case (Fcls =:= nil orelse Fcls =:= []) of
        true -> [lists:reverse(Elems), Acc, Used, Cnt];
        false ->
            C = al_car(Fcls),
            MixP = (al_car(C) =:= mix),
            R = case (not al_truthy(MixP)) of
                true -> xa_air_ipa_recon_elem(C, Lanes, Src, Used, Cnt, Acc);
                false -> case al_truthy(xa_air_v_in_list_p(Tag, al_nth(1, C))) of
                    true -> xa_air_ipa_recon_elem([f64], al_cdr(Lanes), Src, Used, Cnt, Acc);
                    false -> [al_car(Lanes), al_cdr(al_cdr(Lanes)), Acc, Used, Cnt]
                end
            end,
            xa_air_ipa_recon_elems(
                al_cdr(Fcls),
                al_nth(1, R),
                Tag,
                Src,
                al_nth(3, R),
                al_nth(4, R),
                al_cons(al_nth(0, R), Elems),
                al_nth(2, R)
            )
    end.

%% Emits raw struct field stores of type `fty` at offsets `16 + 8k` onto reversed `acc`.
% -spec xa_air_ipa_emit_raw_stores(any(), any(), integer(), any(), any(), any()) -> any().
xa_air_ipa_emit_raw_stores(Fvars, Pvar, K, Fty, Src, Acc) ->
    case (Fvars =:= nil orelse Fvars =:= []) of
        true -> Acc;
        false ->
            xa_air_ipa_emit_raw_stores(
                al_cdr(Fvars),
                Pvar,
                al_wrap((K + 1)),
                Fty,
                Src,
                al_cons(xa_air_mk_inst(
                    nil,
                    "l.store",
                    [['imm-type', Fty], Pvar, ['imm-i', al_wrap((16 + al_wrap((K * 8))))], al_car(Fvars)],
                    nil,
                    Src,
                    nil
                ), Acc)
            )
    end.

%% Instructions (reversed onto `acc`) rebuilding record `r-dst` of aggregate spec `sp` from `elems`. Returns
%% `(insts-rev used cnt)`.
% -spec xa_air_ipa_recon_rec(any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_ipa_recon_rec(Sp, RDst, Elems, Src, Used, Cnt, Acc) ->
    Kind = al_nth(1, Sp),
    case (Kind =:= pair) of
        true -> [al_cons(xa_air_mk_inst([RDst], "h.cons", Elems, nil, Src, nil), Acc), Used, Cnt];
        false -> case (Kind =:= vec) of
            true -> [al_cons(xa_air_mk_inst([RDst], "h.vec.new", Elems, nil, Src, nil), Acc), Used, Cnt];
            false -> Ri = al_nth(4, Sp),
            F1 = xa_air_opt_fresh_var("ipa_s", Cnt, Used),
            U1 = al_put(Used, al_car(F1), true),
            F2 = xa_air_opt_fresh_var("ipa_p", al_cdr(F1), U1),
            Pvar = [var, al_car(F2)],
            Fty = case (al_car(al_car(al_nth(3, Sp))) =:= i64) of
                true -> "i64";
                false -> "f64"
            end,
            Cins = xa_air_mk_inst([[al_car(F1), "val"]], "h.const", [['imm-sym', al_nth(2, Ri)]], nil, Src, nil),
            Ains = xa_air_mk_inst(
                [[al_car(F2), "ptr"]],
                "l.alloc",
                [['imm-i', al_nth(0, Ri)], ['imm-i', al_nth(1, Ri)]],
                nil,
                Src,
                nil
            ),
            S0 = xa_air_mk_inst(
                nil,
                "l.store",
                [['imm-type', "val"], Pvar, ['imm-i', 8], [var, al_car(F1)]],
                nil,
                Src,
                nil
            ),
            Acc1 = xa_air_ipa_emit_raw_stores(Elems, Pvar, 0, Fty, Src, [S0 | [Ains | al_cons(Cins, Acc)]]),
            [
                al_cons(xa_air_mk_inst([RDst], "l.tag", [Pvar, ['imm-i', 5]], nil, Src, nil), Acc1),
                al_put(U1, al_car(F2), true),
                al_cdr(F2)
            ]
        end
    end.

%% Destinations of an `mv` call (the original `dsts`, with a fresh `f64` lane for each unboxed slot) and the re-boxing
%% of those slots. Returns `(dsts insts-rev used cnt)`.
% -spec xa_air_ipa_mv_dsts(any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_mv_dsts(Cls, Dsts, Src, Used, Cnt, Nd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [lists:reverse(Nd), Acc, Used, Cnt];
        false -> case (al_car(Cls) =:= f64) of
            true -> Fr = xa_air_opt_fresh_var("ipa_f", Cnt, Used),
            xa_air_ipa_mv_dsts(
                al_cdr(Cls),
                al_cdr(Dsts),
                Src,
                al_put(Used, al_car(Fr), true),
                al_cdr(Fr),
                al_cons([al_car(Fr), "f64"], Nd),
                al_cons(xa_air_mk_inst(
                    [[xa_air_v_dst_name(al_car(Dsts)), "val"]],
                    "h.f64.box",
                    [[var, al_car(Fr)]],
                    [["kind", "f64"]],
                    Src,
                    nil
                ), Acc)
            );
            false -> xa_air_ipa_mv_dsts(al_cdr(Cls), al_cdr(Dsts), Src, Used, Cnt, al_cons(al_car(Dsts), Nd), Acc)
        end
    end.

%% Call-site entry of `ins` in caller `caller`: `(callee spec)` for a plain direct `call` of a callee with a spec other
%% than `caller` itself, whose capabilities, arguments and `val` results match, or nil.
xa_air_ipa_site_spec(Ins, Caller, Vt, Ccaps, St) ->
    Args = xa_air_inst_args(Ins),
    Hname = case ((al_str(xa_air_inst_op(Ins)) =:= "call") andalso
        (is_list(Args) andalso Args =/= []) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
        false -> nil
    end,
    Sp = case ((Hname =:= nil orelse Hname =:= []) orelse (Hname =:= xa_air_fn_name(Caller))) of
        true -> nil;
        false -> maps:get(Hname, al_nth(1, St), nil)
    end,
    Hfn = case ((not (is_list(Sp) andalso Sp =/= [])) orelse (Sp =:= none) orelse (Sp =:= pending)) of
        true -> nil;
        false -> maps:get(Hname, al_nth(0, St), nil)
    end,
    case ((not (Hfn =:= nil orelse Hfn =:= [])) andalso
        al_truthy(xa_air_ipa_call_ok_p(Ins, Vt)) andalso
        al_truthy(xa_air_cap_allowed_p(
            begin
                C = xa_air_fn_caps(Hfn),
                case is_number(C) of
                    true -> C;
                    false -> 0
                end
            end,
            Ccaps
        )) andalso
        al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), xa_air_fn_params(Hfn), Vt)) andalso
        al_truthy(xa_air_opt_h_inline_dsts_match_p(xa_air_inst_dsts(Ins), xa_air_fn_rets(Hfn)))) of
        true -> [Hname, Sp];
        false -> nil
    end.

%% Block under construction `(name params attrs insts-rev)` with `ins` appended.
xa_air_ipa_rc_push(Cur, Ins) ->
    [al_nth(0, Cur), al_nth(1, Cur), al_nth(2, Cur), al_cons(Ins, al_nth(3, Cur))].

%% Block under construction with the reversed instructions `insts-rev` appended.
xa_air_ipa_rc_push_all(Cur, InstsRev) ->
    [al_nth(0, Cur), al_nth(1, Cur), al_nth(2, Cur), xa_append_fast(InstsRev, al_nth(3, Cur))].

%% Finished block of `cur` ending in `term` (the rebuild renumbers ids).
xa_air_ipa_rc_close(Cur, Term) ->
    xa_air_mk_blk(
        0,
        al_nth(0, Cur),
        al_nth(1, Cur),
        xa_air_list_to_vec(lists:reverse(al_nth(3, Cur))),
        Term,
        al_nth(2, Cur)
    ).

%% Fresh block names for `k` blocks. Returns `(names used cnt)`.
% -spec xa_air_ipa_fresh_blks(integer(), any(), integer(), any()) -> any().
xa_air_ipa_fresh_blks(K, Used, Cnt, Acc) ->
    case (K =< 0) of
        true -> [lists:reverse(Acc), Used, Cnt];
        false ->
            Fr = xa_air_opt_fresh_var("ipa_rb", Cnt, Used),
            xa_air_ipa_fresh_blks(
                al_wrap((K - 1)),
                al_put(Used, al_car(Fr), true),
                al_cdr(Fr),
                al_cons(al_car(Fr), Acc)
            )
    end.

%% Dispatch arm rebuilding the `mix` record with constant `tag` from the call `lanes` (the tag lane first) and jumping
%% to `kname` with it. Returns `(block used cnt)`.
% -spec xa_air_ipa_rc_arm(any(), any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_ipa_rc_arm(Sp, Tag, Lanes, Aname, Kname, Src, Attrs, Used, Cnt) ->
    Er = xa_air_ipa_recon_elems(
        al_cons([const, Tag], al_cdr(al_nth(3, Sp))),
        al_cdr(Lanes),
        Tag,
        Src,
        Used,
        Cnt,
        nil,
        nil
    ),
    Fr = xa_air_opt_fresh_var("ipa_r", al_nth(3, Er), al_nth(2, Er)),
    Rr = xa_air_ipa_recon_rec(
        Sp,
        [al_car(Fr), "val"],
        al_nth(0, Er),
        Src,
        al_put(al_nth(2, Er), al_car(Fr), true),
        al_cdr(Fr),
        al_nth(1, Er)
    ),
    Term = xa_air_mk_term("jump", [['blk-ref', Kname, [[var, al_car(Fr)]]]], Src, nil),
    [xa_air_ipa_rc_close([Aname, nil, Attrs, al_nth(0, Rr)], Term), al_nth(1, Rr), al_nth(2, Rr)].

%% Test instructions (reversed onto `acc`) and branch of one dispatch step: `tag-lane == tag` goes to `then`.
%% Returns `(insts-rev term used cnt)`.
% -spec xa_air_ipa_rc_test(any(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_ipa_rc_test(Tag, TagLane, Then, Els, Src, Used, Cnt, Acc) ->
    F1 = xa_air_opt_fresh_var("ipa_k", Cnt, Used),
    U1 = al_put(Used, al_car(F1), true),
    F2 = xa_air_opt_fresh_var("ipa_q", al_cdr(F1), U1),
    [
        [xa_air_mk_inst([[al_car(F2), "b1"]], "h.eq", [TagLane, [var, al_car(F1)]], nil, Src, nil) | al_cons(xa_air_mk_inst([[al_car(F1), "val"]], "h.const", [Tag], nil, Src, nil), Acc)],
        xa_air_mk_term("br", [[var, al_car(F2)], ['blk-ref', Then, nil], ['blk-ref', Els, nil]], Src, nil),
        al_put(U1, al_car(F2), true),
        al_cdr(F2)
    ].

%% Emits the dispatch of the remaining tags `tags` (arm names `anames`, test block names `tnames`): `cur` is closed with
%% the test of the first tag, the later tests and every arm are added to `out`. Returns `(out used cnt)`.
% -spec xa_air_ipa_rc_chain(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_ipa_rc_chain(Sp, Tags, Anames, Tnames, Lanes, Kname, Cur, Out, Src, Attrs, Used, Cnt) ->
    Ar = xa_air_ipa_rc_arm(Sp, al_car(Tags), Lanes, al_car(Anames), Kname, Src, Attrs, Used, Cnt),
    case al_null(al_cdr(Tags)) of
        true ->
            [
                [al_nth(0, Ar) | al_cons(xa_air_ipa_rc_close(Cur, xa_air_mk_term("jump", [['blk-ref', al_car(Anames), nil]], Src, nil)), Out)],
                al_nth(1, Ar),
                al_nth(2, Ar)
            ];
        false ->
            Els = case al_null(al_cdr(al_cdr(Tags))) of
                true -> al_car(al_cdr(Anames));
                false -> al_car(Tnames)
            end,
            Tr = xa_air_ipa_rc_test(
                al_car(Tags),
                al_car(Lanes),
                al_car(Anames),
                Els,
                Src,
                al_nth(1, Ar),
                al_nth(2, Ar),
                al_nth(3, Cur)
            ),
            Closed = xa_air_ipa_rc_close([al_nth(0, Cur), al_nth(1, Cur), al_nth(2, Cur), al_nth(0, Tr)], al_nth(1, Tr)),
            Out1 = [al_nth(0, Ar) | al_cons(Closed, Out)],
            case al_null(al_cdr(al_cdr(Tags))) of
                true ->
                    Lr = xa_air_ipa_rc_arm(
                        Sp,
                        al_car(al_cdr(Tags)),
                        Lanes,
                        al_car(al_cdr(Anames)),
                        Kname,
                        Src,
                        Attrs,
                        al_nth(2, Tr),
                        al_nth(3, Tr)
                    ),
                    [al_cons(al_nth(0, Lr), Out1), al_nth(1, Lr), al_nth(2, Lr)];
                false ->
                    xa_air_ipa_rc_chain(
                        Sp,
                        al_cdr(Tags),
                        al_cdr(Anames),
                        al_cdr(Tnames),
                        Lanes,
                        Kname,
                        [al_car(Tnames), nil, Attrs, nil],
                        Out1,
                        Src,
                        Attrs,
                        al_nth(2, Tr),
                        al_nth(3, Tr)
                    )
            end
    end.

%% Rewrites call `ins` (callee `snm`, spec `sp`) onto block `cur`: an `mv` or plain aggregate site in place; a `mix`
%% site closes `cur` with its tag dispatch and continues in a fresh block taking the record. Returns
%% `(cur out used cnt)`.
% -spec xa_air_ipa_rc_site(any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_ipa_rc_site(Ins, Snm, Sp, Cur, Out, Attrs, Used, Cnt) ->
    Dsts = xa_air_inst_dsts(Ins),
    Src = xa_air_inst_src(Ins),
    Tys = xa_air_ipa_spec_rets(Sp),
    Cattrs = case (xa_list_len(Tys) >= 2) of
        true -> [["mv-exact", true]];
        false -> nil
    end,
    Cargs = al_cons(['imm-sym', Snm], al_cdr(xa_air_inst_args(Ins))),
    case (al_car(Sp) =:= mv) of
        true ->
            Md = xa_air_ipa_mv_dsts(al_nth(1, Sp), Dsts, Src, Used, Cnt, nil, nil),
            Cins = xa_air_mk_inst(al_nth(0, Md), "call", Cargs, nil, Src, Cattrs),
            [
                xa_air_ipa_rc_push_all(Cur, xa_append_fast(al_nth(1, Md), [Cins])),
                Out,
                al_nth(2, Md),
                al_nth(3, Md)
            ];
        false ->
            Fd = xa_air_ipa_fresh_dsts(Tys, Used, Cnt, nil, nil),
            Cins_1 = xa_air_mk_inst(al_nth(0, Fd), "call", Cargs, nil, Src, Cattrs),
            Cur1 = xa_air_ipa_rc_push(Cur, Cins_1),
            case al_null(al_nth(5, Sp)) of
                true ->
                    Er = xa_air_ipa_recon_elems(
                        al_nth(3, Sp),
                        al_nth(1, Fd),
                        nil,
                        Src,
                        al_nth(2, Fd),
                        al_nth(3, Fd),
                        nil,
                        nil
                    ),
                    Rr = xa_air_ipa_recon_rec(
                        Sp,
                        al_car(Dsts),
                        al_nth(0, Er),
                        Src,
                        al_nth(2, Er),
                        al_nth(3, Er),
                        al_nth(1, Er)
                    ),
                    [xa_air_ipa_rc_push_all(Cur1, al_nth(0, Rr)), Out, al_nth(1, Rr), al_nth(2, Rr)];
                false ->
                    M = xa_list_len(al_nth(5, Sp)),
                    Bn = xa_air_ipa_fresh_blks(
                        al_wrap((al_wrap((M + al_wrap((M - 2)))) + 1)),
                        al_nth(2, Fd),
                        al_nth(3, Fd),
                        nil
                    ),
                    Names = al_nth(0, Bn),
                    Kname = al_car(Names),
                    Anames = xa_air_ipa_take(al_cdr(Names), M, nil),
                    Tnames = xa_air_ipa_drop(al_cdr(Names), M),
                    Cr = xa_air_ipa_rc_chain(
                        Sp,
                        al_nth(5, Sp),
                        Anames,
                        Tnames,
                        al_nth(1, Fd),
                        Kname,
                        Cur1,
                        Out,
                        Src,
                        Attrs,
                        al_nth(1, Bn),
                        al_nth(2, Bn)
                    ),
                    [
                        [Kname, [[xa_air_v_dst_name(al_car(Dsts)), "val"]], Attrs, nil],
                        al_nth(0, Cr),
                        al_nth(1, Cr),
                        al_nth(2, Cr)
                    ]
            end
    end.

%% First `k` elements of `xs`.
% -spec xa_air_ipa_take(any(), integer(), any()) -> any().
xa_air_ipa_take(Xs, K, Acc) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> lists:reverse(Acc);
        false -> xa_air_ipa_take(al_cdr(Xs), al_wrap((K - 1)), al_cons(al_car(Xs), Acc))
    end.

%% `xs` without its first `k` elements.
% -spec xa_air_ipa_drop(any(), integer()) -> any().
xa_air_ipa_drop(Xs, K) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> Xs;
        false -> xa_air_ipa_drop(al_cdr(Xs), al_wrap((K - 1)))
    end.

%% True when an aggregate call site with destination record `r` may be rewritten under spec `sp` in caller context `cx`:
%% the record must not escape, and a `mix` site needs a caller whose blocks may be split.
xa_air_ipa_agg_site_ok_p(Sp, R, Cx) ->
    case (not al_truthy(xa_air_ipa_var_escapes_p(al_nth(2, Cx), 0, al_nth(3, Cx), al_put(#{}, R, true)))) of
        true ->
            case al_null(al_nth(5, Sp)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_nth(5, Cx)
            end;
        false -> nil
    end.

%% Rewrites the call sites of `insts` from `i` in the non-cold caller block `blk` (`cx` = `(caller ccaps cblocks cnb vt
%% split-ok)`): `cur` is the block being built `(name params attrs insts-rev)` and `out` the finished blocks
%% (reversed). Returns `(out st used cnt chg)`.
% -spec xa_air_ipa_rc_insts(any(), integer(), integer(), any(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_ipa_rc_insts(Insts, I, N, Blk, Cx, Cur, Out, St, Used, Cnt, Chg) ->
    case (I >= N) of
        true -> [al_cons(xa_air_ipa_rc_close(Cur, xa_air_blk_term(Blk)), Out), St, Used, Cnt, Chg];
        false ->
            Ins = al_at(Insts, I),
            Ss = case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold")) of
                true -> nil;
                false -> xa_air_ipa_site_spec(Ins, al_nth(0, Cx), al_nth(4, Cx), al_nth(1, Cx), St)
            end,
            Sp = case (Ss =:= nil orelse Ss =:= []) of
                true -> nil;
                false -> al_nth(1, Ss)
            end,
            Ok = case (not (Sp =:= nil orelse Sp =:= [])) of
                true ->
                    case (al_car(Sp) =:= mv) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_ipa_agg_site_ok_p(Sp, xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), Cx)
                    end;
                false -> nil
            end,
            Sr = case al_truthy(Ok) of
                true -> xa_air_ipa_get_ret_spec(al_nth(0, Ss), xa_air_fn_attrs(al_nth(0, Cx)), St);
                false -> nil
            end,
            case (Sr =:= nil orelse Sr =:= []) of
                true ->
                    xa_air_ipa_rc_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Blk,
                        Cx,
                        xa_air_ipa_rc_push(Cur, Ins),
                        Out,
                        St,
                        Used,
                        Cnt,
                        Chg
                    );
                false ->
                    R = xa_air_ipa_rc_site(
                        Ins,
                        al_car(Sr),
                        Sp,
                        Cur,
                        Out,
                        case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold")) of
                            true -> ["cold"];
                            false -> nil
                        end,
                        Used,
                        Cnt
                    ),
                    xa_air_ipa_rc_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Blk,
                        Cx,
                        al_nth(0, R),
                        al_nth(1, R),
                        al_cdr(Sr),
                        al_nth(2, R),
                        al_nth(3, R),
                        true
                    )
            end
    end.

%% Rewrites the call sites of every block of the caller from `b`. Returns `(blocks-rev st used cnt chg)`.
% -spec xa_air_ipa_rc_blks(any(), integer(), integer(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_rc_blks(Blocks, B, Nb, Cx, St, Used, Cnt, Acc, Chg) ->
    case (B >= Nb) of
        true -> [Acc, St, Used, Cnt, Chg];
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            R = xa_air_ipa_rc_insts(
                Insts,
                0,
                al_len(Insts),
                Blk,
                Cx,
                [xa_air_blk_name(Blk), xa_air_blk_params(Blk), xa_air_blk_attrs(Blk), nil],
                nil,
                St,
                Used,
                Cnt,
                nil
            ),
            xa_air_ipa_rc_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Cx,
                al_nth(1, R),
                al_nth(2, R),
                al_nth(3, R),
                case al_truthy(al_nth(4, R)) of
                    true -> xa_append_fast(al_nth(0, R), Acc);
                    false -> al_cons(Blk, Acc)
                end,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(4, R) end
            )
    end.

%% True when a caller may have blocks split at call sites: no handler block and no catch, arena or `h.case` op.
% -spec xa_air_ipa_split_ok_p(any(), integer(), integer()) -> any().
xa_air_ipa_split_ok_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> true;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Blocks, B)), "handler")) of
            true -> nil;
            false -> case al_truthy(xa_air_ipa_region_insts_p(xa_air_blk_insts(al_at(Blocks, B)), 0)) of
                true -> nil;
                false -> xa_air_ipa_split_ok_p(Blocks, al_wrap((B + 1)), Nb)
            end
        end
    end.

%% True when an instruction of `insts` from `i` opens or closes a catch or arena region or is an `h.case`.
% -spec xa_air_ipa_region_insts_p(any(), integer()) -> any().
xa_air_ipa_region_insts_p(Insts, I) ->
    case (I >= al_len(Insts)) of
        true -> nil;
        false -> case al_truthy(begin
            Op = al_str(xa_air_inst_op(al_at(Insts, I))),
            case xa_air_sroa_bx_region_op_p(Op) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (Op =:= "h.case")
            end
        end) of
            true -> true;
            false -> xa_air_ipa_region_insts_p(Insts, al_wrap((I + 1)))
        end
    end.

%% Adds every block name of `blocks` from `b` to the name set `used`.
% -spec xa_air_ipa_blk_names(any(), integer(), integer(), any()) -> any().
xa_air_ipa_blk_names(Blocks, B, Nb, Used) ->
    case (B >= Nb) of
        true -> Used;
        false ->
            xa_air_ipa_blk_names(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_put(Used, xa_air_blk_name(al_at(Blocks, B)), true)
            )
    end.

%% Applies return-value rewriting to the call sites of one `-O2` (`loop-opt`) caller.
xa_air_ipa_ret_caller(Fn, St) ->
    case (not al_truthy(xa_air_ipa_loop_opt_p(Fn))) of
        true -> al_cons(Fn, St);
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Vt = xa_air_fn_valtbl(Fn),
            Ccaps = begin
                C = xa_air_fn_caps(Fn),
                case is_number(C) of
                    true -> C;
                    false -> 0
                end
            end,
            Cx = [Fn, Ccaps, Blocks, Nb, Vt, xa_air_ipa_split_ok_p(Blocks, 0, Nb)],
            Used = xa_air_ipa_blk_names(
                Blocks,
                0,
                Nb,
                case is_map(Vt) of
                    true -> Vt;
                    false -> #{}
                end
            ),
            R = xa_air_ipa_rc_blks(Blocks, 0, Nb, Cx, St, Used, 0, nil, nil),
            case al_truthy(al_nth(4, R)) of
                true -> al_cons(xa_air_opt_rebuild_fn(Fn, xa_air_list_to_vec(lists:reverse(al_nth(0, R)))), al_nth(1, R));
                false -> al_cons(Fn, al_nth(1, R))
            end
    end.

%% True when a block of `blocks` from `b` is a `loop-header` (the caller is a loop).
% -spec xa_air_ipa_loop_fn_p(any(), integer(), integer()) -> any().
xa_air_ipa_loop_fn_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Blocks, B)), "loop-header")) of
            true -> true;
            false -> xa_air_ipa_loop_fn_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% One Pass B sweep over `fs` rewriting the callers whose loop-ness is `loops` (loops first, so the module clone
%% budget goes to the call sites that repeat). Returns `(funcs st changed)`.
xa_air_ipa_ret_sroa_loop(Fs, Loops, St, Acc, Chg) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> [lists:reverse(Acc), St, Chg];
        false ->
            Fn = al_car(Fs),
            Blks = xa_air_fn_blocks(Fn),
            R = case (Loops =:= xa_air_ipa_loop_fn_p(Blks, 0, al_len(Blks))) of
                true -> xa_air_ipa_ret_caller(Fn, St);
                false -> al_cons(Fn, St)
            end,
            Nfn = al_car(R),
            xa_air_ipa_ret_sroa_loop(
                al_cdr(Fs),
                Loops,
                al_cdr(R),
                al_cons(Nfn, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Nfn =:= Fn)) end
            )
    end.

%% True when some name of `ks` has a spec in `specs`.
xa_air_ipa_any_spec_p(Ks, Specs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_pairp(maps:get(al_car(Ks), Specs, nil)) of
            true -> true;
            false -> xa_air_ipa_any_spec_p(al_cdr(Ks), Specs)
        end
    end.

%% Pass B entry point: unboxes the returns of the callees of `-O2` (`loop-opt`) callers (module data kinds
%% `data-kinds` name the `f64` literals).
xa_air_ipa_ret_sroa(Funcs, DataKinds) ->
    Fm = xa_air_sroa_fn_map(Funcs, #{}),
    Lcs = xa_air_ipa_ret_locals(maps:keys(xa_air_ipa_called_names(Funcs, #{})), Fm, DataKinds, #{}, #{}),
    case (al_len(Lcs) =:= 0) of
        true -> Funcs;
        false ->
            Specs = xa_air_ipa_spec_fix(maps:keys(Lcs), Lcs, #{}, Fm, al_wrap((al_len(Lcs) + 1))),
            case (not al_truthy(xa_air_ipa_any_spec_p(maps:keys(Specs), Specs))) of
                true -> Funcs;
                false ->
                    P1 = xa_air_ipa_ret_sroa_loop(Funcs, true, [Fm, Specs, #{}, 0, 0, 0, nil, Lcs], nil, nil),
                    P2 = xa_air_ipa_ret_sroa_loop(al_nth(0, P1), nil, al_nth(1, P1), nil, nil),
                    C1 = lists:reverse(al_nth(6, al_nth(1, P2))),
                    St2 = xa_air_ipa_st_new_fns(al_nth(1, P2), nil),
                    P3 = xa_air_ipa_ret_sroa_loop(C1, true, St2, nil, nil),
                    P4 = xa_air_ipa_ret_sroa_loop(al_nth(0, P3), nil, al_nth(1, P3), nil, nil),
                    case (al_truthy(al_nth(2, P1)) orelse al_truthy(al_nth(2, P2))) of
                        true ->
                            xa_append_fast(
                                al_nth(0, P2),
                                xa_append_fast(al_nth(0, P4), lists:reverse(al_nth(6, al_nth(1, P4))))
                            );
                        false -> Funcs
                    end
            end
    end.

%% Pass B state `st` with its list of new clones replaced by `fns`.
xa_air_ipa_st_new_fns(St, Fns) ->
    [
        al_nth(0, St),
        al_nth(1, St),
        al_nth(2, St),
        al_nth(3, St),
        al_nth(4, St),
        al_nth(5, St),
        Fns,
        al_nth(7, St)
    ].

%% Operand `op` as a comparable immediate (a fixnum, symbol, `nil` or `t`), or nil.
xa_air_sroa_tt_imm(Op) ->
    Tag = case (is_list(Op) andalso Op =/= []) of
        true -> al_car(Op);
        false -> nil
    end,
    case (Tag =:= 'imm-i') of
        true -> case al_null(xa_air_sroa_imm_int(Op)) of
            true -> nil;
            false -> Op
        end;
        false -> case ((Tag =:= 'imm-sym') orelse (Tag =:= 'imm-nil') orelse (Tag =:= 'imm-t')) of
            true -> Op;
            false -> nil
        end
    end.

%% Value of operand `op` during a thread walk: its binding in `env` (an operand, `(cst imm)` for a skipped `h.const`, or
%% 'true / 'false for a decided test), then the `h.const` immediate `cvm` records for a variable, else the operand.
xa_air_sroa_tt_val(Op, Env, Cvm) ->
    Nm = xa_air_sroa_vname(Op),
    V0 = case ((not (Nm =:= nil orelse Nm =:= [])) andalso maps:is_key(Nm, Env)) of
        true -> maps:get(Nm, Env, nil);
        false -> Op
    end,
    V = case ((is_list(V0) andalso V0 =/= []) andalso (al_car(V0) =:= cst)) of
        true -> al_nth(1, V0);
        false -> V0
    end,
    Vn = case is_atom(V) of
        true -> nil;
        false -> xa_air_sroa_vname(V)
    end,
    case ((not (Vn =:= nil orelse Vn =:= [])) andalso maps:is_key(Vn, Cvm)) of
        true -> maps:get(Vn, Cvm, nil);
        false -> V
    end.

%% Truth ('true / 'false) of `h.eq` on two walk values, decided like AIR-H constant folding (`xa-air-opt-h-eval-eq`:
%% symbols compare case-insensitively and `t` is the symbol `t`), or nil unless both are comparable immediates.
xa_air_sroa_tt_eq(A, B) ->
    Ia = case is_atom(A) of
        true -> nil;
        false -> xa_air_sroa_tt_imm(A)
    end,
    Ib = case is_atom(B) of
        true -> nil;
        false -> xa_air_sroa_tt_imm(B)
    end,
    case ((Ia =:= nil orelse Ia =:= []) orelse (Ib =:= nil orelse Ib =:= [])) of
        true -> nil;
        false ->
            R = xa_air_opt_h_eval_eq(Ia, Ib, #{}),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> case al_truthy(al_cdr(R)) of
                    true -> '$alien:sym:true';
                    false -> '$alien:sym:false'
                end
            end
    end.

%% Walk environment after the constant and test instructions of a skipped block: constants bind `(cst imm)` (their
%% immediate for tests only: an edge argument never becomes an immediate, which a `val` parameter would read as a raw
%% word), decided tests their truth and undecided ones their own name. Returns nil at any other instruction (the walk
%% stops before such a block).
xa_air_sroa_tt_insts(Insts, I, N, Env, Cvm) ->
    case (I >= N) of
        true -> Env;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            D = xa_air_sroa_dst1(Ins),
            Args = xa_air_inst_args(Ins),
            case ((D =:= nil orelse D =:= []) orelse (not (is_list(Args) andalso Args =/= []))) of
                true -> nil;
                false -> case (Op =:= "h.const") of
                    true -> C = xa_air_sroa_tt_imm(al_car(Args)),
                    xa_air_sroa_tt_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        al_put(Env, D, case (C =:= nil orelse C =:= []) of
                            true -> [var, D];
                            false -> [cst, C]
                        end),
                        Cvm
                    );
                    false -> case (((Op =:= "h.eq") orelse (Op =:= "h.ne")) andalso al_pairp(al_cdr(Args))) of
                        true -> R = xa_air_sroa_tt_eq(
                            xa_air_sroa_tt_val(al_nth(0, Args), Env, Cvm),
                            xa_air_sroa_tt_val(al_nth(1, Args), Env, Cvm)
                        ),
                        xa_air_sroa_tt_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_put(Env, D, case (R =:= nil orelse R =:= []) of
                                true -> [var, D];
                                false -> case (Op =:= "h.eq") of
                                    true -> R;
                                    false -> case (R =:= '$alien:sym:true') of
                                        true -> '$alien:sym:false';
                                        false -> '$alien:sym:true'
                                    end
                                end
                            end),
                            Cvm
                        );
                        false -> nil
                    end
                end
            end
    end.

%% Edge arguments `args` under the walk environment (a decided test or a skipped constant stands for its own,
%% region-local, name, which the safety check then rejects).
xa_air_sroa_tt_args(Args, Env, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            Nm = xa_air_sroa_vname(A),
            V = case ((not (Nm =:= nil orelse Nm =:= [])) andalso maps:is_key(Nm, Env)) of
                true -> maps:get(Nm, Env, nil);
                false -> A
            end,
            xa_air_sroa_tt_args(
                al_cdr(Args),
                Env,
                al_cons(case (is_atom(V) orelse (al_car(V) =:= cst)) of
                    true -> A;
                    false -> V
                end, Acc)
            )
    end.

%% Successor edge `(name args decided)` of a skipped block's terminator under `env`: a `jump`, or the arm of a `br`
%% whose condition the walk decided. Nil for any other terminator or an undecided `br`.
xa_air_sroa_tt_next(Term, Env) ->
    Op = al_str(xa_air_term_op(Term)),
    Args = xa_air_term_args(Term),
    C = case ((Op =:= "br") andalso (is_list(Args) andalso Args =/= [])) of
        true -> xa_air_sroa_tt_val(al_car(Args), Env, #{});
        false -> nil
    end,
    E = case (Op =:= "jump") of
        true -> al_car(Args);
        false -> case (C =:= '$alien:sym:true') of
            true -> al_nth(1, Args);
            false -> case (C =:= '$alien:sym:false') of
                true -> al_nth(2, Args);
                false -> nil
            end
        end
    end,
    case (xa_air_v_op_tag(E) =:= 'blk-ref') of
        true -> [al_nth(1, E), xa_air_sroa_tt_args(al_nth(2, E), Env, nil), (not (Op =:= "jump"))];
        false -> nil
    end.

%% Binds block parameters to the walk values of their edge arguments.
xa_air_sroa_tt_bind(Ps, Args, Env) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Env;
        false ->
            xa_air_sroa_tt_bind(
                al_cdr(Ps),
                al_cdr(Args),
                al_put(Env, xa_air_v_param_name(al_car(Ps)), al_car(Args))
            )
    end.

%% Follows the edge into block `name` carrying `args` (`cx` = `(blocks blkidx inc badt cvm)`). The first block (the
%% join) may have any number of predecessors; each later one is skipped only when the previous block is its sole
%% predecessor and it holds nothing but constants and tests. Returns `(target targs decided region)` for the first block
%% the walk cannot skip, or nil to abort (a loop header, a special block, an arity mismatch, a cycle, or too long a
%% chain). A loop header is never walked through: the retargeted edge would enter its loop below the header, leaving a
%% cycle without one.
% -spec xa_air_sroa_tt_walk(any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_sroa_tt_walk(Name, Args, Env, Cx, Steps, Decided, Region) ->
    Bi = maps:get(Name, al_nth(1, Cx), nil),
    Blk = case (Bi =:= nil orelse Bi =:= []) of
        true -> nil;
        false -> al_at(al_nth(0, Cx), Bi)
    end,
    First = (al_len(Region) =:= 0),
    case ((Blk =:= nil orelse Blk =:= []) orelse
        maps:is_key(Name, al_nth(3, Cx)) orelse
        maps:is_key(Name, Region) orelse
        (Steps =< 0) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "loop-header")) orelse
        (not (xa_list_len(xa_air_blk_params(Blk)) =:= xa_list_len(Args)))) of
        true -> nil;
        false ->
            Single = case First of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (xa_list_len(maps:get(Name, al_nth(2, Cx), nil)) =:= 1)
            end,
            Insts = xa_air_blk_insts(Blk),
            Env1 = xa_air_sroa_tt_bind(xa_air_blk_params(Blk), Args, Env),
            Env2 = case al_truthy(Single) of
                true -> xa_air_sroa_tt_insts(Insts, 0, al_len(Insts), Env1, al_nth(4, Cx));
                false -> nil
            end,
            Nx = case (Env2 =:= nil orelse Env2 =:= []) of
                true -> nil;
                false -> xa_air_sroa_tt_next(xa_air_blk_term(Blk), Env2)
            end,
            case (not (Nx =:= nil orelse Nx =:= [])) of
                true -> xa_air_sroa_tt_walk(
                    al_nth(0, Nx),
                    al_nth(1, Nx),
                    Env2,
                    Cx,
                    al_wrap((Steps - 1)),
                    case Decided of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> al_nth(2, Nx) end,
                    al_put(Region, Name, true)
                );
                false -> case al_truthy(First) of
                    true -> nil;
                    false -> [Name, Args, Decided, Region]
                end
            end
    end.

%% Adds the parameters and destinations of the region blocks `names` to the set `s`.
xa_air_sroa_tt_defs(Names, Cx, S) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> S;
        false ->
            Blk = al_at(al_nth(0, Cx), maps:get(al_car(Names), al_nth(1, Cx), nil)),
            xa_air_sroa_tt_defs(
                al_cdr(Names),
                Cx,
                xa_air_sroa_defs_insts(
                    xa_air_blk_insts(Blk),
                    0,
                    al_len(xa_air_blk_insts(Blk)),
                    xa_air_sroa_defs_dsts(xa_air_blk_params(Blk), S)
                )
            )
    end.

%% True when an operand of `ops` (block-reference arguments included) names a member of `rn`.
xa_air_sroa_tt_ops_use_p(Ops, Rn) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            case ((Tag =:= var) andalso maps:is_key(al_nth(1, Op), Rn)) of
                true -> true;
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_air_sroa_tt_ops_use_p(xa_append_fast(al_nth(2, Op), al_cdr(Ops)), Rn);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> xa_air_sroa_tt_ops_use_p(al_cons(al_nth(2, Op), al_cdr(Ops)), Rn);
                        false -> xa_air_sroa_tt_ops_use_p(al_cdr(Ops), Rn)
                    end
                end
            end
    end.

%% True when a `len-of` fact of `facts` names a member of `rn`.
xa_air_sroa_tt_facts_use_p(Facts, Rn) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Facts)) andalso
            (al_car(al_car(Facts)) =:= "len-of") andalso
            maps:is_key(al_nth(1, al_car(Facts)), Rn)) of
            true -> true;
            false -> xa_air_sroa_tt_facts_use_p(al_cdr(Facts), Rn)
        end
    end.

%% True when an instruction of `insts` from `i` reads a member of `rn`.
xa_air_sroa_tt_insts_use_p(Insts, I, N, Rn) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_truthy(xa_air_sroa_tt_ops_use_p(xa_air_inst_args(al_at(Insts, I)), Rn)) orelse
            al_truthy(xa_air_sroa_tt_facts_use_p(xa_air_inst_facts(al_at(Insts, I)), Rn))) of
            true -> true;
            false -> xa_air_sroa_tt_insts_use_p(Insts, al_wrap((I + 1)), N, Rn)
        end
    end.

%% True when the facts of a block parameter of `ps` name a member of `rn` (a `len-of` fact).
xa_air_sroa_tt_params_use_p(Ps, Rn) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_sroa_tt_facts_use_p(
            case (al_pairp(al_cdr(al_car(Ps))) andalso al_pairp(al_cdr(al_cdr(al_car(Ps))))) of
                true -> al_nth(2, al_car(Ps));
                false -> nil
            end,
            Rn
        )) of
            true -> true;
            false -> xa_air_sroa_tt_params_use_p(al_cdr(Ps), Rn)
        end
    end.

%% Worklist search from the thread target: true when a block reachable without entering the region reads a region
%% name in an instruction, a terminator or a parameter fact (the retargeted edge would bypass its definition).
xa_air_sroa_tt_unsafe_p(Work, Cx, Region, Rn, Seen) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> nil;
        false ->
            Nm = al_car(Work),
            Bi = maps:get(Nm, al_nth(1, Cx), nil),
            case (maps:is_key(Nm, Seen) orelse maps:is_key(Nm, Region) orelse (Bi =:= nil orelse Bi =:= [])) of
                true -> xa_air_sroa_tt_unsafe_p(al_cdr(Work), Cx, Region, Rn, Seen);
                false ->
                    Blk = al_at(al_nth(0, Cx), Bi),
                    Insts = xa_air_blk_insts(Blk),
                    case (al_truthy(xa_air_sroa_tt_insts_use_p(Insts, 0, al_len(Insts), Rn)) orelse
                        al_truthy(xa_air_sroa_tt_params_use_p(xa_air_blk_params(Blk), Rn)) orelse
                        al_truthy(xa_air_sroa_tt_ops_use_p(xa_air_term_args(xa_air_blk_term(Blk)), Rn))) of
                        true -> true;
                        false ->
                            xa_air_sroa_tt_unsafe_p(
                                xa_append_fast(xa_air_sroa_succ_names(Blk, #{}), al_cdr(Work)),
                                Cx,
                                Region,
                                Rn,
                                al_put(Seen, Nm, true)
                            )
                    end
            end
    end.

%% Threaded replacement of the edge `e` leaving block `pname`, or nil: the walk must decide a branch, end at an
%% ordinary block other than `pname` that is not a loop header, pass it only values defined outside the region, and no
%% block it reaches without re-entering the region may read a region name.
xa_air_sroa_tt_edge(E, Pname, Cx) ->
    W = case (xa_air_v_op_tag(E) =:= 'blk-ref') of
        true -> xa_air_sroa_tt_walk(al_nth(1, E), al_nth(2, E), #{}, Cx, 12, nil, #{});
        false -> nil
    end,
    case ((W =:= nil orelse W =:= []) orelse
        (not al_truthy(al_nth(2, W))) orelse
        (al_nth(0, W) =:= Pname) orelse
        maps:is_key(Pname, al_nth(3, W))) of
        true -> nil;
        false ->
            Tb = al_at(al_nth(0, Cx), maps:get(al_nth(0, W), al_nth(1, Cx), nil)),
            Rn = xa_air_sroa_tt_defs(maps:keys(al_nth(3, W)), Cx, #{}),
            case (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Tb), "loop-header")) orelse
                al_truthy(xa_air_sroa_tt_ops_use_p(al_nth(1, W), Rn)) orelse
                al_truthy(xa_air_sroa_tt_unsafe_p([al_nth(0, W)], Cx, al_nth(3, W), Rn, #{}))) of
                true -> nil;
                false -> ['blk-ref', al_nth(0, W), al_nth(1, W)]
            end
    end.

%% Terminator arguments `ops` with the first threadable block reference replaced. Returns `(ops . changed)`.
xa_air_sroa_tt_term_ops(Ops, Pname, Cx, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> [lists:reverse(Acc)];
        false ->
            Ne = xa_air_sroa_tt_edge(al_car(Ops), Pname, Cx),
            case (Ne =:= nil orelse Ne =:= []) of
                true -> xa_air_sroa_tt_term_ops(al_cdr(Ops), Pname, Cx, al_cons(al_car(Ops), Acc));
                false -> al_cons(xa_append_fast(lists:reverse(Acc), al_cons(Ne, al_cdr(Ops))), true)
            end
    end.

%% Blocks with the first threadable `jump` / `br` edge (from block `b`) retargeted, or nil when no edge threads.
% -spec xa_air_sroa_tt_scan(any(), integer(), integer(), any()) -> any().
xa_air_sroa_tt_scan(Blocks, B, Nb, Cx) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Op = al_str(xa_air_term_op(Term)),
            R = case ((Op =:= "jump") orelse (Op =:= "br")) of
                true -> xa_air_sroa_tt_term_ops(xa_air_term_args(Term), xa_air_blk_name(Blk), Cx, nil);
                false -> nil
            end,
            case ((R =:= nil orelse R =:= []) orelse (not al_truthy(al_cdr(R)))) of
                true -> xa_air_sroa_tt_scan(Blocks, al_wrap((B + 1)), Nb, Cx);
                false ->
                    xa_air_opt_h_merge_blks(
                        Blocks,
                        0,
                        Nb,
                        al_put(#{}, B, xa_air_mk_blk(
                            xa_air_blk_id(Blk),
                            xa_air_blk_name(Blk),
                            xa_air_blk_params(Blk),
                            xa_air_blk_insts(Blk),
                            xa_air_mk_term(Op, al_car(R), xa_air_term_src(Term), xa_air_term_attrs(Term)),
                            xa_air_blk_attrs(Blk)
                        )),
                        nil
                    )
            end
    end.

%% Threads up to `fuel` edges, one per round over a freshly indexed CFG. Returns the new blocks, or nil if none threads.
% -spec xa_air_sroa_tt_loop(any(), integer(), any(), any(), integer(), any()) -> any().
xa_air_sroa_tt_loop(Blocks, Nb, Blkidx, Cvm, Fuel, Chg) ->
    case (Fuel =< 0) of
        true ->
            case al_truthy(Chg) of
                true -> Blocks;
                false -> nil
            end;
        false ->
            Cfg = xa_air_sroa_cfg_loop(Blocks, 0, Nb, #{}, #{}),
            R = xa_air_sroa_tt_scan(Blocks, 0, Nb, [Blocks, Blkidx, al_car(Cfg), al_cdr(Cfg), Cvm]),
            case (R =:= nil orelse R =:= []) of
                true ->
                    case al_truthy(Chg) of
                        true -> Blocks;
                        false -> nil
                    end;
                false -> xa_air_sroa_tt_loop(R, Nb, Blkidx, Cvm, al_wrap((Fuel - 1)), true)
            end
    end.

%% Constant-tag jump threading of a handler-free function of at most 600 blocks (`fn` itself when nothing threads).
xa_air_sroa_tt_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb < 3) orelse (Nb > 600) orelse al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb))) of
        true -> Fn;
        false ->
            R = xa_air_sroa_tt_loop(
                Blocks,
                Nb,
                xa_air_sroa_blkidx(Blocks, 0, Nb, #{}),
                xa_air_sroa_cv_scan(Blocks, 0, Nb, #{}),
                8,
                nil
            ),
            case (R =:= nil orelse R =:= []) of
                true -> Fn;
                false -> xa_air_opt_rebuild_fn(Fn, R)
            end
    end.

%% Adds, for each fact-free parameter of `ps` whose argument is a variable, `param -> argument` to `subst` and its index
%% to the dropped list of block `bname` in `drop`. Returns `(subst . drop)`.
% -spec xa_air_sroa_f1_params(any(), any(), integer(), any(), any()) -> any().
xa_air_sroa_f1_params(Ps, Args, J, Bname, Acc) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            A = al_car(Args),
            Ok = (al_null(case (al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                    true -> al_nth(2, P);
                    false -> nil
                end) andalso
                (not al_null(xa_air_sroa_vname(A))) andalso
                (not (xa_air_sroa_vname(A) =:= xa_air_v_param_name(P)))),
            xa_air_sroa_f1_params(
                al_cdr(Ps),
                al_cdr(Args),
                al_wrap((J + 1)),
                Bname,
                case al_truthy(Ok) of
                    true -> al_cons(al_put(al_car(Acc), xa_air_v_param_name(P), A), al_put(al_cdr(Acc), Bname, al_cons(J, maps:get(Bname, al_cdr(Acc), nil))));
                    false -> Acc
                end
            )
    end.

%% Folding plan of blocks `b`.. with exactly one incoming terminator edge (`inc` maps a block to its incoming argument
%% lists; entry, handler and instruction-target blocks excluded). Returns `(subst . drop)`.
% -spec xa_air_sroa_f1_plan(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_sroa_f1_plan(Blocks, B, Nb, Inc, Badt, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Blk = al_at(Blocks, B),
            Nm = xa_air_blk_name(Blk),
            Es = maps:get(Nm, Inc, nil),
            xa_air_sroa_f1_plan(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Inc,
                Badt,
                case (al_null(xa_air_blk_params(Blk)) orelse
                    maps:is_key(Nm, Badt) orelse
                    (not (is_list(Es) andalso Es =/= [])) orelse
                    (not al_null(al_cdr(Es)))) of
                    true -> Acc;
                    false -> xa_air_sroa_f1_params(xa_air_blk_params(Blk), al_car(Es), 0, Nm, Acc)
                end
            )
    end.

%% Final operand of the substitution chain from `op` (at most `fuel` steps), or nil when the chain does not end within
%% them (a cycle).
% -spec xa_air_sroa_f1_final(any(), any(), integer()) -> any().
xa_air_sroa_f1_final(Op, Subst, Fuel) ->
    Nm = xa_air_sroa_vname(Op),
    Rep = case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> maps:get(Nm, Subst, nil)
    end,
    case (Rep =:= nil orelse Rep =:= []) of
        true -> Op;
        false -> case (Fuel =< 0) of
            true -> nil;
            false -> xa_air_sroa_f1_final(Rep, Subst, al_wrap((Fuel - 1)))
        end
    end.

%% `subst` with every chain of `keys` resolved to its final operand, or nil when one does not end. Flattening first
%% keeps the rewrite independent of `xa-air-sroa-resolve`'s fixed step bound, which a longer chain of folded
%% single-predecessor parameters would exceed and leave a dropped parameter in use.
xa_air_sroa_f1_flatten(Keys, Subst, Out) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Out;
        false ->
            Fin = xa_air_sroa_f1_final(maps:get(al_car(Keys), Subst, nil), Subst, al_len(Subst)),
            case (Fin =:= nil orelse Fin =:= []) of
                true -> nil;
                false -> xa_air_sroa_f1_flatten(al_cdr(Keys), Subst, al_put(Out, al_car(Keys), Fin))
            end
    end.

%% Replaces the fact-free parameters of every single-predecessor block by the arguments of its incoming edge (`fn`
%% itself when none folds, or when a substitution chain is cyclic: unreachable blocks are pruned first, so none is).
xa_air_sroa_f1_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Cfg = xa_air_sroa_cfg_loop(Blocks, 0, Nb, #{}, #{}),
    Pl = xa_air_sroa_f1_plan(Blocks, 1, Nb, al_car(Cfg), al_cdr(Cfg), al_cons(#{}, #{})),
    Flat = case (al_len(al_car(Pl)) =:= 0) of
        true -> nil;
        false -> xa_air_sroa_f1_flatten(maps:keys(al_car(Pl)), al_car(Pl), #{})
    end,
    case (Flat =:= nil orelse Flat =:= []) of
        true -> Fn;
        false ->
            xa_air_opt_rebuild_fn(
                Fn,
                xa_air_sroa_rw_blocks(
                    Blocks,
                    0,
                    Nb,
                    xa_air_sroa_blkidx(Blocks, 0, Nb, #{}),
                    #{},
                    [#{}, Flat, #{}, al_cdr(Pl), #{}, nil],
                    nil
                )
            )
    end.

%% Parameter folding, constant folding and pruning, repeated (at most `fuel` more times) while one of them changes
%% the function: a dispatch whose tag a fold made constant then loses its dead arm and its join a predecessor.
% -spec xa_air_sroa_tt_settle(any(), integer()) -> any().
xa_air_sroa_tt_settle(Fn, Fuel) ->
    F1 = xa_air_sroa_f1_fn(Fn),
    Cf = xa_air_opt_h_cfold(F1),
    Pr = xa_air_opt_prune_unreachable(Cf),
    case ((Fuel =< 0) orelse ((F1 =:= Fn) andalso (Cf =:= F1) andalso (Pr =:= Cf))) of
        true -> Pr;
        false -> xa_air_sroa_tt_settle(Pr, al_wrap((Fuel - 1)))
    end.

%% Constant-tag threading of `fn` followed by the settle loop, or `fn` itself when nothing threads.
xa_air_sroa_tt_clean(Fn) ->
    T1 = xa_air_sroa_tt_fn(Fn),
    case (T1 =:= Fn) of
        true -> Fn;
        false -> xa_air_sroa_tt_settle(xa_air_opt_prune_unreachable(T1), 4)
    end.

%% Self-test fixture functions, part 1: an `f64` pair returner, its tailcall forwarder and their callers (unboxed
%% `(f64 f64)` lanes), and a raw-f64-struct constructor read field by field (unboxed fields, no allocation left).
xa_air_ipa_ret_st_src_a() ->
    Lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n",
    ("  (func rmv_loop ((a f64) (b f64)) -> (val val)\n" ++ Lo ++ "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n" ++ "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" ++ "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n" ++ "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n" ++ "      (ret bx by)))\n" ++ "  (func rmv_fwd ((a f64) (b f64)) -> (val val)\n" ++ Lo ++ "    (block entry ((a f64) (b f64))\n      (tailcall (sym rmv_loop) a b)))\n" ++ "  (func use_rmv ((a f64) (b f64)) -> (f64)\n" ++ Lo ++ "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_fwd) a b) (attr mv-exact t))\n" ++ "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n" ++ "  (func rv2_loop ((a f64) (b f64)) -> (val)\n" ++ Lo ++ "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n" ++ "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" ++ "    (block bd ()\n      (= (x1 f64) (l.fmul x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n" ++ "    (block dn ()\n      (= (s val) (h.const (sym __struct_v2)))\n      (= (p ptr) (l.alloc (i 32) (i 8312)))\n" ++ "      (l.store (type val) p (i 8) s)\n      (l.store (type f64) p (i 16) x)\n      (l.store (type f64) p (i 24) y)\n" ++ "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n" ++ "  (func use_rv2 ((a f64) (b f64)) -> (f64)\n" ++ Lo ++ "    (block entry ((a f64) (b f64))\n      (= (r val) (call (sym rv2_loop) a b))\n" ++ "      (= (x f64) (l.load (type f64) r (i 11)))\n      (= (y f64) (l.load (type f64) r (i 19)))\n" ++ "      (= (z f64) (l.fadd x y))\n      (ret z)))\n").

%% Self-test fixture functions, part 2: a `Result`-shaped returner (`Ok` tag 7 with a fresh `f64` box, `Err` tag 8 with
%% a symbol) read by a caller (a `(val val f64)` clone and a tag dispatch at the call site), the same returner whose
%% record escapes (kept), and a join of two such records dispatched on their constant tags (threaded: no box left).
xa_air_ipa_ret_st_src_b() ->
    Lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n",
    ("  (func rres_loop ((a f64) (n i64)) -> (val)\n" ++ Lo ++ "    (block entry ((a f64) (n i64))\n      (jump lp a n))\n" ++ "    (block lp ((x f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" ++ "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (= (ng b1) (l.lt k1 (i 0)))\n      (br ng er lp2))\n" ++ "    (block lp2 ()\n      (jump lp x k1))\n" ++ "    (block er ()\n      (= (te val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n" ++ "      (= (e val) (h.vec.new te m))\n      (ret e))\n" ++ "    (block dn ()\n      (= (to val) (h.const (i 7)))\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n" ++ "      (= (o val) (h.vec.new to bx))\n      (ret o)))\n" ++ "  (func use_rres ((a f64)) -> (val)\n" ++ Lo ++ "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n" ++ "      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n      (ret pv)))\n" ++ "  (func use_rres_esc ((a f64)) -> (val)\n" ++ Lo ++ "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n      (ret r)))\n" ++ "  (func tt_join ((a f64) (f b1)) -> (f64)\n" ++ Lo ++ "    (block entry ((a f64) (f b1))\n      (br f ok er))\n" ++ "    (block ok ()\n      (= (t1 val) (h.const (i 7)))\n      (= (bx val) (h.f64.box a) (facts (kind f64)))\n" ++ "      (= (r1 val) (h.vec.new t1 bx))\n      (jump j r1))\n" ++ "    (block er ()\n      (= (t2 val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n" ++ "      (= (r2 val) (h.vec.new t2 m))\n      (jump j r2))\n" ++ "    (block j ((r val))\n      (= (i0 val) (h.const (i 0)))\n      (= (tg val) (h.vec.ref r i0))\n      (jump d tg))\n" ++ "    (block d ((g val))\n      (= (k7 val) (h.const (i 7)))\n      (= (c b1) (h.eq g k7))\n      (br c hit miss))\n" ++ "    (block hit ()\n      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n" ++ "      (= (u f64) (h.f64.unbox pv))\n      (ret u))\n" ++ "    (block miss ()\n      (= (w f64) (l.fadd a a))\n      (ret w))))\n").

%% Self-test fixture functions, part 3: a loop whose back edge passes the constant its header dispatches on (never
%% threaded past the header), a dispatch whose target block carries a `len-of` fact on a join parameter (never
%% threaded), and an `f64` pair returner declared without the trap effect (its clone unboxes, so it gains it).
xa_air_ipa_ret_st_src_c() ->
    Lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n",
    ("  (func tt_work ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((x val))\n      (ret x)))\n" ++ "  (func tt_hdr ((k val) (tag val)) -> (val)\n" ++ Lo ++ "    (block entry ((k val) (tag val))\n      (jump hd k tag))\n" ++ "    (block hd ((a val) (tv val))\n      (attrs loop-header)\n      (= (g val) (h.const (sym go)))\n" ++ "      (= (c b1) (h.eq tv g))\n      (br c th el))\n" ++ "    (block th ()\n      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym tt_work) z))\n" ++ "      (= (n val) (h.const (i 999)))\n      (= (d b1) (h.eq r n))\n      (br d dn bk))\n" ++ "    (block dn ()\n      (ret r))\n" ++ "    (block bk ()\n      (= (o val) (h.const (i 1)))\n      (= (g2 val) (h.const (sym go)))\n      (jump hd o g2))\n" ++ "    (block el ()\n      (= (q val) (h.const (i 0)))\n      (ret q)))\n" ++ "  (func tt_lenf ((x val) (c b1)) -> (val)\n" ++ Lo ++ "    (block entry ((x val) (c b1))\n      (br c pa pb))\n" ++ "    (block pa ()\n      (= (k7 val) (h.const (i 7)))\n      (jump jn k7 x))\n" ++ "    (block pb ()\n      (= (k8 val) (h.const (i 8)))\n      (jump jn k8 x))\n" ++ "    (block jn ((tv val) (v val))\n      (= (s7 val) (h.const (i 7)))\n      (= (e b1) (h.eq tv s7))\n" ++ "      (br e (tg x) (ot x)))\n" ++ "    (block tg ((w val ((len-of v))))\n      (ret w))\n" ++ "    (block ot ((u val))\n      (ret u)))\n" ++ "  (func rmv_nt ((a f64) (b f64)) -> (val val)\n    (attrs (effects read write alloc move hp div) loop-opt)\n" ++ "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n" ++ "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" ++ "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n" ++ "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n" ++ "      (ret bx by)))\n" ++ "  (func use_rmv_nt ((a f64) (b f64)) -> (f64)\n" ++ Lo ++ "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_nt) a b) (attr mv-exact t))\n" ++ "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n").

%% Blocks `c<k>`..`c<n>` of the chain fixture, each passing its parameter to the next and the last returning it.
% -spec xa_air_ipa_ret_st_chain_blks(integer(), integer(), any()) -> any().
xa_air_ipa_ret_st_chain_blks(K, N, Acc) ->
    case (K > N) of
        true -> Acc;
        false ->
            Ks = al_str(K),
            Hdr = ("    (block c" ++ (Ks ++ (" ((p" ++ (Ks ++ " val))\n")))),
            Term = case (K =:= N) of
                true -> ("      (ret p" ++ (Ks ++ ")))\n"));
                false -> ("      (jump c" ++ (al_str(al_wrap((K + 1))) ++ (" p" ++ (Ks ++ "))\n"))))
            end,
            xa_air_ipa_ret_st_chain_blks(al_wrap((K + 1)), N, (Acc ++ (Hdr ++ Term)))
    end.

%% Self-test fixture: `f1_chain`, a chain of `n` single-predecessor blocks each forwarding one parameter, longer than
%% the step bound of `xa-air-sroa-resolve`, so folding them must flatten the substitution first.
% -spec xa_air_ipa_ret_st_chain_src(integer()) -> any().
xa_air_ipa_ret_st_chain_src(N) ->
    ("  (func f1_chain ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" ++ ("    (block entry ((x val))\n      (jump c1 x))\n" ++ xa_air_ipa_ret_st_chain_blks(1, N, ""))).

%% First block-reference target of the terminator of block `bname` in `fn`, or nil.
xa_air_ipa_ret_st_target(Fn, Bname) ->
    Blocks = xa_air_fn_blocks(Fn),
    Bi = maps:get(Bname, xa_air_sroa_blkidx(Blocks, 0, al_len(Blocks), #{}), nil),
    Ops = case (Bi =:= nil orelse Bi =:= []) of
        true -> nil;
        false -> xa_air_term_args(xa_air_blk_term(al_at(Blocks, Bi)))
    end,
    Ref = xa_air_ipa_ret_st_first_ref(Ops),
    case (Ref =:= nil orelse Ref =:= []) of
        true -> nil;
        false -> al_nth(1, Ref)
    end.

%% First block reference among the terminator operands `ops`, or nil.
xa_air_ipa_ret_st_first_ref(Ops) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false -> case (xa_air_v_op_tag(al_car(Ops)) =:= 'blk-ref') of
            true -> al_car(Ops);
            false -> xa_air_ipa_ret_st_first_ref(al_cdr(Ops))
        end
    end.

%% Operand returned by the last block of `fn`.
xa_air_ipa_ret_st_last_ret(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    al_car(xa_air_term_args(xa_air_blk_term(al_at(Blocks, al_wrap((al_len(Blocks) - 1)))))).

%% Second half of the return-slot self-test: a 75-block parameter chain folds to the entry parameter and verifies,
%% threading never passes a loop header or a `len-of` parameter fact naming a skipped value, and a clone that unboxes
%% declares the trap effect. Returns the failing check names consed onto `acc`.
xa_air_ipa_ret_selftest_b(Acc) ->
    Pr = xa_air_parse_str(("(air-module st_ipa_ret_b\n" ++ (xa_air_ipa_ret_st_src_c() ++ (xa_air_ipa_ret_st_chain_src(75) ++ ")\n")))),
    case al_truthy(xa_air_err_p(Pr)) of
        true -> al_cons(("ipa-ret-b-parse: " ++ al_str(al_cdr(Pr))), Acc);
        false ->
            M0 = al_cdr(Pr),
            Ch = xa_air_sroa_f1_fn(xa_air_opt_licm_st_find_fn(M0, "f1_chain")),
            Hd = xa_air_sroa_tt_clean(xa_air_opt_licm_st_find_fn(M0, "tt_hdr")),
            Lf = xa_air_sroa_tt_clean(xa_air_opt_licm_st_find_fn(M0, "tt_lenf")),
            F1 = xa_air_ipa_ret_sroa(xa_air_mod_funcs(M0), #{}),
            Nt = xa_air_ipa_ret_st_clone(F1, "rmv_nt"),
            V0 = xa_air_verify_mod(M0),
            V1 = xa_air_verify_mod(xa_air_ipa_ret_st_mod(M0, [xa_air_opt_licm_st_find_fn(M0, "tt_work"), Ch, Hd, Lf])),
            V2 = xa_air_verify_mod(xa_air_ipa_ret_st_mod(M0, F1)),
            xa_append_fast(
                xa_air_opt_licm_st_fails(
                    [
                        xa_air_opt_licm_st_check((not al_null(al_car(V0))), "ipa-ret-b-fixture-verify"),
                        xa_air_opt_licm_st_check(
                            (xa_air_ipa_ret_st_last_ret(Ch) =:= [var, "x"]),
                            "ipa-ret-f1-chain75-flattened"
                        ),
                        xa_air_opt_licm_st_check((not al_null(al_car(V1))), "ipa-ret-f1-thread-verify"),
                        xa_air_opt_licm_st_check(
                            (xa_air_ipa_ret_st_target(Hd, "bk") =:= "hd"),
                            "ipa-ret-thread-keeps-loop-header"
                        ),
                        xa_air_opt_licm_st_check(
                            (xa_air_ipa_ret_st_target(Lf, "pa") =:= "jn"),
                            "ipa-ret-thread-param-fact-use"
                        ),
                        xa_air_opt_licm_st_check(
                            ((not (Nt =:= nil orelse Nt =:= [])) andalso
                                (not ((xa_air_fn_effects(Nt) band xa_air_eff_bit("trap")) =:= 0))),
                            "ipa-ret-clone-trap-effect"
                        ),
                        xa_air_opt_licm_st_check((not al_null(al_car(V2))), "ipa-ret-b-out-verify")
                    ],
                    nil
                ),
                Acc
            )
    end.

%% Module `m0` with its functions replaced by `fs`.
xa_air_ipa_ret_st_mod(M0, Fs) ->
    xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), Fs, xa_air_mod_attrs(M0)).

%% First Pass B clone in `fns` whose `ipa-owner` is `owner`, or nil.
xa_air_ipa_ret_st_clone(Fns, Owner) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false -> case (xa_air_v_get_attr(xa_air_fn_attrs(al_car(Fns)), "ipa-owner") =:= al_cons(true, Owner)) of
            true -> al_car(Fns);
            false -> xa_air_ipa_ret_st_clone(al_cdr(Fns), Owner)
        end
    end.

%% Return types of the first function of `fns` whose `ipa-owner` attribute is `owner` (a Pass B clone), or nil.
xa_air_ipa_ret_st_rets(Fns, Owner) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false -> case (xa_air_v_get_attr(xa_air_fn_attrs(al_car(Fns)), "ipa-owner") =:= al_cons(true, Owner)) of
            true -> xa_air_fn_rets(al_car(Fns));
            false -> xa_air_ipa_ret_st_rets(al_cdr(Fns), Owner)
        end
    end.

%% Runs the return-slot self-test: Pass B over the fixtures (clone lane types, rewritten and kept call sites), SROA
%% after it (no allocation left in the readers), the threading pipeline on the merged dispatch, and the AIR verifier on
%% every result. Returns nil on success or a list of failing check names.
xa_air_ipa_ret_selftest() ->
    Pr = xa_air_parse_str(("(air-module st_ipa_ret\n" ++ (xa_air_ipa_ret_st_src_a() ++ xa_air_ipa_ret_st_src_b()))),
    case al_truthy(xa_air_err_p(Pr)) of
        true -> [("ipa-ret-parse: " ++ al_str(al_cdr(Pr)))];
        false ->
            M0 = al_cdr(Pr),
            F1 = xa_air_ipa_ret_sroa(xa_air_mod_funcs(M0), #{}),
            F2 = xa_air_sroa_st_map(F1, nil),
            Mb = xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), F1, xa_air_mod_attrs(M0)),
            M = xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), F2, xa_air_mod_attrs(M0)),
            Tj = xa_air_opt_h_fn_dk(xa_air_opt_licm_st_find_fn(M0, "tt_join"), #{}),
            Mt = xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), [Tj], xa_air_mod_attrs(M0)),
            V0 = xa_air_verify_mod(M0),
            V1 = xa_air_verify_mod(M),
            V2 = xa_air_verify_mod(Mt),
            xa_air_opt_licm_st_fails(
                [
                    xa_air_opt_licm_st_check((not al_null(al_car(V0))), "ipa-ret-fixture-verify"),
                    xa_air_opt_licm_st_check((not al_null(al_car(V1))), "ipa-ret-out-verify"),
                    xa_air_opt_licm_st_check(
                        (xa_air_ipa_ret_st_rets(F1, "rmv_loop") =:= ["f64", "f64"]),
                        "ipa-ret-mv-f64-lanes"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_ipa_ret_st_rets(F1, "rmv_fwd") =:= ["f64", "f64"]),
                        "ipa-ret-mv-forwarder"
                    ),
                    xa_air_opt_licm_st_check(
                        ((xa_air_sroa_st_n(M, "use_rmv", "call") =:= 1) andalso
                            (xa_air_sroa_st_n(M, "use_rmv", "h.f64.box") =:= 0)),
                        "ipa-ret-mv-caller-unboxed"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_ipa_ret_st_rets(F1, "rv2_loop") =:= ["f64", "f64"]),
                        "ipa-ret-raw-f64-lanes"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "use_rv2", "l.alloc") =:= 0),
                        "ipa-ret-raw-f64-zero-alloc"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_ipa_ret_st_rets(F1, "rres_loop") =:= ["val", "val", "f64"]),
                        "ipa-ret-mix-lanes"
                    ),
                    xa_air_opt_licm_st_check(
                        ((xa_air_sroa_st_n(Mb, "use_rres", "h.vec.new") =:= 2) andalso
                            (xa_air_sroa_st_n(Mb, "use_rres", "h.eq") =:= 1)),
                        "ipa-ret-mix-tag-dispatch"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "use_rres", "h.vec.new") =:= 0),
                        "ipa-ret-mix-record-gone"
                    ),
                    xa_air_opt_licm_st_check(
                        ((xa_air_sroa_st_n(Mb, "use_rres_esc", "h.vec.new") =:= 0) andalso
                            (xa_air_opt_licm_st_find_fn(Mb, "use_rres_esc") =:= xa_air_opt_licm_st_find_fn(M0, "use_rres_esc"))),
                        "ipa-ret-mix-escape-not-rewritten"
                    ),
                    xa_air_opt_licm_st_check((not al_null(al_car(V2))), "ipa-ret-thread-verify"),
                    xa_air_opt_licm_st_check(
                        ((xa_air_sroa_st_n(Mt, "tt_join", "h.f64.box") =:= 0) andalso
                            (xa_air_sroa_st_n(Mt, "tt_join", "h.vec.new") =:= 0)),
                        "ipa-ret-thread-box-gone"
                    )
                ],
                xa_air_ipa_ret_selftest_b(nil)
            )
    end.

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

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_eq(A, B) -> A =:= B.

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

