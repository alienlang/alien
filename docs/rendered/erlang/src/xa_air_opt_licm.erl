% [Alien pure view (erlang) | 91 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_licm_opstr/1, xa_air_opt_licm_str_in_p/2, xa_air_opt_licm_pure_ops/0, xa_air_opt_licm_pvec_kind_p/1, xa_air_opt_licm_sandbox_tc_p/2, xa_air_opt_licm_vec_len_args_p/2, xa_air_opt_licm_op_class/1, xa_air_opt_licm_free_op_p/1, xa_air_opt_licm_var_p/1, xa_air_opt_licm_no_vars_p/1, xa_air_opt_licm_width_mask/1, xa_air_opt_licm_nonzero_imm_p/2, xa_air_opt_licm_tag_p/2, xa_air_opt_licm_facts_of/2, xa_air_opt_licm_type_of/2, xa_air_opt_licm_facts_sub_p/2, xa_air_opt_licm_nonptr_facts_p/1, xa_air_opt_licm_fresh/5, xa_air_opt_licm_fresh_blk/3, xa_air_opt_licm_nonptr_def_p/2, xa_air_opt_licm_any_le_p/2, xa_air_opt_licm_has_retreat_p/4, xa_air_opt_licm_be_succs/4, xa_air_opt_licm_backedges/5, xa_air_opt_licm_headers/3, xa_air_opt_licm_push_preds/3, xa_air_opt_licm_body_wl/4, xa_air_opt_licm_body_order/3, xa_air_opt_licm_outside_preds/3, xa_air_opt_licm_sum_op/2, xa_air_opt_licm_sum_insts/4, xa_air_opt_licm_summary/4, xa_air_opt_licm_refs_to/3, xa_air_opt_licm_edge_args/4, xa_air_opt_licm_all_pass_p/3, xa_air_opt_licm_all_same_p/3, xa_air_opt_licm_inv_params/7, xa_air_opt_licm_mk_cx/8, xa_air_opt_licm_param_has_p/2, xa_air_opt_licm_site/3, xa_air_opt_licm_dblk/2, xa_air_opt_licm_outside_p/2, xa_air_opt_licm_nonptr_vn_p/2, xa_air_opt_licm_map_opnd/3, xa_air_opt_licm_map_args/4, xa_air_opt_licm_facts_ok_p/3, xa_air_opt_licm_stable_p/3, xa_air_opt_licm_all_stable_p/3, xa_air_opt_licm_class_ok_p/5, xa_air_opt_licm_cand/4, xa_air_opt_licm_cand_op/7, xa_air_opt_licm_prefix_safe_p/1, xa_air_opt_licm_sel_insts/7, xa_air_opt_licm_sel_blks/6, xa_air_opt_licm_add_uses/2, xa_air_opt_licm_add_fact_uses/2, xa_air_opt_licm_keep/3, xa_air_opt_licm_dst_set/2, xa_air_opt_licm_drop_insts/6, xa_air_opt_licm_drop_blks/3, xa_air_opt_licm_move_defs/3, xa_air_opt_licm_vec_append/5, xa_air_opt_licm_loop_info/9, xa_air_opt_licm_pre_jump_p/2, xa_air_opt_licm_one/9, xa_air_opt_licm_loops/9, xa_air_opt_licm_bm_init/4, xa_air_opt_licm_blks_from_bm/5, xa_air_opt_licm_rename_params/5, xa_air_opt_licm_param_vars/2, xa_air_opt_licm_entry_pre/4, xa_air_opt_licm_vec_to_list/3, xa_air_opt_licm_run/4, xa_air_opt_licm_fn/1, xa_air_opt_licm_iota/3, xa_air_opt_licm_mod/1, xa_air_opt_licm_fns/2, xa_air_opt_licm_st_check/2, xa_air_opt_licm_st_fails/2, xa_air_opt_licm_st_find_fn_loop/2, xa_air_opt_licm_st_find_fn/2, xa_air_opt_licm_st_insts_def_p/4, xa_air_opt_licm_st_def_loop/4, xa_air_opt_licm_st_def_blk/2, xa_air_opt_licm_st_pos_src/0, xa_air_opt_licm_st_neg_src/0, xa_air_opt_licm_st_r2_src/0, xa_air_opt_licm_st_mod/0, xa_air_opt_licm_st_at_p/4, xa_air_opt_licm_st_r2_checks/1, xa_air_opt_licm_selftest/0]).

%% Normalizes an AIR opcode (string or symbol) to its string spelling.
xa_air_opt_licm_opstr(Op) ->
    case is_list(Op) of
        true -> Op;
        false -> al_str(Op)
    end.

%% Linear string membership over a short constant list.
xa_air_opt_licm_str_in_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_opt_licm_str_in_p(S, al_cdr(Xs))
        end
    end.

%% Total, effect-free, non-trapping opcodes whose speculative execution in a preheader is always safe.
xa_air_opt_licm_pure_ops() ->
    [
        "l.add",
        "l.sub",
        "l.mul",
        "l.and",
        "l.or",
        "l.xor",
        "l.shl",
        "l.shr",
        "l.sar",
        "l.neg",
        "l.not",
        "l.mulh",
        "l.umulh",
        "l.select",
        "l.zext",
        "l.sext",
        "l.trunc",
        "l.val.bits",
        "l.fix.word",
        "l.fadd",
        "l.fsub",
        "l.fmul",
        "l.fdiv",
        "l.fsqrt",
        "l.fma",
        "l.fmin",
        "l.fmax",
        "l.cvt.i64.f64",
        "l.cvt.f64.i64",
        "l.cvt.f32.f64",
        "l.cvt.f64.f32",
        "l.bitcast",
        "l.popcnt",
        "l.clz",
        "l.ctz",
        "l.bswap",
        "l.rotr32",
        "l.ptr.add",
        "l.sym.addr",
        "h.const"
    ].

%% True when an AIR fact list proves a packed typed vector kind (whose +8 length word is immutable forever).
xa_air_opt_licm_pvec_kind_p(Facts) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Facts)) andalso
            (al_car(al_car(Facts)) =:= "kind") andalso
            al_pairp(al_cdr(al_car(Facts)))) of
            true -> K = al_nth(1, al_car(Facts)),
            case ((K =:= "i64-vec") orelse
                (K =:= "f64-vec") orelse
                (K =:= "i32-vec") orelse
                (K =:= "f32-vec") orelse
                (K =:= "u8-vec")) of
                true -> true;
                false -> xa_air_opt_licm_pvec_kind_p(al_cdr(Facts))
            end;
            false -> xa_air_opt_licm_pvec_kind_p(al_cdr(Facts))
        end
    end.

%% True when `l.tc.load` reads the immutable process-wide `sandbox` slot.
xa_air_opt_licm_sandbox_tc_p(Op, Args) ->
    ((Op =:= "l.tc.load") andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        (al_car(al_nth(1, Args)) =:= 'imm-sym') andalso
        (al_str(al_nth(1, al_nth(1, Args))) =:= "sandbox")).

%% True when `l.load` reads offset 3 (+8 untagged length word) of a `val` with proven packed-vector kind.
xa_air_opt_licm_vec_len_args_p(Args, Valtbl) ->
    case (is_list(Args) andalso Args =/= []) of
        true ->
            case al_pairp(al_cdr(Args)) of
                true ->
                    case al_pairp(al_cdr(al_cdr(Args))) of
                        true ->
                            case (al_car(al_nth(0, Args)) =:= 'imm-type') of
                                true ->
                                    case (al_str(al_nth(1, al_nth(0, Args))) =:= "i64") of
                                        true ->
                                            case al_truthy(xa_air_opt_licm_var_p(al_nth(1, Args))) of
                                                true ->
                                                    case (al_car(al_nth(2, Args)) =:= 'imm-i') of
                                                        true ->
                                                            case (al_nth(1, al_nth(2, Args)) =:= 3) of
                                                                true ->
                                                                    xa_air_opt_licm_pvec_kind_p(xa_air_opt_licm_facts_of(al_nth(1, al_nth(1, Args)), Valtbl));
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
    end.

%% Classifies an opcode as 'pure, 'div (traps only on a zero divisor), 'load (may fault), 'tc-load or nil.
xa_air_opt_licm_op_class(Op) ->
    case al_truthy(xa_air_opt_licm_str_in_p(Op, xa_air_opt_licm_pure_ops())) of
        true -> pure;
        false -> case ((Op =:= "l.sdiv") orelse (Op =:= "l.udiv") orelse (Op =:= "l.srem") orelse (Op =:= "l.urem")) of
            true -> 'div';
            false -> case ((Op =:= "l.load") orelse (Op =:= "l.load.imm")) of
                true -> load;
                false -> case (Op =:= "l.tc.load") of
                    true -> 'tc-load';
                    false -> nil
                end
            end
        end
    end.

%% Free re-tags that cost no machine work; like constants they move only to feed another hoisted instruction.
xa_air_opt_licm_free_op_p(Op) ->
    ((Op =:= "h.const") orelse (Op =:= "l.val.bits") orelse (Op =:= "l.fix.word")).

%% True when an operand is an SSA variable reference.
xa_air_opt_licm_var_p(Opnd) ->
    ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= var)).

%% True when an operand list holds no SSA variable reference (an all-immediate constant computation).
xa_air_opt_licm_no_vars_p(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_opt_licm_var_p(al_car(Args))) of
            true -> nil;
            false -> xa_air_opt_licm_no_vars_p(al_cdr(Args))
        end
    end.

%% Bit mask of an integer type narrower than 64 bits, 0 for `i64` (full width) and -1 for any other type.
xa_air_opt_licm_width_mask(Dty) ->
    case (Dty =:= "i8") of
        true -> 255;
        false -> case (Dty =:= "i16") of
            true -> 65535;
            false -> case (Dty =:= "i32") of
                true -> 4294967295;
                false -> case (Dty =:= "i64") of
                    true -> 0;
                    false -> -1
                end
            end
        end
    end.

%% True when the divisor operand of a `dty` division is an integer immediate that stays non-zero after truncation
%% to the `dty` width (so `(i 256)` divides an `i8` by zero and is rejected). Non-integer types, float immediates
%% and narrow-type immediates outside +-2^32 are conservatively rejected.
xa_air_opt_licm_nonzero_imm_p(Opnd, Dty) ->
    Mask = xa_air_opt_licm_width_mask(Dty),
    N = case ((is_list(Opnd) andalso Opnd =/= []) andalso
        (al_car(Opnd) =:= 'imm-i') andalso
        al_pairp(al_cdr(Opnd))) of
        true -> al_nth(1, Opnd);
        false -> nil
    end,
    case ((not is_number(N)) orelse is_float(N) orelse (Mask =:= -1)) of
        true -> nil;
        false -> case (Mask =:= 0) of
            true -> (not (N == 0));
            false -> case ((N < -4294967296) orelse (N > 4294967296)) of
                true -> nil;
                false -> (not ((N band Mask) =:= 0))
            end
        end
    end.

%% True when an item list (attributes, facts) contains a bare or keyed entry named `key`.
xa_air_opt_licm_tag_p(Items, Key) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> nil;
        false -> case (al_str(case al_pairp(al_car(Items)) of
            true -> al_car(al_car(Items));
            false -> al_car(Items)
        end) =:= Key) of
            true -> true;
            false -> xa_air_opt_licm_tag_p(al_cdr(Items), Key)
        end
    end.

%% Fact list of an SSA value from the value table, or nil.
xa_air_opt_licm_facts_of(Vn, Valtbl) ->
    E = case (Valtbl =:= nil orelse Valtbl =:= []) of
        true -> nil;
        false -> maps:get(Vn, Valtbl, nil)
    end,
    case (is_list(E) andalso E =/= []) of
        true -> al_nth(2, E);
        false -> nil
    end.

%% Type of an SSA value from the value table, or nil.
xa_air_opt_licm_type_of(Vn, Valtbl) ->
    E = case (Valtbl =:= nil orelse Valtbl =:= []) of
        true -> nil;
        false -> maps:get(Vn, Valtbl, nil)
    end,
    case (is_list(E) andalso E =/= []) of
        true -> al_nth(1, E);
        false -> nil
    end.

%% True when every fact of `need` also appears in `have` (structural equality).
xa_air_opt_licm_facts_sub_p(Need, Have) ->
    case (Need =:= nil orelse Need =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_opt_list_has_eq_p(Have, al_car(Need))) of
            true -> xa_air_opt_licm_facts_sub_p(al_cdr(Need), Have);
            false -> nil
        end
    end.

%% True when a fact list proves its value a non-pointer word (fixnum, or tag 0 / tag 7 immediate).
xa_air_opt_licm_nonptr_facts_p(Facts) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> case (al_car(Facts) =:= "fix") of
            true -> true;
            false -> case (al_car(Facts) =:= ["tag", 0]) of
                true -> true;
                false -> case (al_car(Facts) =:= ["tag", 7]) of
                    true -> true;
                    false -> xa_air_opt_licm_nonptr_facts_p(al_cdr(Facts))
                end
            end
        end
    end.

%% Fresh name `base` + `sfx` + n (n >= 0) not present in valtbl or the `taken` map.
% -spec xa_air_opt_licm_fresh(any(), any(), integer(), any(), any()) -> any().
xa_air_opt_licm_fresh(Base, Sfx, N, Valtbl, Taken) ->
    Cand = (Base ++ (Sfx ++ al_str(N))),
    case (maps:is_key(Cand, Valtbl) orelse maps:is_key(Cand, Taken)) of
        true -> xa_air_opt_licm_fresh(Base, Sfx, al_wrap((N + 1)), Valtbl, Taken);
        false -> Cand
    end.

%% Fresh block name `pfx` + n not present in the block-name index.
% -spec xa_air_opt_licm_fresh_blk(any(), integer(), any()) -> any().
xa_air_opt_licm_fresh_blk(Pfx, N, Blkidx) ->
    Cand = (Pfx ++ al_str(N)),
    case maps:is_key(Cand, Blkidx) of
        true -> xa_air_opt_licm_fresh_blk(Pfx, al_wrap((N + 1)), Blkidx);
        false -> Cand
    end.

%% True when an instruction defines a word that is never a heap pointer: `l.fix.word`, or `h.const` of an integer
%% or nil immediate.
xa_air_opt_licm_nonptr_def_p(Op, Args) ->
    case (Op =:= "l.fix.word") of
        true -> true;
        false -> case (Op =:= "h.const") of
            true -> A = case (is_list(Args) andalso Args =/= []) of
                true -> al_car(Args);
                false -> nil
            end,
            ((is_list(A) andalso A =/= []) andalso
                ((al_car(A) =:= 'imm-i') orelse (al_car(A) =:= 'imm-nil')));
            false -> nil
        end
    end.

%% True when some id in a successor list is at or before block `b` (every CFG cycle has such an edge).
% -spec xa_air_opt_licm_any_le_p(any(), integer()) -> any().
xa_air_opt_licm_any_le_p(Ss, B) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> nil;
        false -> case (al_car(Ss) =< B) of
            true -> true;
            false -> xa_air_opt_licm_any_le_p(al_cdr(Ss), B)
        end
    end.

%% Cheap necessary condition for a natural loop: some terminator edge retreats in block order.
% -spec xa_air_opt_licm_has_retreat_p(any(), integer(), integer(), any()) -> any().
xa_air_opt_licm_has_retreat_p(Blocks, B, Nb, Blkidx) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_licm_any_le_p(xa_air_opt_blk_succs_opt(al_at(Blocks, B), Blkidx, nil), B)) of
            true -> true;
            false -> xa_air_opt_licm_has_retreat_p(Blocks, al_wrap((B + 1)), Nb, Blkidx)
        end
    end.

%% Adds the backedges `b -> s` (s dominates b) of one block to the header -> latches map.
xa_air_opt_licm_be_succs(Ss, B, Idom, Hm) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Hm;
        false -> case al_truthy(xa_air_v_dom_p(al_car(Ss), B, Idom)) of
            true -> H = al_car(Ss),
            xa_air_opt_licm_be_succs(al_cdr(Ss), B, Idom, al_put(Hm, H, al_cons(B, maps:get(H, Hm, nil))));
            false -> xa_air_opt_licm_be_succs(al_cdr(Ss), B, Idom, Hm)
        end
    end.

%% Collects the header -> latches map over all reachable blocks in RPO.
xa_air_opt_licm_backedges(Rpo, Blocks, Blkidx, Idom, Hm) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Hm;
        false ->
            B = al_car(Rpo),
            xa_air_opt_licm_backedges(
                al_cdr(Rpo),
                Blocks,
                Blkidx,
                Idom,
                xa_air_opt_licm_be_succs(xa_air_opt_blk_succs_opt(al_at(Blocks, B), Blkidx, nil), B, Idom, Hm)
            )
    end.

%% Loop headers in reverse RPO, so inner loops are processed before the loops that contain them.
xa_air_opt_licm_headers(Rpo, Hm, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Acc;
        false -> case maps:is_key(al_car(Rpo), Hm) of
            true -> xa_air_opt_licm_headers(al_cdr(Rpo), Hm, al_cons(al_car(Rpo), Acc));
            false -> xa_air_opt_licm_headers(al_cdr(Rpo), Hm, Acc)
        end
    end.

%% Pushes the reachable predecessors of a block onto a worklist.
xa_air_opt_licm_push_preds(Ps, Rn, Wl) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Wl;
        false -> case maps:is_key(al_car(Ps), Rn) of
            true -> xa_air_opt_licm_push_preds(al_cdr(Ps), Rn, al_cons(al_car(Ps), Wl));
            false -> xa_air_opt_licm_push_preds(al_cdr(Ps), Rn, Wl)
        end
    end.

%% Grows a loop body backwards from its latches, stopping at blocks already in the body (the header first).
xa_air_opt_licm_body_wl(Wl, Body, PredsM, Rn) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Body;
        false -> case maps:is_key(al_car(Wl), Body) of
            true -> xa_air_opt_licm_body_wl(al_cdr(Wl), Body, PredsM, Rn);
            false -> B = al_car(Wl),
            xa_air_opt_licm_body_wl(
                xa_air_opt_licm_push_preds(maps:get(B, PredsM, nil), Rn, al_cdr(Wl)),
                al_put(Body, B, true),
                PredsM,
                Rn
            )
        end
    end.

%% Body blocks in RPO order.
xa_air_opt_licm_body_order(Rpo, Body, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(al_car(Rpo), Body) of
            true -> xa_air_opt_licm_body_order(al_cdr(Rpo), Body, al_cons(al_car(Rpo), Acc));
            false -> xa_air_opt_licm_body_order(al_cdr(Rpo), Body, Acc)
        end
    end.

%% Predecessors of the header that lie outside the loop body (reachable or not).
xa_air_opt_licm_outside_preds(Ps, Body, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> case maps:is_key(al_car(Ps), Body) of
            true -> xa_air_opt_licm_outside_preds(al_cdr(Ps), Body, Acc);
            false -> xa_air_opt_licm_outside_preds(al_cdr(Ps), Body, al_cons(al_car(Ps), Acc))
        end
    end.

%% Folds one opcode into a loop summary `(sp mem bar)`: safepoint/alloc, memory write/call/volatile, region barrier.
xa_air_opt_licm_sum_op(Op, Sum) ->
    Info = xa_air_op_info(Op),
    case (Info =:= nil orelse Info =:= []) of
        true -> [al_nth(0, Sum), al_nth(1, Sum), true];
        false ->
            Eff = al_nth(4, Info),
            Fl = al_nth(5, Info),
            Sp = ((not ((Fl band 1) =:= 0)) orelse (not ((Eff band 28) =:= 0))),
            Mem = ((not ((Eff band 130) =:= 0)) orelse (not ((Fl band 514) =:= 0))),
            Bar = (not ((Fl band 480) =:= 0)),
            [
                case Sp of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(0, Sum) end,
                case Mem of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> al_nth(1, Sum) end,
                case Bar of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> al_nth(2, Sum) end
            ]
    end.

%% Folds every instruction of one block into a loop summary.
% -spec xa_air_opt_licm_sum_insts(any(), integer(), integer(), any()) -> any().
xa_air_opt_licm_sum_insts(Insts, I, N, Sum) ->
    case (I >= N) of
        true -> Sum;
        false ->
            xa_air_opt_licm_sum_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_opt_licm_sum_op(xa_air_opt_licm_opstr(xa_air_inst_op(al_at(Insts, I))), Sum)
            )
    end.

%% Summary `(sp mem bar)` of all loop body blocks; a terminator with effects counts as a barrier.
xa_air_opt_licm_summary(Bids, Bm, Blocks, Sum) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> Sum;
        false ->
            B = al_car(Bids),
            Insts = maps:get(B, Bm, nil),
            Term = xa_air_blk_term(al_at(Blocks, B)),
            Tinfo = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_op_info(xa_air_opt_licm_opstr(xa_air_term_op(Term)))
            end,
            Tbar = ((Tinfo =:= nil orelse Tinfo =:= []) orelse (not (al_nth(4, Tinfo) =:= 0))),
            S1 = xa_air_opt_licm_sum_insts(Insts, 0, al_len(Insts), Sum),
            xa_air_opt_licm_summary(
                al_cdr(Bids),
                Bm,
                Blocks,
                case al_truthy(Tbar) of
                    true -> [al_nth(0, S1), al_nth(1, S1), true];
                    false -> S1
                end
            )
    end.

%% Edge-argument lists of every `blk-ref` / `sw-arm` operand of a terminator that targets block `hname`.
xa_air_opt_licm_refs_to(Args, Hname, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false ->
            A = al_car(Args),
            R = case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= 'blk-ref')) of
                true -> A;
                false -> case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= 'sw-arm')) of
                    true -> al_nth(2, A);
                    false -> nil
                end
            end,
            case ((is_list(R) andalso R =/= []) andalso
                (al_car(R) =:= 'blk-ref') andalso
                (al_nth(1, R) =:= Hname)) of
                true -> xa_air_opt_licm_refs_to(al_cdr(Args), Hname, al_cons(al_nth(2, R), Acc));
                false -> xa_air_opt_licm_refs_to(al_cdr(Args), Hname, Acc)
            end
    end.

%% Edge-argument lists of every edge from the blocks `bids` into the header `hname`.
xa_air_opt_licm_edge_args(Bids, Blocks, Hname, Acc) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> Acc;
        false ->
            Term = xa_air_blk_term(al_at(Blocks, al_car(Bids))),
            xa_air_opt_licm_edge_args(
                al_cdr(Bids),
                Blocks,
                Hname,
                case (Term =:= nil orelse Term =:= []) of
                    true -> Acc;
                    false -> xa_air_opt_licm_refs_to(xa_air_term_args(Term), Hname, Acc)
                end
            )
    end.

%% True when argument `k` of every edge-argument list is exactly the variable `pname`.
% -spec xa_air_opt_licm_all_pass_p(any(), integer(), any()) -> any().
xa_air_opt_licm_all_pass_p(ArgLists, K, Pname) ->
    case (ArgLists =:= nil orelse ArgLists =:= []) of
        true -> true;
        false -> case (al_nth(K, al_car(ArgLists)) =:= [var, Pname]) of
            true -> xa_air_opt_licm_all_pass_p(al_cdr(ArgLists), K, Pname);
            false -> nil
        end
    end.

%% True when argument `k` of every edge-argument list equals the operand `x`.
% -spec xa_air_opt_licm_all_same_p(any(), integer(), any()) -> any().
xa_air_opt_licm_all_same_p(ArgLists, K, X) ->
    case (ArgLists =:= nil orelse ArgLists =:= []) of
        true -> true;
        false -> case (al_nth(K, al_car(ArgLists)) =:= X) of
            true -> xa_air_opt_licm_all_same_p(al_cdr(ArgLists), K, X);
            false -> nil
        end
    end.

%% Maps each header parameter that every latch passes back unchanged to its preheader value: the variable on every
%% preheader edge (same type, facts covering the parameter's facts), or the parameter itself for a new entry preheader.
% -spec xa_air_opt_licm_inv_params(any(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_licm_inv_params(Params, K, LatchArgs, PreArgs, EntryP, Valtbl, Ps) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Ps;
        false ->
            P = al_car(Params),
            Pn = al_nth(0, P),
            Pass = xa_air_opt_licm_all_pass_p(LatchArgs, K, Pn),
            X = case (not al_truthy(Pass)) of
                true -> nil;
                false -> case al_truthy(EntryP) of
                    true -> [var, Pn];
                    false -> case (PreArgs =:= nil orelse PreArgs =:= []) of
                        true -> nil;
                        false -> al_nth(K, al_car(PreArgs))
                    end
                end
            end,
            Ok = case (not (X =:= nil orelse X =:= [])) of
                true ->
                    case EntryP of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(xa_air_opt_licm_var_p(X)) of
                                true ->
                                    case al_truthy(xa_air_opt_licm_all_same_p(PreArgs, K, X)) of
                                        true ->
                                            case (xa_air_opt_licm_type_of(al_nth(1, X), Valtbl) =:= al_nth(1, P)) of
                                                true ->
                                                    xa_air_opt_licm_facts_sub_p(al_nth(2, P), xa_air_opt_licm_facts_of(al_nth(1, X), Valtbl));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end;
                false -> nil
            end,
            xa_air_opt_licm_inv_params(
                al_cdr(Params),
                al_wrap((K + 1)),
                LatchArgs,
                PreArgs,
                EntryP,
                Valtbl,
                case al_truthy(Ok) of
                    true -> al_put(Ps, Pn, X);
                    false -> Ps
                end
            )
    end.

%% Loop context: (vec body hoist-overrides param-subst valtbl blocks sp mem jump-p).
xa_air_opt_licm_mk_cx(Body, Ovr, Ps, Valtbl, Blocks, Sp, Mem, JumpP) ->
    al_vec([Body, Ovr, Ps, Valtbl, Blocks, Sp, Mem, JumpP]).

%% True when a block parameter list declares `vn`.
xa_air_opt_licm_param_has_p(Params, Vn) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Params)) =:= Vn) of
            true -> true;
            false -> xa_air_opt_licm_param_has_p(al_cdr(Params), Vn)
        end
    end.

%% Validated definition site `(blk inst-or-nil)` of `vn`: the value-table coordinates, accepted only when the
%% parameter list or instruction found there in the original blocks really defines `vn`; nil otherwise.
xa_air_opt_licm_site(Vn, Valtbl, Blocks) ->
    E = case (Valtbl =:= nil orelse Valtbl =:= []) of
        true -> nil;
        false -> maps:get(Vn, Valtbl, nil)
    end,
    case (not ((is_list(E) andalso E =/= []) andalso
        is_number(al_nth(3, E)) andalso
        is_number(al_nth(4, E)) andalso
        (al_nth(3, E) >= 0) andalso
        (al_nth(3, E) < al_len(Blocks)))) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, al_nth(3, E)),
            I = al_nth(4, E),
            case (I < 0) of
                true -> case al_truthy(xa_air_opt_licm_param_has_p(xa_air_blk_params(Blk), Vn)) of
                    true -> [al_nth(3, E), nil];
                    false -> nil
                end;
                false -> case (I >= al_len(xa_air_blk_insts(Blk))) of
                    true -> nil;
                    false -> Ins = al_at(xa_air_blk_insts(Blk), I),
                    case al_truthy(xa_air_opt_licm_param_has_p(xa_air_inst_dsts(Ins), Vn)) of
                        true -> [al_nth(3, E), Ins];
                        false -> nil
                    end
                end
            end
    end.

%% Defining block of `vn`: the preheader it was hoisted into, else its validated site, else nil (loop variant).
xa_air_opt_licm_dblk(Vn, Cx) ->
    case maps:is_key(Vn, al_at(Cx, 1)) of
        true -> maps:get(Vn, al_at(Cx, 1), nil);
        false ->
            Site = xa_air_opt_licm_site(Vn, al_at(Cx, 3), al_at(Cx, 4)),
            case (Site =:= nil orelse Site =:= []) of
                true -> nil;
                false -> al_nth(0, Site)
            end
    end.

%% True when `vn` is defined outside the loop body.
xa_air_opt_licm_outside_p(Vn, Cx) ->
    Db = xa_air_opt_licm_dblk(Vn, Cx),
    (is_number(Db) andalso (not maps:is_key(Db, al_at(Cx, 0)))).

%% True when the instruction defining `vn` yields a non-pointer word (see xa-air-opt-licm-nonptr-def-p).
xa_air_opt_licm_nonptr_vn_p(Vn, Cx) ->
    Site = xa_air_opt_licm_site(Vn, al_at(Cx, 3), al_at(Cx, 4)),
    Ins = case (Site =:= nil orelse Site =:= []) of
        true -> nil;
        false -> al_nth(1, Site)
    end,
    case (not (Ins =:= nil orelse Ins =:= [])) of
        true ->
            xa_air_opt_licm_nonptr_def_p(xa_air_opt_licm_opstr(xa_air_inst_op(Ins)), xa_air_inst_args(Ins));
        false -> nil
    end.

%% Rewrites one operand through the invariant-parameter map, or returns 'no when it is not loop invariant.
xa_air_opt_licm_map_opnd(A, Cx, Sel) ->
    case (not al_truthy(xa_air_opt_licm_var_p(A))) of
        true -> A;
        false ->
            Vn = al_nth(1, A),
            Ps = al_at(Cx, 2),
            case maps:is_key(Vn, Ps) of
                true -> maps:get(Vn, Ps, nil);
                false -> case maps:is_key(Vn, Sel) of
                    true -> A;
                    false -> case al_truthy(xa_air_opt_licm_outside_p(Vn, Cx)) of
                        true -> A;
                        false -> no
                    end
                end
            end
    end.

%% Rewrites an operand list for the preheader, or returns 'no when any operand varies inside the loop.
xa_air_opt_licm_map_args(Args, Cx, Sel, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = xa_air_opt_licm_map_opnd(al_car(Args), Cx, Sel),
            case (M =:= no) of
                true -> no;
                false -> xa_air_opt_licm_map_args(al_cdr(Args), Cx, Sel, al_cons(M, Acc))
            end
    end.

%% True when every `len-of` fact names a value available in the preheader.
xa_air_opt_licm_facts_ok_p(Facts, Cx, Sel) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Facts)) andalso (al_car(al_car(Facts)) =:= "len-of")) of
            true -> Vn = al_nth(1, al_car(Facts)),
            case (maps:is_key(Vn, Sel) orelse
                (al_truthy(xa_air_opt_licm_outside_p(Vn, Cx)) andalso (not maps:is_key(Vn, al_at(Cx, 2))))) of
                true -> xa_air_opt_licm_facts_ok_p(al_cdr(Facts), Cx, Sel);
                false -> nil
            end;
            false -> xa_air_opt_licm_facts_ok_p(al_cdr(Facts), Cx, Sel)
        end
    end.

%% True when an operand of type `val` is a proven non-pointer, so its raw bits survive a moving GC.
xa_air_opt_licm_stable_p(Orig, Mapped, Cx) ->
    Valtbl = al_at(Cx, 3),
    case (not al_truthy(xa_air_opt_licm_var_p(Mapped))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (xa_air_opt_licm_type_of(al_nth(1, Mapped), Valtbl) =:= "val")) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_air_opt_licm_nonptr_vn_p(al_nth(1, Mapped), Cx) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_air_opt_licm_nonptr_vn_p(al_nth(1, Orig), Cx) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(al_nth(1, Orig), Valtbl)) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(al_nth(1, Mapped), Valtbl))
                                    end
                            end
                    end
            end
    end.

%% True when every original/mapped operand pair is GC-stable (see xa-air-opt-licm-stable-p).
xa_air_opt_licm_all_stable_p(Origs, Mapped, Cx) ->
    case (Origs =:= nil orelse Origs =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_opt_licm_stable_p(al_car(Origs), al_car(Mapped), Cx)) of
            true -> xa_air_opt_licm_all_stable_p(al_cdr(Origs), al_cdr(Mapped), Cx);
            false -> nil
        end
    end.

%% True when the opcode class and loop summary allow executing the instruction once in the preheader.
xa_air_opt_licm_class_ok_p(Cls, Args, Dty, Cx, PrefixOk) ->
    case (Cls =:= pure) of
        true -> true;
        false -> case (Cls =:= 'div') of
            true -> case (is_list(Args) andalso Args =/= []) of
                true ->
                    case al_pairp(al_cdr(Args)) of
                        true ->
                            xa_air_opt_licm_nonzero_imm_p(al_nth(1, Args), Dty);
                        false -> nil
                    end;
                false -> nil
            end;
            false -> case (Cls =:= load) of
                true -> case al_truthy(PrefixOk) of
                    true ->
                        case al_truthy(al_at(Cx, 7)) of
                            true ->
                                ((not al_truthy(al_at(Cx, 5))) andalso (not al_truthy(al_at(Cx, 6))));
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% The preheader copy of a loop-invariant instruction (operands rewritten through invariant parameters), or nil.
%% The cheap destination test runs before the opcode classification.
xa_air_opt_licm_cand(Ins, Cx, Sel, PrefixOk) ->
    Dsts = xa_air_inst_dsts(Ins),
    D0 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
        true -> al_car(Dsts);
        false -> nil
    end,
    Dty = case (is_list(D0) andalso D0 =/= []) of
        true -> al_nth(1, D0);
        false -> nil
    end,
    case ((not is_list(Dty)) orelse
        (Dty =:= "b1") orelse
        ((Dty =:= "ptr") andalso al_truthy(al_at(Cx, 5)))) of
        true -> nil;
        false ->
            xa_air_opt_licm_cand_op(
                Ins,
                Dsts,
                Dty,
                xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
                Cx,
                Sel,
                PrefixOk
            )
    end.

%% Second half of xa-air-opt-licm-cand for a single-result, non-`b1` instruction with opcode string `op`.
%% Also hoists `(l.tc.load i64 sandbox)` when the loop has no non-nogc calls (so sandbox mode cannot toggle),
%% and immutable packed-vector lengths `(l.load i64 v 3)` when `prefix-ok` and `v` has a proven packed-vector kind.
xa_air_opt_licm_cand_op(Ins, Dsts, Dty, Op, Cx, Sel, PrefixOk) ->
    Cls = xa_air_opt_licm_op_class(Op),
    Args = xa_air_inst_args(Ins),
    SbP = case (not al_truthy(al_at(Cx, 5))) of
        true ->
            case (Cls =:= 'tc-load') of true -> xa_air_opt_licm_sandbox_tc_p(Op, Args); false -> nil end;
        false -> nil
    end,
    VlP = case al_truthy(PrefixOk) of
        true ->
            case (Op =:= "l.load") of
                true ->
                    case (Dty =:= "i64") of
                        true ->
                            xa_air_opt_licm_vec_len_args_p(Args, al_at(Cx, 3));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case ((Cls =:= nil orelse Cls =:= []) orelse
        ((not al_truthy(SbP)) andalso
            (not al_truthy(VlP)) andalso
            (not al_truthy(xa_air_opt_licm_class_ok_p(Cls, Args, Dty, Cx, PrefixOk)))) orelse
        (not al_truthy(xa_air_opt_licm_facts_ok_p(xa_air_inst_facts(Ins), Cx, Sel)))) of
        true -> nil;
        false ->
            Nargs = xa_air_opt_licm_map_args(Args, Cx, Sel, nil),
            case (Nargs =:= no) of
                true -> nil;
                false -> case (al_truthy(VlP) andalso (not al_truthy(xa_air_opt_licm_vec_len_args_p(Nargs, al_at(Cx, 3))))) of
                    true -> nil;
                    false -> case ((not al_truthy(SbP)) andalso
                        (not al_truthy(VlP)) andalso
                        al_truthy(al_at(Cx, 5)) andalso
                        (not (Dty =:= "val")) andalso
                        (not al_truthy(xa_air_opt_licm_all_stable_p(Args, Nargs, Cx)))) of
                        true -> nil;
                        false -> xa_air_mk_inst(
                            Dsts,
                            xa_air_inst_op(Ins),
                            Nargs,
                            xa_air_inst_facts(Ins),
                            xa_air_inst_src(Ins),
                            xa_air_inst_attrs(Ins)
                        )
                    end
                end
            end
    end.

%% True when an instruction cannot fault or have effects, so a later header load may still be hoisted past it.
xa_air_opt_licm_prefix_safe_p(Ins) ->
    Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
    Info = xa_air_op_info(Op),
    ((not (Info =:= nil orelse Info =:= [])) andalso
        (al_nth(4, Info) =:= 0) andalso
        (not (xa_air_opt_licm_op_class(Op) =:= load))).

%% Walks one body block's instructions, collecting preheader copies of invariant instructions in order.
%% State `st` is (list sel-rev sel-set); `skip-p` marks a cold block (only constant computations considered).
% -spec xa_air_opt_licm_sel_insts(any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_licm_sel_insts(Insts, I, N, Cx, St, PrefixOk, SkipP) ->
    case (I >= N) of
        true -> St;
        false ->
            Ins = al_at(Insts, I),
            ConstP = xa_air_opt_licm_no_vars_p(xa_air_inst_args(Ins)),
            C = case (al_truthy(SkipP) andalso (not al_truthy(ConstP))) of
                true -> nil;
                false -> xa_air_opt_licm_cand(Ins, Cx, al_nth(1, St), PrefixOk)
            end,
            St1 = case (C =:= nil orelse C =:= []) of
                true -> St;
                false -> [al_cons(C, al_nth(0, St)), al_put(al_nth(1, St), al_nth(0, al_car(xa_air_inst_dsts(Ins))), true)]
            end,
            Pok = case al_truthy(PrefixOk) of
                true ->
                    case (not (C =:= nil orelse C =:= [])) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_opt_licm_prefix_safe_p(Ins)
                    end;
                false -> nil
            end,
            xa_air_opt_licm_sel_insts(Insts, al_wrap((I + 1)), N, Cx, St1, Pok, SkipP)
    end.

%% Walks the loop body in RPO; only the header starts with an open load prefix.
xa_air_opt_licm_sel_blks(Bids, Hdr, Bm, Blocks, Cx, St) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> St;
        false ->
            B = al_car(Bids),
            Insts = maps:get(B, Bm, nil),
            Cold = xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_at(Blocks, B)), "cold"),
            xa_air_opt_licm_sel_blks(
                al_cdr(Bids),
                Hdr,
                Bm,
                Blocks,
                Cx,
                xa_air_opt_licm_sel_insts(Insts, 0, al_len(Insts), Cx, St, (B =:= Hdr), Cold)
            )
    end.

%% Adds the variable operands of an instruction to a name set.
xa_air_opt_licm_add_uses(Args, Need) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Need;
        false -> case al_truthy(xa_air_opt_licm_var_p(al_car(Args))) of
            true -> xa_air_opt_licm_add_uses(al_cdr(Args), al_put(Need, al_nth(1, al_car(Args)), true));
            false -> xa_air_opt_licm_add_uses(al_cdr(Args), Need)
        end
    end.

%% Adds the variables named by `len-of` facts to a name set (a hoisted fact must keep its referent dominating it).
xa_air_opt_licm_add_fact_uses(Facts, Need) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> Need;
        false -> case (al_pairp(al_car(Facts)) andalso
            (al_car(al_car(Facts)) =:= "len-of") andalso
            al_pairp(al_cdr(al_car(Facts)))) of
            true -> xa_air_opt_licm_add_fact_uses(al_cdr(Facts), al_put(Need, al_nth(1, al_car(Facts)), true));
            false -> xa_air_opt_licm_add_fact_uses(al_cdr(Facts), Need)
        end
    end.

%% Cost filter over the selection in reverse order (users before defs): constants and free re-tags stay only when a
%% kept instruction uses them as an operand or `len-of` fact. Loads are never free, since dropping one would let a
%% later kept load move ahead of it. Returns the kept instructions in original order.
xa_air_opt_licm_keep(SelRev, Need, Acc) ->
    case (SelRev =:= nil orelse SelRev =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(SelRev),
            Args = xa_air_inst_args(Ins),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            Dn = al_nth(0, al_car(xa_air_inst_dsts(Ins))),
            Free = case (not (xa_air_opt_licm_op_class(Op) =:= load)) of
                true ->
                    case (not (xa_air_opt_licm_op_class(Op) =:= 'tc-load')) of
                        true ->
                            case xa_air_opt_licm_no_vars_p(Args) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_air_opt_licm_free_op_p(Op)
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case (al_truthy(Free) andalso (not maps:is_key(Dn, Need))) of
                true -> xa_air_opt_licm_keep(al_cdr(SelRev), Need, Acc);
                false ->
                    xa_air_opt_licm_keep(
                        al_cdr(SelRev),
                        xa_air_opt_licm_add_fact_uses(xa_air_inst_facts(Ins), xa_air_opt_licm_add_uses(Args, Need)),
                        al_cons(Ins, Acc)
                    )
            end
    end.

%% Name set of the destinations of a list of instructions.
xa_air_opt_licm_dst_set(Insts, M) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> M;
        false ->
            xa_air_opt_licm_dst_set(
                al_cdr(Insts),
                al_put(M, al_nth(0, al_car(xa_air_inst_dsts(al_car(Insts)))), true)
            )
    end.

%% Copies the instructions of a block whose single destination is not in the hoisted set.
% -spec xa_air_opt_licm_drop_insts(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_licm_drop_insts(Insts, I, N, Hs, Acc, Changed) ->
    case (I >= N) of
        true ->
            case al_truthy(Changed) of
                true -> xa_air_list_to_vec(lists:reverse(Acc));
                false -> Insts
            end;
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            Hit = ((is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                maps:is_key(al_nth(0, al_car(Dsts)), Hs)),
            xa_air_opt_licm_drop_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Hs,
                case al_truthy(Hit) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end,
                case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Hit end
            )
    end.

%% Removes hoisted instructions from every body block in the block -> instructions map.
xa_air_opt_licm_drop_blks(Bids, Bm, Hs) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> Bm;
        false ->
            Insts = maps:get(al_car(Bids), Bm, nil),
            xa_air_opt_licm_drop_blks(
                al_cdr(Bids),
                al_put(Bm, al_car(Bids), xa_air_opt_licm_drop_insts(Insts, 0, al_len(Insts), Hs, nil, nil)),
                Hs
            )
    end.

%% Points the def-block entries of hoisted destinations at the preheader.
xa_air_opt_licm_move_defs(Kept, Pre, Dm) ->
    case (Kept =:= nil orelse Kept =:= []) of
        true -> Dm;
        false ->
            xa_air_opt_licm_move_defs(
                al_cdr(Kept),
                Pre,
                al_put(Dm, al_nth(0, al_car(xa_air_inst_dsts(al_car(Kept)))), Pre)
            )
    end.

%% Appends a list to the elements of a vector, returning a new vector.
% -spec xa_air_opt_licm_vec_append(any(), integer(), integer(), any(), any()) -> any().
xa_air_opt_licm_vec_append(V, I, N, Tail, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(xa_rev_prepend(Acc, Tail));
        false -> xa_air_opt_licm_vec_append(V, al_wrap((I + 1)), N, Tail, al_cons(al_at(V, I), Acc))
    end.

%% Loop analysis for header `h`: `(bids pre ps sp mem bar)` with pre = preheader id, 'entry or nil (not transformable).
xa_air_opt_licm_loop_info(H, Hm, PredsM, Rn, Rpo, Bm, Blocks, Blkidx, Valtbl) ->
    Body = xa_air_opt_licm_body_wl(maps:get(H, Hm, nil), al_put(#{}, H, true), PredsM, Rn),
    Bids = xa_air_opt_licm_body_order(Rpo, Body, nil),
    Outs = xa_air_opt_licm_outside_preds(maps:get(H, PredsM, nil), Body, nil),
    EntryP = (H =:= 0),
    Pre = case al_truthy(EntryP) of
        true -> case (Outs =:= nil orelse Outs =:= []) of
            true -> entry;
            false -> nil
        end;
        false -> case ((is_list(Outs) andalso Outs =/= []) andalso al_null(al_cdr(Outs))) of
            true -> al_car(Outs);
            false -> nil
        end
    end,
    Sum = xa_air_opt_licm_summary(Bids, Bm, Blocks, [nil, nil, nil]),
    Hblk = al_at(Blocks, H),
    Hname = xa_air_blk_name(Hblk),
    LatchArgs = xa_air_opt_licm_edge_args(maps:get(H, Hm, nil), Blocks, Hname, nil),
    PreArgs = case is_number(Pre) of
        true -> xa_air_opt_licm_edge_args([Pre], Blocks, Hname, nil);
        false -> nil
    end,
    Ps = case ((Pre =:= nil orelse Pre =:= []) orelse al_truthy(al_nth(2, Sum))) of
        true -> #{};
        false -> xa_air_opt_licm_inv_params(xa_air_blk_params(Hblk), 0, LatchArgs, PreArgs, EntryP, Valtbl, #{})
    end,
    [
        Body,
        Bids,
        case al_truthy(al_nth(2, Sum)) of
            true -> nil;
            false -> Pre
        end,
        Ps,
        al_nth(0, Sum),
        al_nth(1, Sum)
    ].

%% True when the preheader's terminator is an unconditional `jump` (so its only successor is the header).
xa_air_opt_licm_pre_jump_p(Pre, Blocks) ->
    case (Pre =:= entry) of
        true -> true;
        false -> Term = xa_air_blk_term(al_at(Blocks, Pre)),
        ((not (Term =:= nil orelse Term =:= [])) andalso
            (xa_air_opt_licm_opstr(xa_air_term_op(Term)) =:= "jump"))
    end.

%% Processes one loop. State `gs` is (vec bm overrides entry-hoisted count); returns the updated state.
xa_air_opt_licm_one(H, Hm, PredsM, Rn, Rpo, Blocks, Blkidx, Valtbl, Gs) ->
    Bm = al_at(Gs, 0),
    Dm = al_at(Gs, 1),
    Li = xa_air_opt_licm_loop_info(H, Hm, PredsM, Rn, Rpo, Bm, Blocks, Blkidx, Valtbl),
    Pre = al_nth(2, Li),
    case (Pre =:= nil orelse Pre =:= []) of
        true -> Gs;
        false ->
            Cx = xa_air_opt_licm_mk_cx(
                al_nth(0, Li),
                Dm,
                al_nth(3, Li),
                Valtbl,
                Blocks,
                al_nth(4, Li),
                al_nth(5, Li),
                xa_air_opt_licm_pre_jump_p(Pre, Blocks)
            ),
            St = xa_air_opt_licm_sel_blks(al_nth(1, Li), H, Bm, Blocks, Cx, [nil, #{}]),
            Kept = xa_air_opt_licm_keep(al_nth(0, St), #{}, nil),
            case (Kept =:= nil orelse Kept =:= []) of
                true -> Gs;
                false ->
                    Hs = xa_air_opt_licm_dst_set(Kept, #{}),
                    Bm1 = xa_air_opt_licm_drop_blks(al_nth(1, Li), Bm, Hs),
                    Cnt = al_wrap((al_at(Gs, 3) + xa_list_len(Kept))),
                    case (Pre =:= entry) of
                        true -> al_vec([Bm1, Dm, Kept, Cnt]);
                        false ->
                            Pv = maps:get(Pre, Bm1, nil),
                            al_vec([
                                al_put(Bm1, Pre, xa_air_opt_licm_vec_append(Pv, 0, al_len(Pv), Kept, nil)),
                                xa_air_opt_licm_move_defs(Kept, Pre, Dm),
                                al_at(Gs, 2),
                                Cnt
                            ])
                    end
            end
    end.

%% Runs xa-air-opt-licm-one over the headers (inner loops first, the entry loop last).
xa_air_opt_licm_loops(Hdrs, Hm, PredsM, Rn, Rpo, Blocks, Blkidx, Valtbl, Gs) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> Gs;
        false ->
            xa_air_opt_licm_loops(
                al_cdr(Hdrs),
                Hm,
                PredsM,
                Rn,
                Rpo,
                Blocks,
                Blkidx,
                Valtbl,
                xa_air_opt_licm_one(al_car(Hdrs), Hm, PredsM, Rn, Rpo, Blocks, Blkidx, Valtbl, Gs)
            )
    end.

%% Initial block -> instructions map.
% -spec xa_air_opt_licm_bm_init(any(), integer(), integer(), any()) -> any().
xa_air_opt_licm_bm_init(Blocks, B, Nb, Bm) ->
    case (B >= Nb) of
        true -> Bm;
        false ->
            xa_air_opt_licm_bm_init(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_put(Bm, B, xa_air_blk_insts(al_at(Blocks, B)))
            )
    end.

%% Rebuilds the block vector from the instruction map (blocks whose instructions did not change are reused).
% -spec xa_air_opt_licm_blks_from_bm(any(), integer(), integer(), any(), any()) -> any().
xa_air_opt_licm_blks_from_bm(Blocks, B, Nb, Bm, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, B),
            Insts = maps:get(B, Bm, nil),
            Nblk = case (Insts =:= xa_air_blk_insts(Blk)) of
                true -> Blk;
                false ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        Insts,
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    )
            end,
            xa_air_opt_licm_blks_from_bm(Blocks, al_wrap((B + 1)), Nb, Bm, al_cons(Nblk, Acc))
    end.

%% Renames the old entry parameters to fresh names: returns `(new-params subst taken)`.
xa_air_opt_licm_rename_params(Params, Valtbl, Taken, Subst, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [lists:reverse(Acc), Subst, Taken];
        false ->
            P = al_car(Params),
            Pn = al_nth(0, P),
            Nn = xa_air_opt_licm_fresh(Pn, "_lh", 0, Valtbl, Taken),
            xa_air_opt_licm_rename_params(
                al_cdr(Params),
                Valtbl,
                al_put(Taken, Nn, true),
                al_put(Subst, Pn, [var, Nn]),
                al_cons(al_cons(Nn, al_cdr(P)), Acc)
            )
    end.

%% Variable operands passing each entry parameter unchanged (the new preheader's jump arguments).
xa_air_opt_licm_param_vars(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_opt_licm_param_vars(al_cdr(Params), al_cons([var, al_nth(0, al_car(Params))], Acc))
    end.

%% Creates the entry preheader holding `kept`: the new block 0 takes the function parameters and jumps to the old
%% entry, whose parameters (and every use of them) are renamed. Returns the new block list.
xa_air_opt_licm_entry_pre(Blks, Kept, Blkidx, Valtbl) ->
    Old = al_car(Blks),
    Params = xa_air_blk_params(Old),
    Rn = xa_air_opt_licm_rename_params(Params, Valtbl, #{}, #{}, nil),
    Renamed = xa_air_mk_blk(
        xa_air_blk_id(Old),
        xa_air_blk_name(Old),
        al_nth(0, Rn),
        xa_air_blk_insts(Old),
        xa_air_blk_term(Old),
        xa_air_blk_attrs(Old)
    ),
    Bv = xa_air_list_to_vec(al_cons(Renamed, al_cdr(Blks))),
    Sv = xa_air_opt_apply_subst_blks(Bv, 0, al_len(Bv), al_nth(1, Rn), nil),
    Pname = xa_air_opt_licm_fresh_blk("licm_pre", 0, Blkidx),
    Pterm = xa_air_mk_term(
        "jump",
        [['blk-ref', xa_air_blk_name(Old), xa_air_opt_licm_param_vars(Params, nil)]],
        nil,
        nil
    ),
    Pblk = xa_air_mk_blk(-1, Pname, Params, xa_air_list_to_vec(Kept), Pterm, nil),
    al_cons(Pblk, xa_air_opt_licm_vec_to_list(Sv, al_wrap((al_len(Sv) - 1)), nil)).

%% Converts a vector to a list.
% -spec xa_air_opt_licm_vec_to_list(any(), integer(), any()) -> any().
xa_air_opt_licm_vec_to_list(V, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xa_air_opt_licm_vec_to_list(V, al_wrap((I - 1)), al_cons(al_at(V, I), Acc))
    end.

%% Full analysis and rewrite of a multi-block function known to contain a retreating edge.
xa_air_opt_licm_run(Fn, Blocks, Blkidx, Valtbl) ->
    Nb = al_len(Blocks),
    Pri = xa_air_opt_blks_pri(Blocks, Blkidx),
    PredsM = al_nth(0, Pri),
    Rpo = al_nth(1, Pri),
    Idom = al_nth(2, Pri),
    Hm = xa_air_opt_licm_backedges(Rpo, Blocks, Blkidx, Idom, #{}),
    case (al_len(Hm) =:= 0) of
        true -> Fn;
        false ->
            Rn = xa_air_opt_build_rpo_num(Rpo, 0, #{}),
            Gs = xa_air_opt_licm_loops(
                xa_air_opt_licm_headers(Rpo, Hm, nil),
                Hm,
                PredsM,
                Rn,
                Rpo,
                Blocks,
                Blkidx,
                Valtbl,
                al_vec([xa_air_opt_licm_bm_init(Blocks, 0, Nb, #{}), #{}, nil, 0])
            ),
            case (al_at(Gs, 3) =:= 0) of
                true -> Fn;
                false ->
                    Blks = xa_air_opt_licm_blks_from_bm(Blocks, 0, Nb, al_at(Gs, 0), nil),
                    Blks2 = case al_null(al_at(Gs, 2)) of
                        true -> Blks;
                        false -> xa_air_opt_licm_entry_pre(Blks, al_at(Gs, 2), Blkidx, Valtbl)
                    end,
                    xa_air_opt_rebuild_fn(Fn, xa_air_list_to_vec(Blks2))
            end
    end.

%% Public AIR-L LICM entry point: hoists loop-invariant, speculation-safe instructions into loop preheaders.
%% Returns the input function unchanged when nothing moves; skips handler and `h.case` functions entirely.
xa_air_opt_licm_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    Blkidx = xa_air_fn_blkidx(Fn),
    case (Nb =< 1) of
        true -> Fn;
        false -> case (Blkidx =:= nil orelse Blkidx =:= []) of
            true -> Fn;
            false -> case (not al_truthy(xa_air_opt_licm_has_retreat_p(Blocks, 0, Nb, Blkidx))) of
                true -> Fn;
                false -> case al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) of
                    true -> Fn;
                    false -> case al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, Nb, nil), Blocks)) of
                        true -> Fn;
                        false -> xa_air_opt_licm_run(Fn, Blocks, Blkidx, xa_air_fn_valtbl(Fn))
                    end
                end
            end
        end
    end.

%% Block id list `[i, n)` in descending construction order (reversed back to ascending).
% -spec xa_air_opt_licm_iota(integer(), integer(), any()) -> any().
xa_air_opt_licm_iota(I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_air_opt_licm_iota(al_wrap((I + 1)), N, al_cons(I, Acc))
    end.

%% Applies xa-air-opt-licm-fn to every function of an AIR-L module record (verification is the caller's job).
xa_air_opt_licm_mod(Lmod) ->
    xa_air_mk_mod(
        xa_air_mod_name(Lmod),
        xa_air_mod_data(Lmod),
        xa_air_opt_licm_fns(xa_air_mod_funcs(Lmod), nil),
        xa_air_mod_attrs(Lmod)
    ).

%% Tail-recursive function-list loop backing xa-air-opt-licm-mod.
xa_air_opt_licm_fns(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_opt_licm_fns(al_cdr(Fns), al_cons(xa_air_opt_licm_fn(al_car(Fns)), Acc))
    end.

%% Self-test assertion: nil on pass, the check name on failure.
xa_air_opt_licm_st_check(Ok, Name) ->
    case al_truthy(Ok) of
        true -> nil;
        false -> Name
    end.

%% Failing check names of a self-test result list, in order.
xa_air_opt_licm_st_fails(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_car(Xs)) of
            true -> xa_air_opt_licm_st_fails(al_cdr(Xs), Acc);
            false -> xa_air_opt_licm_st_fails(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Function record named `fname` in a module's function list, or nil.
xa_air_opt_licm_st_find_fn_loop(Fns, Fname) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false -> case (xa_air_fn_name(al_car(Fns)) =:= Fname) of
            true -> al_car(Fns);
            false -> xa_air_opt_licm_st_find_fn_loop(al_cdr(Fns), Fname)
        end
    end.

%% Function record named `fname` in an AIR module, or nil.
xa_air_opt_licm_st_find_fn(Mod, Fname) ->
    xa_air_opt_licm_st_find_fn_loop(xa_air_mod_funcs(Mod), Fname).

%% True when an instruction vector defines `dn`.
% -spec xa_air_opt_licm_st_insts_def_p(any(), integer(), integer(), any()) -> any().
xa_air_opt_licm_st_insts_def_p(Insts, I, N, Dn) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_licm_param_has_p(xa_air_inst_dsts(al_at(Insts, I)), Dn)) of
            true -> true;
            false -> xa_air_opt_licm_st_insts_def_p(Insts, al_wrap((I + 1)), N, Dn)
        end
    end.

%% Name of the block defining SSA value `dn` (parameter or instruction) among blocks `b..nb-1`, or nil.
% -spec xa_air_opt_licm_st_def_loop(any(), integer(), integer(), any()) -> any().
xa_air_opt_licm_st_def_loop(Blocks, B, Nb, Dn) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            case (al_truthy(xa_air_opt_licm_param_has_p(xa_air_blk_params(Blk), Dn)) orelse
                al_truthy(xa_air_opt_licm_st_insts_def_p(Insts, 0, al_len(Insts), Dn))) of
                true -> xa_air_blk_name(Blk);
                false -> xa_air_opt_licm_st_def_loop(Blocks, al_wrap((B + 1)), Nb, Dn)
            end
    end.

%% Name of the block defining SSA value `dn` in a function, or nil.
xa_air_opt_licm_st_def_blk(Fn, Dn) ->
    Blocks = xa_air_fn_blocks(Fn),
    xa_air_opt_licm_st_def_loop(Blocks, 0, al_len(Blocks), Dn).

%% Positive fixtures: simple, entry-header, nested, constant-divisor, header-load and fixnum-bits hoisting.
xa_air_opt_licm_st_pos_src() ->
    ("  (func licm_simple ((n i64) (k i64)) -> (i64)\n" ++ "    (attrs (effects trap div))\n" ++ "    (block entry ((n i64) (k i64))\n" ++ "      (= (k3 i64) (l.mul k (i 3)))\n" ++ "      (jump (hdr (i 0) (i 0))))\n" ++ "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" ++ "      (= (kk i64) (l.mul k (i 7)))\n" ++ "      (= (c b1) (l.lt i n))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (t1 i64) (l.add kk k3))\n" ++ "      (= (q5 i64) (l.sdiv t1 (i 5)))\n" ++ "      (= (t2 i64) (l.add acc q5))\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (hdr i2 t2)))\n" ++ "    (block done ()\n" ++ "      (ret acc)))\n" ++ "  (func licm_entry ((i i64) (n i64) (a i64) (acc i64)) -> (i64)\n" ++ "    (attrs (effects div))\n" ++ "    (block entry ((i i64) (n i64) (a i64) (acc i64)) (attrs loop-header)\n" ++ "      (= (c b1) (l.lt i n))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (a2 i64) (l.mul a a))\n" ++ "      (= (a3 i64) (l.add a2 (i 5)))\n" ++ "      (= (s i64) (l.add acc a3))\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (entry i2 n a s)))\n" ++ "    (block done ()\n" ++ "      (ret acc)))\n" ++ "  (func licm_nested ((n i64) (m i64) (k i64)) -> (i64)\n" ++ "    (attrs (effects div))\n" ++ "    (block entry ((n i64) (m i64) (k i64))\n" ++ "      (jump (oh (i 0) (i 0))))\n" ++ "    (block oh ((i i64) (acc i64)) (attrs loop-header)\n" ++ "      (= (c b1) (l.lt i n))\n" ++ "      (br c opre done))\n" ++ "    (block opre ()\n" ++ "      (jump (ih (i 0) acc)))\n" ++ "    (block ih ((j i64) (acc2 i64)) (attrs loop-header)\n" ++ "      (= (c2 b1) (l.lt j m))\n" ++ "      (br c2 ibody olatch))\n" ++ "    (block ibody ()\n" ++ "      (= (kk i64) (l.mul k (i 9)))\n" ++ "      (= (ik i64) (l.mul i kk))\n" ++ "      (= (s i64) (l.add acc2 ik))\n" ++ "      (= (j2 i64) (l.add j (i 1)))\n" ++ "      (jump (ih j2 s)))\n" ++ "    (block olatch ()\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (oh i2 acc2)))\n" ++ "    (block done ()\n" ++ "      (ret acc)))\n" ++ "  (func licm_load ((p ptr) (n i64)) -> (i64)\n" ++ "    (attrs (effects read div))\n" ++ "    (block entry ((p ptr) (n i64))\n" ++ "      (jump (hdr (i 0) (i 0))))\n" ++ "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" ++ "      (= (ln i64) (l.load (type i64) p (i 8)))\n" ++ "      (= (q ptr) (l.ptr.add p (i 16)))\n" ++ "      (= (c b1) (l.lt i ln))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (w i64) (l.load (type i64) q (i 0)))\n" ++ "      (= (s i64) (l.add acc w))\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (hdr i2 s)))\n" ++ "    (block done ()\n" ++ "      (ret acc)))\n").

%% Negative fixtures: guarded/zero division, loads across a store or call, missing preheader, GC-moved pointer bits.
xa_air_opt_licm_st_neg_src() ->
    ("  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps))\n" ++ "    (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n" ++ "  (func licm_div ((n i64) (d i64)) -> (i64)\n" ++ "    (attrs (effects trap div))\n" ++ "    (block entry ((n i64) (d i64))\n" ++ "      (jump (hdr (i 0) (i 0))))\n" ++ "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" ++ "      (= (c b1) (l.lt i n))\n" ++ "      (br c chk done))\n" ++ "    (block chk ()\n" ++ "      (= (nz b1) (l.ne d (i 0)))\n" ++ "      (br nz dv skip))\n" ++ "    (block dv ()\n" ++ "      (= (qd i64) (l.sdiv n d))\n" ++ "      (= (q0 i64) (l.sdiv n (i 0)))\n" ++ "      (= (s i64) (l.add qd q0))\n" ++ "      (jump (lt s)))\n" ++ "    (block skip ()\n" ++ "      (jump (lt acc)))\n" ++ "    (block lt ((a2 i64))\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (hdr i2 a2)))\n" ++ "    (block done ()\n" ++ "      (ret acc)))\n" ++ "  (func licm_store ((p ptr) (n i64)) -> (i64)\n" ++ "    (attrs (effects read write div))\n" ++ "    (block entry ((p ptr) (n i64))\n" ++ "      (jump (hdr (i 0))))\n" ++ "    (block hdr ((i i64)) (attrs loop-header)\n" ++ "      (= (ln i64) (l.load (type i64) p (i 8)))\n" ++ "      (= (c b1) (l.lt i ln))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (l.store (type i64) p (i 8) i)\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (hdr i2)))\n" ++ "    (block done ()\n" ++ "      (ret i)))\n" ++ "  (func licm_call ((x val) (fx val (fix)) (n i64)) -> (i64)\n" ++ "    (attrs (effects read alloc move hp trap div))\n" ++ "    (block entry ((x val) (fx val (fix)) (n i64))\n" ++ "      (jump (hdr (i 0) (i 0))))\n" ++ "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" ++ "      (= (ln i64) (l.load (type i64) x (i 7)))\n" ++ "      (= (c b1) (l.lt i n))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (xb i64) (l.val.bits x))\n" ++ "      (= (xm i64) (l.and xb (i 4095)))\n" ++ "      (= (fb i64) (l.val.bits fx))\n" ++ "      (= (fm i64) (l.sar fb (i 3)))\n" ++ "      (= (r val) (call helper x))\n" ++ "      (= (s1 i64) (l.add acc xm))\n" ++ "      (= (s2 i64) (l.add s1 fm))\n" ++ "      (= (s i64) (l.add s2 ln))\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (hdr i2 s)))\n" ++ "    (block done ()\n" ++ "      (ret acc)))\n" ++ "  (func licm_nopre ((n i64) (k i64) (f b1)) -> (i64)\n" ++ "    (attrs (effects div))\n" ++ "    (block entry ((n i64) (k i64) (f b1))\n" ++ "      (br f a b))\n" ++ "    (block a ()\n" ++ "      (jump (hdr (i 0))))\n" ++ "    (block b ()\n" ++ "      (jump (hdr (i 1))))\n" ++ "    (block hdr ((i i64)) (attrs loop-header)\n" ++ "      (= (kk i64) (l.mul k (i 7)))\n" ++ "      (= (i2 i64) (l.add i kk))\n" ++ "      (= (c b1) (l.lt i2 n))\n" ++ "      (br c (hdr i2) done))\n" ++ "    (block done ()\n" ++ "      (ret i)))\n").

%% Round-2 regression fixtures: narrow divisors that truncate to zero, a hoisted `len-of` fact whose referent is a
%% free re-tag, and an all-immediate header load ahead of a variable header load.
xa_air_opt_licm_st_r2_src() ->
    ("  (func licm_divw ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64)) -> (i64)\n" ++ "    (attrs (effects trap div))\n" ++ "    (block entry ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64))\n" ++ "      (jump (hdr (i 0))))\n" ++ "    (block hdr ((i i64)) (attrs loop-header)\n" ++ "      (= (c b1) (l.lt i n))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (q8 i8) (l.sdiv x8 (i 256)))\n" ++ "      (= (q16 i16) (l.udiv x16 (i 65536)))\n" ++ "      (= (q32 i32) (l.srem x32 (i 4294967296)))\n" ++ "      (= (q8n i8) (l.urem x8 (i -256)))\n" ++ "      (= (q8ok i8) (l.sdiv x8 (i 3)))\n" ++ "      (= (q64ok i64) (l.sdiv x64 (i 4294967296)))\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (hdr i2)))\n" ++ "    (block done ()\n" ++ "      (ret i)))\n" ++ "  (func licm_lenof ((x val) (k i64) (n i64)) -> (i64)\n" ++ "    (attrs (effects div))\n" ++ "    (block entry ((x val) (k i64) (n i64))\n" ++ "      (jump (hdr (i 0))))\n" ++ "    (block hdr ((i i64)) (attrs loop-header)\n" ++ "      (= (c b1) (l.lt i n))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (xb i64) (l.val.bits x))\n" ++ "      (= (y i64) (l.and k (i 7)) (facts (len-of xb)))\n" ++ "      (= (i2 i64) (l.add i y))\n" ++ "      (jump (hdr i2)))\n" ++ "    (block done ()\n" ++ "      (ret i)))\n" ++ "  (func licm_ldimm ((p ptr) (n i64)) -> (i64)\n" ++ "    (attrs (effects read div))\n" ++ "    (block entry ((p ptr) (n i64))\n" ++ "      (jump (hdr (i 0))))\n" ++ "    (block hdr ((i i64)) (attrs loop-header)\n" ++ "      (= (g i64) (l.load (type i64) (data licm_d) (i 0)))\n" ++ "      (= (ln i64) (l.load (type i64) p (i 8)))\n" ++ "      (= (c b1) (l.lt i ln))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (i2 i64) (l.add i (i 1)))\n" ++ "      (jump (hdr i2)))\n" ++ "    (block done ()\n" ++ "      (ret i)))\n").

%% Parses, hoists and verifies the privileged fixture module, returning `(fn-or-nil verify-ok)` lookups by name.
xa_air_opt_licm_st_mod() ->
    Src = ("(air-module licm_st (attrs privileged) (data licm_d string \"abcdefgh\")\n" ++ (xa_air_opt_licm_st_pos_src() ++ (xa_air_opt_licm_st_neg_src() ++ (xa_air_opt_licm_st_r2_src() ++ ")\n")))),
    Pr = xa_air_parse_str(Src),
    case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false ->
            M = xa_air_opt_licm_mod(al_cdr(Pr)),
            V0 = xa_air_verify_mod_opts(al_cdr(Pr), true),
            V1 = xa_air_verify_mod_opts(M, true),
            [M, (not al_null(al_car(V0))), (not al_null(al_car(V1)))]
    end.

%% True when SSA value `dn` of function `fname` is defined in a block named `bname` (nil `bname`: any block 0).
xa_air_opt_licm_st_at_p(M, Fname, Dn, Bname) ->
    Fn = xa_air_opt_licm_st_find_fn(M, Fname),
    ((not (Fn =:= nil orelse Fn =:= [])) andalso
        (xa_air_opt_licm_st_def_blk(Fn, Dn) =:= case (Bname =:= nil orelse Bname =:= []) of
            true -> xa_air_blk_name(al_at(xa_air_fn_blocks(Fn), 0));
            false -> Bname
        end)).

%% Round-2 checks over the transformed module `m`: truncated-zero divisors stay, non-zero ones move, a `len-of`
%% referent moves with its user, and an immediate header load stays ordered before the variable load it precedes.
xa_air_opt_licm_st_r2_checks(M) ->
    [
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_divw", "q8", "body"), "licm-div-i8-256"),
        xa_air_opt_licm_st_check(
            xa_air_opt_licm_st_at_p(M, "licm_divw", "q16", "body"),
            "licm-div-i16-65536"
        ),
        xa_air_opt_licm_st_check(
            xa_air_opt_licm_st_at_p(M, "licm_divw", "q32", "body"),
            "licm-div-i32-2^32"
        ),
        xa_air_opt_licm_st_check(
            xa_air_opt_licm_st_at_p(M, "licm_divw", "q8n", "body"),
            "licm-div-i8-neg256"
        ),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_divw", "q8ok", "entry"), "licm-div-i8-3"),
        xa_air_opt_licm_st_check(
            xa_air_opt_licm_st_at_p(M, "licm_divw", "q64ok", "entry"),
            "licm-div-i64-2^32"
        ),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_lenof", "y", "entry"), "licm-lenof-user"),
        xa_air_opt_licm_st_check(
            xa_air_opt_licm_st_at_p(M, "licm_lenof", "xb", "entry"),
            "licm-lenof-referent"
        ),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_ldimm", "g", "entry"), "licm-ldimm-kept"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_ldimm", "ln", "entry"), "licm-ldimm-next")
    ].

%% Runs the LICM self-test: positive hoists land in the expected preheaders, every negative stays put, and the
%% transformed module passes the privileged AIR verifier. Returns nil on success or a list of failing check names.
xa_air_opt_licm_selftest() ->
    R = xa_air_opt_licm_st_mod(),
    case (R =:= nil orelse R =:= []) of
        true -> ["licm-parse"];
        false ->
            M = al_nth(0, R),
            EntryFn = xa_air_opt_licm_st_find_fn(M, "licm_entry"),
            Checks = [
                xa_air_opt_licm_st_check(al_nth(1, R), "licm-fixture-verify"),
                xa_air_opt_licm_st_check(al_nth(2, R), "licm-out-verify"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_simple", "kk", "entry"), "licm-simple-kk"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_simple", "t1", "entry"), "licm-simple-t1"),
                xa_air_opt_licm_st_check(
                    xa_air_opt_licm_st_at_p(M, "licm_simple", "q5", "entry"),
                    "licm-simple-div5"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_licm_st_at_p(M, "licm_simple", "c", "hdr"),
                    "licm-simple-b1-stays"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_licm_st_at_p(M, "licm_simple", "i2", "body"),
                    "licm-simple-iv-stays"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_entry", "a3", nil), "licm-entry-a3"),
                xa_air_opt_licm_st_check(
                    ((not (EntryFn =:= nil orelse EntryFn =:= [])) andalso
                        (not (xa_air_blk_name(al_at(xa_air_fn_blocks(EntryFn), 0)) =:= "entry"))),
                    "licm-entry-preheader"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_licm_st_at_p(M, "licm_nested", "kk", "entry"),
                    "licm-nested-outer"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_licm_st_at_p(M, "licm_nested", "ik", "opre"),
                    "licm-nested-inner"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_load", "ln", "entry"), "licm-load-hdr"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_load", "q", "entry"), "licm-ptr-add"),
                xa_air_opt_licm_st_check(
                    xa_air_opt_licm_st_at_p(M, "licm_load", "w", "body"),
                    "licm-load-body-stays"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_div", "qd", "dv"), "licm-div-guarded"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_div", "q0", "dv"), "licm-div-zero"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_store", "ln", "hdr"), "licm-load-store"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_call", "ln", "hdr"), "licm-load-call"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_call", "xm", "body"), "licm-gc-ptr-bits"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_call", "fm", "entry"), "licm-gc-fix-bits"),
                xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(M, "licm_nopre", "kk", "hdr"), "licm-no-preheader")
            ],
            xa_air_opt_licm_st_fails((Checks ++ xa_air_opt_licm_st_r2_checks(M)), nil)
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

