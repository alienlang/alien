% [Alien pure view (erlang) | 150 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_l_op_tag0_p/2, xa_air_opt_u64_pow2_exp_loop/3, xa_air_opt_u64_pow2_exp/1, xa_air_opt_ceil_log2_pair/3, xa_air_opt_u64_wrap/1, xa_air_opt_i64_wrap/1, xa_air_opt_fresh_var/3, xa_air_opt_val_kind/2, xa_air_opt_match_eq7_var/2, xa_air_opt_l_op_const_i64/2, xa_air_opt_l_eval_bin/3, xa_air_opt_l_eval_cmp/3, xa_air_opt_l_same_cmp_truth/1, xa_air_opt_l_b1_fold_inst/4, xa_air_opt_l_val_has_fix_p/3, xa_air_opt_l_bin_op_p/1, xa_air_opt_l_cmp_op_p/1, xa_air_opt_l_cmp_result_p/2, xa_air_opt_l_unmask_shift_count/3, xa_air_opt_remove_nearby_block/4, xa_air_opt_loop_layout_body/4, xa_air_opt_loop_layout/5, xa_air_opt_l_fact_fit61_p/1, xa_air_opt_l_facts_fit61_p/1, xa_air_opt_l_op_fit61_p/3, xa_air_opt_l_sr_kills_mem_p/1, xa_air_opt_l_match_tag_valbits/2, xa_air_opt_l_match_add_imm/6, xa_air_opt_l_match_f64_load/4, xa_air_opt_l_update_fstore/3, xa_air_opt_l_copy_to_op/9, xa_air_opt_l_emit_udivrem_sr/10, xa_air_opt_sdiv_magic_loop/4, xa_air_opt_sdiv_magic/1, xa_air_opt_trunc_sdiv/2, xa_air_opt_trunc_srem/2, xa_air_opt_l_emit_sdivrem_sr/10, xa_air_opt_l_match_zext_b1/6, xa_air_opt_l_sr_acc/6, xa_air_opt_l_sr_insts/15, xa_air_opt_l_sr_term/3, xa_air_opt_l_sr_rpo_loop/14, xa_air_opt_l_sr_with_rpo_opt/4, xa_air_opt_l_sr_with_rpo/3, xa_air_opt_l_sr_core/3, xa_air_opt_l_sr/1, xa_air_opt_l_const_alloc_size/1, xa_air_opt_l_coalesce_barrier_p/1, xa_air_opt_l_strip_batch_attrs/1, xa_air_opt_l_clear_batch_inst/1, xa_air_opt_l_mark_batch_insts/5, xa_air_opt_l_flush_batch/4, xa_air_opt_l_flush_members/2, xa_air_opt_l_scan_coalesce/7, xa_air_opt_l_coalesce_blk/1, xa_air_opt_l_coalesce_blks/5, xa_air_opt_l_coalesce/1, xa_air_opt_l_passthru_target/1, xa_air_opt_l_cbr_candidate/1, xa_air_opt_l_cbr_single_uses_p/2, xa_air_opt_l_build_pt_cbr_maps/6, xa_air_opt_l_pt_cbr_scan/7, xa_air_opt_l_cbr_want_names/3, xa_air_opt_l_cbr_single_slots_p/3, xa_air_opt_l_cbr_collect/4, xa_air_opt_l_pt_cbr_maps/2, xa_air_opt_l_scan_pred_selects/6, xa_air_opt_l_resolve_blkref/4, xa_air_opt_l_thread_op/2, xa_air_opt_l_thread_ops/4, xa_air_opt_l_thread_br_arm/5, xa_air_opt_l_thread_cbr_term/4, xa_air_opt_l_thread_term/4, xa_air_opt_l_thread_insts/6, xa_air_opt_l_thread_blks_opt/8, xa_air_opt_l_thread_blks/7, xa_air_opt_l_jump_thread_core_opt/2, xa_air_opt_l_jump_thread_core/1, xa_air_opt_l_jump_thread/1, xa_air_opt_l_cfg_dce/1, xa_air_opt_l_sbpos_rt_gated_p/1, xa_air_opt_l_sbpos_rt_pure_p/1, xa_air_opt_l_sbpos_safe_op_p/1, xa_air_opt_l_sbpos_tc_sb_p/3, xa_air_opt_l_sbpos_var_imm/2, xa_air_opt_l_sbpos_gt0_var/2, xa_air_opt_l_sbpos_nth_var_name/2, xa_air_opt_l_sbpos_maybe_put/2, xa_air_opt_l_sbpos_rt_nz_args/4, xa_air_opt_l_sbpos_rt_fix_ret_p/1, xa_air_opt_l_sbpos_op_is_fix_p/3, xa_air_opt_l_sbpos_def_adds_fix_p/3, xa_air_opt_l_sbpos_init_fix_v_params/2, xa_air_opt_l_sbpos_prescan_rpo/9, xa_air_opt_l_sbpos_map_inter_loop/3, xa_air_opt_l_sbpos_sub_p/2, xa_air_opt_l_sbpos_map_inter/2, xa_air_opt_l_sbpos_map_eq_p/2, xa_air_opt_l_sbpos_bot/0, xa_air_opt_l_sbpos_meet/2, xa_air_opt_l_sbpos_state_eq_p/2, xa_air_opt_l_sbpos_xfer_insts/11, xa_air_opt_l_sbpos_del_params/2, xa_air_opt_l_sbpos_bind_params_loop/4, xa_air_opt_l_sbpos_with_edge_params/3, xa_air_opt_l_sbpos_clear_edge_params/2, xa_air_opt_l_sbpos_br_arm_state/6, xa_air_opt_l_sbpos_meet_sw_edges/7, xa_air_opt_l_sbpos_meet_pred_edges/7, xa_air_opt_l_sbpos_meet_preds/8, xa_air_opt_l_sbpos_bot_init/1, xa_air_opt_l_sbpos_fixpoint/10, xa_air_opt_l_sbpos_pos_proven_p/6, xa_air_opt_l_sbpos_rw_insts/13, xa_air_opt_l_sbpos_rw_rpo/6, xa_air_opt_l_build_blkidx/4, xa_air_opt_l_append_blks/5, xa_air_opt_l_sbpos_ops_use2_p/3, xa_air_opt_l_sbpos_ssa_clash_p/7, xa_air_opt_l_sbpos_used_other_p/6, xa_air_opt_l_sbpos_is_sbtrap_blk_p/2, xa_air_opt_l_sbpos_pred_sb_mix/8, xa_air_opt_l_sbpos_mk_pre_params/5, xa_air_opt_l_sbpos_redir_preds/8, xa_air_opt_l_sb_pos_core/5]).

%% Tag-0 & constant-i64 helpers
%% Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
xa_air_opt_l_op_tag0_p(Opnd, Tag0M) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-i') of
                true -> (al_mod(al_nth(1, Opnd), 8) == 0);
                false -> case (Tag =:= var) of
                    true -> maps:is_key(al_nth(1, Opnd), Tag0M);
                    false -> nil
                end
            end
    end.

%% Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
xa_air_opt_u64_pow2_exp_loop(N, P, K) ->
    case (K > 63) of
        true -> -1;
        false -> case (N == P) of
            true -> K;
            false -> case (N < P) of
                true -> -1;
                false -> xa_air_opt_u64_pow2_exp_loop(N, (P * 2), al_wrap((K + 1)))
            end
        end
    end.

%% Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
xa_air_opt_u64_pow2_exp(N) ->
    case ((not is_number(N)) orelse is_float(N) orelse (N < 2)) of
        true -> -1;
        false -> xa_air_opt_u64_pow2_exp_loop(N, 2, 1)
    end.

%% Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
xa_air_opt_ceil_log2_pair(D, P, K) ->
    case (D < P) of
        true -> al_cons(K, P);
        false -> xa_air_opt_ceil_log2_pair(D, (P * 2), al_wrap((K + 1)))
    end.

%% Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
xa_air_opt_u64_wrap(N) ->
    case (N < 0) of
        true -> (N + 18446744073709551616);
        false -> N
    end.

%% Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
xa_air_opt_i64_wrap(N) ->
    case (N >= 9223372036854775808) of
        true -> (N - 18446744073709551616);
        false -> N
    end.

%% Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
xa_air_opt_fresh_var(Pfx, Id, Valtbl) ->
    Cand = (Pfx ++ al_str(Id)),
    case ((not (Valtbl =:= nil orelse Valtbl =:= [])) andalso maps:is_key(Cand, Valtbl)) of
        true -> xa_air_opt_fresh_var(Pfx, al_wrap((Id + 1)), Valtbl);
        false -> al_cons(Cand, al_wrap((Id + 1)))
    end.

%% Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
xa_air_opt_val_kind(Opnd, DefM) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-nil') of
                true -> 'k-nil';
                false -> case ((Tag =:= 'imm-t') orelse
                    (Tag =:= 'imm-sym') orelse
                    (Tag =:= 'imm-i') orelse
                    (Tag =:= 'imm-f') orelse
                    (Tag =:= 'imm-str') orelse
                    (Tag =:= 'imm-data')) of
                    true -> 'k-non-nil';
                    false -> case (Tag =:= var) of
                        true -> D = maps:get(al_nth(1, Opnd), DefM, nil),
                        case (D =:= nil orelse D =:= []) of
                            true -> nil;
                            false -> case (al_car(D) =:= 'const-nil') of
                                true -> 'k-nil';
                                false -> case ((al_car(D) =:= 'const-fix') orelse
                                    (al_car(D) =:= 'const-non-nil') orelse
                                    (al_car(D) =:= 'fix-word')) of
                                    true -> 'k-non-nil';
                                    false -> nil
                                end
                            end
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
xa_air_opt_match_eq7_var(Opstr, Args) ->
    case (((Opstr =:= "l.eq") orelse (Opstr =:= "l.ne")) andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true ->
            A0 = al_nth(0, Args),
            A1 = al_nth(1, Args),
            case ((xa_air_v_op_tag(A0) =:= var) andalso
                (xa_air_v_op_tag(A1) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(A1) == 7)) of
                true -> xa_air_v_op_arg1(A0);
                false -> case ((xa_air_v_op_tag(A1) =:= var) andalso
                    (xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(A0) == 7)) of
                    true -> xa_air_v_op_arg1(A1);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
xa_air_opt_l_op_const_i64(Opnd, Ci64M) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-i') of
                true -> al_cons(true, al_nth(1, Opnd));
                false -> case (Tag =:= var) of
                    true -> xa_sb_get(al_nth(1, Opnd), Ci64M);
                    false -> nil
                end
            end
    end.

%% Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops (61-bit fast path + full 64-bit bitwise/shift).
xa_air_opt_l_eval_bin(Opstr, A, B) ->
    case (not (al_truthy(xa_air_l_fixnum_fits(A)) andalso al_truthy(xa_air_l_fixnum_fits(B)))) of
        true -> xa_air_opt_l_eval_bin64(Opstr, A, B);
        false -> case (Opstr =:= "l.add") of
            true -> R = (A + B),
            case al_truthy(xa_air_l_fixnum_fits(R)) of
                true -> al_cons(true, R);
                false -> nil
            end;
            false -> case (Opstr =:= "l.sub") of
                true -> R_1 = (A - B),
                case al_truthy(xa_air_l_fixnum_fits(R_1)) of
                    true -> al_cons(true, R_1);
                    false -> nil
                end;
                false -> case (Opstr =:= "l.mul") of
                    true -> R_2 = (A * B),
                    case al_truthy(xa_air_l_fixnum_fits(R_2)) of
                        true -> al_cons(true, R_2);
                        false -> nil
                    end;
                    false -> case (Opstr =:= "l.and") of
                        true -> al_cons(true, (A band B));
                        false -> case (Opstr =:= "l.or") of
                            true -> al_cons(true, (A bor B));
                            false -> case (Opstr =:= "l.xor") of
                                true -> al_cons(true, (A bxor B));
                                false -> case (Opstr =:= "l.sar") of
                                    true -> al_cons(true, (A bsr ((B band 63) band 63)));
                                    false -> case (Opstr =:= "l.shr") of
                                        true -> case (A >= 0) of
                                            true -> al_cons(true, (A bsr ((B band 63) band 63)));
                                            false -> xa_air_opt_l_eval_bin64(Opstr, A, B)
                                        end;
                                        false -> case (Opstr =:= "l.shl") of
                                            true -> S = (B band 63),
                                            case (S =:= 0) of
                                                true -> al_cons(true, A);
                                                false -> case (A == 0) of
                                                    true -> al_cons(true, 0);
                                                    false -> case (S > 60) of
                                                        true -> xa_air_opt_l_eval_bin64(Opstr, A, B);
                                                        false -> R_3 = (A * xa_air_opt_pow2_val(S, 1)),
                                                        case al_truthy(xa_air_l_fixnum_fits(R_3)) of
                                                            true -> al_cons(true, R_3);
                                                            false -> xa_air_opt_l_eval_bin64(Opstr, A, B)
                                                        end
                                                    end
                                                end
                                            end;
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

%% Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
xa_air_opt_l_eval_cmp(Opstr, A, B) ->
    case (Opstr =:= "l.eq") of
        true -> al_cons(true, (A == B));
        false -> case (Opstr =:= "l.ne") of
            true -> al_cons(true, (not (A == B)));
            false -> case (Opstr =:= "l.lt") of
                true -> al_cons(true, (A < B));
                false -> case (Opstr =:= "l.le") of
                    true -> al_cons(true, (A =< B));
                    false -> case (Opstr =:= "l.gt") of
                        true -> al_cons(true, (A > B));
                        false -> case (Opstr =:= "l.ge") of
                            true -> al_cons(true, (A >= B));
                            false -> case (Opstr =:= "l.ult") of
                                true -> al_cons(true, xa_air_opt_u64_lt(A, B));
                                false -> case (Opstr =:= "l.ule") of
                                    true -> al_cons(true, case (A == B) of
    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
    _ ->
        xa_air_opt_u64_lt(A, B)
end);
                                    false -> case (Opstr =:= "l.ugt") of
                                        true -> al_cons(true, xa_air_opt_u64_lt(B, A));
                                        false -> case (Opstr =:= "l.uge") of
                                            true -> al_cons(true, case (A == B) of
    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
    _ ->
        xa_air_opt_u64_lt(B, A)
end);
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

%% Returns the static boolean truth value for reflexive integer comparisons (x op x).
xa_air_opt_l_same_cmp_truth(Opstr) ->
    case ((Opstr =:= "l.eq") orelse
        (Opstr =:= "l.le") orelse
        (Opstr =:= "l.ge") orelse
        (Opstr =:= "l.ule") orelse
        (Opstr =:= "l.uge")) of
        true -> al_cons(true, true);
        false -> case ((Opstr =:= "l.ne") orelse
            (Opstr =:= "l.lt") orelse
            (Opstr =:= "l.gt") orelse
            (Opstr =:= "l.ult") orelse
            (Opstr =:= "l.ugt")) of
            true -> [true];
            false -> nil
        end
    end.

%% Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
xa_air_opt_l_b1_fold_inst(Dsts, Src, Attrs, TruthP) ->
    Rhs = case al_truthy(TruthP) of
        true -> [['imm-i', 0], ['imm-i', 0]];
        false -> [['imm-i', 0], ['imm-i', 1]]
    end,
    xa_air_mk_inst(Dsts, "l.eq", Rhs, nil, Src, Attrs).

%% Recognizes values that have a fixnum fact or are made by l.fix.word, which masks off the tag bits.
xa_air_opt_l_val_has_fix_p(Opnd, Valtbl, Blocks) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Vn = xa_air_v_op_arg1(Opnd),
            Ent = xa_air_v_val_entry(Vn, Valtbl),
            case (Ent =:= nil orelse Ent =:= []) of
                true -> nil;
                false -> case al_truthy(xa_air_v_has_fact_p(al_nth(2, Ent), "fix")) of
                    true -> true;
                    false -> Op0 = al_nth(5, Ent),
                    Op = case is_list(Op0) of
                        true -> Op0;
                        false -> al_str(Op0)
                    end,
                    case (Op =:= "l.fix.word") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case ((Op =:= "h.refine") orelse (Op =:= "h.check")) of
                                true ->
                                    xa_air_v_chain_has_fact_loop(Vn, "fix", Valtbl, Blocks, #{}, 0);
                                false -> nil
                            end
                    end
                end
            end
    end.

%% Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
xa_air_opt_l_bin_op_p(Opstr) ->
    case ((al_len(Opstr) < 3) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            C2 = al_at(Opstr, 2),
            case (C2 =:= 97) of
                true -> ((Opstr =:= "l.add") orelse (Opstr =:= "l.and"));
                false -> case (C2 =:= 109) of
                    true -> (Opstr =:= "l.mul");
                    false -> case (C2 =:= 111) of
                        true -> (Opstr =:= "l.or");
                        false -> case (C2 =:= 115) of
                            true -> ((Opstr =:= "l.sub") orelse
                                (Opstr =:= "l.shl") orelse
                                (Opstr =:= "l.sar") orelse
                                (Opstr =:= "l.shr"));
                            false -> case (C2 =:= 120) of
                                true -> (Opstr =:= "l.xor");
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
xa_air_opt_l_cmp_op_p(Opstr) ->
    case ((al_len(Opstr) < 3) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            C2 = al_at(Opstr, 2),
            case (C2 =:= 101) of
                true -> (Opstr =:= "l.eq");
                false -> case (C2 =:= 103) of
                    true -> ((Opstr =:= "l.gt") orelse (Opstr =:= "l.ge"));
                    false -> case (C2 =:= 108) of
                        true -> ((Opstr =:= "l.lt") orelse (Opstr =:= "l.le"));
                        false -> case (C2 =:= 110) of
                            true -> (Opstr =:= "l.ne");
                            false -> case (C2 =:= 117) of
                                true -> ((Opstr =:= "l.ult") orelse
                                    (Opstr =:= "l.ule") orelse
                                    (Opstr =:= "l.ugt") orelse
                                    (Opstr =:= "l.uge"));
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Identify comparison results that the native backends already materialize as full-width 0 or 1.
xa_air_opt_l_cmp_result_p(Op, Valtbl) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true ->
            begin
                DefOp = al_str(al_nth(5, xa_air_v_val_entry(xa_air_v_op_arg1(Op), Valtbl))),
                case xa_air_opt_l_cmp_op_p(DefOp) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (DefOp =:= "l.fcmp")
                end
            end;
        false -> nil
    end.

%% Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
%% including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
xa_air_opt_l_unmask_shift_count(Op, Valtbl, Blocks) ->
    case (not (xa_air_v_op_tag(Op) =:= var)) of
        true -> Op;
        false ->
            Ent = xa_air_v_val_entry(xa_air_v_op_arg1(Op), Valtbl),
            case (not (al_str(al_nth(5, Ent)) =:= "l.and")) of
                true -> Op;
                false ->
                    Blk = xa_air_v_blk_at(Blocks, al_nth(3, Ent)),
                    Ins = xa_air_v_inst_at(xa_air_blk_insts(Blk), al_nth(4, Ent)),
                    Args = xa_air_inst_args(Ins),
                    A = al_nth(0, Args),
                    B = al_nth(1, Args),
                    case (A =:= ['imm-i', 63]) of
                        true -> B;
                        false -> case (B =:= ['imm-i', 63]) of
                            true -> A;
                            false -> Op
                        end
                    end
            end
    end.

%% Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
xa_air_opt_remove_nearby_block(Ord, Bid, Budget, Prefix) ->
    case ((Ord =:= nil orelse Ord =:= []) orelse (Budget =:= 0)) of
        true -> nil;
        false -> case (al_car(Ord) =:= Bid) of
            true -> al_cons(true, xa_rev_prepend(Prefix, al_cdr(Ord)));
            false -> xa_air_opt_remove_nearby_block(
                al_cdr(Ord),
                Bid,
                al_wrap((Budget - 1)),
                al_cons(al_car(Ord), Prefix)
            )
        end
    end.

%% Recognize a hot single-block loop whose body can fall through to the condition.
%% Leave the exit immediately after the condition so the only loop branch is the backedge.
xa_air_opt_loop_layout_body(Head, Ord, Blks, Bmap) ->
    Term = xa_air_blk_term(Head),
    Args = xa_air_term_args(Term),
    Take = al_nth(1, Args),
    case ((al_str(xa_air_term_op(Term)) =:= "br") andalso al_null(xa_air_v_op_arg2(Take))) of
        true ->
            BodyId = maps:get(xa_air_v_op_arg1(Take), Bmap, nil),
            ExitId = maps:get(xa_air_v_op_arg1(al_nth(2, Args)), Bmap, nil),
            Rest = case ((BodyId =:= nil orelse BodyId =:= []) orelse (BodyId =:= 0)) of
                true -> nil;
                false -> xa_air_opt_remove_nearby_block(Ord, BodyId, 8, nil)
            end,
            case (al_pairp(al_cdr(Rest)) andalso (al_car(al_cdr(Rest)) =:= ExitId)) of
                true ->
                    Body = xa_air_v_blk_at(Blks, BodyId),
                    Attrs = xa_air_blk_attrs(Body),
                    Back = xa_air_blk_term(Body),
                    case (al_null(xa_air_blk_params(Body)) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "cold"))) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "handler"))) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "loop-header"))) andalso
                        (al_str(xa_air_term_op(Back)) =:= "jump") andalso
                        (xa_air_v_op_arg1(al_car(xa_air_term_args(Back))) =:= xa_air_blk_name(Head))) of
                        true -> al_cons(BodyId, al_cdr(Rest));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Rotate native block layout while leaving every CFG edge and its copies in place.
%% Record new loop-body alignment in the returned map for the x86-64 emitter.
xa_air_opt_loop_layout(Ord, Blks, Bmap, Acc, AlignM) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> al_cons(lists:reverse(Acc), AlignM);
        false ->
            Bid = al_car(Ord),
            Blk = xa_air_v_blk_at(Blks, Bid),
            Attrs = xa_air_blk_attrs(Blk),
            Rot = case ((Bid > 0) andalso
                (is_list(Attrs) andalso Attrs =/= []) andalso
                al_truthy(xa_air_v_has_attr_p(Attrs, "loop-header")) andalso
                (not al_truthy(xa_air_v_has_attr_p(Attrs, "cold"))) andalso
                (not al_truthy(xa_air_v_has_attr_p(Attrs, "handler")))) of
                true -> xa_air_opt_loop_layout_body(Blk, al_cdr(Ord), Blks, Bmap);
                false -> nil
            end,
            case (Rot =:= nil orelse Rot =:= []) of
                true -> xa_air_opt_loop_layout(al_cdr(Ord), Blks, Bmap, al_cons(Bid, Acc), AlignM);
                false ->
                    M = case (AlignM =:= nil orelse AlignM =:= []) of
                        true -> #{};
                        false -> AlignM
                    end,
                    xa_air_opt_loop_layout(
                        al_cdr(Rot),
                        Blks,
                        Bmap,
                        [Bid | al_cons(al_car(Rot), Acc)],
                        al_put(al_put(M, Bid, head), al_car(Rot), body)
                    )
            end
    end.

%% Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
xa_air_opt_l_fact_fit61_p(F) ->
    case (F =:= "fix") of
        true -> true;
        false -> case ((is_list(F) andalso F =/= []) andalso
            (al_car(F) =:= "range") andalso
            al_pairp(al_cdr(F)) andalso
            al_pairp(al_cdr(al_cdr(F)))) of
            true -> case al_truthy(xa_air_l_fixnum_fits(al_nth(1, F))) of
                true ->
                    xa_air_l_fixnum_fits(al_nth(2, F));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
xa_air_opt_l_facts_fit61_p(Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_l_fact_fit61_p(al_car(Flist))) of
            true -> true;
            false -> xa_air_opt_l_facts_fit61_p(al_cdr(Flist))
        end
    end.

%% Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
xa_air_opt_l_op_fit61_p(Opnd, Fit61M, Valtbl) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-i') of
                true -> xa_air_l_fixnum_fits(al_nth(1, Opnd));
                false -> case (Tag =:= var) of
                    true -> Vn = al_nth(1, Opnd),
                    case maps:is_key(Vn, Fit61M) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_opt_l_facts_fit61_p(xa_air_v_val_facts(Vn, Valtbl))
                    end;
                    false -> nil
                end
            end
    end.

%% Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
xa_air_opt_l_sr_kills_mem_p(Ins) ->
    Op = xa_air_inst_op(Ins),
    Opstr = al_str(Op),
    Info = xa_air_op_info(Op),
    case (Info =:= nil orelse Info =:= []) of
        true -> true;
        false ->
            Eff = xa_air_opt_inst_eff_with_info(Ins, Info),
            case xa_air_v_any_call_op_p(Opstr) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Opstr =:= "h.mv.call") orelse
                        (Opstr =:= "l.alloc.fill") orelse
                        (Opstr =:= "l.store") orelse
                        (Opstr =:= "l.storex") orelse
                        (Opstr =:= "l.store.wb") orelse
                        (Opstr =:= "l.store.rel") orelse
                        (Opstr =:= "l.store.sc") orelse
                        (Opstr =:= "l.memcpy") orelse
                        (Opstr =:= "l.memset") orelse
                        (Opstr =:= "l.tc.store") orelse
                        (Opstr =:= "v.store") orelse
                        (Opstr =:= "l.cas") orelse
                        (Opstr =:= "l.xchg") orelse
                        (Opstr =:= "l.xadd") orelse
                        (Opstr =:= "l.sys") orelse
                        (Opstr =:= "h.arena.enter") orelse
                        (Opstr =:= "h.arena.exit") orelse
                        (Opstr =:= "h.catch.enter") orelse
                        (Opstr =:= "h.catch.exit") orelse
                        ((not (Opstr =:= "l.alloc")) andalso (not ((Eff band 130) =:= 0))))
            end
    end.

%% Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
xa_air_opt_l_match_tag_valbits(XOp, DefM) ->
    case (not (xa_air_v_op_tag(XOp) =:= var)) of
        true -> nil;
        false ->
            Dx = maps:get(xa_air_v_op_arg1(XOp), DefM, nil),
            case ((not (Dx =:= nil orelse Dx =:= [])) andalso
                (al_car(Dx) =:= 'val-bits') andalso
                (xa_air_v_op_tag(al_nth(1, Dx)) =:= var)) of
                true ->
                    Dv = maps:get(xa_air_v_op_arg1(al_nth(1, Dx)), DefM, nil),
                    case ((not (Dv =:= nil orelse Dv =:= [])) andalso (al_car(Dv) =:= tag)) of
                        true -> al_cons(true, al_nth(2, Dv));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
xa_air_opt_l_match_add_imm(Opstr, A0, A1, Ca, Cb, DefM) ->
    case (((Opstr =:= "l.add") orelse (Opstr =:= "l.sub")) andalso
        (xa_air_v_op_tag(A0) =:= var) andalso
        (not (Cb =:= nil orelse Cb =:= [])) andalso
        is_number(al_cdr(Cb)) andalso
        (not is_float(al_cdr(Cb)))) of
        true -> Da = maps:get(xa_air_v_op_arg1(A0), DefM, nil),
        case ((not (Da =:= nil orelse Da =:= [])) andalso (al_car(Da) =:= 'add-imm')) of
            true ->
                D1 = al_nth(2, Da),
                K2 = al_cdr(Cb),
                Comb = case (Opstr =:= "l.add") of
                    true -> (D1 + K2);
                    false -> (D1 - K2)
                end,
                case ((Comb >= -2147483648) andalso (Comb =< 2147483647)) of
                    true -> [al_nth(1, Da), Comb];
                    false -> nil
                end;
            false -> nil
        end;
        false -> case ((Opstr =:= "l.add") andalso
            (xa_air_v_op_tag(A1) =:= var) andalso
            (not (Ca =:= nil orelse Ca =:= [])) andalso
            is_number(al_cdr(Ca)) andalso
            (not is_float(al_cdr(Ca)))) of
            true -> Db = maps:get(xa_air_v_op_arg1(A1), DefM, nil),
            case ((not (Db =:= nil orelse Db =:= [])) andalso (al_car(Db) =:= 'add-imm')) of
                true ->
                    Comb_1 = (al_nth(2, Db) + al_cdr(Ca)),
                    case ((Comb_1 >= -2147483648) andalso (Comb_1 =< 2147483647)) of
                        true -> [al_nth(1, Db), Comb_1];
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
xa_air_opt_l_match_f64_load(Args, Valtbl, DefM, FstoreM) ->
    Mops = xa_air_v_mem_operands(Args),
    Mty = al_nth(0, Mops),
    BaseOp = al_nth(1, Mops),
    OffOp = al_nth(2, Mops),
    case (((Mty =:= nil orelse Mty =:= []) orelse (al_str(Mty) =:= "f64")) andalso
        (xa_air_v_op_tag(BaseOp) =:= var) andalso
        (xa_air_v_op_tag(OffOp) =:= 'imm-i')) of
        true ->
            Bname = xa_air_v_op_arg1(BaseOp),
            Loff = xa_air_v_op_arg1(OffOp),
            Dh = maps:get(Bname, FstoreM, nil),
            case ((not (Dh =:= nil orelse Dh =:= [])) andalso (Loff == al_car(Dh))) of
                true -> al_cdr(Dh);
                false ->
                    Dv = maps:get(Bname, DefM, nil),
                    case ((not (Dv =:= nil orelse Dv =:= [])) andalso
                        (al_car(Dv) =:= tag) andalso
                        (xa_air_v_op_tag(al_nth(1, Dv)) =:= var)) of
                        true ->
                            Th = maps:get(xa_air_v_op_arg1(al_nth(1, Dv)), FstoreM, nil),
                            case ((not (Th =:= nil orelse Th =:= [])) andalso ((Loff + al_nth(2, Dv)) == al_car(Th))) of
                                true -> al_cdr(Th);
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
xa_air_opt_l_update_fstore(Args, Valtbl, AllocM) ->
    case (AllocM =:= nil orelse AllocM =:= []) of
        true -> nil;
        false ->
            Mops = xa_air_v_mem_operands(Args),
            Mty = al_nth(0, Mops),
            BaseOp = al_nth(1, Mops),
            OffOp = al_nth(2, Mops),
            ValOp = al_nth(3, Mops),
            case (((Mty =:= nil orelse Mty =:= []) orelse (al_str(Mty) =:= "f64")) andalso
                (not (ValOp =:= nil orelse ValOp =:= [])) andalso
                (al_str(xa_air_v_op_type(ValOp, Valtbl)) =:= "f64") andalso
                (xa_air_v_op_tag(BaseOp) =:= var) andalso
                (xa_air_v_op_tag(OffOp) =:= 'imm-i') andalso
                maps:is_key(xa_air_v_op_arg1(BaseOp), AllocM)) of
                true -> al_put(#{}, xa_air_v_op_arg1(BaseOp), al_cons(xa_air_v_op_arg1(OffOp), ValOp));
                false -> nil
            end
    end.

%% Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
xa_air_opt_l_copy_to_op(D0, RepOp, D0ty, Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst) ->
    IsVar = (xa_air_v_op_tag(RepOp) =:= var),
    SameTy = case al_truthy(IsVar) of
        true ->
            (al_str(xa_air_v_op_type(RepOp, Valtbl)) =:= D0ty);
        false -> nil
    end,
    IsI64Imm = ((D0ty =:= "i64") andalso (xa_air_v_op_tag(RepOp) =:= 'imm-i')),
    IsF64Imm = ((D0ty =:= "f64") andalso (xa_air_v_op_tag(RepOp) =:= 'imm-f')),
    CanSubst = case SameTy of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case IsI64Imm of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> IsF64Imm end
    end,
    Nsubst = case al_truthy(CanSubst) of
        true -> al_put(Subst, D0, RepOp);
        false -> Subst
    end,
    Ntag0 = case ((D0ty =:= "i64") andalso al_truthy(xa_air_opt_l_op_tag0_p(RepOp, Tag0M))) of
        true -> al_put(Tag0M, D0, true);
        false -> Tag0M
    end,
    Rc = xa_air_opt_l_op_const_i64(RepOp, Ci64M),
    Nci64 = case ((D0ty =:= "i64") andalso (not (Rc =:= nil orelse Rc =:= []))) of
        true -> al_put(Ci64M, D0, al_cdr(Rc));
        false -> Ci64M
    end,
    Ndef = case al_truthy(IsVar) of
        true ->
            D = maps:get(xa_air_v_op_arg1(RepOp), DefM, nil),
            case (D =:= nil orelse D =:= []) of
                true -> DefM;
                false -> al_put(DefM, D0, D)
            end;
        false -> DefM
    end,
    Nfit = case ((D0ty =:= "i64") andalso al_truthy(xa_air_opt_l_op_fit61_p(RepOp, Fit61M, Valtbl))) of
        true -> al_put(Fit61M, D0, true);
        false -> Fit61M
    end,
    [Nsubst, Ntag0, Nci64, Ndef, Nfit].

%% Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
%% l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
xa_air_opt_l_emit_udivrem_sr(IsRem, Dsts, A0, D, Facts, Src, Attrs, Valtbl, TmpId, Acc) ->
    P2k = xa_air_opt_u64_pow2_exp(D),
    case (P2k >= 1) of
        true ->
            Nins = case al_truthy(IsRem) of
                true -> xa_air_mk_inst(Dsts, "l.and", [A0, ['imm-i', (D - 1)]], Facts, Src, Attrs);
                false -> xa_air_mk_inst(Dsts, "l.shr", [A0, ['imm-i', P2k]], Facts, Src, Attrs)
            end,
            al_cons(al_cons(Nins, Acc), TmpId);
        false ->
            Lp = xa_air_opt_ceil_log2_pair(D, 2, 1),
            L = al_car(Lp),
            PL = al_cdr(Lp),
            S = al_wrap((L - 1)),
            PS = al_div(PL, 2),
            W64 = 18446744073709551616,
            P64s = (W64 * PS),
            R2 = (D - al_mod(P64s, D)),
            Nworst = ((W64 - 1) - al_mod(W64, D)),
            Use2op = ((Nworst * R2) < P64s),
            Qr = case al_truthy(IsRem) of
                true -> xa_air_opt_fresh_var("_sr_q_", TmpId, Valtbl);
                false -> al_cons(nil, TmpId)
            end,
            Qv = al_car(Qr),
            Id1 = al_cdr(Qr),
            QDsts = case al_truthy(IsRem) of
                true -> [[Qv, "i64"]];
                false -> Dsts
            end,
            QFacts = case al_truthy(IsRem) of
                true -> nil;
                false -> Facts
            end,
            QAttrs = case al_truthy(IsRem) of
                true -> nil;
                false -> Attrs
            end,
            Qres = case al_truthy(Use2op) of
                true ->
                    M2 = (al_div(P64s, D) + 1),
                    Tr1 = xa_air_opt_fresh_var("_sr_t_", Id1, Valtbl),
                    T1 = al_car(Tr1),
                    Id2 = al_cdr(Tr1),
                    I1 = xa_air_mk_inst([[T1, "i64"]], "l.umulh", [A0, ['imm-i', M2]], nil, Src, nil),
                    I2 = xa_air_mk_inst(QDsts, "l.shr", [[var, T1], ['imm-i', S]], QFacts, Src, QAttrs),
                    al_cons([I2 | al_cons(I1, Acc)], Id2);
                false ->
                    M1 = (al_div((W64 * (PL - D)), D) + 1),
                    Tr1_1 = xa_air_opt_fresh_var("_sr_t_", Id1, Valtbl),
                    T1_1 = al_car(Tr1_1),
                    Tr2 = xa_air_opt_fresh_var("_sr_t_", al_cdr(Tr1_1), Valtbl),
                    T2 = al_car(Tr2),
                    Tr3 = xa_air_opt_fresh_var("_sr_t_", al_cdr(Tr2), Valtbl),
                    T3 = al_car(Tr3),
                    Tr4 = xa_air_opt_fresh_var("_sr_t_", al_cdr(Tr3), Valtbl),
                    T4 = al_car(Tr4),
                    Id2_1 = al_cdr(Tr4),
                    I1_1 = xa_air_mk_inst([[T1_1, "i64"]], "l.umulh", [A0, ['imm-i', M1]], nil, Src, nil),
                    I2_1 = xa_air_mk_inst([[T2, "i64"]], "l.sub", [A0, [var, T1_1]], nil, Src, nil),
                    I3 = xa_air_mk_inst([[T3, "i64"]], "l.shr", [[var, T2], ['imm-i', 1]], nil, Src, nil),
                    I4 = xa_air_mk_inst([[T4, "i64"]], "l.add", [[var, T1_1], [var, T3]], nil, Src, nil),
                    I5 = xa_air_mk_inst(QDsts, "l.shr", [[var, T4], ['imm-i', S]], QFacts, Src, QAttrs),
                    al_cons([I5 | [I4 | [I3 | [I2_1 | al_cons(I1_1, Acc)]]]], Id2_1)
            end,
            case (not al_truthy(IsRem)) of
                true -> Qres;
                false ->
                    Qdr = xa_air_opt_fresh_var("_sr_qd_", al_cdr(Qres), Valtbl),
                    Qd = al_car(Qdr),
                    Ir1 = xa_air_mk_inst([[Qd, "i64"]], "l.mul", [[var, Qv], ['imm-i', D]], nil, Src, nil),
                    Ir2 = xa_air_mk_inst(Dsts, "l.sub", [A0, [var, Qd]], Facts, Src, Attrs),
                    al_cons([Ir2 | al_cons(Ir1, al_car(Qres))], al_cdr(Qdr))
            end
    end.

%% Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
xa_air_opt_sdiv_magic_loop(D, Anc, P, P2) ->
    R = al_mod(P2, D),
    E = (D - R),
    case ((P >= 127) orelse ((E * Anc) < P2)) of
        true -> al_cons(al_wrap((P - 64)), al_div((P2 + E), D));
        false -> xa_air_opt_sdiv_magic_loop(D, Anc, al_wrap((P + 1)), (P2 * 2))
    end.

%% Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
xa_air_opt_sdiv_magic(D) ->
    H = 9223372036854775808,
    Anc = ((H - 1) - al_mod(H, D)),
    xa_air_opt_sdiv_magic_loop(D, Anc, 64, 18446744073709551616).

%% Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
xa_air_opt_trunc_sdiv(A, D) ->
    case (A >= 0) of
        true -> al_div(A, D);
        false -> (0 - al_div((0 - A), D))
    end.

%% Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
xa_air_opt_trunc_srem(A, D) ->
    case (A >= 0) of
        true -> al_mod(A, D);
        false -> (0 - al_mod((0 - A), D))
    end.

%% Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
%% sign-correction sequences (with a - q*d subtraction for remainder).
xa_air_opt_l_emit_sdivrem_sr(IsRem, Dsts, A0, D, Facts, Src, Attrs, Valtbl, TmpId, Acc) ->
    P2k = xa_air_opt_u64_pow2_exp(D),
    Qr = case al_truthy(IsRem) of
        true -> xa_air_opt_fresh_var("_sr_sq_", TmpId, Valtbl);
        false -> al_cons(nil, TmpId)
    end,
    Qv = al_car(Qr),
    Id1 = al_cdr(Qr),
    QDsts = case al_truthy(IsRem) of
        true -> [[Qv, "i64"]];
        false -> Dsts
    end,
    QFacts = case al_truthy(IsRem) of
        true -> nil;
        false -> Facts
    end,
    QAttrs = case al_truthy(IsRem) of
        true -> nil;
        false -> Attrs
    end,
    case (P2k >= 1) of
        true ->
            Qres = case (P2k =:= 1) of
                true ->
                    Tr1 = xa_air_opt_fresh_var("_sr_st_", Id1, Valtbl),
                    T1 = al_car(Tr1),
                    Tr2 = xa_air_opt_fresh_var("_sr_st_", al_cdr(Tr1), Valtbl),
                    T2 = al_car(Tr2),
                    Id2 = al_cdr(Tr2),
                    I1 = xa_air_mk_inst([[T1, "i64"]], "l.shr", [A0, ['imm-i', 63]], nil, Src, nil),
                    I2 = xa_air_mk_inst([[T2, "i64"]], "l.add", [A0, [var, T1]], nil, Src, nil),
                    I3 = xa_air_mk_inst(QDsts, "l.sar", [[var, T2], ['imm-i', 1]], QFacts, Src, QAttrs),
                    al_cons([I3 | [I2 | al_cons(I1, Acc)]], Id2);
                false ->
                    Tr1_1 = xa_air_opt_fresh_var("_sr_st_", Id1, Valtbl),
                    T1_1 = al_car(Tr1_1),
                    Tr2_1 = xa_air_opt_fresh_var("_sr_st_", al_cdr(Tr1_1), Valtbl),
                    T2_1 = al_car(Tr2_1),
                    Tr3 = xa_air_opt_fresh_var("_sr_st_", al_cdr(Tr2_1), Valtbl),
                    T3 = al_car(Tr3),
                    Id2_1 = al_cdr(Tr3),
                    I1_1 = xa_air_mk_inst([[T1_1, "i64"]], "l.sar", [A0, ['imm-i', 63]], nil, Src, nil),
                    I2_1 = xa_air_mk_inst(
                        [[T2_1, "i64"]],
                        "l.shr",
                        [[var, T1_1], ['imm-i', al_wrap((64 - P2k))]],
                        nil,
                        Src,
                        nil
                    ),
                    I3_1 = xa_air_mk_inst([[T3, "i64"]], "l.add", [A0, [var, T2_1]], nil, Src, nil),
                    I4 = xa_air_mk_inst(QDsts, "l.sar", [[var, T3], ['imm-i', P2k]], QFacts, Src, QAttrs),
                    al_cons([I4 | [I3_1 | [I2_1 | al_cons(I1_1, Acc)]]], Id2_1)
            end,
            case (not al_truthy(IsRem)) of
                true -> Qres;
                false ->
                    Qdr = xa_air_opt_fresh_var("_sr_sqd_", al_cdr(Qres), Valtbl),
                    Qd = al_car(Qdr),
                    Ir1 = xa_air_mk_inst([[Qd, "i64"]], "l.shl", [[var, Qv], ['imm-i', P2k]], nil, Src, nil),
                    Ir2 = xa_air_mk_inst(Dsts, "l.sub", [A0, [var, Qd]], Facts, Src, Attrs),
                    al_cons([Ir2 | al_cons(Ir1, al_car(Qres))], al_cdr(Qdr))
            end;
        false ->
            Mg = xa_air_opt_sdiv_magic(D),
            S = al_car(Mg),
            Ms = xa_air_opt_i64_wrap(al_cdr(Mg)),
            Tr0 = xa_air_opt_fresh_var("_sr_sm_", Id1, Valtbl),
            T0 = al_car(Tr0),
            Id2_2 = al_cdr(Tr0),
            I0 = xa_air_mk_inst([[T0, "i64"]], "l.mulh", [A0, ['imm-i', Ms]], nil, Src, nil),
            Acc0 = al_cons(I0, Acc),
            FixPair = case (Ms < 0) of
                true ->
                    Tr1_2 = xa_air_opt_fresh_var("_sr_sm_", Id2_2, Valtbl),
                    T1_2 = al_car(Tr1_2),
                    Ia = xa_air_mk_inst([[T1_2, "i64"]], "l.add", [[var, T0], A0], nil, Src, nil),
                    [T1_2, al_cons(Ia, Acc0), al_cdr(Tr1_2)];
                false -> [T0, Acc0, Id2_2]
            end,
            V1 = al_nth(0, FixPair),
            Acc1 = al_nth(1, FixPair),
            Id3 = al_nth(2, FixPair),
            ShPair = case (S > 0) of
                true ->
                    Tr2_2 = xa_air_opt_fresh_var("_sr_sm_", Id3, Valtbl),
                    T2_2 = al_car(Tr2_2),
                    Ish = xa_air_mk_inst([[T2_2, "i64"]], "l.sar", [[var, V1], ['imm-i', S]], nil, Src, nil),
                    [T2_2, al_cons(Ish, Acc1), al_cdr(Tr2_2)];
                false -> [V1, Acc1, Id3]
            end,
            V2 = al_nth(0, ShPair),
            Acc2 = al_nth(1, ShPair),
            Id4 = al_nth(2, ShPair),
            Trs = xa_air_opt_fresh_var("_sr_ss_", Id4, Valtbl),
            Ts = al_car(Trs),
            Id5 = al_cdr(Trs),
            Isgn = xa_air_mk_inst([[Ts, "i64"]], "l.shr", [A0, ['imm-i', 63]], nil, Src, nil),
            Iq = xa_air_mk_inst(QDsts, "l.add", [[var, V2], [var, Ts]], QFacts, Src, QAttrs),
            Qres_1 = al_cons([Iq | al_cons(Isgn, Acc2)], Id5),
            case (not al_truthy(IsRem)) of
                true -> Qres_1;
                false ->
                    Qdr_1 = xa_air_opt_fresh_var("_sr_sqd_", al_cdr(Qres_1), Valtbl),
                    Qd_1 = al_car(Qdr_1),
                    Ir1_1 = xa_air_mk_inst([[Qd_1, "i64"]], "l.mul", [[var, Qv], ['imm-i', D]], nil, Src, nil),
                    Ir2_1 = xa_air_mk_inst(Dsts, "l.sub", [A0, [var, Qd_1]], Facts, Src, Attrs),
                    al_cons([Ir2_1 | al_cons(Ir1_1, al_car(Qres_1))], al_cdr(Qdr_1))
            end
    end.

%% Finds the b1 underlying an i64 zero-extension tested against a bit constant.
xa_air_opt_l_match_zext_b1(Op, A, B, Ca, Cb, DefM) ->
    case ((Op =:= "l.eq") orelse (Op =:= "l.ne")) of
        true ->
            RhsConst = ((not (Cb =:= nil orelse Cb =:= [])) andalso (xa_air_v_op_tag(A) =:= var)),
            LhsConst = ((not (Ca =:= nil orelse Ca =:= [])) andalso (xa_air_v_op_tag(B) =:= var)),
            D = case al_truthy(RhsConst) of
                true -> maps:get(xa_air_v_op_arg1(A), DefM, nil);
                false -> case al_truthy(LhsConst) of
                    true -> maps:get(xa_air_v_op_arg1(B), DefM, nil);
                    false -> nil
                end
            end,
            K = case al_truthy(RhsConst) of
                true -> Cb;
                false -> Ca
            end,
            case ((is_list(D) andalso D =/= []) andalso
                (al_car(D) =:= 'zext-b1') andalso
                (not (K =:= nil orelse K =:= [])) andalso
                ((al_cdr(K) == 0) orelse (al_cdr(K) == 1))) of
                true -> al_cons(al_nth(1, D), ((Op =:= "l.eq") =:= (al_cdr(K) == 1)));
                false -> nil
            end;
        false -> nil
    end.

%% Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, NewChg) ->
    case al_truthy(Chg) of
        true -> al_cons(Ins, Acc);
        false -> case al_truthy(NewChg) of
            true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
            false -> nil
        end
    end.

%% Carries tag0 through overflow arithmetic without rewriting the instruction.
% local
% -spec xa_air_opt_l_sr_overflow(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_overflow(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, AccKeep, NchgKeep, Opstr, Args, D0) ->
    T0A = xa_air_opt_l_op_tag0_p(al_nth(0, Args), Tag0M),
    T0B = xa_air_opt_l_op_tag0_p(al_nth(1, Args), Tag0M),
    IsT0 = case (Opstr =:= "l.mul.ovf") of
        true -> case T0A of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> T0B end;
        false -> case al_truthy(T0A) of true -> T0B; false -> nil end
    end,
    Ntag0 = case al_truthy(IsT0) of
        true -> al_put(Tag0M, D0, true);
        false -> Tag0M
    end,
    xa_air_opt_l_sr_insts(
        Insts,
        al_wrap((I + 1)),
        N,
        Valtbl,
        Blocks,
        Ntag0,
        Ci64M,
        Cb1M,
        NotB1M,
        DefM,
        Subst,
        Ext1,
        TmpId,
        AccKeep,
        NchgKeep
    ).

%% Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
%% tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
% -spec xa_air_opt_l_sr_insts(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_insts(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext, TmpId, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                al_nth(0, Ext),
                TmpId,
                Chg,
                ((not al_null(al_nth(1, Ext))) andalso maps:is_key("__hcase__", al_nth(1, Ext)))
            ];
        false ->
            Orig = al_at(Insts, I),
            Ins = case (al_len(Subst) =:= 0) of
                true -> Orig;
                false -> xa_air_opt_subst_inst(Orig, Subst)
            end,
            SubChg = (not (Ins =:= Orig)),
            Dsts = xa_air_inst_dsts(Ins),
            Iop = xa_air_inst_op(Ins),
            Iargs = xa_air_inst_args(Ins),
            Ifacts = xa_air_inst_facts(Ins),
            Isrc = xa_air_inst_src(Ins),
            Iattrs = xa_air_inst_attrs(Ins),
            D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Fit61M = al_nth(0, Ext),
            AllocM = al_nth(1, Ext),
            FstoreM = al_nth(2, Ext),
            case (not is_list(D0)) of
                true ->
                    xa_air_opt_l_sr_void_inst(
                        Insts,
                        I,
                        N,
                        Valtbl,
                        Blocks,
                        Tag0M,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        DefM,
                        Subst,
                        Ext,
                        TmpId,
                        Acc,
                        Chg,
                        Iop,
                        Iargs,
                        Ifacts,
                        Isrc,
                        Iattrs,
                        Ins,
                        SubChg,
                        Fit61M,
                        AllocM,
                        FstoreM
                    );
                false ->
                    Op = Iop,
                    Opstr = case is_list(Op) of
                        true -> Op;
                        false -> al_str(Op)
                    end,
                    Olen = al_len(Opstr),
                    C0 = case (Olen >= 3) of
                        true -> al_at(Opstr, 0);
                        false -> 0
                    end,
                    C2 = case (Olen >= 3) of
                        true -> al_at(Opstr, 2);
                        false -> 0
                    end,
                    Args0 = Iargs,
                    Count0 = case ((C0 =:= 108) andalso
                        (C2 =:= 115) andalso
                        ((Opstr =:= "l.shl") orelse (Opstr =:= "l.shr") orelse (Opstr =:= "l.sar"))) of
                        true -> al_nth(1, Args0);
                        false -> nil
                    end,
                    Count1 = case (Count0 =:= nil orelse Count0 =:= []) of
                        true -> nil;
                        false -> xa_air_opt_l_unmask_shift_count(Count0, Valtbl, Blocks)
                    end,
                    Args = case (Count0 =:= Count1) of
                        true -> Args0;
                        false -> [al_car(Args0), xa_air_opt_subst_op(Count1, Subst)]
                    end,
                    Facts = Ifacts,
                    Attrs = Iattrs,
                    SubChg_1 = case SubChg of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (not (Args =:= Args0))
                    end,
                    Ins_1 = case (Args =:= Args0) of
                        true -> Ins;
                        false -> xa_air_mk_inst(Dsts, Op, Args, Facts, Isrc, Attrs)
                    end,
                    Fstore1 = case ((not (FstoreM =:= nil orelse FstoreM =:= [])) andalso
                        al_truthy(xa_air_opt_l_sr_kills_mem_p(Ins_1))) of
                        true -> nil;
                        false -> FstoreM
                    end,
                    Ext1 = case (Fstore1 =:= FstoreM) of
                        true -> Ext;
                        false -> [Fit61M, AllocM, Fstore1]
                    end,
                    AccKeep = xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, SubChg_1),
                    NchgKeep = case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SubChg_1 end,
                    case (C0 =:= 104) of
                        true -> xa_air_opt_l_sr_high(
                            Insts,
                            I,
                            N,
                            Valtbl,
                            Blocks,
                            Tag0M,
                            Ci64M,
                            Cb1M,
                            NotB1M,
                            DefM,
                            Subst,
                            Ext1,
                            TmpId,
                            Acc,
                            Chg,
                            AccKeep,
                            NchgKeep,
                            D0,
                            Dsts,
                            Op,
                            Opstr,
                            C2,
                            Args,
                            Facts,
                            Isrc,
                            Attrs,
                            Ins_1,
                            SubChg_1,
                            Fit61M,
                            AllocM,
                            Fstore1
                        );
                        false -> case (not (C0 =:= 108)) of
                            true -> xa_air_opt_l_sr_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Valtbl,
                                Blocks,
                                Tag0M,
                                Ci64M,
                                Cb1M,
                                NotB1M,
                                DefM,
                                Subst,
                                Ext1,
                                TmpId,
                                AccKeep,
                                NchgKeep
                            );
                            false -> case ((C2 =:= 118) andalso (Opstr =:= "l.val.bits") andalso (is_list(Args) andalso Args =/= [])) of
                                true -> xa_air_opt_l_sr_val_bits(
                                    Insts,
                                    I,
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    DefM,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    Acc,
                                    Chg,
                                    AccKeep,
                                    NchgKeep,
                                    D0,
                                    Dsts,
                                    Args,
                                    Facts,
                                    Isrc,
                                    Attrs,
                                    Ins_1,
                                    Fit61M,
                                    AllocM,
                                    Fstore1
                                );
                                false -> case ((C2 =:= 102) andalso (Opstr =:= "l.fix.word") andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> xa_air_opt_l_sr_fix_word(
                                        Insts,
                                        I,
                                        N,
                                        Valtbl,
                                        Blocks,
                                        Tag0M,
                                        Ci64M,
                                        Cb1M,
                                        NotB1M,
                                        DefM,
                                        Subst,
                                        Ext1,
                                        TmpId,
                                        Acc,
                                        Chg,
                                        AccKeep,
                                        NchgKeep,
                                        D0,
                                        Dsts,
                                        Op,
                                        Args,
                                        Facts,
                                        Isrc,
                                        Attrs,
                                        Ins_1,
                                        SubChg_1,
                                        Fit61M
                                    );
                                    false -> case ((C2 =:= 97) andalso (Opstr =:= "l.alloc")) of
                                        true -> xa_air_opt_l_sr_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Valtbl,
                                            Blocks,
                                            Tag0M,
                                            Ci64M,
                                            Cb1M,
                                            NotB1M,
                                            DefM,
                                            Subst,
                                            [
                                                Fit61M,
                                                al_put(case (AllocM =:= nil orelse AllocM =:= []) of
                                                    true -> #{};
                                                    false -> AllocM
                                                end, D0, true),
                                                Fstore1
                                            ],
                                            TmpId,
                                            AccKeep,
                                            NchgKeep
                                        );
                                        false -> case ((C2 =:= 116) andalso
                                            (Opstr =:= "l.tag") andalso
                                            (is_list(Args) andalso Args =/= []) andalso
                                            al_pairp(al_cdr(Args)) andalso
                                            (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i')) of
                                            true -> Ndef = al_put(DefM, D0, [tag, al_nth(0, Args), xa_air_v_op_arg1(al_nth(1, Args))]),
                                            xa_air_opt_l_sr_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                Valtbl,
                                                Blocks,
                                                Tag0M,
                                                Ci64M,
                                                Cb1M,
                                                NotB1M,
                                                Ndef,
                                                Subst,
                                                Ext1,
                                                TmpId,
                                                AccKeep,
                                                NchgKeep
                                            );
                                            false -> case ((C2 =:= 108) andalso
                                                (Opstr =:= "l.load") andalso
                                                (not (Fstore1 =:= nil orelse Fstore1 =:= [])) andalso
                                                (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "f64") andalso
                                                (is_list(Args) andalso Args =/= [])) of
                                                true -> xa_air_opt_l_sr_f64_load(
                                                    Insts,
                                                    I,
                                                    N,
                                                    Valtbl,
                                                    Blocks,
                                                    Tag0M,
                                                    Ci64M,
                                                    Cb1M,
                                                    NotB1M,
                                                    DefM,
                                                    Subst,
                                                    Ext1,
                                                    TmpId,
                                                    Acc,
                                                    Chg,
                                                    AccKeep,
                                                    NchgKeep,
                                                    D0,
                                                    Args,
                                                    Ins_1,
                                                    Fit61M,
                                                    Fstore1
                                                );
                                                false -> case ((C2 =:= 108) andalso
                                                    (Opstr =:= "l.load") andalso
                                                    al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(al_car(Dsts)), "i64")) andalso
                                                    al_pairp(al_cdr(al_cdr(Args))) andalso
                                                    al_truthy(xa_air_opt_l_sr_len_load_fit61_p(Args, Valtbl))) of
                                                    true -> xa_air_opt_l_sr_insts(
                                                        Insts,
                                                        al_wrap((I + 1)),
                                                        N,
                                                        Valtbl,
                                                        Blocks,
                                                        Tag0M,
                                                        Ci64M,
                                                        Cb1M,
                                                        NotB1M,
                                                        DefM,
                                                        Subst,
                                                        [al_put(Fit61M, D0, true), AllocM, Fstore1],
                                                        TmpId,
                                                        AccKeep,
                                                        NchgKeep
                                                    );
                                                    false -> case ((C2 =:= 108) andalso (Opstr =:= "l.loadx") andalso (is_list(Args) andalso Args =/= [])) of
                                                        true -> Lxf = xa_air_opt_l_fold_loadx_inst(Dsts, Args, Facts, Isrc, Attrs, Ci64M),
                                                        xa_air_opt_l_sr_insts(
                                                            Insts,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            Valtbl,
                                                            Blocks,
                                                            Tag0M,
                                                            Ci64M,
                                                            Cb1M,
                                                            NotB1M,
                                                            DefM,
                                                            Subst,
                                                            Ext1,
                                                            TmpId,
                                                            case (Lxf =:= nil orelse Lxf =:= []) of
                                                                true -> AccKeep;
                                                                false -> xa_air_opt_l_sr_acc(Insts, I, Lxf, Acc, Chg, true)
                                                            end,
                                                            case NchgKeep of
                                                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                                _ ->
                                                                    (not (Lxf =:= nil orelse Lxf =:= []))
                                                            end
                                                        );
                                                        false -> case ((C2 =:= 117) andalso
                                                            (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                            ((Opstr =:= "l.udiv") orelse (Opstr =:= "l.urem")) andalso
                                                            (is_list(Args) andalso Args =/= []) andalso
                                                            al_pairp(al_cdr(Args)) andalso
                                                            (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64")) of
                                                            true -> xa_air_opt_l_sr_unsigned_divrem(
                                                                Insts,
                                                                I,
                                                                N,
                                                                Valtbl,
                                                                Blocks,
                                                                Tag0M,
                                                                Ci64M,
                                                                Cb1M,
                                                                NotB1M,
                                                                DefM,
                                                                Subst,
                                                                Ext1,
                                                                TmpId,
                                                                Acc,
                                                                Chg,
                                                                AccKeep,
                                                                NchgKeep,
                                                                D0,
                                                                Dsts,
                                                                Opstr,
                                                                Args,
                                                                Facts,
                                                                Isrc,
                                                                Attrs,
                                                                Fit61M,
                                                                AllocM,
                                                                Fstore1
                                                            );
                                                            false -> case ((C2 =:= 115) andalso
                                                                (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.srem")) andalso
                                                                (is_list(Args) andalso Args =/= []) andalso
                                                                al_pairp(al_cdr(Args)) andalso
                                                                (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64")) of
                                                                true -> xa_air_opt_l_sr_signed_divrem(
                                                                    Insts,
                                                                    I,
                                                                    N,
                                                                    Valtbl,
                                                                    Blocks,
                                                                    Tag0M,
                                                                    Ci64M,
                                                                    Cb1M,
                                                                    NotB1M,
                                                                    DefM,
                                                                    Subst,
                                                                    Ext1,
                                                                    TmpId,
                                                                    Acc,
                                                                    Chg,
                                                                    AccKeep,
                                                                    NchgKeep,
                                                                    D0,
                                                                    Dsts,
                                                                    Opstr,
                                                                    Args,
                                                                    Facts,
                                                                    Isrc,
                                                                    Attrs,
                                                                    Fit61M,
                                                                    AllocM,
                                                                    Fstore1
                                                                );
                                                                false -> case ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                    (is_list(Args) andalso Args =/= []) andalso
                                                                    al_pairp(al_cdr(Args)) andalso
                                                                    al_truthy(xa_air_opt_l_bin_op_p(Opstr))) of
                                                                    true -> xa_air_opt_l_sr_binop(
                                                                        Insts,
                                                                        I,
                                                                        N,
                                                                        Valtbl,
                                                                        Blocks,
                                                                        Tag0M,
                                                                        Ci64M,
                                                                        Cb1M,
                                                                        NotB1M,
                                                                        DefM,
                                                                        Subst,
                                                                        Ext1,
                                                                        TmpId,
                                                                        Acc,
                                                                        Chg,
                                                                        AccKeep,
                                                                        NchgKeep,
                                                                        D0,
                                                                        Dsts,
                                                                        Opstr,
                                                                        Args,
                                                                        Facts,
                                                                        Isrc,
                                                                        Attrs,
                                                                        Ins_1,
                                                                        Fit61M,
                                                                        AllocM,
                                                                        Fstore1
                                                                    );
                                                                    false -> case (((Opstr =:= "l.add.ovf") orelse (Opstr =:= "l.sub.ovf") orelse (Opstr =:= "l.mul.ovf")) andalso
                                                                        (is_list(Args) andalso Args =/= []) andalso
                                                                        al_pairp(al_cdr(Args))) of
                                                                        true -> xa_air_opt_l_sr_overflow(
                                                                            Insts,
                                                                            I,
                                                                            N,
                                                                            Valtbl,
                                                                            Blocks,
                                                                            Tag0M,
                                                                            Ci64M,
                                                                            Cb1M,
                                                                            NotB1M,
                                                                            DefM,
                                                                            Subst,
                                                                            Ext1,
                                                                            TmpId,
                                                                            AccKeep,
                                                                            NchgKeep,
                                                                            Opstr,
                                                                            Args,
                                                                            D0
                                                                        );
                                                                        false -> case ((is_list(Args) andalso Args =/= []) andalso
                                                                            al_pairp(al_cdr(Args)) andalso
                                                                            al_truthy(xa_air_opt_l_cmp_op_p(Opstr))) of
                                                                            true -> xa_air_opt_l_sr_compare(
                                                                                Insts,
                                                                                I,
                                                                                N,
                                                                                Valtbl,
                                                                                Blocks,
                                                                                Tag0M,
                                                                                Ci64M,
                                                                                Cb1M,
                                                                                NotB1M,
                                                                                DefM,
                                                                                Subst,
                                                                                Ext1,
                                                                                TmpId,
                                                                                Acc,
                                                                                Chg,
                                                                                AccKeep,
                                                                                NchgKeep,
                                                                                D0,
                                                                                Dsts,
                                                                                Opstr,
                                                                                Args,
                                                                                Isrc,
                                                                                Attrs,
                                                                                Ins_1,
                                                                                Fit61M
                                                                            );
                                                                            false -> case ((C2 =:= 115) andalso
                                                                                (Opstr =:= "l.select") andalso
                                                                                (is_list(Args) andalso Args =/= []) andalso
                                                                                al_pairp(al_cdr(Args)) andalso
                                                                                al_pairp(al_cdr(al_cdr(Args)))) of
                                                                                true -> xa_air_opt_l_sr_select(
                                                                                    Insts,
                                                                                    I,
                                                                                    N,
                                                                                    Valtbl,
                                                                                    Blocks,
                                                                                    Tag0M,
                                                                                    Ci64M,
                                                                                    Cb1M,
                                                                                    NotB1M,
                                                                                    DefM,
                                                                                    Subst,
                                                                                    Ext1,
                                                                                    TmpId,
                                                                                    Acc,
                                                                                    Chg,
                                                                                    AccKeep,
                                                                                    NchgKeep,
                                                                                    D0,
                                                                                    Dsts,
                                                                                    Args,
                                                                                    Ins_1,
                                                                                    Fit61M,
                                                                                    AllocM,
                                                                                    Fstore1
                                                                                );
                                                                                false -> case ((C2 =:= 122) andalso
                                                                                    (Opstr =:= "l.zext") andalso
                                                                                    (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                                    (is_list(Args) andalso Args =/= [])) of
                                                                                    true -> xa_air_opt_l_sr_zext(
                                                                                        Insts,
                                                                                        I,
                                                                                        N,
                                                                                        Valtbl,
                                                                                        Blocks,
                                                                                        Tag0M,
                                                                                        Ci64M,
                                                                                        Cb1M,
                                                                                        NotB1M,
                                                                                        DefM,
                                                                                        Subst,
                                                                                        Ext1,
                                                                                        TmpId,
                                                                                        Acc,
                                                                                        Chg,
                                                                                        AccKeep,
                                                                                        NchgKeep,
                                                                                        D0,
                                                                                        Dsts,
                                                                                        Args,
                                                                                        Facts,
                                                                                        Isrc,
                                                                                        Attrs,
                                                                                        Fit61M,
                                                                                        AllocM,
                                                                                        Fstore1
                                                                                    );
                                                                                    false -> case ((C2 =:= 115) andalso
                                                                                        (Opstr =:= "l.sext") andalso
                                                                                        (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                                        (is_list(Args) andalso Args =/= [])) of
                                                                                        true -> xa_air_opt_l_sr_sext(
                                                                                            Insts,
                                                                                            I,
                                                                                            N,
                                                                                            Valtbl,
                                                                                            Blocks,
                                                                                            Tag0M,
                                                                                            Ci64M,
                                                                                            Cb1M,
                                                                                            NotB1M,
                                                                                            DefM,
                                                                                            Subst,
                                                                                            Ext1,
                                                                                            TmpId,
                                                                                            AccKeep,
                                                                                            NchgKeep,
                                                                                            D0,
                                                                                            Args,
                                                                                            Fit61M,
                                                                                            AllocM,
                                                                                            Fstore1
                                                                                        );
                                                                                        false -> case ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                                            (is_list(Args) andalso Args =/= []) andalso
                                                                                            ((Opstr =:= "l.ctz") orelse (Opstr =:= "l.not"))) of
                                                                                            true -> xa_air_opt_l_sr_insts(
                                                                                                Insts,
                                                                                                al_wrap((I + 1)),
                                                                                                N,
                                                                                                Valtbl,
                                                                                                Blocks,
                                                                                                Tag0M,
                                                                                                Ci64M,
                                                                                                Cb1M,
                                                                                                NotB1M,
                                                                                                al_put(DefM, D0, [
                                                                                                    case (Opstr =:= "l.ctz") of
                                                                                                        true -> ctz;
                                                                                                        false -> 'not'
                                                                                                    end,
                                                                                                    al_nth(0, Args)
                                                                                                ]),
                                                                                                Subst,
                                                                                                Ext1,
                                                                                                TmpId,
                                                                                                AccKeep,
                                                                                                NchgKeep
                                                                                            );
                                                                                            false -> xa_air_opt_l_sr_insts(
                                                                                                Insts,
                                                                                                al_wrap((I + 1)),
                                                                                                N,
                                                                                                Valtbl,
                                                                                                Blocks,
                                                                                                Tag0M,
                                                                                                Ci64M,
                                                                                                Cb1M,
                                                                                                NotB1M,
                                                                                                DefM,
                                                                                                Subst,
                                                                                                Ext1,
                                                                                                TmpId,
                                                                                                AccKeep,
                                                                                                NchgKeep
                                                                                            )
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

%% Records high-level constant definitions and marks blocks containing h.case.
% local
% -spec xa_air_opt_l_sr_high(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_high(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Op, Opstr, C2, Args, Facts, Isrc, Attrs, Ins, SubChg, Fit61M, AllocM, Fstore1) ->
    case ((C2 =:= 99) andalso (Opstr =:= "h.const") andalso (is_list(Args) andalso Args =/= [])) of
        true -> A0 = al_nth(0, Args),
        Atag = xa_air_v_op_tag(A0),
        case ((Atag =:= 'imm-i') andalso al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(A0)))) of
            true -> Nval = xa_air_v_op_arg1(A0),
            Nfacts = xa_air_opt_facts_add(Facts, "fix"),
            Fchg = (not (Nfacts =:= Facts)),
            Nins = case al_truthy(Fchg) of
                true -> xa_air_mk_inst(Dsts, Op, Args, Nfacts, Isrc, Attrs);
                false -> Ins
            end,
            Ndef = al_put(DefM, D0, ['const-fix', Nval]),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                Ndef,
                Subst,
                Ext1,
                TmpId,
                xa_air_opt_l_sr_acc(
                    Insts,
                    I,
                    Nins,
                    Acc,
                    Chg,
                    case SubChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Fchg end
                ),
                case NchgKeep of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Fchg end
            );
            false -> case (Atag =:= 'imm-nil') of
                true -> Ndef_1 = al_put(DefM, D0, ['const-nil']),
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    Tag0M,
                    Ci64M,
                    Cb1M,
                    NotB1M,
                    Ndef_1,
                    Subst,
                    Ext1,
                    TmpId,
                    AccKeep,
                    NchgKeep
                );
                false -> case ((Atag =:= 'imm-t') orelse
                    (Atag =:= 'imm-sym') orelse
                    (Atag =:= 'imm-i') orelse
                    (Atag =:= 'imm-f') orelse
                    (Atag =:= 'imm-str') orelse
                    (Atag =:= 'imm-data')) of
                    true -> Ndef_2 = al_put(DefM, D0, ['const-non-nil']),
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Tag0M,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        Ndef_2,
                        Subst,
                        Ext1,
                        TmpId,
                        AccKeep,
                        NchgKeep
                    );
                    false -> xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Tag0M,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        DefM,
                        Subst,
                        Ext1,
                        TmpId,
                        AccKeep,
                        NchgKeep
                    )
                end
            end
        end;
        false -> case ((C2 =:= 99) andalso (Opstr =:= "h.case")) of
            true -> xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                [
                    Fit61M,
                    al_put(case (AllocM =:= nil orelse AllocM =:= []) of
                        true -> #{};
                        false -> AllocM
                    end, "__hcase__", true),
                    Fstore1
                ],
                TmpId,
                AccKeep,
                NchgKeep
            );
            false -> xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                Ext1,
                TmpId,
                AccKeep,
                NchgKeep
            )
        end
    end.

%% Folds fixnum and nil bit patterns and records facts for remaining l.val.bits.
% local
% -spec xa_air_opt_l_sr_val_bits(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_val_bits(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Args, Facts, Isrc, Attrs, Ins, Fit61M, AllocM, Fstore1) ->
    A0 = al_nth(0, Args),
    A0IsVar = (xa_air_v_op_tag(A0) =:= var),
    D = case al_truthy(A0IsVar) of
        true -> maps:get(xa_air_v_op_arg1(A0), DefM, nil);
        false -> nil
    end,
    case ((not (D =:= nil orelse D =:= [])) andalso (al_car(D) =:= 'fix-word')) of
        true -> WOp = al_nth(1, D),
        case al_truthy(xa_air_opt_l_op_tag0_p(WOp, Tag0M)) of
            true ->
                Cr = xa_air_opt_l_copy_to_op(D0, WOp, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                Next = [al_nth(4, Cr), AllocM, Fstore1],
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    al_nth(1, Cr),
                    al_nth(2, Cr),
                    Cb1M,
                    NotB1M,
                    al_nth(3, Cr),
                    al_nth(0, Cr),
                    Next,
                    TmpId,
                    xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                    true
                );
            false ->
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    al_put(Tag0M, D0, true),
                    Ci64M,
                    Cb1M,
                    NotB1M,
                    al_put(DefM, D0, ['val-bits', A0]),
                    Subst,
                    Ext1,
                    TmpId,
                    AccKeep,
                    NchgKeep
                )
        end;
        false -> case ((not (D =:= nil orelse D =:= [])) andalso (al_car(D) =:= 'const-fix')) of
            true -> W = (al_nth(1, D) * 8),
            Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', W], ['imm-i', 0]], Facts, Isrc, Attrs),
            Nsubst = al_put(Subst, D0, ['imm-i', W]),
            Nci64 = al_put(Ci64M, D0, W),
            Ntag0 = al_put(Tag0M, D0, true),
            Nfit = case al_truthy(xa_air_l_fixnum_fits(W)) of
                true -> al_put(Fit61M, D0, true);
                false -> Fit61M
            end,
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Ntag0,
                Nci64,
                Cb1M,
                NotB1M,
                DefM,
                Nsubst,
                [Nfit, AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                true
            );
            false -> case ((xa_air_v_op_tag(A0) =:= 'imm-nil') orelse
                ((not (D =:= nil orelse D =:= [])) andalso (al_car(D) =:= 'const-nil'))) of
                true -> Nins_1 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 7], ['imm-i', 0]], Facts, Isrc, Attrs),
                Nsubst_1 = al_put(Subst, D0, ['imm-i', 7]),
                Nci64_1 = al_put(Ci64M, D0, 7),
                Nfit_1 = al_put(Fit61M, D0, true),
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    Tag0M,
                    Nci64_1,
                    Cb1M,
                    NotB1M,
                    DefM,
                    Nsubst_1,
                    [Nfit_1, AllocM, Fstore1],
                    TmpId,
                    xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                    true
                );
                false -> case al_truthy(xa_air_opt_l_val_has_fix_p(A0, Valtbl, Blocks)) of
                    true -> Ntag0_1 = al_put(Tag0M, D0, true),
                    Ndef = al_put(DefM, D0, ['val-bits', A0]),
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Ntag0_1,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        Ndef,
                        Subst,
                        Ext1,
                        TmpId,
                        AccKeep,
                        NchgKeep
                    );
                    false -> Ndef_1 = al_put(DefM, D0, ['val-bits', A0]),
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Tag0M,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        Ndef_1,
                        Subst,
                        Ext1,
                        TmpId,
                        AccKeep,
                        NchgKeep
                    )
                end
            end
        end
    end.

%% Cancels a proven fixnum bit round-trip or records the l.fix.word definition.
% local
% -spec xa_air_opt_l_sr_fix_word(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_fix_word(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Op, Args, Facts, Isrc, Attrs, Ins, SubChg, Fit61M) ->
    A0 = al_nth(0, Args),
    A0IsVar = (xa_air_v_op_tag(A0) =:= var),
    D = case al_truthy(A0IsVar) of
        true -> maps:get(xa_air_v_op_arg1(A0), DefM, nil);
        false -> nil
    end,
    case ((not (D =:= nil orelse D =:= [])) andalso
        (al_car(D) =:= 'val-bits') andalso
        al_truthy(xa_air_opt_l_val_has_fix_p(al_nth(1, D), Valtbl, Blocks))) of
        true -> XOp = al_nth(1, D),
        Cr = xa_air_opt_l_copy_to_op(D0, XOp, "val", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
        xa_air_opt_l_sr_insts(
            Insts,
            al_wrap((I + 1)),
            N,
            Valtbl,
            Blocks,
            al_nth(1, Cr),
            al_nth(2, Cr),
            Cb1M,
            NotB1M,
            al_nth(3, Cr),
            al_nth(0, Cr),
            Ext1,
            TmpId,
            xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
            true
        );
        false -> case al_truthy(xa_air_opt_l_op_tag0_p(A0, Tag0M)) of
            true -> HasT0 = xa_air_opt_tags_has_p(Attrs, "tag0"),
            Nattrs = case al_truthy(HasT0) of
                true -> Attrs;
                false -> xa_air_opt_attrs_set(Attrs, "tag0", true)
            end,
            Nins = case al_truthy(HasT0) of
                true -> Ins;
                false -> xa_air_mk_inst(Dsts, Op, Args, Facts, Isrc, Nattrs)
            end,
            Ndef = al_put(DefM, D0, ['fix-word', A0]),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                Ndef,
                Subst,
                Ext1,
                TmpId,
                xa_air_opt_l_sr_acc(
                    Insts,
                    I,
                    Nins,
                    Acc,
                    Chg,
                    case SubChg of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (not al_truthy(HasT0))
                    end
                ),
                case NchgKeep of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        (not al_truthy(HasT0))
                end
            );
            false -> Ndef_1 = al_put(DefM, D0, ['fix-word', A0]),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                Ndef_1,
                Subst,
                Ext1,
                TmpId,
                AccKeep,
                NchgKeep
            )
        end
    end.

%% Forwards a tracked f64 box store to a matching load when available.
% local
% -spec xa_air_opt_l_sr_f64_load(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_f64_load(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Args, Ins, Fit61M, Fstore1) ->
    Fwd = xa_air_opt_l_match_f64_load(Args, Valtbl, DefM, Fstore1),
    case (Fwd =:= nil orelse Fwd =:= []) of
        true ->
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                Ext1,
                TmpId,
                AccKeep,
                NchgKeep
            );
        false ->
            Cr = xa_air_opt_l_copy_to_op(D0, Fwd, "f64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                al_nth(1, Cr),
                al_nth(2, Cr),
                Cb1M,
                NotB1M,
                al_nth(3, Cr),
                al_nth(0, Cr),
                Ext1,
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                true
            )
    end.

%% Folds or lowers unsigned division and remainder by supported positive constants.
% local
% -spec xa_air_opt_l_sr_unsigned_divrem(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_unsigned_divrem(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Opstr, Args, Facts, Isrc, Attrs, Fit61M, AllocM, Fstore1) ->
    A0 = al_nth(0, Args),
    A1 = al_nth(1, Args),
    Ca = xa_air_opt_l_op_const_i64(A0, Ci64M),
    Cb = xa_air_opt_l_op_const_i64(A1, Ci64M),
    D = case (Cb =:= nil orelse Cb =:= []) of
        true -> nil;
        false -> al_cdr(Cb)
    end,
    DOk = ((not (D =:= nil orelse D =:= [])) andalso
        is_number(D) andalso
        (not is_float(D)) andalso
        (D > 0) andalso
        (D < 18446744073709551616)),
    IsRem = (Opstr =:= "l.urem"),
    case (not al_truthy(DOk)) of
        true -> xa_air_opt_l_sr_insts(
            Insts,
            al_wrap((I + 1)),
            N,
            Valtbl,
            Blocks,
            Tag0M,
            Ci64M,
            Cb1M,
            NotB1M,
            DefM,
            Subst,
            Ext1,
            TmpId,
            AccKeep,
            NchgKeep
        );
        false -> case ((not (Ca =:= nil orelse Ca =:= [])) andalso
            is_number(al_cdr(Ca)) andalso
            (not is_float(al_cdr(Ca))) andalso
            (xa_air_opt_u64_wrap(al_cdr(Ca)) >= 0) andalso
            (xa_air_opt_u64_wrap(al_cdr(Ca)) < 18446744073709551616)) of
            true -> Ua = xa_air_opt_u64_wrap(al_cdr(Ca)),
            Urv = case al_truthy(IsRem) of
                true -> al_mod(Ua, D);
                false -> al_div(Ua, D)
            end,
            Rv = xa_air_opt_i64_wrap(Urv),
            Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv], ['imm-i', 0]], Facts, Isrc, Attrs),
            Nsubst = al_put(Subst, D0, ['imm-i', Rv]),
            Nci64 = al_put(Ci64M, D0, Rv),
            Ntag0 = case (al_mod(Rv, 8) == 0) of
                true -> al_put(Tag0M, D0, true);
                false -> Tag0M
            end,
            Nfit = case al_truthy(xa_air_l_fixnum_fits(Rv)) of
                true -> al_put(Fit61M, D0, true);
                false -> Fit61M
            end,
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Ntag0,
                Nci64,
                Cb1M,
                NotB1M,
                DefM,
                Nsubst,
                [Nfit, AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                true
            );
            false -> case (D == 1) of
                true -> case al_truthy(IsRem) of
                    true ->
                        Nins_1 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
                        Nsubst_1 = al_put(Subst, D0, ['imm-i', 0]),
                        Nci64_1 = al_put(Ci64M, D0, 0),
                        Ntag0_1 = al_put(Tag0M, D0, true),
                        Nfit_1 = al_put(Fit61M, D0, true),
                        xa_air_opt_l_sr_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Valtbl,
                            Blocks,
                            Ntag0_1,
                            Nci64_1,
                            Cb1M,
                            NotB1M,
                            DefM,
                            Nsubst_1,
                            [Nfit_1, AllocM, Fstore1],
                            TmpId,
                            xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                            true
                        );
                    false ->
                        Nins_2 = xa_air_mk_inst(Dsts, "l.add", [A0, ['imm-i', 0]], Facts, Isrc, Attrs),
                        Cr = xa_air_opt_l_copy_to_op(D0, A0, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                        xa_air_opt_l_sr_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Valtbl,
                            Blocks,
                            al_nth(1, Cr),
                            al_nth(2, Cr),
                            Cb1M,
                            NotB1M,
                            al_nth(3, Cr),
                            al_nth(0, Cr),
                            [al_nth(4, Cr), AllocM, Fstore1],
                            TmpId,
                            xa_air_opt_l_sr_acc(Insts, I, Nins_2, Acc, Chg, true),
                            true
                        )
                end;
                false -> Acc0 = case al_truthy(Chg) of
                    true -> Acc;
                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                end,
                Sr = xa_air_opt_l_emit_udivrem_sr(IsRem, Dsts, A0, D, Facts, Isrc, Attrs, Valtbl, TmpId, Acc0),
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    Tag0M,
                    Ci64M,
                    Cb1M,
                    NotB1M,
                    DefM,
                    Subst,
                    Ext1,
                    al_cdr(Sr),
                    al_car(Sr),
                    true
                )
            end
        end
    end.

%% Folds or lowers signed division and remainder by supported positive constants.
% local
% -spec xa_air_opt_l_sr_signed_divrem(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_signed_divrem(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Opstr, Args, Facts, Isrc, Attrs, Fit61M, AllocM, Fstore1) ->
    A0 = al_nth(0, Args),
    A1 = al_nth(1, Args),
    Ca = xa_air_opt_l_op_const_i64(A0, Ci64M),
    Cb = xa_air_opt_l_op_const_i64(A1, Ci64M),
    D = case (Cb =:= nil orelse Cb =:= []) of
        true -> nil;
        false -> xa_air_opt_i64_wrap(al_cdr(Cb))
    end,
    DOk = ((not (D =:= nil orelse D =:= [])) andalso
        is_number(D) andalso
        (not is_float(D)) andalso
        (D > 0) andalso
        (D < 9223372036854775808)),
    IsRem = (Opstr =:= "l.srem"),
    case (not al_truthy(DOk)) of
        true -> xa_air_opt_l_sr_insts(
            Insts,
            al_wrap((I + 1)),
            N,
            Valtbl,
            Blocks,
            Tag0M,
            Ci64M,
            Cb1M,
            NotB1M,
            DefM,
            Subst,
            Ext1,
            TmpId,
            AccKeep,
            NchgKeep
        );
        false -> case ((not (Ca =:= nil orelse Ca =:= [])) andalso
            is_number(al_cdr(Ca)) andalso
            (not is_float(al_cdr(Ca)))) of
            true -> Sa = xa_air_opt_i64_wrap(al_cdr(Ca)),
            Rv = case al_truthy(IsRem) of
                true -> xa_air_opt_trunc_srem(Sa, D);
                false -> xa_air_opt_trunc_sdiv(Sa, D)
            end,
            Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv], ['imm-i', 0]], Facts, Isrc, Attrs),
            Nsubst = al_put(Subst, D0, ['imm-i', Rv]),
            Nci64 = al_put(Ci64M, D0, Rv),
            Ntag0 = case (al_mod(Rv, 8) == 0) of
                true -> al_put(Tag0M, D0, true);
                false -> Tag0M
            end,
            Nfit = case al_truthy(xa_air_l_fixnum_fits(Rv)) of
                true -> al_put(Fit61M, D0, true);
                false -> Fit61M
            end,
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Ntag0,
                Nci64,
                Cb1M,
                NotB1M,
                DefM,
                Nsubst,
                [Nfit, AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                true
            );
            false -> case (D == 1) of
                true -> case al_truthy(IsRem) of
                    true ->
                        Nins_1 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
                        Nsubst_1 = al_put(Subst, D0, ['imm-i', 0]),
                        Nci64_1 = al_put(Ci64M, D0, 0),
                        Ntag0_1 = al_put(Tag0M, D0, true),
                        Nfit_1 = al_put(Fit61M, D0, true),
                        xa_air_opt_l_sr_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Valtbl,
                            Blocks,
                            Ntag0_1,
                            Nci64_1,
                            Cb1M,
                            NotB1M,
                            DefM,
                            Nsubst_1,
                            [Nfit_1, AllocM, Fstore1],
                            TmpId,
                            xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                            true
                        );
                    false ->
                        Nins_2 = xa_air_mk_inst(Dsts, "l.add", [A0, ['imm-i', 0]], Facts, Isrc, Attrs),
                        Cr = xa_air_opt_l_copy_to_op(D0, A0, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                        xa_air_opt_l_sr_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Valtbl,
                            Blocks,
                            al_nth(1, Cr),
                            al_nth(2, Cr),
                            Cb1M,
                            NotB1M,
                            al_nth(3, Cr),
                            al_nth(0, Cr),
                            [al_nth(4, Cr), AllocM, Fstore1],
                            TmpId,
                            xa_air_opt_l_sr_acc(Insts, I, Nins_2, Acc, Chg, true),
                            true
                        )
                end;
                false -> Acc0 = case al_truthy(Chg) of
                    true -> Acc;
                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                end,
                Sr = xa_air_opt_l_emit_sdivrem_sr(IsRem, Dsts, A0, D, Facts, Isrc, Attrs, Valtbl, TmpId, Acc0),
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    Tag0M,
                    Ci64M,
                    Cb1M,
                    NotB1M,
                    DefM,
                    Subst,
                    Ext1,
                    al_cdr(Sr),
                    al_car(Sr),
                    true
                )
            end
        end
    end.

%% Tracks tag0, defining operations, and fit61 on binops left unchanged.
% local
% -spec xa_air_opt_l_sr_binop_facts(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_binop_facts(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, AccKeep, NchgKeep, D0, Opstr, Fit61M, AllocM, Fstore1, A0, A1, Ca, Cb) ->
    IsT0 = case (Opstr =:= "l.shl") of
        true -> case case (not (Cb =:= nil orelse Cb =:= [])) of
            true ->
                case al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb))) of
                    true ->
                        ((al_cdr(Cb) band 63) >= 3);
                    false -> nil
                end;
            false -> nil
        end of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                xa_air_opt_l_op_tag0_p(A0, Tag0M)
        end;
        false -> case ((Opstr =:= "l.mul") orelse (Opstr =:= "l.and")) of
            true -> case xa_air_opt_l_op_tag0_p(A0, Tag0M) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_air_opt_l_op_tag0_p(A1, Tag0M) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            (((not (Ca =:= nil orelse Ca =:= [])) andalso (al_mod(al_cdr(Ca), 8) == 0)) orelse
                                ((not (Cb =:= nil orelse Cb =:= [])) andalso (al_mod(al_cdr(Cb), 8) == 0)))
                    end
            end;
            false -> case ((Opstr =:= "l.add") orelse
                (Opstr =:= "l.sub") orelse
                (Opstr =:= "l.or") orelse
                (Opstr =:= "l.xor")) of
                true -> case al_truthy(xa_air_opt_l_op_tag0_p(A0, Tag0M)) of
                    true ->
                        xa_air_opt_l_op_tag0_p(A1, Tag0M);
                    false -> nil
                end;
                false -> nil
            end
        end
    end,
    Ntag0 = case al_truthy(IsT0) of
        true -> al_put(Tag0M, D0, true);
        false -> Tag0M
    end,
    Ndef = case ((Opstr =:= "l.shl") andalso
        (not (Cb =:= nil orelse Cb =:= [])) andalso
        al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb)))) of
        true -> Sh = (al_cdr(Cb) band 63),
        case (Sh =:= 3) of
            true -> al_put(al_put(DefM, D0, [shl, A0, Sh]), "!s3!", true);
            false -> al_put(DefM, D0, [shl, A0, Sh])
        end;
        false -> case ((Opstr =:= "l.add") andalso
            (xa_air_v_op_tag(A0) =:= var) andalso
            (not (Cb =:= nil orelse Cb =:= [])) andalso
            is_number(al_cdr(Cb)) andalso
            (not is_float(al_cdr(Cb))) andalso
            (al_str(xa_air_v_op_type(A0, Valtbl)) =:= "i64")) of
            true -> al_put(DefM, D0, ['add-imm', A0, al_cdr(Cb)]);
            false -> case ((Opstr =:= "l.add") andalso
                (xa_air_v_op_tag(A1) =:= var) andalso
                (not (Ca =:= nil orelse Ca =:= [])) andalso
                is_number(al_cdr(Ca)) andalso
                (not is_float(al_cdr(Ca))) andalso
                (al_str(xa_air_v_op_type(A1, Valtbl)) =:= "i64")) of
                true -> al_put(DefM, D0, ['add-imm', A1, al_cdr(Ca)]);
                false -> case ((Opstr =:= "l.sub") andalso
                    (xa_air_v_op_tag(A0) =:= var) andalso
                    (not (Cb =:= nil orelse Cb =:= [])) andalso
                    is_number(al_cdr(Cb)) andalso
                    (not is_float(al_cdr(Cb))) andalso
                    (al_str(xa_air_v_op_type(A0, Valtbl)) =:= "i64")) of
                    true -> al_put(DefM, D0, ['add-imm', A0, (0 - al_cdr(Cb))]);
                    false -> xa_air_opt_l_sr_record_bit_def(DefM, D0, Opstr, A0, A1, Ca, Cb, Valtbl)
                end
            end
        end
    end,
    IsF61 = case (Opstr =:= "l.sar") of
        true -> case (not (Cb =:= nil orelse Cb =:= [])) of
            true ->
                case al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb))) of
                    true ->
                        ((al_cdr(Cb) band 63) >= 3);
                    false -> nil
                end;
            false -> nil
        end;
        false -> case (Opstr =:= "l.shr") of
            true -> case (not (Cb =:= nil orelse Cb =:= [])) of
                true ->
                    case al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb))) of
                        true ->
                            ((al_cdr(Cb) band 63) >= 4);
                        false -> nil
                    end;
                false -> nil
            end;
            false -> case (Opstr =:= "l.and") of
                true -> case ((not (Ca =:= nil orelse Ca =:= [])) andalso
                    (al_cdr(Ca) >= 0) andalso
                    (al_cdr(Ca) =< 1152921504606846975)) of
                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                    _ ->
                        case ((not (Cb =:= nil orelse Cb =:= [])) andalso
                            (al_cdr(Cb) >= 0) andalso
                            (al_cdr(Cb) =< 1152921504606846975)) of
                            AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                            _ ->
                                case al_truthy(xa_air_opt_l_op_fit61_p(A0, Fit61M, Valtbl)) of
                                    true ->
                                        xa_air_opt_l_op_fit61_p(A1, Fit61M, Valtbl);
                                    false -> nil
                                end
                        end
                end;
                false -> case ((Opstr =:= "l.or") orelse (Opstr =:= "l.xor")) of
                    true -> case al_truthy(xa_air_opt_l_op_fit61_p(A0, Fit61M, Valtbl)) of
                        true ->
                            xa_air_opt_l_op_fit61_p(A1, Fit61M, Valtbl);
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end,
    Nfit = case al_truthy(IsF61) of
        true -> al_put(Fit61M, D0, true);
        false -> Fit61M
    end,
    Next = case (Nfit =:= Fit61M) of
        true -> Ext1;
        false -> [Nfit, AllocM, Fstore1]
    end,
    xa_air_opt_l_sr_insts(
        Insts,
        al_wrap((I + 1)),
        N,
        Valtbl,
        Blocks,
        Ntag0,
        Ci64M,
        Cb1M,
        NotB1M,
        Ndef,
        Subst,
        Next,
        TmpId,
        AccKeep,
        NchgKeep
    ).

%% Applies tag and shift rewrites before falling back to binop fact tracking.
% local
% -spec xa_air_opt_l_sr_binop_bits(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_binop_bits(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Opstr, Facts, Isrc, Attrs, Ins, Fit61M, AllocM, Fstore1, A0, A1, Ca, Cb) ->
    case ((Opstr =:= "l.and") andalso
        (((not (Cb =:= nil orelse Cb =:= [])) andalso
                (al_cdr(Cb) == 7) andalso
                (not al_null(xa_air_opt_l_match_tag_valbits(A0, DefM)))) orelse
            ((not (Ca =:= nil orelse Ca =:= [])) andalso
                (al_cdr(Ca) == 7) andalso
                (not al_null(xa_air_opt_l_match_tag_valbits(A1, DefM)))))) of
        true -> Tv = case ((not (Cb =:= nil orelse Cb =:= [])) andalso (al_cdr(Cb) == 7)) of
            true -> xa_air_opt_l_match_tag_valbits(A0, DefM);
            false -> xa_air_opt_l_match_tag_valbits(A1, DefM)
        end,
        Rv = al_cdr(Tv),
        Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv], ['imm-i', 0]], Facts, Isrc, Attrs),
        Nsubst = al_put(Subst, D0, ['imm-i', Rv]),
        Nci64 = al_put(Ci64M, D0, Rv),
        Nfit = al_put(Fit61M, D0, true),
        xa_air_opt_l_sr_insts(
            Insts,
            al_wrap((I + 1)),
            N,
            Valtbl,
            Blocks,
            Tag0M,
            Nci64,
            Cb1M,
            NotB1M,
            DefM,
            Nsubst,
            [Nfit, AllocM, Fstore1],
            TmpId,
            xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
            true
        );
        false -> case ((Opstr =:= "l.and") andalso
            (((not (Cb =:= nil orelse Cb =:= [])) andalso
                    (al_cdr(Cb) >= 0) andalso
                    (al_cdr(Cb) =< 7) andalso
                    al_truthy(xa_air_opt_l_op_tag0_p(A0, Tag0M))) orelse
                ((not (Ca =:= nil orelse Ca =:= [])) andalso
                    (al_cdr(Ca) >= 0) andalso
                    (al_cdr(Ca) =< 7) andalso
                    al_truthy(xa_air_opt_l_op_tag0_p(A1, Tag0M))))) of
            true -> Nins_1 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
            Nsubst_1 = al_put(Subst, D0, ['imm-i', 0]),
            Nci64_1 = al_put(Ci64M, D0, 0),
            Ntag0 = al_put(Tag0M, D0, true),
            Nfit_1 = al_put(Fit61M, D0, true),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Ntag0,
                Nci64_1,
                Cb1M,
                NotB1M,
                DefM,
                Nsubst_1,
                [Nfit_1, AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                true
            );
            false -> case ((Opstr =:= "l.sar") andalso
                (not (Cb =:= nil orelse Cb =:= [])) andalso
                (al_cdr(Cb) == 3) andalso
                (xa_air_v_op_tag(A0) =:= var) andalso
                al_truthy(begin
                    Da0 = maps:get(xa_air_v_op_arg1(A0), DefM, nil),
                    case (not (Da0 =:= nil orelse Da0 =:= [])) of
                        true ->
                            case (al_car(Da0) =:= shl) of
                                true ->
                                    case (al_nth(2, Da0) == 3) of
                                        true ->
                                            xa_air_opt_l_op_fit61_p(al_nth(1, Da0), Fit61M, Valtbl);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
                end)) of
                true -> XOp = al_nth(1, maps:get(xa_air_v_op_arg1(A0), DefM, nil)),
                Cr = xa_air_opt_l_copy_to_op(D0, XOp, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    al_nth(1, Cr),
                    al_nth(2, Cr),
                    Cb1M,
                    NotB1M,
                    al_nth(3, Cr),
                    al_nth(0, Cr),
                    [al_nth(4, Cr), AllocM, Fstore1],
                    TmpId,
                    xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                    true
                );
                false -> case ((Opstr =:= "l.mul") andalso
                    (((not (Cb =:= nil orelse Cb =:= [])) andalso (xa_air_opt_pow2_exp(al_cdr(Cb)) >= 1)) orelse
                        ((not (Ca =:= nil orelse Ca =:= [])) andalso (xa_air_opt_pow2_exp(al_cdr(Ca)) >= 1)))) of
                    true -> RightP = ((not (Cb =:= nil orelse Cb =:= [])) andalso (xa_air_opt_pow2_exp(al_cdr(Cb)) >= 1)),
                    XOp_1 = case al_truthy(RightP) of
                        true -> A0;
                        false -> A1
                    end,
                    K = xa_air_opt_pow2_exp(
                        case al_truthy(RightP) of
                            true -> al_cdr(Cb);
                            false -> al_cdr(Ca)
                        end
                    ),
                    Nins_2 = xa_air_mk_inst(Dsts, "l.shl", [XOp_1, ['imm-i', K]], Facts, Isrc, Attrs),
                    IsT0 = case (K >= 3) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_opt_l_op_tag0_p(XOp_1, Tag0M)
                    end,
                    Ntag0_1 = case al_truthy(IsT0) of
                        true -> al_put(Tag0M, D0, true);
                        false -> Tag0M
                    end,
                    Ndef = al_put(DefM, D0, [shl, XOp_1, K]),
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Ntag0_1,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        Ndef,
                        Subst,
                        Ext1,
                        TmpId,
                        xa_air_opt_l_sr_acc(Insts, I, Nins_2, Acc, Chg, true),
                        true
                    );
                    false -> case (not al_null(xa_air_opt_l_match_mul_k(Opstr, A0, A1, Ca, Cb, DefM, Tag0M))) of
                        true -> xa_air_opt_l_sr_mul_k(
                            Insts,
                            I,
                            N,
                            Valtbl,
                            Blocks,
                            Tag0M,
                            Ci64M,
                            Cb1M,
                            NotB1M,
                            DefM,
                            Subst,
                            Ext1,
                            TmpId,
                            Acc,
                            Chg,
                            D0,
                            Dsts,
                            Facts,
                            Isrc,
                            Attrs,
                            xa_air_opt_l_match_mul_k(Opstr, A0, A1, Ca, Cb, DefM, Tag0M)
                        );
                        false -> case (not al_null(xa_air_opt_l_match_bit_reassoc(Opstr, A0, A1, Ca, Cb, DefM, Tag0M))) of
                            true -> Br = xa_air_opt_l_match_bit_reassoc(Opstr, A0, A1, Ca, Cb, DefM, Tag0M),
                            Bk = al_car(Br),
                            Bx = al_nth(1, Br),
                            Bv = al_nth(2, Br),
                            case (Bk =:= const) of
                                true -> Nins_3 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Bv], ['imm-i', 0]], Facts, Isrc, Attrs),
                                xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    case (al_mod(Bv, 8) == 0) of
                                        true -> al_put(Tag0M, D0, true);
                                        false -> Tag0M
                                    end,
                                    al_put(Ci64M, D0, Bv),
                                    Cb1M,
                                    NotB1M,
                                    DefM,
                                    al_put(Subst, D0, ['imm-i', Bv]),
                                    [
                                        case al_truthy(xa_air_l_fixnum_fits(Bv)) of
                                            true -> al_put(Fit61M, D0, true);
                                            false -> Fit61M
                                        end,
                                        AllocM,
                                        Fstore1
                                    ],
                                    TmpId,
                                    xa_air_opt_l_sr_acc(Insts, I, Nins_3, Acc, Chg, true),
                                    true
                                );
                                false -> case (Bk =:= copy) of
                                    true -> Cr_1 = xa_air_opt_l_copy_to_op(D0, Bx, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                    xa_air_opt_l_sr_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Valtbl,
                                        Blocks,
                                        al_nth(1, Cr_1),
                                        al_nth(2, Cr_1),
                                        Cb1M,
                                        NotB1M,
                                        al_nth(3, Cr_1),
                                        al_nth(0, Cr_1),
                                        [al_nth(4, Cr_1), AllocM, Fstore1],
                                        TmpId,
                                        xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                                        true
                                    );
                                    false -> Nins_4 = xa_air_mk_inst(Dsts, Opstr, [Bx, ['imm-i', Bv]], Facts, Isrc, Attrs),
                                    Ndef_1 = xa_air_opt_l_sr_record_bit_def(DefM, D0, Opstr, Bx, ['imm-i', Bv], nil, al_cons(true, Bv), Valtbl),
                                    Nt0 = case (((Opstr =:= "l.shl") andalso (Bv >= 3)) orelse
                                        ((Opstr =:= "l.and") andalso (al_mod(Bv, 8) == 0))) of
                                        true -> al_put(Tag0M, D0, true);
                                        false -> Tag0M
                                    end,
                                    xa_air_opt_l_sr_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Valtbl,
                                        Blocks,
                                        Nt0,
                                        Ci64M,
                                        Cb1M,
                                        NotB1M,
                                        Ndef_1,
                                        Subst,
                                        Ext1,
                                        TmpId,
                                        xa_air_opt_l_sr_acc(Insts, I, Nins_4, Acc, Chg, true),
                                        true
                                    )
                                end
                            end;
                            false -> case (not al_null(xa_air_opt_l_match_ctz_bit(Opstr, A0, A1, DefM, Valtbl))) of
                                true -> Cm = xa_air_opt_l_match_ctz_bit(Opstr, A0, A1, DefM, Valtbl),
                                WOp = al_cdr(Cm),
                                Tr = xa_air_opt_fresh_var("_sr_bt_", TmpId, Valtbl),
                                Tv_1 = al_car(Tr),
                                I1 = xa_air_mk_inst(
                                    [[Tv_1, "i64"]],
                                    case (al_car(Cm) =:= 'set-low0') of
                                        true -> "l.add";
                                        false -> "l.sub"
                                    end,
                                    [WOp, ['imm-i', 1]],
                                    nil,
                                    Isrc,
                                    nil
                                ),
                                I2 = xa_air_mk_inst(Dsts, Opstr, [WOp, [var, Tv_1]], Facts, Isrc, Attrs),
                                Acc0 = case al_truthy(Chg) of
                                    true -> Acc;
                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                end,
                                xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    DefM,
                                    Subst,
                                    Ext1,
                                    al_cdr(Tr),
                                    [I2 | al_cons(I1, Acc0)],
                                    true
                                );
                                false -> xa_air_opt_l_sr_binop_facts(
                                    Insts,
                                    I,
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    DefM,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    AccKeep,
                                    NchgKeep,
                                    D0,
                                    Opstr,
                                    Fit61M,
                                    AllocM,
                                    Fstore1,
                                    A0,
                                    A1,
                                    Ca,
                                    Cb
                                )
                            end
                        end
                    end
                end
            end
        end
    end.

%% Folds raw integer binops and applies algebraic identities and reassociation first.
% local
% -spec xa_air_opt_l_sr_binop(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_binop(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Opstr, Args, Facts, Isrc, Attrs, Ins, Fit61M, AllocM, Fstore1) ->
    A0 = al_nth(0, Args),
    A1 = al_nth(1, Args),
    Ca = xa_air_opt_l_op_const_i64(A0, Ci64M),
    Cb = xa_air_opt_l_op_const_i64(A1, Ci64M),
    Cfold = case ((not (Ca =:= nil orelse Ca =:= [])) andalso (not (Cb =:= nil orelse Cb =:= []))) of
        true -> xa_air_opt_l_eval_bin(Opstr, al_cdr(Ca), al_cdr(Cb));
        false -> nil
    end,
    AddRe = case ((Cfold =:= nil orelse Cfold =:= []) andalso ((Opstr =:= "l.add") orelse (Opstr =:= "l.sub"))) of
        true -> xa_air_opt_l_match_add_imm(Opstr, A0, A1, Ca, Cb, DefM);
        false -> nil
    end,
    case (not (Cfold =:= nil orelse Cfold =:= [])) of
        true -> Rv = al_cdr(Cfold),
        Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv], ['imm-i', 0]], Facts, Isrc, Attrs),
        Nsubst = al_put(Subst, D0, ['imm-i', Rv]),
        Nci64 = al_put(Ci64M, D0, Rv),
        Ntag0 = case (al_mod(Rv, 8) == 0) of
            true -> al_put(Tag0M, D0, true);
            false -> Tag0M
        end,
        Nfit = case al_truthy(xa_air_l_fixnum_fits(Rv)) of
            true -> al_put(Fit61M, D0, true);
            false -> Fit61M
        end,
        xa_air_opt_l_sr_insts(
            Insts,
            al_wrap((I + 1)),
            N,
            Valtbl,
            Blocks,
            Ntag0,
            Nci64,
            Cb1M,
            NotB1M,
            DefM,
            Nsubst,
            [Nfit, AllocM, Fstore1],
            TmpId,
            xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
            true
        );
        false -> case (((Opstr =:= "l.mul") andalso
                (((not (Ca =:= nil orelse Ca =:= [])) andalso (al_cdr(Ca) == 0)) orelse
                    ((not (Cb =:= nil orelse Cb =:= [])) andalso (al_cdr(Cb) == 0)))) orelse
            ((Opstr =:= "l.and") andalso
                (((not (Ca =:= nil orelse Ca =:= [])) andalso (al_cdr(Ca) == 0)) orelse
                    ((not (Cb =:= nil orelse Cb =:= [])) andalso (al_cdr(Cb) == 0)))) orelse
            (((Opstr =:= "l.sub") orelse (Opstr =:= "l.xor")) andalso
                (xa_air_v_op_tag(A0) =:= var) andalso
                (xa_air_v_op_tag(A1) =:= var) andalso
                (xa_air_v_op_arg1(A0) =:= xa_air_v_op_arg1(A1)))) of
            true -> Nins_1 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
            Nsubst_1 = al_put(Subst, D0, ['imm-i', 0]),
            Nci64_1 = al_put(Ci64M, D0, 0),
            Ntag0_1 = al_put(Tag0M, D0, true),
            Nfit_1 = al_put(Fit61M, D0, true),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Ntag0_1,
                Nci64_1,
                Cb1M,
                NotB1M,
                DefM,
                Nsubst_1,
                [Nfit_1, AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                true
            );
            false -> case ((((Opstr =:= "l.add") orelse
                        (Opstr =:= "l.sub") orelse
                        (Opstr =:= "l.or") orelse
                        (Opstr =:= "l.xor")) andalso
                    (not (Cb =:= nil orelse Cb =:= [])) andalso
                    (al_cdr(Cb) == 0)) orelse
                (((Opstr =:= "l.shl") orelse (Opstr =:= "l.sar") orelse (Opstr =:= "l.shr")) andalso
                    (not (Cb =:= nil orelse Cb =:= [])) andalso
                    al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb))) andalso
                    ((al_cdr(Cb) band 63) =:= 0)) orelse
                ((Opstr =:= "l.mul") andalso (not (Cb =:= nil orelse Cb =:= [])) andalso (al_cdr(Cb) == 1)) orelse
                ((Opstr =:= "l.and") andalso (not (Cb =:= nil orelse Cb =:= [])) andalso (al_cdr(Cb) == -1)) orelse
                (((Opstr =:= "l.and") orelse (Opstr =:= "l.or")) andalso
                    (xa_air_v_op_tag(A0) =:= var) andalso
                    (xa_air_v_op_tag(A1) =:= var) andalso
                    (xa_air_v_op_arg1(A0) =:= xa_air_v_op_arg1(A1)))) of
                true -> Cr = xa_air_opt_l_copy_to_op(D0, A0, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    al_nth(1, Cr),
                    al_nth(2, Cr),
                    Cb1M,
                    NotB1M,
                    al_nth(3, Cr),
                    al_nth(0, Cr),
                    [al_nth(4, Cr), AllocM, Fstore1],
                    TmpId,
                    xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                    true
                );
                false -> case ((((Opstr =:= "l.add") orelse (Opstr =:= "l.or") orelse (Opstr =:= "l.xor")) andalso
                        (not (Ca =:= nil orelse Ca =:= [])) andalso
                        (al_cdr(Ca) == 0)) orelse
                    ((Opstr =:= "l.mul") andalso (not (Ca =:= nil orelse Ca =:= [])) andalso (al_cdr(Ca) == 1)) orelse
                    ((Opstr =:= "l.and") andalso (not (Ca =:= nil orelse Ca =:= [])) andalso (al_cdr(Ca) == -1))) of
                    true -> Cr_1 = xa_air_opt_l_copy_to_op(D0, A1, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        al_nth(1, Cr_1),
                        al_nth(2, Cr_1),
                        Cb1M,
                        NotB1M,
                        al_nth(3, Cr_1),
                        al_nth(0, Cr_1),
                        [al_nth(4, Cr_1), AllocM, Fstore1],
                        TmpId,
                        xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                        true
                    );
                    false -> case (not (AddRe =:= nil orelse AddRe =:= [])) of
                        true -> XOp = al_nth(0, AddRe),
                        Comb = al_nth(1, AddRe),
                        case (Comb == 0) of
                            true ->
                                Cr_2 = xa_air_opt_l_copy_to_op(D0, XOp, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    al_nth(1, Cr_2),
                                    al_nth(2, Cr_2),
                                    Cb1M,
                                    NotB1M,
                                    al_nth(3, Cr_2),
                                    al_nth(0, Cr_2),
                                    [al_nth(4, Cr_2), AllocM, Fstore1],
                                    TmpId,
                                    xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                                    true
                                );
                            false ->
                                UseSub = ((Comb < 0) andalso (Comb >= -2147483647)),
                                Nins_2 = case al_truthy(UseSub) of
                                    true -> xa_air_mk_inst(Dsts, "l.sub", [XOp, ['imm-i', (0 - Comb)]], Facts, Isrc, Attrs);
                                    false -> xa_air_mk_inst(Dsts, "l.add", [XOp, ['imm-i', Comb]], Facts, Isrc, Attrs)
                                end,
                                IsT0 = case al_truthy(xa_air_opt_l_op_tag0_p(XOp, Tag0M)) of
                                    true ->
                                        (al_mod(Comb, 8) == 0);
                                    false -> nil
                                end,
                                Ntag0_2 = case al_truthy(IsT0) of
                                    true -> al_put(Tag0M, D0, true);
                                    false -> Tag0M
                                end,
                                Ndef = al_put(DefM, D0, ['add-imm', XOp, Comb]),
                                xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Ntag0_2,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    Ndef,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    xa_air_opt_l_sr_acc(Insts, I, Nins_2, Acc, Chg, true),
                                    true
                                )
                        end;
                        false -> xa_air_opt_l_sr_binop_bits(
                            Insts,
                            I,
                            N,
                            Valtbl,
                            Blocks,
                            Tag0M,
                            Ci64M,
                            Cb1M,
                            NotB1M,
                            DefM,
                            Subst,
                            Ext1,
                            TmpId,
                            Acc,
                            Chg,
                            AccKeep,
                            NchgKeep,
                            D0,
                            Dsts,
                            Opstr,
                            Facts,
                            Isrc,
                            Attrs,
                            Ins,
                            Fit61M,
                            AllocM,
                            Fstore1,
                            A0,
                            A1,
                            Ca,
                            Cb
                        )
                    end
                end
            end
        end
    end.

%% Folds integer comparisons and tracks direct or negated b1 equivalents.
% local
% -spec xa_air_opt_l_sr_compare(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_compare(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Opstr, Args, Isrc, Attrs, Ins, Fit61M) ->
    A0 = al_nth(0, Args),
    A1 = al_nth(1, Args),
    Ca = xa_air_opt_l_op_const_i64(A0, Ci64M),
    Cb = xa_air_opt_l_op_const_i64(A1, Ci64M),
    Res = case ((xa_air_v_op_tag(A0) =:= var) andalso
        (xa_air_v_op_tag(A1) =:= var) andalso
        (xa_air_v_op_arg1(A0) =:= xa_air_v_op_arg1(A1))) of
        true -> xa_air_opt_l_same_cmp_truth(Opstr);
        false -> case ((not (Ca =:= nil orelse Ca =:= [])) andalso
            (not (Cb =:= nil orelse Cb =:= [])) andalso
            al_truthy(xa_air_l_fixnum_fits(al_cdr(Ca))) andalso
            al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb)))) of
            true -> xa_air_opt_l_eval_cmp(Opstr, al_cdr(Ca), al_cdr(Cb));
            false -> nil
        end
    end,
    case (not (Res =:= nil orelse Res =:= [])) of
        true ->
            Truth = al_cdr(Res),
            Nins = xa_air_opt_l_b1_fold_inst(Dsts, Isrc, Attrs, Truth),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                al_put(Cb1M, D0, case al_truthy(Truth) of
                    true -> '$alien:sym:true';
                    false -> '$alien:sym:false'
                end),
                NotB1M,
                DefM,
                Subst,
                Ext1,
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                true
            );
        false ->
            Zb = xa_air_opt_l_match_zext_b1(Opstr, A0, A1, Ca, Cb, DefM),
            Eq7v = case (Zb =:= nil orelse Zb =:= []) of
                true -> xa_air_opt_match_eq7_var(Opstr, Args);
                false -> nil
            end,
            Vb = case (Eq7v =:= nil orelse Eq7v =:= []) of
                true -> nil;
                false -> maps:get(Eq7v, DefM, nil)
            end,
            SelOp = case ((not (Vb =:= nil orelse Vb =:= [])) andalso
                (al_car(Vb) =:= 'val-bits') andalso
                (xa_air_v_op_tag(al_nth(1, Vb)) =:= var)) of
                true -> maps:get(xa_air_v_op_arg1(al_nth(1, Vb)), DefM, nil);
                false -> nil
            end,
            Shl3R = case ((Zb =:= nil orelse Zb =:= []) andalso
                (SelOp =:= nil orelse SelOp =:= []) andalso
                (al_len(Opstr) =:= 4) andalso
                maps:is_key("!s3!", DefM)) of
                true -> xa_air_opt_l_sr_cmp_shl3(Opstr, A0, A1, Ca, Cb, Attrs, DefM, Fit61M, Valtbl, Blocks);
                false -> nil
            end,
            DefM1 = case (is_list(Shl3R) andalso Shl3R =/= []) of
                true -> al_car(Shl3R);
                false -> DefM
            end,
            Shl3 = case (is_list(Shl3R) andalso Shl3R =/= []) of
                true -> al_cdr(Shl3R);
                false -> nil
            end,
            case ((is_list(Zb) andalso Zb =/= []) andalso al_truthy(al_cdr(Zb))) of
                true -> xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    Tag0M,
                    Ci64M,
                    Cb1M,
                    NotB1M,
                    DefM,
                    al_put(Subst, D0, al_car(Zb)),
                    Ext1,
                    TmpId,
                    xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                    true
                );
                false -> case (is_list(Zb) andalso Zb =/= []) of
                    true -> xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Tag0M,
                        Ci64M,
                        Cb1M,
                        al_put(NotB1M, D0, al_car(Zb)),
                        DefM,
                        Subst,
                        Ext1,
                        TmpId,
                        AccKeep,
                        NchgKeep
                    );
                    false -> case ((not (SelOp =:= nil orelse SelOp =:= [])) andalso
                        (al_car(SelOp) =:= 'select-bool') andalso
                        (xa_air_v_op_tag(al_nth(1, SelOp)) =:= var)) of
                        true -> FlagOp = al_nth(1, SelOp),
                        TIsNil = al_nth(2, SelOp),
                        IsEq = (Opstr =:= "l.eq"),
                        case (IsEq =:= TIsNil) of
                            true ->
                                Cr = xa_air_opt_l_copy_to_op(D0, FlagOp, "b1", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    al_nth(1, Cr),
                                    al_nth(2, Cr),
                                    Cb1M,
                                    NotB1M,
                                    al_nth(3, Cr),
                                    al_nth(0, Cr),
                                    Ext1,
                                    TmpId,
                                    xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                                    true
                                );
                            false ->
                                xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    al_put(NotB1M, D0, FlagOp),
                                    DefM,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    AccKeep,
                                    NchgKeep
                                )
                        end;
                        false -> case ((is_list(Shl3) andalso Shl3 =/= []) andalso (al_car(Shl3) =:= const)) of
                            true -> xa_air_opt_l_sr_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Valtbl,
                                Blocks,
                                Tag0M,
                                Ci64M,
                                al_put(Cb1M, D0, case al_truthy(al_cdr(Shl3)) of
                                    true -> '$alien:sym:true';
                                    false -> '$alien:sym:false'
                                end),
                                NotB1M,
                                DefM1,
                                Subst,
                                Ext1,
                                TmpId,
                                xa_air_opt_l_sr_acc(
                                    Insts,
                                    I,
                                    xa_air_opt_l_b1_fold_inst(Dsts, Isrc, nil, al_cdr(Shl3)),
                                    Acc,
                                    Chg,
                                    true
                                ),
                                true
                            );
                            false -> case ((is_list(Shl3) andalso Shl3 =/= []) andalso (al_car(Shl3) =:= cmp)) of
                                true -> xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    DefM1,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    xa_air_opt_l_sr_acc(
                                        Insts,
                                        I,
                                        xa_air_mk_inst(Dsts, al_nth(1, Shl3), [al_nth(2, Shl3), al_nth(3, Shl3)], nil, Isrc, nil),
                                        Acc,
                                        Chg,
                                        true
                                    ),
                                    true
                                );
                                false -> xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    DefM1,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    AccKeep,
                                    NchgKeep
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Eliminates constant selects or records boolean and fit61 facts about their arms.
% local
% -spec xa_air_opt_l_sr_select(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_select(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Args, Ins, Fit61M, AllocM, Fstore1) ->
    COp = al_nth(0, Args),
    Cv = case (xa_air_v_op_tag(COp) =:= var) of
        true -> maps:get(xa_air_v_op_arg1(COp), Cb1M, nil);
        false -> nil
    end,
    case (not (Cv =:= nil orelse Cv =:= [])) of
        true ->
            Arm = case (Cv =:= '$alien:sym:true') of
                true -> al_nth(1, Args);
                false -> al_nth(2, Args)
            end,
            Cr = xa_air_opt_l_copy_to_op(
                D0,
                Arm,
                al_str(xa_air_v_dst_type(al_car(Dsts))),
                Valtbl,
                Tag0M,
                Ci64M,
                DefM,
                Fit61M,
                Subst
            ),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                al_nth(1, Cr),
                al_nth(2, Cr),
                Cb1M,
                NotB1M,
                al_nth(3, Cr),
                al_nth(0, Cr),
                [al_nth(4, Cr), AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                true
            );
        false ->
            Tk = xa_air_opt_val_kind(al_nth(1, Args), DefM),
            Fk = xa_air_opt_val_kind(al_nth(2, Args), DefM),
            Ndef = case ((not (Tk =:= nil orelse Tk =:= [])) andalso
                (not (Fk =:= nil orelse Fk =:= [])) andalso
                (not (Tk =:= Fk))) of
                true -> al_put(DefM, D0, ['select-bool', COp, (Tk =:= 'k-nil')]);
                false -> DefM
            end,
            Nfit = case ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                al_truthy(xa_air_opt_l_op_fit61_p(al_nth(1, Args), Fit61M, Valtbl)) andalso
                al_truthy(xa_air_opt_l_op_fit61_p(al_nth(2, Args), Fit61M, Valtbl))) of
                true -> al_put(Fit61M, D0, true);
                false -> Fit61M
            end,
            Next = case (Nfit =:= Fit61M) of
                true -> Ext1;
                false -> [Nfit, AllocM, Fstore1]
            end,
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                Ndef,
                Subst,
                Next,
                TmpId,
                AccKeep,
                NchgKeep
            )
    end.

%% Folds zero-extended b1 constants and tracks the width of narrow extensions.
% local
% -spec xa_air_opt_l_sr_zext(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_zext(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, Args, Facts, Isrc, Attrs, Fit61M, AllocM, Fstore1) ->
    SOp = case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') of
        true -> al_nth(1, Args);
        false -> al_car(Args)
    end,
    Cv = case ((not (SOp =:= nil orelse SOp =:= [])) andalso (xa_air_v_op_tag(SOp) =:= var)) of
        true -> maps:get(xa_air_v_op_arg1(SOp), Cb1M, nil);
        false -> nil
    end,
    case (Cv =:= nil orelse Cv =:= []) of
        true ->
            Sty = case (SOp =:= nil orelse SOp =:= []) of
                true -> nil;
                false -> al_str(xa_air_v_op_type(SOp, Valtbl))
            end,
            IsSmall = ((Sty =:= "b1") orelse (Sty =:= "i8") orelse (Sty =:= "i16") orelse (Sty =:= "i32")),
            Nfit = case al_truthy(IsSmall) of
                true -> al_put(Fit61M, D0, true);
                false -> Fit61M
            end,
            Ndef = case ((Sty =:= "b1") andalso (xa_air_v_op_tag(SOp) =:= var)) of
                true -> al_put(DefM, D0, ['zext-b1', SOp]);
                false -> DefM
            end,
            Next = case (Nfit =:= Fit61M) of
                true -> Ext1;
                false -> [Nfit, AllocM, Fstore1]
            end,
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                Ndef,
                Subst,
                Next,
                TmpId,
                AccKeep,
                NchgKeep
            );
        false ->
            Rv = case (Cv =:= '$alien:sym:true') of
                true -> 1;
                false -> 0
            end,
            Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv], ['imm-i', 0]], Facts, Isrc, Attrs),
            Nsubst = al_put(Subst, D0, ['imm-i', Rv]),
            Nci64 = al_put(Ci64M, D0, Rv),
            Nfit_1 = al_put(Fit61M, D0, true),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Nci64,
                Cb1M,
                NotB1M,
                DefM,
                Nsubst,
                [Nfit_1, AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                true
            )
    end.

%% Marks narrow sign extensions as fitting within a signed fixnum.
% local
% -spec xa_air_opt_l_sr_sext(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_sext(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, AccKeep, NchgKeep, D0, Args, Fit61M, AllocM, Fstore1) ->
    SOp = case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') of
        true -> al_nth(1, Args);
        false -> al_car(Args)
    end,
    Sty = case (SOp =:= nil orelse SOp =:= []) of
        true -> nil;
        false -> al_str(xa_air_v_op_type(SOp, Valtbl))
    end,
    IsSmall = ((Sty =:= "i8") orelse (Sty =:= "i16") orelse (Sty =:= "i32")),
    Nfit = case al_truthy(IsSmall) of
        true -> al_put(Fit61M, D0, true);
        false -> Fit61M
    end,
    Next = case (Nfit =:= Fit61M) of
        true -> Ext1;
        false -> [Nfit, AllocM, Fstore1]
    end,
    xa_air_opt_l_sr_insts(
        Insts,
        al_wrap((I + 1)),
        N,
        Valtbl,
        Blocks,
        Tag0M,
        Ci64M,
        Cb1M,
        NotB1M,
        DefM,
        Subst,
        Next,
        TmpId,
        AccKeep,
        NchgKeep
    ).

%% Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
xa_air_opt_l_sr_term(Term, NotB1M, Cb1M) ->
    T1 = case ((not (Term =:= nil orelse Term =:= [])) andalso
        (al_str(xa_air_term_op(Term)) =:= "br") andalso
        (al_len(NotB1M) > 0)) of
        true ->
            Args = xa_air_term_args(Term),
            COp = al_nth(0, Args),
            case (xa_air_v_op_tag(COp) =:= var) of
                true ->
                    OrigC = maps:get(xa_air_v_op_arg1(COp), NotB1M, nil),
                    case (OrigC =:= nil orelse OrigC =:= []) of
                        true -> Term;
                        false ->
                            xa_air_mk_term(
                                "br",
                                [OrigC, al_nth(2, Args), al_nth(1, Args)],
                                xa_air_term_src(Term),
                                xa_air_term_attrs(Term)
                            )
                    end;
                false -> Term
            end;
        false -> Term
    end,
    xa_air_opt_cfold_term(T1, Cb1M).

%% Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
xa_air_opt_l_sr_rpo_loop(Rpo, Blocks, Valtbl, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Fit61M, Subst, TmpId, BlksM, CfgChg, HasHcase) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Subst, BlksM, CfgChg, HasHcase];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Bparams = xa_air_blk_params(Blk),
            Insts = xa_air_blk_insts(Blk),
            OrigTerm = xa_air_blk_term(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            Ir = xa_air_opt_l_sr_insts(
                Insts,
                0,
                al_len(Insts),
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                [Fit61M, nil, nil],
                TmpId,
                nil,
                nil
            ),
            Ir1 = al_cdr(Ir),
            Nt0 = al_car(Ir1),
            Ir2 = al_cdr(Ir1),
            Nci = al_car(Ir2),
            Ir3 = al_cdr(Ir2),
            Ncb1 = al_car(Ir3),
            Ir4 = al_cdr(Ir3),
            Nnotb1 = al_car(Ir4),
            Ir5 = al_cdr(Ir4),
            Ndef = al_car(Ir5),
            Ir6 = al_cdr(Ir5),
            Nsubst = al_car(Ir6),
            Ir7 = al_cdr(Ir6),
            Nfit = al_car(Ir7),
            Ir8 = al_cdr(Ir7),
            Ntmp = al_car(Ir8),
            Ir9 = al_cdr(Ir8),
            Ichg = al_car(Ir9),
            Nhcase = case HasHcase of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_car(al_cdr(Ir9))
            end,
            Term0 = case (al_len(Nsubst) =:= 0) of
                true -> OrigTerm;
                false -> xa_air_opt_subst_term(OrigTerm, Nsubst)
            end,
            Nterm = xa_air_opt_l_sr_term(Term0, Nnotb1, Ncb1),
            Tchg = (not (Nterm =:= Term0)),
            Bchg = case Ichg of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    (not (Nterm =:= OrigTerm))
            end,
            NblksM = case al_truthy(Bchg) of
                true -> al_put(BlksM, B, xa_air_mk_blk(B, Bname, Bparams, al_nth(0, Ir), Nterm, Battrs));
                false -> BlksM
            end,
            xa_air_opt_l_sr_rpo_loop(
                al_cdr(Rpo),
                Blocks,
                Valtbl,
                Nt0,
                Nci,
                Ncb1,
                Nnotb1,
                Ndef,
                Nfit,
                Nsubst,
                Ntmp,
                NblksM,
                case CfgChg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Tchg end,
                Nhcase
            )
    end.

%% Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
%% Returns (blocks changed rpo-pair has-hcase).
xa_air_opt_l_sr_with_rpo_opt(Blocks, Valtbl, Blkidx, HasHnd) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> [Blocks, nil, nil, nil];
        false ->
            RpoPair = case (Nb =:= 1) of
                true -> al_cons([0], al_put(#{}, 0, 0));
                false -> xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd)
            end,
            Rpo = al_car(RpoPair),
            Rr = xa_air_opt_l_sr_rpo_loop(Rpo, Blocks, Valtbl, #{}, #{}, #{}, #{}, #{}, #{}, #{}, 0, #{}, nil, nil),
            Subst = al_nth(0, Rr),
            BlksM = al_nth(1, Rr),
            CfgChg = al_nth(2, Rr),
            HasHcase = al_nth(3, Rr),
            case ((al_len(BlksM) =:= 0) andalso (al_len(Subst) =:= 0)) of
                true -> [Blocks, nil, RpoPair, HasHcase];
                false ->
                    Blks0 = case (al_len(BlksM) =:= 0) of
                        true -> Blocks;
                        false -> xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil)
                    end,
                    AllVis = (xa_air_opt_rn_count(al_cdr(RpoPair)) =:= Nb),
                    Blks1 = case ((al_len(Subst) =:= 0) orelse al_truthy(AllVis)) of
                        true -> Blks0;
                        false -> xa_air_opt_apply_subst_blks(Blks0, 0, al_len(Blks0), Subst, nil)
                    end,
                    [
                        Blks1,
                        true,
                        case al_truthy(CfgChg) of
                            true -> nil;
                            false -> RpoPair
                        end,
                        HasHcase
                    ]
            end
    end.

%% Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
xa_air_opt_l_sr_with_rpo(Blocks, Valtbl, Blkidx) ->
    Nb = al_len(Blocks),
    xa_air_opt_l_sr_with_rpo_opt(
        Blocks,
        Valtbl,
        Blkidx,
        case (Nb =< 1) of
            true -> nil;
            false -> xa_air_opt_has_handler_p(Blocks, 0, Nb)
        end
    ).

%% Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
xa_air_opt_l_sr_core(Blocks, Valtbl, Blkidx) ->
    Sr = xa_air_opt_l_sr_with_rpo(Blocks, Valtbl, Blkidx),
    al_cons(al_nth(0, Sr), al_nth(1, Sr)).

%% Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
xa_air_opt_l_sr(Fn) ->
    Sr = xa_air_opt_l_sr_core(xa_air_fn_blocks(Fn), xa_air_fn_valtbl(Fn), xa_air_fn_blkidx(Fn)),
    case al_null(al_cdr(Sr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(Sr))
    end.

%% Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
%% Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
xa_air_opt_l_const_alloc_size(Ins) ->
    Op = xa_air_inst_op(Ins),
    case (case is_list(Op) of
        true -> Op;
        false -> al_str(Op)
    end =:= "l.alloc") of
        true ->
            Args = xa_air_inst_args(Ins),
            case ((is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args)) andalso
                (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-i') andalso
                (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i')) of
                true ->
                    Sz = xa_air_v_op_arg1(al_nth(0, Args)),
                    case ((Sz >= 8) andalso (Sz =< xa_air_young_max()) andalso (al_mod(Sz, 8) == 0)) of
                        true -> Sz;
                        false -> -1
                    end;
                false -> -1
            end;
        false -> -1
    end.

%% Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
xa_air_opt_l_coalesce_barrier_p(Ins) ->
    Op = xa_air_inst_op(Ins),
    Opstr = al_str(Op),
    Info = xa_air_op_info(Op),
    case (Info =:= nil orelse Info =:= []) of
        true -> true;
        false ->
            Flags = xa_air_v_op_flags(Info),
            Eff = xa_air_opt_inst_eff_with_info(Ins, Info),
            case (not ((Eff band 508) =:= 0)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not ((Flags band 1001) =:= 0)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_v_any_call_op_p(Opstr) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    ((Opstr =:= "h.mv.call") orelse
                                        (Opstr =:= "l.alloc") orelse
                                        (Opstr =:= "l.alloc.fill") orelse
                                        (Opstr =:= "l.store.wb") orelse
                                        (Opstr =:= "l.memcpy") orelse
                                        (Opstr =:= "l.memset") orelse
                                        (Opstr =:= "l.tc.store") orelse
                                        (Opstr =:= "l.sys") orelse
                                        (Opstr =:= "h.arena.enter") orelse
                                        (Opstr =:= "h.arena.exit") orelse
                                        (Opstr =:= "h.catch.enter") orelse
                                        (Opstr =:= "h.catch.exit") orelse
                                        (Opstr =:= "h.fuel"))
                            end
                    end
            end
    end.

%% Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
xa_air_opt_l_strip_batch_attrs(Attrs) ->
    xa_air_opt_attrs_del(xa_air_opt_attrs_del(Attrs, "alloc-batch-total"), "alloc-batch-member").

%% Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
xa_air_opt_l_clear_batch_inst(Ins) ->
    case (al_str(xa_air_inst_op(Ins)) =:= "l.alloc") of
        true ->
            xa_air_mk_inst(
                xa_air_inst_dsts(Ins),
                xa_air_inst_op(Ins),
                xa_air_inst_args(Ins),
                xa_air_inst_facts(Ins),
                xa_air_inst_src(Ins),
                xa_air_opt_l_strip_batch_attrs(xa_air_inst_attrs(Ins))
            );
        false -> Ins
    end.

%% Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
xa_air_opt_l_mark_batch_insts(Insts, I, N, BatchMap, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = xa_air_opt_l_clear_batch_inst(al_at(Insts, I)),
            Bval = maps:get(I, BatchMap, nil),
            Nins = case (Bval =:= nil orelse Bval =:= []) of
                true -> Ins;
                false ->
                    Nattrs = case (Bval =:= member) of
                        true -> xa_air_opt_attrs_set(xa_air_inst_attrs(Ins), "alloc-batch-member", true);
                        false -> xa_air_opt_attrs_set(xa_air_inst_attrs(Ins), "alloc-batch-total", Bval)
                    end,
                    xa_air_mk_inst(
                        xa_air_inst_dsts(Ins),
                        xa_air_inst_op(Ins),
                        xa_air_inst_args(Ins),
                        xa_air_inst_facts(Ins),
                        xa_air_inst_src(Ins),
                        Nattrs
                    )
            end,
            xa_air_opt_l_mark_batch_insts(Insts, al_wrap((I + 1)), N, BatchMap, al_cons(Nins, Acc))
    end.

%% Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap) ->
    case ((LeaderIdx < 0) orelse (Members =:= nil orelse Members =:= [])) of
        true -> BatchMap;
        false ->
            xa_air_opt_l_flush_members(
                Members,
                al_put(case (BatchMap =:= nil orelse BatchMap =:= []) of
                    true -> #{};
                    false -> BatchMap
                end, LeaderIdx, Total)
            )
    end.

%% Marks every follower instruction index of a coalesced allocation batch as 'member.
xa_air_opt_l_flush_members(Members, BatchMap) ->
    case (Members =:= nil orelse Members =:= []) of
        true -> BatchMap;
        false -> xa_air_opt_l_flush_members(al_cdr(Members), al_put(BatchMap, al_car(Members), member))
    end.

%% Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
xa_air_opt_l_scan_coalesce(Insts, I, N, LeaderIdx, Members, Total, BatchMap) ->
    case (I >= N) of
        true -> xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap);
        false ->
            Ins = al_at(Insts, I),
            Sz = xa_air_opt_l_const_alloc_size(Ins),
            case (Sz > 0) of
                true -> case ((LeaderIdx >= 0) andalso ((Total + Sz) =< xa_air_young_max())) of
                    true ->
                        xa_air_opt_l_scan_coalesce(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            LeaderIdx,
                            al_cons(I, Members),
                            (Total + Sz),
                            BatchMap
                        );
                    false ->
                        Bm1 = xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap),
                        xa_air_opt_l_scan_coalesce(Insts, al_wrap((I + 1)), N, I, nil, Sz, Bm1)
                end;
                false -> case ((LeaderIdx >= 0) andalso al_truthy(xa_air_opt_l_coalesce_barrier_p(Ins))) of
                    true -> Bm1_1 = xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap),
                    xa_air_opt_l_scan_coalesce(Insts, al_wrap((I + 1)), N, -1, nil, 0, Bm1_1);
                    false -> xa_air_opt_l_scan_coalesce(Insts, al_wrap((I + 1)), N, LeaderIdx, Members, Total, BatchMap)
                end
            end
    end.

%% Annotates coalesced allocation batches within a single basic block.
xa_air_opt_l_coalesce_blk(Blk) ->
    Insts = xa_air_blk_insts(Blk),
    N = al_len(Insts),
    case (N < 2) of
        true -> [Blk];
        false ->
            Bm = xa_air_opt_l_scan_coalesce(Insts, 0, N, -1, nil, 0, nil),
            case (Bm =:= nil orelse Bm =:= []) of
                true -> [Blk];
                false ->
                    Ninsts = xa_air_opt_l_mark_batch_insts(Insts, 0, N, Bm, nil),
                    al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ninsts,
    xa_air_blk_term(Blk),
    xa_air_blk_attrs(Blk)
), true)
            end
    end.

%% Runs allocation-coalescing batch annotation across every block in a block vector.
xa_air_opt_l_coalesce_blks(Blocks, B, Nb, Acc, Changed) ->
    case (B >= Nb) of
        true ->
            case (Changed =:= nil orelse Changed =:= []) of
                true -> [Blocks];
                false -> al_cons(xa_air_list_to_vec(lists:reverse(Acc)), true)
            end;
        false ->
            Br = xa_air_opt_l_coalesce_blk(al_at(Blocks, B)),
            xa_air_opt_l_coalesce_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_cons(al_car(Br), Acc),
                case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Br) end
            )
    end.

%% Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
xa_air_opt_l_coalesce(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Cr = xa_air_opt_l_coalesce_blks(Blocks, 0, al_len(Blocks), nil, nil),
    case al_null(al_cdr(Cr)) of
        true -> Fn;
        false ->
            xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_fn_params(Fn),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                al_car(Cr),
                xa_air_fn_valtbl(Fn),
                xa_air_fn_valord(Fn),
                xa_air_fn_blkidx(Fn),
                xa_air_fn_attrs(Fn)
            )
    end.

%% L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
%% Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
xa_air_opt_l_passthru_target(Blk) ->
    Bparams = xa_air_blk_params(Blk),
    Binsts = xa_air_blk_insts(Blk),
    case ((xa_air_blk_id(Blk) =:= 0) orelse
        (is_list(Bparams) andalso Bparams =/= []) orelse
        (not (al_len(Binsts) =:= 0))) of
        true -> nil;
        false ->
            Term = xa_air_blk_term(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            case ((not (Term =:= nil orelse Term =:= [])) andalso
                al_truthy(begin
                    Top = xa_air_term_op(Term),
                    (case is_list(Top) of
                    true -> Top;
                    false -> al_str(Top)
                end =:= "jump")
                end) andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "handler"))) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "loop-header")))) of
                true ->
                    Tgt = al_car(Targs),
                    case ((xa_air_v_op_tag(Tgt) =:= 'blk-ref') andalso
                        (not (xa_air_v_op_arg1(Tgt) =:= xa_air_blk_name(Blk)))) of
                        true -> Tgt;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Finds a branch-join shape and its required single-use names before scanning any uses.
xa_air_opt_l_cbr_candidate(Blk) ->
    Bparams = xa_air_blk_params(Blk),
    Insts = xa_air_blk_insts(Blk),
    case ((xa_air_blk_id(Blk) =:= 0) orelse
        (not (is_list(Bparams) andalso Bparams =/= [])) orelse
        al_pairp(al_cdr(Bparams)) orelse
        (al_len(Insts) > 2)) of
        true -> nil;
        false ->
            Bname = xa_air_blk_name(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            Term = xa_air_blk_term(Blk),
            case ((not (Term =:= nil orelse Term =:= [])) andalso
                al_truthy(begin
                    Top = xa_air_term_op(Term),
                    (case is_list(Top) of
                    true -> Top;
                    false -> al_str(Top)
                end =:= "br")
                end) andalso
                al_pairp(xa_air_term_args(Term)) andalso
                al_pairp(al_cdr(xa_air_term_args(Term))) andalso
                al_pairp(al_cdr(al_cdr(xa_air_term_args(Term)))) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "handler"))) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "loop-header")))) of
                true ->
                    Targs = xa_air_term_args(Term),
                    COp = al_nth(0, Targs),
                    TRef = al_nth(1, Targs),
                    FRef = al_nth(2, Targs),
                    case ((xa_air_v_op_tag(COp) =:= var) andalso
                        (xa_air_v_op_tag(TRef) =:= 'blk-ref') andalso
                        (xa_air_v_op_tag(FRef) =:= 'blk-ref') andalso
                        (not (xa_air_v_op_arg1(TRef) =:= Bname)) andalso
                        (not (xa_air_v_op_arg1(FRef) =:= Bname))) of
                        true ->
                            P = xa_air_v_param_name(al_car(Bparams)),
                            Pty = al_str(xa_air_v_param_type(al_car(Bparams))),
                            Cname = xa_air_v_op_arg1(COp),
                            Ni = al_len(Insts),
                            case ((Ni =:= 0) andalso (Pty =:= "b1") andalso (Cname =:= P)) of
                                true -> [['b1-direct', TRef, FRef] | [P]];
                                false -> case ((Ni =:= 2) andalso (Pty =:= "val")) of
                                    true -> I0 = al_at(Insts, 0),
                                    I1 = al_at(Insts, 1),
                                    D0s = xa_air_inst_dsts(I0),
                                    D1s = xa_air_inst_dsts(I1),
                                    case ((al_str(xa_air_inst_op(I0)) =:= "l.val.bits") andalso
                                        (is_list(D0s) andalso D0s =/= []) andalso
                                        al_null(al_cdr(D0s)) andalso
                                        (al_str(xa_air_v_dst_type(al_car(D0s))) =:= "i64") andalso
                                        (xa_air_inst_args(I0) =:= [[var, P]]) andalso
                                        (is_list(D1s) andalso D1s =/= []) andalso
                                        al_null(al_cdr(D1s)) andalso
                                        (xa_air_v_dst_name(al_car(D1s)) =:= Cname)) of
                                        true ->
                                            V1 = xa_air_v_dst_name(al_car(D0s)),
                                            Op1 = al_str(xa_air_inst_op(I1)),
                                            Eq7v = xa_air_opt_match_eq7_var(Op1, xa_air_inst_args(I1)),
                                            case (Eq7v =:= V1) of
                                                true ->
                                                    [[
    case (Op1 =:= "l.eq") of
        true -> 'val-is-nil';
        false -> 'val-not-nil'
    end,
    TRef,
    FRef
] | [P, V1, Cname]];
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Tests only the SSA names whose single-use status matters for a threading candidate.
xa_air_opt_l_cbr_single_uses_p(Names, UsesM) ->
    case (Names =:= nil orelse Names =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (maps:get(al_car(Names), UsesM, nil) =:= 1) of
                true ->
                    xa_air_opt_l_cbr_single_uses_p(al_cdr(Names), UsesM);
                false -> nil
            end
    end.

%% Shares a whole-function use count lazily across the structurally eligible branch joins.
xa_air_opt_l_build_pt_cbr_maps(Blocks, B, Nb, UsesM, PtM, CbrM) ->
    case (B >= Nb) of
        true -> al_cons(PtM, CbrM);
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Pt = xa_air_opt_l_passthru_target(Blk),
            Npt = case (Pt =:= nil orelse Pt =:= []) of
                true -> PtM;
                false -> al_put(PtM, Bname, Pt)
            end,
            Cand = case (Pt =:= nil orelse Pt =:= []) of
                true -> xa_air_opt_l_cbr_candidate(Blk);
                false -> nil
            end,
            Nu = case ((not (Cand =:= nil orelse Cand =:= [])) andalso (UsesM =:= nil orelse UsesM =:= [])) of
                true -> xa_air_opt_count_uses_blks(Blocks, 0, Nb, #{});
                false -> UsesM
            end,
            Ncbr = case ((not (Cand =:= nil orelse Cand =:= [])) andalso
                al_truthy(xa_air_opt_l_cbr_single_uses_p(al_cdr(Cand), Nu))) of
                true -> al_put(CbrM, Bname, al_car(Cand));
                false -> CbrM
            end,
            xa_air_opt_l_build_pt_cbr_maps(Blocks, al_wrap((B + 1)), Nb, Nu, Npt, Ncbr)
    end.

%% First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
%% `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
%% Returns `(pt-m cands-rev want nw)`.
% -spec xa_air_opt_l_pt_cbr_scan(any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_opt_l_pt_cbr_scan(Blocks, B, Nb, PtM, Cands, Want, Nw) ->
    case (B >= Nb) of
        true -> [PtM, Cands, Want, Nw];
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Pt = xa_air_opt_l_passthru_target(Blk),
            Cand = case (Pt =:= nil orelse Pt =:= []) of
                true -> xa_air_opt_l_cbr_candidate(Blk);
                false -> nil
            end,
            case (not (Pt =:= nil orelse Pt =:= [])) of
                true -> xa_air_opt_l_pt_cbr_scan(Blocks, al_wrap((B + 1)), Nb, al_put(PtM, Bname, Pt), Cands, Want, Nw);
                false -> case (Cand =:= nil orelse Cand =:= []) of
                    true -> xa_air_opt_l_pt_cbr_scan(Blocks, al_wrap((B + 1)), Nb, PtM, Cands, Want, Nw);
                    false -> Wr = xa_air_opt_l_cbr_want_names(al_cdr(Cand), Want, Nw),
                    xa_air_opt_l_pt_cbr_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        PtM,
                        al_cons(al_cons(Bname, Cand), Cands),
                        al_car(Wr),
                        al_cdr(Wr)
                    )
                end
            end
    end.

%% Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
% -spec xa_air_opt_l_cbr_want_names(any(), any(), integer()) -> any().
xa_air_opt_l_cbr_want_names(Names, Want, Nw) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Want, Nw);
        false -> case maps:is_key(al_car(Names), Want) of
            true -> xa_air_opt_l_cbr_want_names(al_cdr(Names), Want, Nw);
            false -> xa_air_opt_l_cbr_want_names(al_cdr(Names), al_put(Want, al_car(Names), Nw), al_wrap((Nw + 1)))
        end
    end.

%% Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
%% xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_opt_l_cbr_count_ops(any(), any(), list(integer())) -> list(integer()).
xa_air_opt_l_cbr_count_ops(Wl, Want, Cnt) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Cnt;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> K = maps:get(al_car(al_cdr(Op)), Want, nil),
                        case (K =:= nil orelse K =:= []) of
                            true -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt);
                            false -> xa_air_opt_l_cbr_count_ops(Rem, Want, i64_vec_set(Cnt, K, al_wrap((al_at(Cnt, K) + 1))))
                        end;
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_l_cbr_count_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                Want,
                                Cnt
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_l_cbr_count_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            Want,
                                            Cnt
                                        );
                                    false -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt)
                                end;
                                false -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt)
                            end
                        end
                    end
            end
    end.

%% Counts wanted-name uses over one block's instruction arguments.
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_opt_l_cbr_count_insts(any(), integer(), integer(), any(), list(integer())) -> list(integer()).
xa_air_opt_l_cbr_count_insts(Insts, I, N, Want, Cnt) ->
    case (I >= N) of
        true -> Cnt;
        false ->
            xa_air_opt_l_cbr_count_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Want,
                xa_air_opt_l_cbr_count_ops(xa_air_inst_args(al_at(Insts, I)), Want, Cnt)
            )
    end.

%% Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_opt_l_cbr_count_blks(any(), integer(), integer(), any(), list(integer())) -> list(integer()).
xa_air_opt_l_cbr_count_blks(Blocks, B, Nb, Want, Cnt) ->
    case (B >= Nb) of
        true -> Cnt;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            xa_air_opt_l_cbr_count_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Want,
                xa_air_opt_l_cbr_count_ops(
                    case (Term =:= nil orelse Term =:= []) of
                        true -> nil;
                        false -> xa_air_term_args(Term)
                    end,
                    Want,
                    xa_air_opt_l_cbr_count_insts(Insts, 0, al_len(Insts), Want, Cnt)
                )
            )
    end.

%% True when every name of a candidate has exactly one use in the counter slots.
xa_air_opt_l_cbr_single_slots_p(Names, Want, Cnt) ->
    case (Names =:= nil orelse Names =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_at(Cnt, maps:get(al_car(Names), Want, nil)) =:= 1) of
                true ->
                    xa_air_opt_l_cbr_single_slots_p(al_cdr(Names), Want, Cnt);
                false -> nil
            end
    end.

%% Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
xa_air_opt_l_cbr_collect(CandsRev, Want, Cnt, CbrM) ->
    case (CandsRev =:= nil orelse CandsRev =:= []) of
        true -> CbrM;
        false ->
            C = al_car(CandsRev),
            xa_air_opt_l_cbr_collect(
                al_cdr(CandsRev),
                Want,
                Cnt,
                case al_truthy(xa_air_opt_l_cbr_single_slots_p(al_cdr(al_cdr(C)), Want, Cnt)) of
                    true -> al_put(CbrM, al_car(C), al_car(al_cdr(C)));
                    false -> CbrM
                end
            )
    end.

%% Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
%% only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
% -spec xa_air_opt_l_pt_cbr_maps(any(), integer()) -> any().
xa_air_opt_l_pt_cbr_maps(Blocks, Nb) ->
    Sc = xa_air_opt_l_pt_cbr_scan(Blocks, 0, Nb, #{}, nil, #{}, 0),
    Cands = al_nth(1, Sc),
    Nw = al_nth(3, Sc),
    case (Cands =:= nil orelse Cands =:= []) of
        true -> al_cons(al_nth(0, Sc), #{});
        false -> case (Nw > xa_air_opt_dense_cap()) of
            true -> xa_air_opt_l_build_pt_cbr_maps(Blocks, 0, Nb, nil, #{}, #{});
            false -> Cnt = xa_air_opt_l_cbr_count_blks(
                Blocks,
                0,
                Nb,
                al_nth(2, Sc),
                al_vec(lists:duplicate(case (Nw =:= 0) of
                    true -> 1;
                    false -> Nw
                end, 0))
            ),
            al_cons(al_nth(0, Sc), xa_air_opt_l_cbr_collect(Cands, al_nth(2, Sc), Cnt, #{}))
        end
    end.

%% Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
xa_air_opt_l_scan_pred_selects(Insts, I, N, DefM, SelM, ArgOp) ->
    case (I >= N) of
        true ->
            Kind = xa_air_opt_val_kind(ArgOp, DefM),
            case (Kind =:= 'k-nil') of
                true -> 'nil-val';
                false -> case (Kind =:= 'k-non-nil') of
                    true -> 'non-nil-val';
                    false -> maps:get(xa_air_v_op_arg1(ArgOp), SelM, nil)
                end
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            Args = xa_air_inst_args(Ins),
            D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            case (not is_list(D0)) of
                true -> xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, SelM, ArgOp);
                false -> case ((Opstr =:= "h.const") andalso (is_list(Args) andalso Args =/= [])) of
                    true -> Atag = xa_air_v_op_tag(al_nth(0, Args)),
                    case (Atag =:= 'imm-nil') of
                        true -> xa_air_opt_l_scan_pred_selects(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_put(DefM, D0, ['const-nil']),
                            SelM,
                            ArgOp
                        );
                        false -> case ((Atag =:= 'imm-t') orelse
                            (Atag =:= 'imm-sym') orelse
                            (Atag =:= 'imm-i') orelse
                            (Atag =:= 'imm-f') orelse
                            (Atag =:= 'imm-str') orelse
                            (Atag =:= 'imm-data')) of
                            true -> xa_air_opt_l_scan_pred_selects(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_put(DefM, D0, ['const-non-nil']),
                                SelM,
                                ArgOp
                            );
                            false -> xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, SelM, ArgOp)
                        end
                    end;
                    false -> case (Opstr =:= "l.tag") of
                        true -> xa_air_opt_l_scan_pred_selects(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_put(DefM, D0, ['const-non-nil']),
                            SelM,
                            ArgOp
                        );
                        false -> case ((Opstr =:= "l.select") andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_pairp(al_cdr(al_cdr(Args)))) of
                            true -> COp = al_nth(0, Args),
                            Tk = xa_air_opt_val_kind(al_nth(1, Args), DefM),
                            Fk = xa_air_opt_val_kind(al_nth(2, Args), DefM),
                            Nsel = case ((xa_air_v_op_tag(COp) =:= var) andalso
                                (not (Tk =:= nil orelse Tk =:= [])) andalso
                                (not (Fk =:= nil orelse Fk =:= [])) andalso
                                (not (Tk =:= Fk))) of
                                true -> al_put(SelM, D0, [COp, (Tk =:= 'k-non-nil')]);
                                false -> SelM
                            end,
                            xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, Nsel, ArgOp);
                            false -> xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, SelM, ArgOp)
                        end
                    end
                end
            end
    end.

%% Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
xa_air_opt_l_resolve_blkref(Bref, PtM, Visited, Steps) ->
    case ((Steps >= 32) orelse
        (not ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')))) of
        true -> Bref;
        false ->
            Bname = al_nth(1, Bref),
            Bargs = al_nth(2, Bref),
            case ((not (Bargs =:= nil orelse Bargs =:= [])) orelse maps:is_key(Bname, Visited)) of
                true -> Bref;
                false ->
                    Tgt = maps:get(Bname, PtM, nil),
                    case (Tgt =:= nil orelse Tgt =:= []) of
                        true -> Bref;
                        false -> xa_air_opt_l_resolve_blkref(Tgt, PtM, al_put(Visited, Bname, true), al_wrap((Steps + 1)))
                    end
            end
    end.

%% Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
xa_air_opt_l_thread_op(Opnd, PtM) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> [Opnd];
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'blk-ref') of
                true -> Res = xa_air_opt_l_resolve_blkref(Opnd, PtM, #{}, 0),
                al_cons(Res, (not (Res =:= Opnd)));
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = al_nth(2, Opnd),
                    Res_1 = xa_air_opt_l_resolve_blkref(Bref, PtM, #{}, 0),
                    case (Res_1 =:= Bref) of
                        true -> [Opnd];
                        false -> al_cons(['sw-arm', al_nth(1, Opnd), Res_1], true)
                    end;
                    false -> [Opnd]
                end
            end
    end.

%% Threads passthrough targets across an operand list for terminators or h.case instructions.
xa_air_opt_l_thread_ops(Ops, PtM, Acc, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(lists:reverse(Acc), Chg);
        false ->
            R = xa_air_opt_l_thread_op(al_car(Ops), PtM),
            xa_air_opt_l_thread_ops(
                al_cdr(Ops),
                PtM,
                al_cons(al_car(R), Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(R) end
            )
    end.

%% Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
xa_air_opt_l_thread_br_arm(Bref, Cname, TruthP, PtM, CbrM) ->
    case (not (xa_air_v_op_tag(Bref) =:= 'blk-ref')) of
        true -> [Bref];
        false ->
            Bname = xa_air_v_op_arg1(Bref),
            Bargs = xa_air_v_op_arg2(Bref),
            case ((is_list(Bargs) andalso Bargs =/= []) andalso
                al_null(al_cdr(Bargs)) andalso
                (xa_air_v_op_tag(al_car(Bargs)) =:= var) andalso
                (xa_air_v_op_arg1(al_car(Bargs)) =:= Cname)) of
                true ->
                    Cbr = maps:get(Bname, CbrM, nil),
                    case ((not (Cbr =:= nil orelse Cbr =:= [])) andalso (al_nth(0, Cbr) =:= 'b1-direct')) of
                        true ->
                            Raw = case al_truthy(TruthP) of
                                true -> al_nth(1, Cbr);
                                false -> al_nth(2, Cbr)
                            end,
                            Res = case (al_len(PtM) =:= 0) of
                                true -> Raw;
                                false -> xa_air_opt_l_resolve_blkref(Raw, PtM, #{}, 0)
                            end,
                            al_cons(Res, true);
                        false -> [Bref]
                    end;
                false -> [Bref]
            end
    end.

%% Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
xa_air_opt_l_thread_cbr_term(Term, Insts, PtM, CbrM) ->
    case ((Term =:= nil orelse Term =:= []) orelse (al_len(CbrM) =:= 0)) of
        true -> [Term];
        false ->
            Top = al_str(xa_air_term_op(Term)),
            Targs = xa_air_term_args(Term),
            case ((Top =:= "br") andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                al_pairp(al_cdr(Targs)) andalso
                al_pairp(al_cdr(al_cdr(Targs))) andalso
                (xa_air_v_op_tag(al_nth(0, Targs)) =:= var)) of
                true -> Cname = xa_air_v_op_arg1(al_nth(0, Targs)),
                Tr = xa_air_opt_l_thread_br_arm(al_nth(1, Targs), Cname, true, PtM, CbrM),
                Fr = xa_air_opt_l_thread_br_arm(al_nth(2, Targs), Cname, nil, PtM, CbrM),
                case (al_truthy(al_cdr(Tr)) orelse al_truthy(al_cdr(Fr))) of
                    true ->
                        al_cons(xa_air_mk_term(
    "br",
    [al_nth(0, Targs), al_car(Tr), al_car(Fr)],
    xa_air_term_src(Term),
    xa_air_term_attrs(Term)
), true);
                    false -> [Term]
                end;
                false -> case (not ((Top =:= "jump") andalso
                    (is_list(Targs) andalso Targs =/= []) andalso
                    al_null(al_cdr(Targs)) andalso
                    (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref'))) of
                    true -> [Term];
                    false -> Bref = al_car(Targs),
                    Bname = xa_air_v_op_arg1(Bref),
                    Bargs = xa_air_v_op_arg2(Bref),
                    Cbr = case ((is_list(Bargs) andalso Bargs =/= []) andalso al_null(al_cdr(Bargs))) of
                        true -> maps:get(Bname, CbrM, nil);
                        false -> nil
                    end,
                    case (Cbr =:= nil orelse Cbr =:= []) of
                        true -> [Term];
                        false ->
                            ArgOp = al_car(Bargs),
                            Ckind = al_nth(0, Cbr),
                            TRef0 = al_nth(1, Cbr),
                            FRef0 = al_nth(2, Cbr),
                            TRef = case (al_len(PtM) =:= 0) of
                                true -> TRef0;
                                false -> xa_air_opt_l_resolve_blkref(TRef0, PtM, #{}, 0)
                            end,
                            FRef = case (al_len(PtM) =:= 0) of
                                true -> FRef0;
                                false -> xa_air_opt_l_resolve_blkref(FRef0, PtM, #{}, 0)
                            end,
                            case (not (xa_air_v_op_tag(ArgOp) =:= var)) of
                                true -> [Term];
                                false -> case (Ckind =:= 'b1-direct') of
                                    true -> al_cons(xa_air_mk_term("br", [ArgOp, TRef, FRef], xa_air_term_src(Term), xa_air_term_attrs(Term)), true);
                                    false -> Si = xa_air_opt_l_scan_pred_selects(Insts, 0, al_len(Insts), #{}, #{}, ArgOp),
                                    WantNonNilForT = (Ckind =:= 'val-not-nil'),
                                    case (Si =:= nil orelse Si =:= []) of
                                        true -> [Term];
                                        false -> case ((Si =:= 'nil-val') orelse (Si =:= 'non-nil-val')) of
                                            true -> Target = case ((Si =:= 'non-nil-val') =:= WantNonNilForT) of
                                                true -> TRef;
                                                false -> FRef
                                            end,
                                            al_cons(xa_air_mk_term("jump", [Target], xa_air_term_src(Term), xa_air_term_attrs(Term)), true);
                                            false -> FlagOp = al_nth(0, Si),
                                            FlagToT = (al_nth(1, Si) =:= WantNonNilForT),
                                            al_cons(xa_air_mk_term(
    "br",
    [
        FlagOp,
        case al_truthy(FlagToT) of
            true -> TRef;
            false -> FRef
        end,
        case al_truthy(FlagToT) of
            true -> FRef;
            false -> TRef
        end
    ],
    xa_air_term_src(Term),
    xa_air_term_attrs(Term)
), true)
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
xa_air_opt_l_thread_term(Term, Insts, PtM, CbrM) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> [nil];
        false ->
            Cr = xa_air_opt_l_thread_cbr_term(Term, Insts, PtM, CbrM),
            T1 = al_car(Cr),
            Cchg = al_cdr(Cr),
            case (not (Cchg =:= nil orelse Cchg =:= [])) of
                true -> al_cons(xa_air_opt_collapse_same_br(T1), true);
                false ->
                    Opstr = al_str(xa_air_term_op(T1)),
                    case ((al_len(PtM) > 0) andalso
                        ((Opstr =:= "jump") orelse (Opstr =:= "br") orelse (Opstr =:= "switch"))) of
                        true ->
                            R = xa_air_opt_l_thread_ops(xa_air_term_args(T1), PtM, nil, nil),
                            case al_null(al_cdr(R)) of
                                true -> [T1];
                                false ->
                                    Nt = xa_air_mk_term(xa_air_term_op(T1), al_car(R), xa_air_term_src(T1), xa_air_term_attrs(T1)),
                                    al_cons(case (Opstr =:= "br") of
    true -> xa_air_opt_collapse_same_br(Nt);
    false -> Nt
end, true)
                            end;
                        false -> [T1]
                    end
            end
    end.

%% Threads passthrough block references embedded inside h.case instructions within a block.
xa_air_opt_l_thread_insts(Insts, I, N, PtM, Acc, Chg) ->
    case ((I >= N) orelse (al_len(PtM) =:= 0)) of
        true ->
            case ((Chg =:= nil orelse Chg =:= []) orelse (al_len(PtM) =:= 0)) of
                true -> [Insts];
                false -> al_cons(xa_air_list_to_vec(lists:reverse(Acc)), Chg)
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            Ir = case ((Op =:= "h.case") orelse (Op =:= 'h.case')) of
                true ->
                    R = xa_air_opt_l_thread_ops(xa_air_inst_args(Ins), PtM, nil, nil),
                    case al_null(al_cdr(R)) of
                        true -> [Ins];
                        false ->
                            al_cons(xa_air_mk_inst(
    xa_air_inst_dsts(Ins),
    Op,
    al_car(R),
    xa_air_inst_facts(Ins),
    xa_air_inst_src(Ins),
    xa_air_inst_attrs(Ins)
), true)
                    end;
                false -> [Ins]
            end,
            xa_air_opt_l_thread_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                PtM,
                al_cons(al_car(Ir), Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Ir) end
            )
    end.

%% Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
xa_air_opt_l_thread_blks_opt(Blocks, B, Nb, PtM, CbrM, ScanInstsP, Acc, Chg) ->
    case (B >= Nb) of
        true -> al_cons(xa_air_list_to_vec(lists:reverse(Acc)), Chg);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ir = case al_truthy(ScanInstsP) of
                true -> xa_air_opt_l_thread_insts(Insts, 0, al_len(Insts), PtM, nil, nil);
                false -> [Insts]
            end,
            Tr = xa_air_opt_l_thread_term(xa_air_blk_term(Blk), Insts, PtM, CbrM),
            Bchg = case al_cdr(Ir) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Tr) end,
            Nblk = case (Bchg =:= nil orelse Bchg =:= []) of
                true -> Blk;
                false ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_car(Ir),
                        al_car(Tr),
                        xa_air_blk_attrs(Blk)
                    )
            end,
            xa_air_opt_l_thread_blks_opt(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                PtM,
                CbrM,
                ScanInstsP,
                al_cons(Nblk, Acc),
                case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Bchg end
            )
    end.

%% Applies instruction and terminator jump threading across every block in a function.
xa_air_opt_l_thread_blks(Blocks, B, Nb, PtM, CbrM, Acc, Chg) ->
    xa_air_opt_l_thread_blks_opt(Blocks, B, Nb, PtM, CbrM, true, Acc, Chg).

%% Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
xa_air_opt_l_jump_thread_core_opt(Blocks, ScanInstsP) ->
    Nb = al_len(Blocks),
    Maps = xa_air_opt_l_pt_cbr_maps(Blocks, Nb),
    PtM = al_car(Maps),
    CbrM = al_cdr(Maps),
    case ((al_len(PtM) =:= 0) andalso (al_len(CbrM) =:= 0)) of
        true -> [Blocks];
        false -> xa_air_opt_l_thread_blks_opt(Blocks, 0, Nb, PtM, CbrM, ScanInstsP, nil, nil)
    end.

%% Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
xa_air_opt_l_jump_thread_core(Blocks) ->
    xa_air_opt_l_jump_thread_core_opt(Blocks, true).

%% Standalone AIR-L jump-threading pass on a function.
xa_air_opt_l_jump_thread(Fn) ->
    Tr = xa_air_opt_l_jump_thread_core(xa_air_fn_blocks(Fn)),
    case al_null(al_cdr(Tr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(Tr))
    end.

%% Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
xa_air_opt_l_cfg_dce(Fn) ->
    Blocks0 = xa_air_fn_blocks(Fn),
    Blkidx0 = xa_air_fn_blkidx(Fn),
    Tr = xa_air_opt_l_jump_thread_core(Blocks0),
    Pr = xa_air_opt_prune_unreachable_core(al_car(Tr), Blkidx0),
    Dr = xa_air_opt_dce_core(al_nth(0, Pr), al_nth(1, Pr)),
    case (al_truthy(al_cdr(Tr)) orelse al_truthy(al_nth(2, Pr)) orelse al_truthy(al_cdr(Dr))) of
        true -> xa_air_opt_rebuild_fn(Fn, al_car(Dr));
        false -> Fn
    end.

%% True for FFI runtime calls that enforce the Tier-1 `sandbox == 2` trap on entry and never mutate TC[sandbox].
xa_air_opt_l_sbpos_rt_gated_p(Rtn) ->
    ((Rtn =:= "rt_ffi_find_json_special") orelse
        (Rtn =:= "rt_ffi_skip_json_ws") orelse
        (Rtn =:= "rt_ffi_span_eq") orelse
        (Rtn =:= "rt_ffi_memeq") orelse
        (Rtn =:= "rt_ffi_copy_at") orelse
        (Rtn =:= "rt_ffi_memcpy") orelse
        (Rtn =:= "rt_ffi_memset") orelse
        (Rtn =:= "rt_ffi_read_u8") orelse
        (Rtn =:= "rt_ffi_write_u8") orelse
        (Rtn =:= "rt_ffi_read_i64") orelse
        (Rtn =:= "rt_ffi_read_i64_fx") orelse
        (Rtn =:= "rt_ffi_write_i64") orelse
        (Rtn =:= "rt_ffi_read_i32") orelse
        (Rtn =:= "rt_ffi_read_u32") orelse
        (Rtn =:= "rt_ffi_write_i32") orelse
        (Rtn =:= "rt_ffi_read_u32_be") orelse
        (Rtn =:= "rt_ffi_write_u32_be") orelse
        (Rtn =:= "rt_ffi_read_u64_be") orelse
        (Rtn =:= "rt_ffi_write_u64_be") orelse
        (Rtn =:= "rt_ffi_read_f64") orelse
        (Rtn =:= "rt_ffi_write_f64") orelse
        (Rtn =:= "rt_ffi_read_f32") orelse
        (Rtn =:= "rt_ffi_write_f32") orelse
        (Rtn =:= "rt_ffi_f64_dot_ptr_u") orelse
        (Rtn =:= "rt_ffi_parse_f64_to") orelse
        (Rtn =:= "rt_ffi_scan_copy_json_str") orelse
        (Rtn =:= "rt_ffi_parse_i64_to") orelse
        (Rtn =:= "rt_ffi_read_leb128_to") orelse
        (Rtn =:= "rt_ffi_read_zigzag_to") orelse
        (Rtn =:= "rt_ffi_read_zigzag_array") orelse
        (Rtn =:= "rt_ffi_write_leb128") orelse
        (Rtn =:= "rt_ffi_write_zigzag") orelse
        (Rtn =:= "rt_ffi_write_zigzag_from") orelse
        (Rtn =:= "rt_ffi_write_zigzag_array") orelse
        (Rtn =:= "rt_ffi_write_bytes") orelse
        (Rtn =:= "rt_ffi_write_i64_dec")).

%% True for verified call.rt targets that cannot mutate TC[sandbox] (Tier-1 FFI, read-only scan/string, pure numeric).
xa_air_opt_l_sbpos_rt_pure_p(Rtn) ->
    case xa_air_opt_l_sbpos_rt_gated_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Rtn =:= "rt_b_bytes_find_json_special") orelse
                (Rtn =:= "rt_b_bytes_skip_json_ws") orelse
                (Rtn =:= "rt_b_bytes_find_byte") orelse
                (Rtn =:= "rt_b_bytes_find_byte_in") orelse
                (Rtn =:= "rt_b_bytes_find_html_special") orelse
                (Rtn =:= "rt_b_bytes_u32_at") orelse
                (Rtn =:= "rt_b_string_eq_at") orelse
                (Rtn =:= "rt_b_char_code_at") orelse
                (Rtn =:= "rt_add2") orelse
                (Rtn =:= "rt_sub2") orelse
                (Rtn =:= "rt_mul2") orelse
                (Rtn =:= "rt_add2_fold") orelse
                (Rtn =:= "rt_sub2_fold") orelse
                (Rtn =:= "rt_mul2_fold") orelse
                (Rtn =:= "rt_b_lt") orelse
                (Rtn =:= "rt_b_le") orelse
                (Rtn =:= "rt_b_gt") orelse
                (Rtn =:= "rt_b_ge") orelse
                (Rtn =:= "rt_b_eq") orelse
                (Rtn =:= "rt_f64_unbox"))
    end.

%% Allowlist of non-call AIR-L/AIR-H instructions that cannot mutate TC[sandbox] (all stores/calls clear by default).
xa_air_opt_l_sbpos_safe_op_p(Op) ->
    case (al_len(Op) < 3) of
        true -> nil;
        false ->
            C0 = al_at(Op, 0),
            C2 = al_at(Op, 2),
            case (C0 =:= 104) of
                true -> ((Op =:= "h.const") orelse
                    (Op =:= "h.refine") orelse
                    (Op =:= "h.check") orelse
                    (Op =:= "h.is") orelse
                    (Op =:= "h.copy"));
                false -> case (not (C0 =:= 108)) of
                    true -> nil;
                    false -> case (C2 =:= 97) of
                        true -> ((Op =:= "l.add") orelse (Op =:= "l.add.ovf") orelse (Op =:= "l.and"));
                        false -> case (C2 =:= 98) of
                            true -> ((Op =:= "l.bits.f64") orelse (Op =:= "l.bitcast") orelse (Op =:= "l.bswap"));
                            false -> case (C2 =:= 99) of
                                true -> ((Op =:= "l.copy") orelse
                                    (Op =:= "l.clz") orelse
                                    (Op =:= "l.ctz") orelse
                                    (Op =:= "l.cvt.f64.f32") orelse
                                    (Op =:= "l.cvt.f32.f64") orelse
                                    (Op =:= "l.cvt.f64.i64") orelse
                                    (Op =:= "l.cvt.i64.f64"));
                                false -> case (C2 =:= 101) of
                                    true -> (Op =:= "l.eq");
                                    false -> case (C2 =:= 102) of
                                        true -> ((Op =:= "l.fix.word") orelse
                                            (Op =:= "l.fadd") orelse
                                            (Op =:= "l.fsub") orelse
                                            (Op =:= "l.fmul") orelse
                                            (Op =:= "l.fdiv") orelse
                                            (Op =:= "l.feq") orelse
                                            (Op =:= "l.flt") orelse
                                            (Op =:= "l.fle") orelse
                                            (Op =:= "l.fgt") orelse
                                            (Op =:= "l.fge") orelse
                                            (Op =:= "l.fne") orelse
                                            (Op =:= "l.f64.to.i64") orelse
                                            (Op =:= "l.f64.bits") orelse
                                            (Op =:= "l.fmin") orelse
                                            (Op =:= "l.fmax") orelse
                                            (Op =:= "l.fcmp") orelse
                                            (Op =:= "l.fsqrt") orelse
                                            (Op =:= "l.fma") orelse
                                            (Op =:= "l.fmsub"));
                                        false -> case (C2 =:= 103) of
                                            true -> ((Op =:= "l.gt") orelse (Op =:= "l.ge"));
                                            false -> case (C2 =:= 105) of
                                                true -> ((Op =:= "l.i64.to.ptr") orelse (Op =:= "l.i64.to.f64"));
                                                false -> case (C2 =:= 108) of
                                                    true -> ((Op =:= "l.load") orelse
                                                        (Op =:= "l.loadx") orelse
                                                        (Op =:= "l.load.imm") orelse
                                                        (Op =:= "l.lt") orelse
                                                        (Op =:= "l.le"));
                                                    false -> case (C2 =:= 109) of
                                                        true -> ((Op =:= "l.mul") orelse (Op =:= "l.mul.ovf") orelse (Op =:= "l.memcpy"));
                                                        false -> case (C2 =:= 110) of
                                                            true -> ((Op =:= "l.ne") orelse (Op =:= "l.neg") orelse (Op =:= "l.not") orelse (Op =:= "l.nop"));
                                                            false -> case (C2 =:= 111) of
                                                                true -> (Op =:= "l.or");
                                                                false -> case (C2 =:= 112) of
                                                                    true -> ((Op =:= "l.ptr.to.i64") orelse (Op =:= "l.popcnt"));
                                                                    false -> case (C2 =:= 115) of
                                                                        true -> ((Op =:= "l.sub") orelse
                                                                            (Op =:= "l.sub.ovf") orelse
                                                                            (Op =:= "l.shl") orelse
                                                                            (Op =:= "l.shr") orelse
                                                                            (Op =:= "l.sar") orelse
                                                                            (Op =:= "l.select") orelse
                                                                            (Op =:= "l.sext") orelse
                                                                            (Op =:= "l.store") orelse
                                                                            (Op =:= "l.storex"));
                                                                        false -> case (C2 =:= 116) of
                                                                            true -> ((Op =:= "l.tag") orelse (Op =:= "l.tc.load") orelse (Op =:= "l.trunc"));
                                                                            false -> case (C2 =:= 117) of
                                                                                true -> ((Op =:= "l.untag") orelse
                                                                                    (Op =:= "l.ult") orelse
                                                                                    (Op =:= "l.ule") orelse
                                                                                    (Op =:= "l.ugt") orelse
                                                                                    (Op =:= "l.uge"));
                                                                                false -> case (C2 =:= 118) of
                                                                                    true -> (Op =:= "l.val.bits");
                                                                                    false -> case (C2 =:= 120) of
                                                                                        true -> (Op =:= "l.xor");
                                                                                        false -> case (C2 =:= 122) of
                                                                                            true -> (Op =:= "l.zext");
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
    end.

%% True when an instruction is a canonical unindexed `(l.tc.load (type i64) (sym sandbox))` with no special attrs.
xa_air_opt_l_sbpos_tc_sb_p(Op, Args, Attrs) ->
    ((Op =:= "l.tc.load") andalso
        (Attrs =:= nil orelse Attrs =:= []) andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args))) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') andalso
        (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "i64") andalso
        (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-sym') andalso
        (al_str(xa_air_v_op_arg1(al_nth(1, Args))) =:= "sandbox")).

%% Returns the SSA var name when `args` holds one `'var` and one `(imm-i want)` in either order, else nil.
xa_air_opt_l_sbpos_var_imm(Args, Want) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true ->
            A = al_car(Args),
            B = al_nth(1, Args),
            case ((xa_air_v_op_tag(A) =:= var) andalso
                (xa_air_v_op_tag(B) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(B) =:= Want)) of
                true -> xa_air_v_op_arg1(A);
                false -> case ((xa_air_v_op_tag(B) =:= var) andalso
                    (xa_air_v_op_tag(A) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(A) =:= Want)) of
                    true -> xa_air_v_op_arg1(B);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Returns the SSA var name `v` for `(l.gt v (i 0))` or `(l.lt (i 0) v)`, else nil.
xa_air_opt_l_sbpos_gt0_var(Op, Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true ->
            A = al_car(Args),
            B = al_nth(1, Args),
            case ((Op =:= "l.gt") andalso
                (xa_air_v_op_tag(A) =:= var) andalso
                (xa_air_v_op_tag(B) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(B) =:= 0)) of
                true -> xa_air_v_op_arg1(A);
                false -> case ((Op =:= "l.lt") andalso
                    (xa_air_v_op_tag(A) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(A) =:= 0) andalso
                    (xa_air_v_op_tag(B) =:= var)) of
                    true -> xa_air_v_op_arg1(B);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Extracts an SSA var name from `(nth k args)` when the operand is `'var`, else nil. Used to record proven
%% non-null pointer slots on return from verified FFI runtime calls.
xa_air_opt_l_sbpos_nth_var_name(Args, K) ->
    N = xa_list_len(Args),
    case (K < N) of
        true ->
            A = al_nth(K, Args),
            case ((not (A =:= nil orelse A =:= [])) andalso (xa_air_v_op_tag(A) =:= var)) of
                true -> xa_air_v_op_arg1(A);
                false -> nil
            end;
        false -> nil
    end.

%% Puts `v` into `m` when `v` is non-nil; returns `m` unchanged otherwise.
xa_air_opt_l_sbpos_maybe_put(M, V) ->
    case (V =:= nil orelse V =:= []) of
        true -> M;
        false -> al_put(M, V, true)
    end.

%% Records proven (val.bits p) > 0 on canonical user-space platforms (< 2^63); never populate with weaker !=0 facts pointer arguments guaranteed on normal return from verified FFI runtime calls.
xa_air_opt_l_sbpos_rt_nz_args(Rtn, Args, ZeroM, NzM) ->
    A1 = case al_pairp(al_cdr(Args)) of
        true -> al_nth(1, Args);
        false -> nil
    end,
    P1 = case ((not (A1 =:= nil orelse A1 =:= [])) andalso (xa_air_v_op_tag(A1) =:= var)) of
        true -> xa_air_v_op_arg1(A1);
        false -> nil
    end,
    case (P1 =:= nil orelse P1 =:= []) of
        true -> NzM;
        false -> case ((Rtn =:= "rt_ffi_find_json_special") orelse
            (Rtn =:= "rt_ffi_skip_json_ws") orelse
            (Rtn =:= "rt_ffi_span_eq") orelse
            (Rtn =:= "rt_ffi_memset")) of
            true -> al_put(NzM, P1, true);
            false -> case (Rtn =:= "rt_ffi_memcpy") of
                true -> M1 = al_put(NzM, P1, true),
                A2 = case al_pairp(al_cdr(al_cdr(Args))) of
                    true -> al_nth(2, Args);
                    false -> nil
                end,
                case ((not (A2 =:= nil orelse A2 =:= [])) andalso (xa_air_v_op_tag(A2) =:= var)) of
                    true -> al_put(M1, xa_air_v_op_arg1(A2), true);
                    false -> M1
                end;
                false -> case ((Rtn =:= "rt_ffi_copy_at") orelse
                    (Rtn =:= "rt_ffi_memeq") orelse
                    (Rtn =:= "rt_ffi_write_zigzag_from") orelse
                    (Rtn =:= "rt_ffi_write_zigzag_array")) of
                    true -> M1_1 = al_put(NzM, P1, true),
                    A3 = case (al_pairp(al_cdr(al_cdr(Args))) andalso al_pairp(al_cdr(al_cdr(al_cdr(Args))))) of
                        true -> al_nth(3, Args);
                        false -> nil
                    end,
                    case ((not (A3 =:= nil orelse A3 =:= [])) andalso (xa_air_v_op_tag(A3) =:= var)) of
                        true -> al_put(M1_1, xa_air_v_op_arg1(A3), true);
                        false -> M1_1
                    end;
                    false -> case ((Rtn =:= "rt_ffi_scan_copy_json_str") orelse
                        (Rtn =:= "rt_ffi_parse_i64_to") orelse
                        (Rtn =:= "rt_ffi_parse_f64_to") orelse
                        (Rtn =:= "rt_ffi_read_leb128_to") orelse
                        (Rtn =:= "rt_ffi_read_zigzag_to") orelse
                        (Rtn =:= "rt_ffi_read_zigzag_array")) of
                        true -> M1_2 = al_put(NzM, P1, true),
                        xa_air_opt_l_sbpos_maybe_put(M1_2, xa_air_opt_l_sbpos_nth_var_name(Args, 4));
                        false -> case ((Rtn =:= "rt_ffi_read_u8") orelse
                            (Rtn =:= "rt_ffi_write_u8") orelse
                            (Rtn =:= "rt_ffi_read_i64") orelse
                            (Rtn =:= "rt_ffi_read_i64_fx") orelse
                            (Rtn =:= "rt_ffi_write_i64") orelse
                            (Rtn =:= "rt_ffi_read_i32") orelse
                            (Rtn =:= "rt_ffi_read_u32") orelse
                            (Rtn =:= "rt_ffi_write_i32") orelse
                            (Rtn =:= "rt_ffi_read_u32_be") orelse
                            (Rtn =:= "rt_ffi_write_u32_be") orelse
                            (Rtn =:= "rt_ffi_read_u64_be") orelse
                            (Rtn =:= "rt_ffi_write_u64_be") orelse
                            (Rtn =:= "rt_ffi_read_f64") orelse
                            (Rtn =:= "rt_ffi_write_f64") orelse
                            (Rtn =:= "rt_ffi_read_f32") orelse
                            (Rtn =:= "rt_ffi_write_f32") orelse
                            (Rtn =:= "rt_ffi_write_leb128") orelse
                            (Rtn =:= "rt_ffi_write_zigzag") orelse
                            (Rtn =:= "rt_ffi_write_bytes") orelse
                            (Rtn =:= "rt_ffi_write_i64_dec") orelse
                            (Rtn =:= "rt_ffi_ptr_add")) of
                            true -> al_put(NzM, P1, true);
                            false -> NzM
                        end
                    end
                end
            end
        end
    end.

%% True when a `call.rt` target is verified to return a tagged fixnum on every normal-return path.
xa_air_opt_l_sbpos_rt_fix_ret_p(Rtn) ->
    ((Rtn =:= "rt_ffi_read_u8") orelse
        (Rtn =:= "rt_ffi_read_i64_fx") orelse
        (Rtn =:= "rt_ffi_read_i32") orelse
        (Rtn =:= "rt_ffi_read_u32") orelse
        (Rtn =:= "rt_ffi_read_u32_be") orelse
        (Rtn =:= "rt_ffi_scan_copy_json_str") orelse
        (Rtn =:= "rt_ffi_parse_i64_to") orelse
        (Rtn =:= "rt_ffi_parse_f64_to") orelse
        (Rtn =:= "rt_ffi_read_leb128_to") orelse
        (Rtn =:= "rt_ffi_read_zigzag_to") orelse
        (Rtn =:= "rt_ffi_read_zigzag_array") orelse
        (Rtn =:= "rt_ffi_write_leb128") orelse
        (Rtn =:= "rt_ffi_write_zigzag") orelse
        (Rtn =:= "rt_ffi_write_zigzag_from") orelse
        (Rtn =:= "rt_ffi_write_zigzag_array") orelse
        (Rtn =:= "rt_ffi_write_bytes") orelse
        (Rtn =:= "rt_ffi_write_i64_dec") orelse
        (Rtn =:= "rt_ffi_find_json_special") orelse
        (Rtn =:= "rt_ffi_skip_json_ws")).

%% True when operand `opnd` is a proven fixnum SSA variable under `fix-v` (raw `'imm-i` immediates are never
%% treated as tagged `val` fixnums, preventing any unboxed-immediate confusion on `l.select` or block edges).
xa_air_opt_l_sbpos_op_is_fix_p(Opnd, Ptype, FixV) ->
    ((xa_air_v_op_tag(Opnd) =:= var) andalso maps:is_key(xa_air_v_op_arg1(Opnd), FixV)).

%% True for instruction forms that introduce a fresh provably-fix-tagged value: `l.fix.word`, any
%% instruction whose refinement facts already carry the "fix" bit, fixnum `h.const` / copy / refine / select,
%% or single-dst `call.rt` to a runtime routine proven to always return a tagged fixnum on normal return.
xa_air_opt_l_sbpos_def_adds_fix_p(Op, Ins, FixV) ->
    case (Op =:= "l.fix.word") of
        true -> true;
        false -> case al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "fix")) of
            true -> true;
            false -> case (Op =:= "h.const") of
                true -> Dsts = xa_air_inst_dsts(Ins),
                Args = xa_air_inst_args(Ins),
                case (is_list(Dsts) andalso Dsts =/= []) of
                    true ->
                        case al_null(al_cdr(Dsts)) of
                            true ->
                                case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        case al_null(al_cdr(Args)) of
                                            true ->
                                                case (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "val") of
                                                    true ->
                                                        case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-i') of
                                                            true ->
                                                                xa_air_l_fixnum_fits(xa_air_v_op_arg1(al_car(Args)));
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
                false -> case ((Op =:= "h.refine") orelse (Op =:= "h.copy") orelse (Op =:= "l.copy")) of
                    true -> Args_1 = xa_air_inst_args(Ins),
                    ((is_list(Args_1) andalso Args_1 =/= []) andalso
                        (xa_air_v_op_tag(al_car(Args_1)) =:= var) andalso
                        maps:is_key(xa_air_v_op_arg1(al_car(Args_1)), FixV));
                    false -> case (Op =:= "l.select") of
                        true -> Dsts_1 = xa_air_inst_dsts(Ins),
                        Args_2 = xa_air_inst_args(Ins),
                        case (is_list(Dsts_1) andalso Dsts_1 =/= []) of
                            true ->
                                case al_null(al_cdr(Dsts_1)) of
                                    true ->
                                        case (is_list(Args_2) andalso Args_2 =/= []) of
                                            true ->
                                                case al_pairp(al_cdr(Args_2)) of
                                                    true ->
                                                        case al_pairp(al_cdr(al_cdr(Args_2))) of
                                                            true ->
                                                                begin
                                                                    Dty = xa_air_v_dst_type(al_car(Dsts_1)),
                                                                    case (al_str(Dty) =:= "val") of
                                                                        true ->
                                                                            case al_truthy(xa_air_opt_l_sbpos_op_is_fix_p(al_nth(1, Args_2), Dty, FixV)) of
                                                                                true ->
                                                                                    xa_air_opt_l_sbpos_op_is_fix_p(al_nth(2, Args_2), Dty, FixV);
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end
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
                        false -> case (Op =:= "call.rt") of
                            true -> Args_3 = xa_air_inst_args(Ins),
                            A0 = case (is_list(Args_3) andalso Args_3 =/= []) of
                                true -> al_car(Args_3);
                                false -> nil
                            end,
                            case (not (A0 =:= nil orelse A0 =:= [])) of
                                true ->
                                    case (xa_air_v_op_tag(A0) =:= 'imm-sym') of
                                        true ->
                                            xa_air_opt_l_sbpos_rt_fix_ret_p(al_str(xa_air_v_op_arg1(A0)));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Seeds the entry fix-v set from function parameters (block 0's params) that carry the "fix" refinement fact,
%% so closed-world guard-elided `i64`/fixnum params participate in the `(l.gt (l.val.bits p) 0)` fold.
xa_air_opt_l_sbpos_init_fix_v_params(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            P = al_car(Params),
            xa_air_opt_l_sbpos_init_fix_v_params(
                al_cdr(Params),
                case al_truthy(xa_air_v_has_fact_p(xa_air_v_param_facts(P), "fix")) of
                    true -> al_put(Acc, xa_air_v_param_name(P), true);
                    false -> Acc
                end
            )
    end.

%% Unified in-place `!map` prescan over reachable blocks in RPO order, tracking `has-cand` and `has-sb` (`l.tc.load sandbox`).
% local
% !unique: ZeroM: !map, VbM: !map, A7M: !map, FixM: !map, NfixM: !map, Gt0M: !map
% -spec xa_air_opt_l_sbpos_prescan_u(any(), list(), any(), integer(), integer(), any(), any(), map(), map(), map(), map(), map(), map()) -> any().
xa_air_opt_l_sbpos_prescan_u(Rpo, Blocks, Insts, I, Ni, HasCand, HasSb, ZeroM, VbM, A7M, FixM, NfixM, Gt0M) ->
    case (I < Ni) of
        true -> Ins = al_at(Insts, I),
        Op0 = xa_air_inst_op(Ins),
        Op = case is_list(Op0) of
            true -> Op0;
            false -> al_str(Op0)
        end,
        C0 = case (al_len(Op) > 2) of
            true -> al_at(Op, 0);
            false -> 0
        end,
        C2 = case (al_len(Op) > 2) of
            true -> al_at(Op, 2);
            false -> 0
        end,
        case (not (((C0 =:= 104) andalso (C2 =:= 99)) orelse
            ((C0 =:= 108) andalso
                ((C2 =:= 118) orelse
                    (C2 =:= 97) orelse
                    (C2 =:= 101) orelse
                    (C2 =:= 110) orelse
                    (C2 =:= 103) orelse
                    (C2 =:= 108) orelse
                    (C2 =:= 116))))) of
            true ->
                xa_air_opt_l_sbpos_prescan_u(
                    Rpo,
                    Blocks,
                    Insts,
                    al_wrap((I + 1)),
                    Ni,
                    HasCand,
                    HasSb,
                    ZeroM,
                    VbM,
                    A7M,
                    FixM,
                    NfixM,
                    Gt0M
                );
            false ->
                Dsts = xa_air_inst_dsts(Ins),
                D0 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                    true -> xa_air_v_dst_name(al_car(Dsts));
                    false -> nil
                end,
                Args = xa_air_inst_args(Ins),
                ZHit = ((not (D0 =:= nil orelse D0 =:= [])) andalso
                    (C0 =:= 104) andalso
                    (Op =:= "h.const") andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_null(al_cdr(Args)) andalso
                    (xa_air_v_op_tag(al_car(Args)) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(al_car(Args)) =:= 0)),
                VbHit = ((not (D0 =:= nil orelse D0 =:= [])) andalso
                    (C2 =:= 118) andalso
                    (Op =:= "l.val.bits") andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_null(al_cdr(Args)) andalso
                    (xa_air_v_op_tag(al_car(Args)) =:= var)),
                Vb1 = case al_truthy(VbHit) of
                    true -> al_put(VbM, D0, xa_air_v_op_arg1(al_car(Args)));
                    false -> VbM
                end,
                A7v = case ((not (D0 =:= nil orelse D0 =:= [])) andalso (C2 =:= 97) andalso (Op =:= "l.and")) of
                    true -> xa_air_opt_l_sbpos_var_imm(Args, 7);
                    false -> nil
                end,
                A71 = case ((not (A7v =:= nil orelse A7v =:= [])) andalso maps:is_key(A7v, Vb1)) of
                    true -> al_put(A7M, D0, maps:get(A7v, Vb1, nil));
                    false -> A7M
                end,
                Eq0v = case ((not (D0 =:= nil orelse D0 =:= [])) andalso (C2 =:= 101) andalso (Op =:= "l.eq")) of
                    true -> xa_air_opt_l_sbpos_var_imm(Args, 0);
                    false -> nil
                end,
                FixVal = case (not (Eq0v =:= nil orelse Eq0v =:= [])) of
                    true -> maps:get(Eq0v, A71, nil);
                    false -> nil
                end,
                FixHit = (not (FixVal =:= nil orelse FixVal =:= [])),
                Ne0v = case ((not (D0 =:= nil orelse D0 =:= [])) andalso (C2 =:= 110) andalso (Op =:= "l.ne")) of
                    true -> xa_air_opt_l_sbpos_var_imm(Args, 0);
                    false -> nil
                end,
                NfixVal = case (not (Ne0v =:= nil orelse Ne0v =:= [])) of
                    true -> maps:get(Ne0v, A71, nil);
                    false -> nil
                end,
                NfixHit = (not (NfixVal =:= nil orelse NfixVal =:= [])),
                Gtv = case (((C2 =:= 103) orelse (C2 =:= 108)) andalso (not (D0 =:= nil orelse D0 =:= []))) of
                    true -> xa_air_opt_l_sbpos_gt0_var(Op, Args);
                    false -> nil
                end,
                SbHit = case (C2 =:= 116) of
                    true ->
                        xa_air_opt_l_sbpos_tc_sb_p(Op, Args, xa_air_inst_attrs(Ins));
                    false -> nil
                end,
                xa_air_opt_l_sbpos_prescan_u(
                    Rpo,
                    Blocks,
                    Insts,
                    al_wrap((I + 1)),
                    Ni,
                    case HasCand of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case SbHit of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case (not (Gtv =:= nil orelse Gtv =:= [])) of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case FixHit of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> NfixHit end
                                    end
                            end
                    end,
                    case HasSb of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> SbHit end,
                    case al_truthy(ZHit) of
                        true -> al_put(ZeroM, D0, true);
                        false -> ZeroM
                    end,
                    Vb1,
                    A71,
                    case al_truthy(FixHit) of
                        true -> al_put(FixM, D0, FixVal);
                        false -> FixM
                    end,
                    case al_truthy(NfixHit) of
                        true -> al_put(NfixM, D0, NfixVal);
                        false -> NfixM
                    end,
                    case (not (Gtv =:= nil orelse Gtv =:= [])) of
                        true -> al_put(Gt0M, D0, Gtv);
                        false -> Gt0M
                    end
                )
        end;
        false -> case (Rpo =:= nil orelse Rpo =:= []) of
            true -> [HasCand, ZeroM, VbM, FixM, NfixM, Gt0M, HasSb];
            false -> Nis = xa_air_blk_insts(al_at(Blocks, al_car(Rpo))),
            xa_air_opt_l_sbpos_prescan_u(
                al_cdr(Rpo),
                Blocks,
                Nis,
                0,
                al_len(Nis),
                HasCand,
                HasSb,
                ZeroM,
                VbM,
                A7M,
                FixM,
                NfixM,
                Gt0M
            )
        end
    end.

%% Prescans all reachable blocks in RPO order using in-place `!map`s so every SSA def is seen before its uses.
xa_air_opt_l_sbpos_prescan_rpo(Rpo, Blocks, HasCand, ZeroM, VbM, A7M, FixM, NfixM, Gt0M) ->
    xa_air_opt_l_sbpos_prescan_u(Rpo, Blocks, nil, 0, 0, HasCand, nil, #{}, #{}, #{}, #{}, #{}, #{}).

%% Intersects keys of `ks` against `other`, accumulating matching entries into `acc`.
xa_air_opt_l_sbpos_map_inter_loop(Ks, Other, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xa_air_opt_l_sbpos_map_inter_loop(
                al_cdr(Ks),
                Other,
                case maps:is_key(K, Other) of
                    true -> al_put(Acc, K, true);
                    false -> Acc
                end
            )
    end.

%% True when every key of the boolean fact map `m1` is in `m2`: one native unsorted merge, no sorted `map-keys`.
xa_air_opt_l_sbpos_sub_p(M1, M2) ->
    ((M1 =:= M2) orelse (al_len(map_merge(M2, M1)) =:= al_len(M2))).

%% Computes the key intersection of two boolean fact maps (every value is `t`): an operand contained in the other is
%% the result as is; otherwise the smaller map's keys are scanned.
xa_air_opt_l_sbpos_map_inter(M1, M2) ->
    N1 = al_len(M1),
    N2 = al_len(M2),
    case (M1 =:= M2) of
        true -> M1;
        false -> case ((N1 =:= 0) orelse (N2 =:= 0)) of
            true -> #{};
            false -> case (N1 =< N2) of
                true -> case al_truthy(xa_air_opt_l_sbpos_sub_p(M1, M2)) of
                    true -> M1;
                    false -> xa_air_opt_l_sbpos_map_inter_loop(maps:keys(M1), M2, #{})
                end;
                false -> case al_truthy(xa_air_opt_l_sbpos_sub_p(M2, M1)) of
                    true -> M2;
                    false -> xa_air_opt_l_sbpos_map_inter_loop(maps:keys(M2), M1, #{})
                end
            end
        end
    end.

%% True when two boolean fact maps contain the exact same key set.
xa_air_opt_l_sbpos_map_eq_p(M1, M2) ->
    case (al_len(M1) =:= al_len(M2)) of true -> xa_air_opt_l_sbpos_sub_p(M1, M2); false -> nil end.

%% Lattice bottom state: nothing known about TC[sandbox] or positive/fixnum SSA values.
xa_air_opt_l_sbpos_bot() ->
    [nil, #{}, #{}, #{}, #{}].

%% Lattice meet of two dataflow states (`'top` is the identity element).
xa_air_opt_l_sbpos_meet(S1, S2) ->
    case ((S1 =:= top) orelse (S1 =:= S2)) of
        true -> S2;
        false -> case (S2 =:= top) of
            true -> S1;
            false -> [
                case al_truthy(al_nth(0, S1)) of true -> al_nth(0, S2); false -> nil end,
                xa_air_opt_l_sbpos_map_inter(al_nth(1, S1), al_nth(1, S2)),
                xa_air_opt_l_sbpos_map_inter(al_nth(2, S1), al_nth(2, S2)),
                xa_air_opt_l_sbpos_map_inter(al_nth(3, S1), al_nth(3, S2)),
                xa_air_opt_l_sbpos_map_inter(al_nth(4, S1), al_nth(4, S2))
            ]
        end
    end.

%% Exact structural equality on two concrete dataflow states (for fixpoint convergence).
xa_air_opt_l_sbpos_state_eq_p(S1, S2) ->
    case (S1 =:= S2) of
        true -> true;
        false -> case ((S1 =:= top) orelse (S2 =:= top)) of
            true -> nil;
            false -> case (al_nth(0, S1) =:= al_nth(0, S2)) of
                true ->
                    case al_truthy(xa_air_opt_l_sbpos_map_eq_p(al_nth(1, S1), al_nth(1, S2))) of
                        true ->
                            case al_truthy(xa_air_opt_l_sbpos_map_eq_p(al_nth(2, S1), al_nth(2, S2))) of
                                true ->
                                    case al_truthy(xa_air_opt_l_sbpos_map_eq_p(al_nth(3, S1), al_nth(3, S2))) of
                                        true ->
                                            xa_air_opt_l_sbpos_map_eq_p(al_nth(4, S1), al_nth(4, S2));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Transfers `(sb-not2 pos-m pos-v nz-v fix-v)` plus intra-block `sb-loads`/`sb-eq2s` across one block's instructions.
xa_air_opt_l_sbpos_xfer_insts(Insts, I, N, Sb, PosM, PosV, NzV, FixV, SbLoads, SbEq2s, ZeroM) ->
    case (I >= N) of
        true -> al_cons([Sb, PosM, PosV, NzV, FixV], SbEq2s);
        false ->
            Ins = al_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            D0 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Args = xa_air_inst_args(Ins),
            Attrs = xa_air_inst_attrs(Ins),
            FixV_1 = case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(Op, Ins, FixV))) of
                true -> al_put(FixV, D0, true);
                false -> FixV
            end,
            case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                (Op =:= "call.rt") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                true -> Rtn = al_str(xa_air_v_op_arg1(al_car(Args))),
                Nz1 = xa_air_opt_l_sbpos_rt_nz_args(Rtn, Args, ZeroM, NzV),
                case al_truthy(xa_air_opt_l_sbpos_rt_gated_p(Rtn)) of
                    true -> xa_air_opt_l_sbpos_xfer_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        true,
                        PosM,
                        PosV,
                        Nz1,
                        FixV_1,
                        SbLoads,
                        SbEq2s,
                        ZeroM
                    );
                    false -> case al_truthy(xa_air_opt_l_sbpos_rt_pure_p(Rtn)) of
                        true -> xa_air_opt_l_sbpos_xfer_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Sb,
                            PosM,
                            PosV,
                            Nz1,
                            FixV_1,
                            SbLoads,
                            SbEq2s,
                            ZeroM
                        );
                        false -> xa_air_opt_l_sbpos_xfer_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            nil,
                            PosM,
                            PosV,
                            Nz1,
                            FixV_1,
                            #{},
                            #{},
                            ZeroM
                        )
                    end
                end;
                false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                    al_truthy(xa_air_opt_l_sbpos_tc_sb_p(Op, Args, Attrs))) of
                    true -> xa_air_opt_l_sbpos_xfer_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Sb,
                        PosM,
                        PosV,
                        NzV,
                        FixV_1,
                        al_put(SbLoads, D0, true),
                        SbEq2s,
                        ZeroM
                    );
                    false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso (Op =:= "l.eq")) of
                        true -> Sbm = xa_air_opt_l_sbpos_var_imm(Args, 2),
                        Eq1 = case ((not (Sbm =:= nil orelse Sbm =:= [])) andalso maps:is_key(Sbm, SbLoads)) of
                            true -> al_put(SbEq2s, D0, true);
                            false -> SbEq2s
                        end,
                        xa_air_opt_l_sbpos_xfer_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Sb,
                            PosM,
                            PosV,
                            NzV,
                            FixV_1,
                            SbLoads,
                            Eq1,
                            ZeroM
                        );
                        false -> case al_truthy(xa_air_opt_l_sbpos_safe_op_p(Op)) of
                            true -> xa_air_opt_l_sbpos_xfer_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Sb,
                                PosM,
                                PosV,
                                NzV,
                                FixV_1,
                                SbLoads,
                                SbEq2s,
                                ZeroM
                            );
                            false -> xa_air_opt_l_sbpos_xfer_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                nil,
                                PosM,
                                PosV,
                                NzV,
                                FixV_1,
                                #{},
                                #{},
                                ZeroM
                            )
                        end
                    end
                end
            end
    end.

%% Removes all block-parameter names in `params` from `fix-v` (conservative fallback for unmatched/mismatched edges).
xa_air_opt_l_sbpos_del_params(Params, FixV) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> FixV;
        false ->
            Pn = xa_air_v_param_name(al_car(Params)),
            xa_air_opt_l_sbpos_del_params(
                al_cdr(Params),
                case maps:is_key(Pn, FixV) of
                    true -> maps:remove(Pn, FixV);
                    false -> FixV
                end
            )
    end.

%% Simultaneously binds `params` from incoming `eargs` against snapshot `old-fix`, setting proven-fix params and
%% clearing non-fix params so backedges cannot retain stale loop-header facts from prior fixpoint iterations.
xa_air_opt_l_sbpos_bind_params_loop(Params, Eargs, OldFix, CurFix) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> CurFix;
        false ->
            P = al_car(Params),
            Pn = xa_air_v_param_name(P),
            Pt = xa_air_v_param_type(P),
            Ok = case xa_air_v_has_fact_p(xa_air_v_param_facts(P), "fix") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_opt_l_sbpos_op_is_fix_p(al_car(Eargs), Pt, OldFix)
            end,
            Nf = case al_truthy(Ok) of
                true -> al_put(CurFix, Pn, true);
                false -> case maps:is_key(Pn, CurFix) of
                    true -> maps:remove(Pn, CurFix);
                    false -> CurFix
                end
            end,
            xa_air_opt_l_sbpos_bind_params_loop(al_cdr(Params), al_cdr(Eargs), OldFix, Nf)
    end.

%% Applies incoming edge argument list `eargs` to target block parameters `bparams` on state `st`.
xa_air_opt_l_sbpos_with_edge_params(St, Bparams, Eargs) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> St;
        false ->
            OldFx = al_nth(4, St),
            NewFx = case (xa_list_len(Bparams) =:= xa_list_len(Eargs)) of
                true -> xa_air_opt_l_sbpos_bind_params_loop(Bparams, Eargs, OldFx, OldFx);
                false -> xa_air_opt_l_sbpos_del_params(Bparams, OldFx)
            end,
            [al_nth(0, St), al_nth(1, St), al_nth(2, St), al_nth(3, St), NewFx]
    end.

%% Conservatively clears all `bparams` from `st`'s `fix-v` when no matching edge-argument list is available.
xa_air_opt_l_sbpos_clear_edge_params(St, Bparams) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> St;
        false ->
            [
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St),
                al_nth(3, St),
                xa_air_opt_l_sbpos_del_params(Bparams, al_nth(4, St))
            ]
    end.

%% Refines a `br` predecessor's exit state for its true (`is-true-p=t`) or false arm when `bt != bf`.
xa_air_opt_l_sbpos_br_arm_state(OutPair, COp, IsTrueP, Bt, Bf, Info) ->
    St = al_car(OutPair),
    SbEq2s = al_cdr(OutPair),
    case ((not (xa_air_v_op_tag(COp) =:= var)) orelse
        (Bt =:= nil orelse Bt =:= []) orelse
        (Bf =:= nil orelse Bf =:= []) orelse
        (Bt =:= Bf)) of
        true -> St;
        false ->
            Cn = xa_air_v_op_arg1(COp),
            Sb = al_nth(0, St),
            PosM = al_nth(1, St),
            PosV = al_nth(2, St),
            NzV = al_nth(3, St),
            FixV = al_nth(4, St),
            VbM = al_nth(2, Info),
            FixM = al_nth(3, Info),
            Gt0M = al_nth(5, Info),
            case (not al_truthy(IsTrueP)) of
                true ->
                    case maps:is_key(Cn, SbEq2s) of
                        true -> [true, PosM, PosV, NzV, FixV];
                        false -> St
                    end;
                false ->
                    Gv = maps:get(Cn, Gt0M, nil),
                    Gp = case (Gv =:= nil orelse Gv =:= []) of
                        true -> nil;
                        false -> maps:get(Gv, VbM, nil)
                    end,
                    Pos1 = case (Gv =:= nil orelse Gv =:= []) of
                        true -> PosM;
                        false -> al_put(PosM, Gv, true)
                    end,
                    Pv1 = case (Gp =:= nil orelse Gp =:= []) of
                        true -> PosV;
                        false -> al_put(PosV, Gp, true)
                    end,
                    Nz1 = case (Gp =:= nil orelse Gp =:= []) of
                        true -> NzV;
                        false -> al_put(NzV, Gp, true)
                    end,
                    Fp = maps:get(Cn, FixM, nil),
                    Fx1 = case (Fp =:= nil orelse Fp =:= []) of
                        true -> FixV;
                        false -> al_put(FixV, Fp, true)
                    end,
                    [Sb, Pos1, Pv1, Nz1, Fx1]
            end
    end.

%% Meets all `switch` outgoing arms targeting `dst-b` (with their edge argument lists) into `acc`, returning `(cons acc hit-p)`.
xa_air_opt_l_sbpos_meet_sw_edges(Sargs, St, Blkidx, DstB, Bparams, Acc, HitP) ->
    case (Sargs =:= nil orelse Sargs =:= []) of
        true -> al_cons(Acc, HitP);
        false ->
            A = al_car(Sargs),
            Tag = xa_air_v_op_tag(A),
            Bref = case (Tag =:= 'blk-ref') of
                true -> A;
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_v_op_arg2(A);
                    false -> nil
                end
            end,
            case ((not (Bref =:= nil orelse Bref =:= [])) andalso
                (xa_air_v_op_tag(Bref) =:= 'blk-ref') andalso
                (maps:get(xa_air_v_op_arg1(Bref), Blkidx, nil) =:= DstB)) of
                true ->
                    xa_air_opt_l_sbpos_meet_sw_edges(
                        al_cdr(Sargs),
                        St,
                        Blkidx,
                        DstB,
                        Bparams,
                        xa_air_opt_l_sbpos_meet(
                            Acc,
                            xa_air_opt_l_sbpos_with_edge_params(St, Bparams, xa_air_v_op_arg2(Bref))
                        ),
                        true
                    );
                false -> xa_air_opt_l_sbpos_meet_sw_edges(al_cdr(Sargs), St, Blkidx, DstB, Bparams, Acc, HitP)
            end
    end.

%% Meets every outgoing CFG edge from one predecessor `term` targeting `dst-b`, refining branch guards before
%% binding `bparams` from each edge's argument list (handling multi-edge `br`/`switch` joins soundly).
xa_air_opt_l_sbpos_meet_pred_edges(OutPair, Term, Blkidx, Info, DstB, Bparams, Acc) ->
    St = al_car(OutPair),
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
        (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref') andalso
        (maps:get(xa_air_v_op_arg1(al_car(Targs)), Blkidx, nil) =:= DstB)) of
        true -> xa_air_opt_l_sbpos_meet(
            Acc,
            xa_air_opt_l_sbpos_with_edge_params(St, Bparams, xa_air_v_op_arg2(al_car(Targs)))
        );
        false -> case ((Top =:= "br") andalso
            (is_list(Targs) andalso Targs =/= []) andalso
            al_pairp(al_cdr(Targs)) andalso
            al_pairp(al_cdr(al_cdr(Targs)))) of
            true -> COp = al_nth(0, Targs),
            BtOp = al_nth(1, Targs),
            BfOp = al_nth(2, Targs),
            Bt = case (xa_air_v_op_tag(BtOp) =:= 'blk-ref') of
                true -> maps:get(xa_air_v_op_arg1(BtOp), Blkidx, nil);
                false -> nil
            end,
            Bf = case (xa_air_v_op_tag(BfOp) =:= 'blk-ref') of
                true -> maps:get(xa_air_v_op_arg1(BfOp), Blkidx, nil);
                false -> nil
            end,
            HitT = (Bt =:= DstB),
            HitF = (Bf =:= DstB),
            Acc1 = case al_truthy(HitT) of
                true ->
                    xa_air_opt_l_sbpos_meet(
                        Acc,
                        xa_air_opt_l_sbpos_with_edge_params(
                            xa_air_opt_l_sbpos_br_arm_state(OutPair, COp, true, Bt, Bf, Info),
                            Bparams,
                            xa_air_v_op_arg2(BtOp)
                        )
                    );
                false -> Acc
            end,
            Acc2 = case al_truthy(HitF) of
                true ->
                    xa_air_opt_l_sbpos_meet(
                        Acc1,
                        xa_air_opt_l_sbpos_with_edge_params(
                            xa_air_opt_l_sbpos_br_arm_state(OutPair, COp, nil, Bt, Bf, Info),
                            Bparams,
                            xa_air_v_op_arg2(BfOp)
                        )
                    );
                false -> Acc1
            end,
            case (al_truthy(HitT) orelse al_truthy(HitF)) of
                true -> Acc2;
                false -> xa_air_opt_l_sbpos_meet(Acc, xa_air_opt_l_sbpos_clear_edge_params(St, Bparams))
            end;
            false -> case ((Top =:= "switch") andalso (is_list(Targs) andalso Targs =/= [])) of
                true -> R = xa_air_opt_l_sbpos_meet_sw_edges(al_cdr(Targs), St, Blkidx, DstB, Bparams, Acc, nil),
                case al_truthy(al_cdr(R)) of
                    true -> al_car(R);
                    false -> xa_air_opt_l_sbpos_meet(Acc, xa_air_opt_l_sbpos_clear_edge_params(St, Bparams))
                end;
                false -> xa_air_opt_l_sbpos_meet(Acc, xa_air_opt_l_sbpos_clear_edge_params(St, Bparams))
            end
        end
    end.

%% Meets incoming edge states from predecessor list `ps` into accumulator `acc` (`'top` until a visited pred is seen).
xa_air_opt_l_sbpos_meet_preds(Ps, DstB, Bparams, Blocks, OutM, Blkidx, Info, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            Op = maps:get(P, OutM, nil),
            case (Op =:= nil orelse Op =:= []) of
                true -> xa_air_opt_l_sbpos_meet_preds(al_cdr(Ps), DstB, Bparams, Blocks, OutM, Blkidx, Info, Acc);
                false ->
                    xa_air_opt_l_sbpos_meet_preds(
                        al_cdr(Ps),
                        DstB,
                        Bparams,
                        Blocks,
                        OutM,
                        Blkidx,
                        Info,
                        xa_air_opt_l_sbpos_meet_pred_edges(
                            Op,
                            xa_air_blk_term(al_at(Blocks, P)),
                            Blkidx,
                            Info,
                            DstB,
                            Bparams,
                            Acc
                        )
                    )
            end
    end.

%% Entry/handler/unreachable fallback: carries the per-fn `init-fix-v` seeded from (facts fix) params so
%% immutable parameter facts hold on every reachable block including handlers.
xa_air_opt_l_sbpos_bot_init(InitFixV) ->
    [nil, #{}, #{}, #{}, InitFixV].

%% Fast transfer over one block when `has-sb == nil` and `gt0-m` is empty: only tracks `fix-v` additions (zero map allocs).
% local
% -spec xa_air_opt_l_sbpos_xfer_fix_only(any(), integer(), integer(), any()) -> any().
xa_air_opt_l_sbpos_xfer_fix_only(Insts, I, N, FixV) ->
    case (I >= N) of
        true -> FixV;
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            D0 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            case (D0 =:= nil orelse D0 =:= []) of
                true -> xa_air_opt_l_sbpos_xfer_fix_only(Insts, al_wrap((I + 1)), N, FixV);
                false ->
                    Op0 = xa_air_inst_op(Ins),
                    Op = case is_list(Op0) of
                        true -> Op0;
                        false -> al_str(Op0)
                    end,
                    xa_air_opt_l_sbpos_xfer_fix_only(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        case al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(Op, Ins, FixV)) of
                            true -> al_put(FixV, D0, true);
                            false -> FixV
                        end
                    )
            end
    end.

%% Fused `!map` (`in-m`) bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps).
% local
% !unique: InM: !map
% -spec xa_air_opt_l_sbpos_fix_u(any(), any(), any(), any(), any(), any(), any(), any(), any(), map(), any(), any()) -> any().
xa_air_opt_l_sbpos_fix_u(Iter, MaxIter, FullRpo, Rpo, Blocks, Preds, Blkidx, Info, InitBot, InM, OutM, Chg) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> case (not al_truthy(Chg)) of
            true -> al_cons(InM, OutM);
            false -> case (al_wrap((Iter + 1)) >= MaxIter) of
                true -> nil;
                false -> xa_air_opt_l_sbpos_fix_u(
                    al_wrap((Iter + 1)),
                    MaxIter,
                    FullRpo,
                    FullRpo,
                    Blocks,
                    Preds,
                    Blkidx,
                    Info,
                    InitBot,
                    InM,
                    OutM,
                    nil
                )
            end
        end;
        false -> B = al_car(Rpo),
        Ps = maps:get(B, Preds, nil),
        Bparams = case (B =:= 0) of
            true -> nil;
            false -> xa_air_blk_params(al_at(Blocks, B))
        end,
        StIn0 = case ((B =:= 0) orelse (Ps =:= handler) orelse (Ps =:= nil orelse Ps =:= [])) of
            true -> InitBot;
            false -> M = xa_air_opt_l_sbpos_meet_preds(Ps, B, Bparams, Blocks, OutM, Blkidx, Info, top),
            case (M =:= top) of
                true -> InitBot;
                false -> M
            end
        end,
        StIn = case (Bparams =:= nil orelse Bparams =:= []) of
            true -> StIn0;
            false ->
                [
                    al_nth(0, StIn0),
                    al_nth(1, StIn0),
                    al_nth(2, StIn0),
                    al_nth(3, StIn0),
                    xa_air_opt_l_sbpos_init_fix_v_params(Bparams, al_nth(4, StIn0))
                ]
        end,
        PrevIn = maps:get(B, InM, nil),
        Bchg = ((PrevIn =:= nil orelse PrevIn =:= []) orelse
            (not al_truthy(xa_air_opt_l_sbpos_state_eq_p(PrevIn, StIn)))),
        Insts = xa_air_blk_insts(al_at(Blocks, B)),
        FixOnly = ((not al_truthy(al_nth(6, Info))) andalso (al_len(al_nth(5, Info)) =:= 0)),
        OutPair = case (al_truthy(Bchg) orelse al_null(maps:get(B, OutM, nil))) of
            true ->
                case al_truthy(FixOnly) of
                    true ->
                        Fx1 = xa_air_opt_l_sbpos_xfer_fix_only(Insts, 0, al_len(Insts), al_nth(4, StIn)),
                        al_cons(case (Fx1 =:= al_nth(4, StIn)) of
    true -> StIn;
    false -> [nil, al_nth(1, StIn), al_nth(2, StIn), al_nth(3, StIn), Fx1]
end, #{});
                    false ->
                        xa_air_opt_l_sbpos_xfer_insts(
                            Insts,
                            0,
                            al_len(Insts),
                            al_nth(0, StIn),
                            al_nth(1, StIn),
                            al_nth(2, StIn),
                            al_nth(3, StIn),
                            al_nth(4, StIn),
                            #{},
                            #{},
                            al_nth(1, Info)
                        )
                end;
            false -> maps:get(B, OutM, nil)
        end,
        xa_air_opt_l_sbpos_fix_u(
            Iter,
            MaxIter,
            FullRpo,
            al_cdr(Rpo),
            Blocks,
            Preds,
            Blkidx,
            Info,
            InitBot,
            case al_truthy(Bchg) of
                true -> al_put(InM, B, StIn);
                false -> InM
            end,
            case al_truthy(Bchg) of
                true -> al_put(OutM, B, OutPair);
                false -> OutM
            end,
            case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Bchg end
        )
    end.

%% Bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps); returns `(cons in-m out-m)` or nil.
xa_air_opt_l_sbpos_fixpoint(Iter, MaxIter, Rpo, Blocks, Preds, Blkidx, Info, InitBot, InM, OutM) ->
    case (Iter >= MaxIter) of
        true -> nil;
        false ->
            xa_air_opt_l_sbpos_fix_u(
                Iter,
                MaxIter,
                Rpo,
                Rpo,
                Blocks,
                Preds,
                Blkidx,
                Info,
                InitBot,
                case (al_len(InM) =:= 0) of
                    true -> #{};
                    false -> xa_air_copy_to_umap(maps:keys(InM), InM, #{})
                end,
                OutM,
                nil
            )
    end.

%% True when `(signed-i64 v) > 0` is guaranteed by `pos-m`, `pos-v`, or `nz-v` + `fix-v`.
xa_air_opt_l_sbpos_pos_proven_p(V, PosM, PosV, NzV, FixV, VbM) ->
    case maps:is_key(V, PosM) of
        true -> true;
        false ->
            P = maps:get(V, VbM, nil),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> (maps:is_key(P, PosV) orelse (maps:is_key(P, NzV) andalso maps:is_key(P, FixV)))
            end
    end.

%% Rewrites one block's instructions using the converged entry state, folding proven `sandbox == 2` and `v > 0` tests.
xa_air_opt_l_sbpos_rw_insts(Insts, I, N, Sb, PosM, PosV, NzV, FixV, SbLoads, Info, FoldedB1, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                FoldedB1,
                Chg
            ];
        false ->
            Ins = al_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            D0 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Args = xa_air_inst_args(Ins),
            Attrs = xa_air_inst_attrs(Ins),
            ZeroM = al_nth(1, Info),
            VbM = al_nth(2, Info),
            FixV_1 = case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(Op, Ins, FixV))) of
                true -> al_put(FixV, D0, true);
                false -> FixV
            end,
            case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                al_truthy(Sb) andalso
                (Op =:= "l.eq") andalso
                al_truthy(begin
                    Sbm = xa_air_opt_l_sbpos_var_imm(Args, 2),
                    ((not (Sbm =:= nil orelse Sbm =:= [])) andalso maps:is_key(Sbm, SbLoads))
                end)) of
                true -> Acc0 = case al_truthy(Chg) of
                    true -> Acc;
                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                end,
                Nins = xa_air_opt_l_b1_fold_inst(Dsts, xa_air_inst_src(Ins), Attrs, nil),
                xa_air_opt_l_sbpos_rw_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Sb,
                    PosM,
                    PosV,
                    NzV,
                    FixV_1,
                    SbLoads,
                    Info,
                    al_put(FoldedB1, D0, '$alien:sym:false'),
                    al_cons(Nins, Acc0),
                    true
                );
                false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                    al_truthy(begin
                        Gv = xa_air_opt_l_sbpos_gt0_var(Op, Args),
                        case (not (Gv =:= nil orelse Gv =:= [])) of
                            true ->
                                xa_air_opt_l_sbpos_pos_proven_p(Gv, PosM, PosV, NzV, FixV_1, VbM);
                            false -> nil
                        end
                    end)) of
                    true -> Acc0_1 = case al_truthy(Chg) of
                        true -> Acc;
                        false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                    end,
                    Nins_1 = xa_air_opt_l_b1_fold_inst(Dsts, xa_air_inst_src(Ins), Attrs, true),
                    xa_air_opt_l_sbpos_rw_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Sb,
                        PosM,
                        PosV,
                        NzV,
                        FixV_1,
                        SbLoads,
                        Info,
                        al_put(FoldedB1, D0, '$alien:sym:true'),
                        al_cons(Nins_1, Acc0_1),
                        true
                    );
                    false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                        al_truthy(begin
                            FixM = al_nth(3, Info),
                            Fv = maps:get(D0, FixM, nil),
                            ((not (Fv =:= nil orelse Fv =:= [])) andalso maps:is_key(Fv, FixV_1))
                        end)) of
                        true -> Acc0_2 = case al_truthy(Chg) of
                            true -> Acc;
                            false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                        end,
                        Nins_2 = xa_air_opt_l_b1_fold_inst(Dsts, xa_air_inst_src(Ins), Attrs, true),
                        xa_air_opt_l_sbpos_rw_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Sb,
                            PosM,
                            PosV,
                            NzV,
                            FixV_1,
                            SbLoads,
                            Info,
                            al_put(FoldedB1, D0, '$alien:sym:true'),
                            al_cons(Nins_2, Acc0_2),
                            true
                        );
                        false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                            al_truthy(begin
                                NfixM = al_nth(4, Info),
                                Nfv = maps:get(D0, NfixM, nil),
                                ((not (Nfv =:= nil orelse Nfv =:= [])) andalso maps:is_key(Nfv, FixV_1))
                            end)) of
                            true -> Acc0_3 = case al_truthy(Chg) of
                                true -> Acc;
                                false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                            end,
                            Nins_3 = xa_air_opt_l_b1_fold_inst(Dsts, xa_air_inst_src(Ins), Attrs, nil),
                            xa_air_opt_l_sbpos_rw_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Sb,
                                PosM,
                                PosV,
                                NzV,
                                FixV_1,
                                SbLoads,
                                Info,
                                al_put(FoldedB1, D0, '$alien:sym:false'),
                                al_cons(Nins_3, Acc0_3),
                                true
                            );
                            false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                                (Op =:= "call.rt") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                                true -> Rtn = al_str(xa_air_v_op_arg1(al_car(Args))),
                                Nz1 = xa_air_opt_l_sbpos_rt_nz_args(Rtn, Args, ZeroM, NzV),
                                Sb1 = case al_truthy(xa_air_opt_l_sbpos_rt_gated_p(Rtn)) of
                                    true -> true;
                                    false -> case al_truthy(xa_air_opt_l_sbpos_rt_pure_p(Rtn)) of
                                        true -> Sb;
                                        false -> nil
                                    end
                                end,
                                Sl1 = case al_truthy(xa_air_opt_l_sbpos_rt_pure_p(Rtn)) of
                                    true -> SbLoads;
                                    false -> #{}
                                end,
                                xa_air_opt_l_sbpos_rw_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Sb1,
                                    PosM,
                                    PosV,
                                    Nz1,
                                    FixV_1,
                                    Sl1,
                                    Info,
                                    FoldedB1,
                                    case al_truthy(Chg) of
                                        true -> al_cons(Ins, Acc);
                                        false -> Acc
                                    end,
                                    Chg
                                );
                                false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                                    al_truthy(xa_air_opt_l_sbpos_tc_sb_p(Op, Args, Attrs))) of
                                    true -> xa_air_opt_l_sbpos_rw_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Sb,
                                        PosM,
                                        PosV,
                                        NzV,
                                        FixV_1,
                                        al_put(SbLoads, D0, true),
                                        Info,
                                        FoldedB1,
                                        case al_truthy(Chg) of
                                            true -> al_cons(Ins, Acc);
                                            false -> Acc
                                        end,
                                        Chg
                                    );
                                    false -> case al_truthy(xa_air_opt_l_sbpos_safe_op_p(Op)) of
                                        true -> xa_air_opt_l_sbpos_rw_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Sb,
                                            PosM,
                                            PosV,
                                            NzV,
                                            FixV_1,
                                            SbLoads,
                                            Info,
                                            FoldedB1,
                                            case al_truthy(Chg) of
                                                true -> al_cons(Ins, Acc);
                                                false -> Acc
                                            end,
                                            Chg
                                        );
                                        false -> xa_air_opt_l_sbpos_rw_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            nil,
                                            PosM,
                                            PosV,
                                            NzV,
                                            FixV_1,
                                            #{},
                                            Info,
                                            FoldedB1,
                                            case al_truthy(Chg) of
                                                true -> al_cons(Ins, Acc);
                                                false -> Acc
                                            end,
                                            Chg
                                        )
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Rewrites all reachable blocks in RPO order using the converged dataflow states and folds `br` on folded b1s.
xa_air_opt_l_sbpos_rw_rpo(Rpo, Blocks, InM, Info, FoldedB1, BlksM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> BlksM;
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            St = maps:get(B, InM, nil),
            Insts = xa_air_blk_insts(Blk),
            Rr = xa_air_opt_l_sbpos_rw_insts(
                Insts,
                0,
                al_len(Insts),
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St),
                al_nth(3, St),
                al_nth(4, St),
                #{},
                Info,
                FoldedB1,
                nil,
                nil
            ),
            Ninsts = al_nth(0, Rr),
            Fb1 = al_nth(1, Rr),
            Ichg = al_nth(2, Rr),
            Term = xa_air_blk_term(Blk),
            Nterm = case (al_len(Fb1) =:= 0) of
                true -> Term;
                false -> xa_air_opt_cfold_term(Term, Fb1)
            end,
            Tchg = (not (Nterm =:= Term)),
            Bm1 = case (al_truthy(Ichg) orelse al_truthy(Tchg)) of
                true ->
                    al_put(BlksM, B, xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ninsts,
    Nterm,
    xa_air_blk_attrs(Blk)
));
                false -> BlksM
            end,
            xa_air_opt_l_sbpos_rw_rpo(al_cdr(Rpo), Blocks, InM, Info, Fb1, Bm1)
    end.

%% Builds a block-name -> block-index map across `blocks[i..n)`.
xa_air_opt_l_build_blkidx(Blocks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_opt_l_build_blkidx(
                Blocks,
                al_wrap((I + 1)),
                N,
                al_put(Acc, xa_air_blk_name(al_at(Blocks, I)), I)
            )
    end.

%% Copies `blocks[0..nb)` into a list with `extra` appended.
xa_air_opt_l_append_blks(Blocks, I, Nb, Extra, Acc) ->
    case (I >= Nb) of
        true -> xa_air_list_to_vec(xa_append_fast(lists:reverse(Acc), Extra));
        false -> xa_air_opt_l_append_blks(Blocks, al_wrap((I + 1)), Nb, Extra, al_cons(al_at(Blocks, I), Acc))
    end.

%% True when operand list `ops` references SSA name `v1` or `v2` (strictly tail-recursive worklist).
xa_air_opt_l_sbpos_ops_use2_p(Ops, V1, V2) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false ->
            O = al_car(Ops),
            Tg = xa_air_v_op_tag(O),
            case ((Tg =:= var) andalso
                al_truthy(begin
                    Nm = xa_air_v_op_arg1(O),
                    ((Nm =:= V1) orelse (Nm =:= V2))
                end)) of
                true -> true;
                false -> case (Tg =:= 'blk-ref') of
                    true -> xa_air_opt_l_sbpos_ops_use2_p(xa_append_fast(xa_air_v_op_arg2(O), al_cdr(Ops)), V1, V2);
                    false -> case (Tg =:= 'sw-arm') of
                        true -> xa_air_opt_l_sbpos_ops_use2_p(al_cons(xa_air_v_op_arg2(O), al_cdr(Ops)), V1, V2);
                        false -> xa_air_opt_l_sbpos_ops_use2_p(al_cdr(Ops), V1, V2)
                    end
                end
            end
    end.

%% True when any instruction in `insts[i..n)` references SSA name `v1` or `v2`.
% local
xa_air_opt_l_sbpos_insts_use2_p(Insts, I, N, V1, V2) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_inst_args(al_at(Insts, I)), V1, V2)) of
            true -> true;
            false -> xa_air_opt_l_sbpos_insts_use2_p(Insts, al_wrap((I + 1)), N, V1, V2)
        end
    end.

%% True when any name in `(name ...)` entry list `es` starts with `pfx` or equals `v1` or `v2` (allocation-free prefix
%% test: this scan runs over every SSA definition once per sandbox-peeling candidate header).
% local
xa_air_opt_l_sbpos_entries_hit_p(Es, Pfx, Pn, V1, V2) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false ->
            Nm = al_car(al_car(Es)),
            case ((Nm =:= V1) orelse
                (Nm =:= V2) orelse
                (is_list(Nm) andalso (al_len(Nm) >= Pn) andalso al_truthy(string_eq_at(Nm, 0, Pfx)))) of
                true -> true;
                false -> xa_air_opt_l_sbpos_entries_hit_p(al_cdr(Es), Pfx, Pn, V1, V2)
            end
    end.

%% True when any instruction in `insts[i..n)` defines a name hitting `pfx`/`v1`/`v2`.
% local
xa_air_opt_l_sbpos_insts_def_hit_p(Insts, I, N, Pfx, Pn, V1, V2) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_l_sbpos_entries_hit_p(xa_air_inst_dsts(al_at(Insts, I)), Pfx, Pn, V1, V2)) of
            true -> true;
            false -> xa_air_opt_l_sbpos_insts_def_hit_p(Insts, al_wrap((I + 1)), N, Pfx, Pn, V1, V2)
        end
    end.

%% True when any block in `blocks[i..nb)` defines an SSA param/dst colliding with `pfx`/`v1`/`v2`.
xa_air_opt_l_sbpos_ssa_clash_p(Blocks, I, Nb, Pfx, Pn, V1, V2) ->
    case (I >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, I),
            Insts = xa_air_blk_insts(Blk),
            case (al_truthy(xa_air_opt_l_sbpos_entries_hit_p(xa_air_blk_params(Blk), Pfx, Pn, V1, V2)) orelse
                al_truthy(xa_air_opt_l_sbpos_insts_def_hit_p(Insts, 0, al_len(Insts), Pfx, Pn, V1, V2))) of
                true -> true;
                false -> xa_air_opt_l_sbpos_ssa_clash_p(Blocks, al_wrap((I + 1)), Nb, Pfx, Pn, V1, V2)
            end
    end.

%% True when any block other than `skip-b` references `v1` or `v2`.
xa_air_opt_l_sbpos_used_other_p(Blocks, I, Nb, SkipB, V1, V2) ->
    case (I >= Nb) of
        true -> nil;
        false -> case (I =:= SkipB) of
            true -> xa_air_opt_l_sbpos_used_other_p(Blocks, al_wrap((I + 1)), Nb, SkipB, V1, V2);
            false -> Blk = al_at(Blocks, I),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            case (al_truthy(xa_air_opt_l_sbpos_insts_use2_p(Insts, 0, al_len(Insts), V1, V2)) orelse
                ((not (Term =:= nil orelse Term =:= [])) andalso
                    al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_term_args(Term), V1, V2)))) of
                true -> true;
                false -> xa_air_opt_l_sbpos_used_other_p(Blocks, al_wrap((I + 1)), Nb, SkipB, V1, V2)
            end
        end
    end.

%% Scans `insts[i..n)` skipping pure ops (`xa-air-opt-l-sbpos-safe-op-p`) for a leading sandbox-gated `call.rt`.
% local
xa_air_opt_l_sbpos_lead_gated_call_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            case (((Op =:= "call.rt") orelse (Op =:= "tailcall.rt")) andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                true -> xa_air_opt_l_sbpos_rt_gated_p(al_str(xa_air_v_op_arg1(al_car(Args))));
                false -> case al_truthy(xa_air_opt_l_sbpos_safe_op_p(Op)) of
                    true -> xa_air_opt_l_sbpos_lead_gated_call_p(Insts, al_wrap((I + 1)), N);
                    false -> nil
                end
            end
    end.

%% True when block `lt-idx` unconditionally raises a Tier-1 sandbox capability trap when `sandbox == 2`.
xa_air_opt_l_sbpos_is_sbtrap_blk_p(Blocks, LtIdx) ->
    case (LtIdx =:= nil orelse LtIdx =:= []) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, LtIdx),
            Insts = xa_air_blk_insts(Blk),
            N = al_len(Insts),
            Term = xa_air_blk_term(Blk),
            case ((N =:= 0) andalso
                (not (Term =:= nil orelse Term =:= [])) andalso
                (al_str(xa_air_term_op(Term)) =:= "trap") andalso
                al_pairp(xa_air_term_args(Term)) andalso
                (xa_air_v_op_tag(al_car(xa_air_term_args(Term))) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_car(xa_air_term_args(Term)))) =:= "cap")) of
                true -> true;
                false -> case (N >= 1) of
                    true -> xa_air_opt_l_sbpos_lead_gated_call_p(Insts, 0, N);
                    false -> nil
                end
            end
    end.

%% Inspects all incoming edges from `ps` into `dst-b`: returns `(cons has-t has-nil)` if every edge is `jump`/`br`
%% with computed exit state, else `nil`.
xa_air_opt_l_sbpos_pred_sb_mix(Ps, DstB, Blocks, OutM, Blkidx, Info, HasT, HasNil) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true ->
            case (al_truthy(HasT) andalso al_truthy(HasNil)) of
                true -> al_cons(HasT, HasNil);
                false -> nil
            end;
        false ->
            P = al_car(Ps),
            Op = maps:get(P, OutM, nil),
            Term = xa_air_blk_term(al_at(Blocks, P)),
            Top = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            case (Op =:= nil orelse Op =:= []) of
                true -> nil;
                false -> case ((Top =:= "jump") andalso
                    (is_list(Targs) andalso Targs =/= []) andalso
                    (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref') andalso
                    (maps:get(xa_air_v_op_arg1(al_car(Targs)), Blkidx, nil) =:= DstB)) of
                    true -> Sb = al_nth(0, al_car(Op)),
                    xa_air_opt_l_sbpos_pred_sb_mix(
                        al_cdr(Ps),
                        DstB,
                        Blocks,
                        OutM,
                        Blkidx,
                        Info,
                        case HasT of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Sb end,
                        case HasNil of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                (not al_truthy(Sb))
                        end
                    );
                    false -> case ((Top =:= "br") andalso
                        (is_list(Targs) andalso Targs =/= []) andalso
                        al_pairp(al_cdr(Targs)) andalso
                        al_pairp(al_cdr(al_cdr(Targs)))) of
                        true -> COp = al_nth(0, Targs),
                        Bt = case (xa_air_v_op_tag(al_nth(1, Targs)) =:= 'blk-ref') of
                            true -> maps:get(xa_air_v_op_arg1(al_nth(1, Targs)), Blkidx, nil);
                            false -> nil
                        end,
                        Bf = case (xa_air_v_op_tag(al_nth(2, Targs)) =:= 'blk-ref') of
                            true -> maps:get(xa_air_v_op_arg1(al_nth(2, Targs)), Blkidx, nil);
                            false -> nil
                        end,
                        Ht = (Bt =:= DstB),
                        Hf = (Bf =:= DstB),
                        Sbt = case al_truthy(Ht) of
                            true -> al_nth(0, xa_air_opt_l_sbpos_br_arm_state(Op, COp, true, Bt, Bf, Info));
                            false -> nil
                        end,
                        Sbf = case al_truthy(Hf) of
                            true -> al_nth(0, xa_air_opt_l_sbpos_br_arm_state(Op, COp, nil, Bt, Bf, Info));
                            false -> nil
                        end,
                        case (not (al_truthy(Ht) orelse al_truthy(Hf))) of
                            true -> nil;
                            false ->
                                xa_air_opt_l_sbpos_pred_sb_mix(
                                    al_cdr(Ps),
                                    DstB,
                                    Blocks,
                                    OutM,
                                    Blkidx,
                                    Info,
                                    case HasT of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case case al_truthy(Ht) of true -> Sbt; false -> nil end of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    case al_truthy(Hf) of true -> Sbf; false -> nil end
                                            end
                                    end,
                                    case HasNil of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case case al_truthy(Ht) of true -> (not al_truthy(Sbt)); false -> nil end of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case al_truthy(Hf) of true -> (not al_truthy(Sbf)); false -> nil end
                                            end
                                    end
                                )
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Builds fresh pre-check block params and forwarding var args mirroring `bparams`.
xa_air_opt_l_sbpos_mk_pre_params(Bparams, Pfx, K, Pacc, Aacc) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> al_cons(lists:reverse(Pacc), lists:reverse(Aacc));
        false ->
            P = al_car(Bparams),
            Qnm = (Pfx ++ al_str(K)),
            Pt = xa_air_v_param_type(P),
            Pf = xa_air_v_param_facts(P),
            Qp = case (Pf =:= nil orelse Pf =:= []) of
                true -> [Qnm, Pt];
                false -> [Qnm, Pt, Pf]
            end,
            xa_air_opt_l_sbpos_mk_pre_params(
                al_cdr(Bparams),
                Pfx,
                al_wrap((K + 1)),
                al_cons(Qp, Pacc),
                al_cons([var, Qnm], Aacc)
            )
    end.

%% Redirects `sb == nil` edges targeting `dst-b` inside predecessor `p` to `pre-name`.
xa_air_opt_l_sbpos_redir_preds(Ps, DstB, PreName, Blocks, OutM, Blkidx, Info, BlksM) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> BlksM;
        false ->
            P = al_car(Ps),
            Blk = begin
                M = maps:get(P, BlksM, nil),
                case (M =:= nil orelse M =:= []) of
                    true -> al_at(Blocks, P);
                    false -> M
                end
            end,
            Op = maps:get(P, OutM, nil),
            Term = xa_air_blk_term(Blk),
            Top = al_str(xa_air_term_op(Term)),
            Targs = xa_air_term_args(Term),
            Nterm = case (Top =:= "jump") of
                true -> case (al_truthy(al_nth(0, al_car(Op))) orelse
                    (not ((is_list(Targs) andalso Targs =/= []) andalso
                        (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref') andalso
                        (maps:get(xa_air_v_op_arg1(al_car(Targs)), Blkidx, nil) =:= DstB)))) of
                    true -> Term;
                    false ->
                        xa_air_mk_term(
                            "jump",
                            [['blk-ref', PreName, xa_air_v_op_arg2(al_car(Targs))]],
                            xa_air_term_src(Term),
                            xa_air_term_attrs(Term)
                        )
                end;
                false -> case (Top =:= "br") of
                    true -> COp = al_nth(0, Targs),
                    BtOp = al_nth(1, Targs),
                    BfOp = al_nth(2, Targs),
                    Bt = maps:get(xa_air_v_op_arg1(BtOp), Blkidx, nil),
                    Bf = maps:get(xa_air_v_op_arg1(BfOp), Blkidx, nil),
                    Rt = ((Bt =:= DstB) andalso
                        (not al_truthy(al_nth(0, xa_air_opt_l_sbpos_br_arm_state(Op, COp, true, Bt, Bf, Info))))),
                    Rf = ((Bf =:= DstB) andalso
                        (not al_truthy(al_nth(0, xa_air_opt_l_sbpos_br_arm_state(Op, COp, nil, Bt, Bf, Info))))),
                    case (al_truthy(Rt) orelse al_truthy(Rf)) of
                        true ->
                            xa_air_mk_term(
                                "br",
                                [
                                    COp,
                                    case al_truthy(Rt) of
                                        true -> ['blk-ref', PreName, xa_air_v_op_arg2(BtOp)];
                                        false -> BtOp
                                    end,
                                    case al_truthy(Rf) of
                                        true -> ['blk-ref', PreName, xa_air_v_op_arg2(BfOp)];
                                        false -> BfOp
                                    end
                                ],
                                xa_air_term_src(Term),
                                xa_air_term_attrs(Term)
                            );
                        false -> Term
                    end;
                    false -> Term
                end
            end,
            xa_air_opt_l_sbpos_redir_preds(
                al_cdr(Ps),
                DstB,
                PreName,
                Blocks,
                OutM,
                Blkidx,
                Info,
                case (Nterm =:= Term) of
                    true -> BlksM;
                    false ->
                        al_put(BlksM, P, xa_air_mk_blk(
                    xa_air_blk_id(Blk),
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    xa_air_blk_insts(Blk),
                    Nterm,
                    xa_air_blk_attrs(Blk)
                ))
                end
            )
    end.

%% Finds the first loop-header sandbox-check block with mixed `sb == nil` (entry) and `sb == t` (back-edge)
%% predecessors and peels a pre-check block on entry edges so back-edges skip `tc.load sandbox` (W12C).
% local
xa_air_opt_l_sbpos_try_split_loop(Rpo, Blocks, Preds, InM, OutM, Blkidx, Info, Nb) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> nil;
        false ->
            B = al_car(Rpo),
            St = maps:get(B, InM, nil),
            Ps = maps:get(B, Preds, nil),
            case ((B =:= 0) orelse
                (St =:= nil orelse St =:= []) orelse
                al_truthy(al_nth(0, St)) orelse
                (Ps =:= handler) orelse
                (not (is_list(Ps) andalso Ps =/= [])) orelse
                (not al_pairp(al_cdr(Ps)))) of
                true -> xa_air_opt_l_sbpos_try_split_loop(al_cdr(Rpo), Blocks, Preds, InM, OutM, Blkidx, Info, Nb);
                false ->
                    Blk = al_at(Blocks, B),
                    Bn = xa_air_blk_name(Blk),
                    Insts = xa_air_blk_insts(Blk),
                    Term = xa_air_blk_term(Blk),
                    PreName = ("__sbpre_" ++ al_str(Nb)),
                    TrpName = ("__sbtrp_" ++ al_str(Nb)),
                    Ppfx = ("__sbp_" ++ al_str(Nb) ++ "_"),
                    VSb2 = ("__sbv_" ++ al_str(Nb)),
                    VEq2 = ("__sbe_" ++ al_str(Nb)),
                    case ((not (al_len(Insts) =:= 2)) orelse
                        (Term =:= nil orelse Term =:= []) orelse
                        (not (al_str(xa_air_term_op(Term)) =:= "br")) orelse
                        maps:is_key(PreName, Blkidx) orelse
                        maps:is_key(TrpName, Blkidx)) of
                        true -> xa_air_opt_l_sbpos_try_split_loop(al_cdr(Rpo), Blocks, Preds, InM, OutM, Blkidx, Info, Nb);
                        false ->
                            I0 = al_at(Insts, 0),
                            I1 = al_at(Insts, 1),
                            D0s = xa_air_inst_dsts(I0),
                            D1s = xa_air_inst_dsts(I1),
                            Vsb = case ((is_list(D0s) andalso D0s =/= []) andalso al_null(al_cdr(D0s))) of
                                true -> xa_air_v_dst_name(al_car(D0s));
                                false -> nil
                            end,
                            Veq = case ((is_list(D1s) andalso D1s =/= []) andalso al_null(al_cdr(D1s))) of
                                true -> xa_air_v_dst_name(al_car(D1s));
                                false -> nil
                            end,
                            Targs = xa_air_term_args(Term),
                            COp = al_nth(0, Targs),
                            BtOp = al_nth(1, Targs),
                            BfOp = al_nth(2, Targs),
                            case ((not (Vsb =:= nil orelse Vsb =:= [])) andalso
                                (not (Veq =:= nil orelse Veq =:= [])) andalso
                                al_truthy(xa_air_opt_l_sbpos_tc_sb_p(al_str(xa_air_inst_op(I0)), xa_air_inst_args(I0), xa_air_inst_attrs(I0))) andalso
                                (al_str(xa_air_inst_op(I1)) =:= "l.eq") andalso
                                (xa_air_opt_l_sbpos_var_imm(xa_air_inst_args(I1), 2) =:= Vsb) andalso
                                (xa_air_v_op_tag(COp) =:= var) andalso
                                (xa_air_v_op_arg1(COp) =:= Veq) andalso
                                (xa_air_v_op_tag(BtOp) =:= 'blk-ref') andalso
                                (xa_air_v_op_tag(BfOp) =:= 'blk-ref') andalso
                                (not (xa_air_v_op_arg1(BtOp) =:= Bn)) andalso
                                (not (xa_air_v_op_arg1(BfOp) =:= Bn)) andalso
                                (not (xa_air_v_op_arg1(BtOp) =:= xa_air_v_op_arg1(BfOp))) andalso
                                al_truthy(xa_air_opt_l_sbpos_is_sbtrap_blk_p(Blocks, maps:get(xa_air_v_op_arg1(BtOp), Blkidx, nil))) andalso
                                (not al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(BtOp), Vsb, Veq))) andalso
                                (not al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(BfOp), Vsb, Veq))) andalso
                                (not al_truthy(xa_air_opt_l_sbpos_used_other_p(Blocks, 0, Nb, B, Vsb, Veq))) andalso
                                (not al_null(xa_air_opt_l_sbpos_pred_sb_mix(Ps, B, Blocks, OutM, Blkidx, Info, nil, nil))) andalso
                                (not al_truthy(xa_air_opt_l_sbpos_ssa_clash_p(Blocks, 0, Nb, Ppfx, al_len(Ppfx), VSb2, VEq2)))) of
                                true ->
                                    Pp = xa_air_opt_l_sbpos_mk_pre_params(xa_air_blk_params(Blk), Ppfx, 0, nil, nil),
                                    Pi0 = xa_air_mk_inst(
                                        [[VSb2, "i64"]],
                                        "l.tc.load",
                                        [['imm-type', "i64"], ['imm-sym', "sandbox"]],
                                        nil,
                                        nil,
                                        nil
                                    ),
                                    Pi1 = xa_air_mk_inst([[VEq2, "b1"]], "l.eq", [[var, VSb2], ['imm-i', 2]], nil, nil, nil),
                                    Pterm = xa_air_mk_term(
                                        "br",
                                        [[var, VEq2], ['blk-ref', TrpName, nil], ['blk-ref', Bn, al_cdr(Pp)]],
                                        nil,
                                        nil
                                    ),
                                    BPre = xa_air_mk_blk(Nb, PreName, al_car(Pp), xa_air_list_to_vec([Pi0, Pi1]), Pterm, nil),
                                    BTrp = xa_air_mk_blk(
                                        al_wrap((Nb + 1)),
                                        TrpName,
                                        nil,
                                        xa_air_list_to_vec(nil),
                                        xa_air_mk_term("trap", [['imm-sym', "cap"]], nil, nil),
                                        ["cold"]
                                    ),
                                    BNew = xa_air_mk_blk(
                                        xa_air_blk_id(Blk),
                                        Bn,
                                        xa_air_blk_params(Blk),
                                        xa_air_list_to_vec(nil),
                                        xa_air_mk_term("jump", [BfOp], xa_air_term_src(Term), xa_air_term_attrs(Term)),
                                        xa_air_blk_attrs(Blk)
                                    ),
                                    Bm0 = xa_air_opt_l_sbpos_redir_preds(Ps, B, PreName, Blocks, OutM, Blkidx, Info, al_put(#{}, B, BNew)),
                                    Merged = xa_air_opt_h_merge_blks(Blocks, 0, Nb, Bm0, nil),
                                    xa_air_opt_l_append_blks(Merged, 0, Nb, [BPre, BTrp], nil);
                                false -> xa_air_opt_l_sbpos_try_split_loop(al_cdr(Rpo), Blocks, Preds, InM, OutM, Blkidx, Info, Nb)
                            end
                    end
            end
    end.

%% Forward dataflow pass folding dominated `sandbox == 2` and `wp > 0` guards to compile-time b1 constants,
%% plus W12C loop-header sandbox pre-check peeling when entry has `sb=nil` and back-edges prove `sb=t`.
xa_air_opt_l_sb_pos_core(Blocks, Blkidx, RrOpt, HasHnd, HasHcase) ->
    Nb = al_len(Blocks),
    case ((Nb =< 1) orelse al_truthy(HasHcase)) of
        true -> [Blocks];
        false ->
            Rr = case (RrOpt =:= nil orelse RrOpt =:= []) of
                true -> xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd);
                false -> RrOpt
            end,
            Rpo = al_car(Rr),
            Info = xa_air_opt_l_sbpos_prescan_rpo(Rpo, Blocks, nil, #{}, #{}, #{}, #{}, #{}, #{}),
            case (not al_truthy(al_nth(0, Info))) of
                true -> [Blocks];
                false ->
                    Preds = xa_air_opt_gvn_preds_opt(
                        Rpo,
                        Blocks,
                        Blkidx,
                        #{},
                        case HasHnd of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> HasHcase end
                    ),
                    case (Preds =:= nil orelse Preds =:= []) of
                        true -> [Blocks];
                        false ->
                            InitFixV = xa_air_opt_l_sbpos_init_fix_v_params(xa_air_blk_params(al_at(Blocks, 0)), #{}),
                            InitBot = xa_air_opt_l_sbpos_bot_init(InitFixV),
                            Fxp = xa_air_opt_l_sbpos_fixpoint(0, 12, Rpo, Blocks, Preds, Blkidx, Info, InitBot, #{}, #{}),
                            case (Fxp =:= nil orelse Fxp =:= []) of
                                true -> [Blocks];
                                false ->
                                    InM = al_car(Fxp),
                                    OutM = al_cdr(Fxp),
                                    BlksM = xa_air_opt_l_sbpos_rw_rpo(Rpo, Blocks, InM, Info, #{}, #{}),
                                    case (al_len(BlksM) > 0) of
                                        true -> al_cons(xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil), true);
                                        false -> case (not al_truthy(al_nth(6, Info))) of
                                            true -> [Blocks];
                                            false -> Cands = xa_air_opt_l_sbpos_split_cands(Rpo, Blocks, Preds, InM, OutM, Blkidx, Info, nil),
                                            S1 = case (Cands =:= nil orelse Cands =:= []) of
                                                true -> nil;
                                                false -> xa_air_opt_l_sbpos_try_split_loop(Cands, Blocks, Preds, InM, OutM, Blkidx, Info, Nb)
                                            end,
                                            Sblks = case (al_truthy(S1) orelse (Cands =:= nil orelse Cands =:= [])) of
                                                true -> S1;
                                                false -> xa_air_opt_l_sbpos_try_split_hdr(Cands, Blocks, Preds, InM, OutM, Blkidx, Info, Nb)
                                            end,
                                            case (Sblks =:= nil orelse Sblks =:= []) of
                                                true -> [Blocks];
                                                false -> al_cons(Sblks, true)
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

