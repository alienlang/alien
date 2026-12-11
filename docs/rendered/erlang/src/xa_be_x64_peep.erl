% [Alien pure view (erlang) | 157 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_peep_al_get/2, xa_be_x64_peep_al_has_copy_p/2, xa_be_x64_peep_al_del_copy_loop/3, xa_be_x64_peep_al_del_copy/3, xa_be_x64_peep_al_has_and_p/2, xa_be_x64_peep_al_del_and_loop/3, xa_be_x64_peep_al_del_and/3, xa_be_x64_peep_al_has_slot_reg_p/2, xa_be_x64_peep_al_del_slot_reg_loop/3, xa_be_x64_peep_al_del_slot_reg/3, xa_be_x64_peep_al_has_slot_off_p/2, xa_be_x64_peep_al_del_slot_off_loop/3, xa_be_x64_peep_al_del_slot_off/3, xa_be_x64_peep_al_del_slot_overlap/4, xa_be_x64_peep_skip_unref_lbls/2, xa_be_x64_peep_local_lbl_p/1, xa_be_x64_peep_label_info_r2/7, xa_be_x64_peep_def_lbl_span/4, xa_be_x64_peep_label_info_ex/5, xa_be_x64_peep_label_info/3, xa_be_x64_peep_copy_root/3, xa_be_x64_peep_subst_ins/2, xa_be_x64_peep_base_flags_on_def/2, xa_be_x64_peep_flags_on_def/2, xa_be_x64_peep_const_set/3, xa_be_x64_peep_static_jcc/3, xa_be_x64_peep_branch_consts/3, xa_be_x64_peep_trim_dead_cmp/3, xa_be_x64_peep_skip_dead_to_lbl/1, xa_be_x64_peep_flag_sink_p/1, xa_be_x64_peep_flag_transp_p/1, xa_be_x64_peep_flags_dead_next_p/3, xa_be_x64_peep_leading_lbl_p/2, xa_be_x64_peep_overwrites_gpr_p/2, xa_be_x64_peep_trim_acc_lbl/2, xa_be_x64_peep_single_gpr_def_p/1, xa_be_x64_peep_logic_op_p/1, xa_be_x64_peep_addsub_op_p/1, xa_be_x64_peep_fold_lea_load/2, xa_be_x64_peep_fold_lea_copy/2, xa_be_x64_peep_al_isect/3, xa_be_x64_peep_copy_isect/3, xa_be_x64_peep_cfg_bm/1, xa_be_x64_peep_record_edge_ex/6, xa_be_x64_peep_record_edge/4, xa_be_x64_peep_al_has_const_p/2, xa_be_x64_peep_al_del_const_loop/3, xa_be_x64_peep_al_del_const/3, xa_be_x64_peep_rt_sv_p/1, xa_be_x64_peep_fold_leasib_load/2, xa_be_x64_peep_run_ex/12, xa_be_x64_peep_run_ex_tail/14, xa_be_x64_fold_trunc_imm/2, xa_be_x64_peep_arm_145/13, xa_be_x64_peep_arm_189/13, xa_be_x64_peep_run_ex_tail_b/14, xa_be_x64_peep_arm_0/13, xa_be_x64_peep_arm_1/13, xa_be_x64_peep_arm_2/13, xa_be_x64_peep_arm_5/13, xa_be_x64_peep_arm_14/13, xa_be_x64_peep_arm_11_12/14, xa_be_x64_peep_run/9, xa_be_x64_fn_has_jtbl_or_fp_p/5, xa_be_x64_blk_has_fp_get_p/3, xa_be_x64_peep_collect_data_lbls/3, xa_be_x64_collect_blk_arities/5, xa_be_x64_collect_fn_arities/5, xa_be_x64_parcopy_fpo/1, xa_be_x64_resolve_parcopy_fr/2, xa_be_x64_pp_ext_pass/1, xa_be_x64_framed_raw_opt/2, xa_be_x64_lv_fold_add_sib/4, xa_be_x64_lv_fold_shl_add/4, xa_be_x64_lv_fold_leasib/3, xa_be_x64_lv_shl_cmp_chain/9]).

%% Lookup integer key `k` in peephole alist `al`, returning its cdr or nil.
xa_be_x64_peep_al_get(K, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= K) of
            true -> al_cdr(al_car(Al));
            false -> xa_be_x64_peep_al_get(K, al_cdr(Al))
        end
    end.

%% Return true if GPR `r` appears as destination or source in register-copy alist `al`.
xa_be_x64_peep_al_has_copy_p(R, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Al)) =:= R) orelse (al_cdr(al_car(Al)) =:= R)) of
            true -> true;
            false -> xa_be_x64_peep_al_has_copy_p(R, al_cdr(Al))
        end
    end.

%% Tail-recursively filter register-copy cache entries involving GPR `r`.
xa_be_x64_peep_al_del_copy_loop(R, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            xa_be_x64_peep_al_del_copy_loop(
                R,
                al_cdr(Al),
                case ((al_car(P) =:= R) orelse (al_cdr(P) =:= R)) of
                    true -> Acc;
                    false -> al_cons(P, Acc)
                end
            )
    end.

%% Remove all register-copy cache entries involving GPR `r` (zero-alloc when absent).
xa_be_x64_peep_al_del_copy(R, Al, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) andalso (not al_truthy(xa_be_x64_peep_al_has_copy_p(R, Al)))) of
        true -> Al;
        false -> xa_be_x64_peep_al_del_copy_loop(R, Al, Acc)
    end.

%% Return true if GPR `r` appears as result or input in cached `and`-mask alist `al`.
xa_be_x64_peep_al_has_and_p(R, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Al)) =:= R) orelse (al_car(al_cdr(al_car(Al))) =:= R)) of
            true -> true;
            false -> xa_be_x64_peep_al_has_and_p(R, al_cdr(Al))
        end
    end.

%% Tail-recursively filter cached `and`-mask facts involving GPR `r`.
xa_be_x64_peep_al_del_and_loop(R, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            xa_be_x64_peep_al_del_and_loop(
                R,
                al_cdr(Al),
                case ((al_car(P) =:= R) orelse (al_car(al_cdr(P)) =:= R)) of
                    true -> Acc;
                    false -> al_cons(P, Acc)
                end
            )
    end.

%% Remove all cached `and`-mask facts involving GPR `r` (zero-alloc when absent).
xa_be_x64_peep_al_del_and(R, Al, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) andalso (not al_truthy(xa_be_x64_peep_al_has_and_p(R, Al)))) of
        true -> Al;
        false -> xa_be_x64_peep_al_del_and_loop(R, Al, Acc)
    end.

%% Return true if any stack-slot cache entry currently maps to GPR `r`.
xa_be_x64_peep_al_has_slot_reg_p(R, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_cdr(al_car(Al)) =:= R) of
            true -> true;
            false -> xa_be_x64_peep_al_has_slot_reg_p(R, al_cdr(Al))
        end
    end.

%% Tail-recursively filter stack-slot cache entries whose cached value resides in GPR `r`.
xa_be_x64_peep_al_del_slot_reg_loop(R, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            xa_be_x64_peep_al_del_slot_reg_loop(
                R,
                al_cdr(Al),
                case (al_cdr(P) =:= R) of
                    true -> Acc;
                    false -> al_cons(P, Acc)
                end
            )
    end.

%% Find another live GPR aliased to `r` in copy alist `cm`, or -1.
% local
xa_be_x64_peep_copy_peer(R, Cm) ->
    case (Cm =:= nil orelse Cm =:= []) of
        true -> -1;
        false -> case (al_car(al_car(Cm)) =:= R) of
            true -> al_cdr(al_car(Cm));
            false -> case (al_cdr(al_car(Cm)) =:= R) of
                true -> al_car(al_car(Cm));
                false -> xa_be_x64_peep_copy_peer(R, al_cdr(Cm))
            end
        end
    end.

%% Rewrite stack-slot entries cached in `r` to peer GPR `p`.
% local
xa_be_x64_peep_al_xfer_slot_loop(R, P, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            E = al_car(Al),
            xa_be_x64_peep_al_xfer_slot_loop(
                R,
                P,
                al_cdr(Al),
                al_cons(case (al_cdr(E) =:= R) of
                    true -> al_cons(al_car(E), P);
                    false -> E
                end, Acc)
            )
    end.

%% Transfer stack-slot entries cached in `r` to a live copy peer in `cm`, else drop them (zero-alloc when absent).
% local
xa_be_x64_peep_al_xfer_slot_reg(R, Cm, Sm) ->
    case ((Sm =:= nil orelse Sm =:= []) orelse (not al_truthy(xa_be_x64_peep_al_has_slot_reg_p(R, Sm)))) of
        true -> Sm;
        false ->
            P = case (Cm =:= nil orelse Cm =:= []) of
                true -> -1;
                false -> xa_be_x64_peep_copy_peer(R, Cm)
            end,
            case ((P >= 0) andalso (not (P =:= 4)) andalso (not (P =:= 5))) of
                true -> xa_be_x64_peep_al_xfer_slot_loop(R, P, Sm, nil);
                false -> xa_be_x64_peep_al_del_slot_reg_loop(R, Sm, nil)
            end
    end.

%% Invalidate stack-slot cache entries whose cached value resides in GPR `r` (zero-alloc when absent).
xa_be_x64_peep_al_del_slot_reg(R, Al, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) andalso
        (not al_truthy(xa_be_x64_peep_al_has_slot_reg_p(R, Al)))) of
        true -> Al;
        false -> xa_be_x64_peep_al_del_slot_reg_loop(R, Al, Acc)
    end.

%% Return true if frame offset `off` is present in stack-slot cache `al`.
xa_be_x64_peep_al_has_slot_off_p(Off, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= Off) of
            true -> true;
            false -> xa_be_x64_peep_al_has_slot_off_p(Off, al_cdr(Al))
        end
    end.

%% Tail-recursively filter the stack-slot cache entry for frame offset `off`.
xa_be_x64_peep_al_del_slot_off_loop(Off, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            xa_be_x64_peep_al_del_slot_off_loop(
                Off,
                al_cdr(Al),
                case (al_car(P) =:= Off) of
                    true -> Acc;
                    false -> al_cons(P, Acc)
                end
            )
    end.

%% Invalidate the stack-slot cache entry for frame offset `off` (zero-alloc when absent).
xa_be_x64_peep_al_del_slot_off(Off, Al, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) andalso
        (not al_truthy(xa_be_x64_peep_al_has_slot_off_p(Off, Al)))) of
        true -> Al;
        false -> xa_be_x64_peep_al_del_slot_off_loop(Off, Al, Acc)
    end.

%% Invalidate cached stack-slot entries whose `[k, k+w)` byte range overlaps `[off, off+w)`.
xa_be_x64_peep_al_del_slot_overlap(Off, W, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            K = al_car(P),
            case ((al_wrap((K + W)) > Off) andalso (K < al_wrap((Off + W)))) of
                true -> xa_be_x64_peep_al_del_slot_overlap(Off, W, al_cdr(Al), Acc);
                false -> xa_be_x64_peep_al_del_slot_overlap(Off, W, al_cdr(Al), al_cons(P, Acc))
            end
    end.

%% Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
%% (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
xa_be_x64_peep_skip_unref_lbls(Xs, RefM) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso
        (al_car(al_car(Xs)) =:= 0) andalso
        al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(Xs)))) andalso
        (not maps:is_key(al_nth(1, al_car(Xs)), al_car(RefM)))) of
        true -> xa_be_x64_peep_skip_unref_lbls(al_cdr(Xs), RefM);
        false -> Xs
    end.

%% Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string).
xa_be_x64_peep_local_lbl_p(Lbl) ->
    (is_number(Lbl) orelse
        (is_list(Lbl) andalso
            (al_len(Lbl) >= 2) andalso
            (al_at(Lbl, 0) =:= 46) andalso
            (al_at(Lbl, 1) =:= 76))).

%% Record a predecessor fact once. Any disagreement (including an unknown input) is absorbing.
% local
xa_be_x64_peep_note_pred(M, Lbl, Fact) ->
    Old = maps:get(Lbl, M, nil),
    case (Old =:= bad) of
        true -> M;
        false -> case (Old =:= nil orelse Old =:= []) of
            true -> al_put(M, Lbl, Fact);
            false -> case (Old =:= Fact) of
                true -> M;
                false -> al_put(M, Lbl, bad)
            end
        end
    end.

%% A single predecessor can supply either a slot store or a register copy, never both.
% local
xa_be_x64_peep_pred_fact(Ins) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> bad;
        false -> case ((al_car(Ins) =:= 3) andalso
            (al_car(al_cdr(Ins)) =:= 5) andalso
            (al_nth(2, Ins) < 0) andalso
            (not (al_nth(3, Ins) =:= 5))) of
            true -> [slot | al_cons(al_nth(2, Ins), al_nth(3, Ins))];
            false -> case (al_car(Ins) =:= 1) of
                true -> D = al_car(al_cdr(Ins)),
                Src = al_nth(2, Ins),
                case ((D =:= Src) orelse (D =:= 4) orelse (D =:= 5) orelse (Src =:= 4) orelse (Src =:= 5)) of
                    true -> bad;
                    false -> [copy | al_cons(D, Src)]
                end;
                false -> bad
            end
        end
    end.

%% Collect refs, flags, back edges, and a uniform predecessor fact for each local target.
%% A target with mixed or unknown inputs gets no fact, just as with separate store/copy tables.
%% The labels already passed live in a bit table over the span of the fixnum labels `xs` defines when `seen` starts
%% empty and the span is at most 65536 (`xa-be-x64-peep-label-info-bs`), else in the `seen` map.
xa_be_x64_peep_label_info_r2(Xs, RefM, FlagM, Seen, BackM, PredM, PrevIns) ->
    Rg = case (al_len(Seen) =:= 0) of
        true -> xa_be_x64_peep_def_lbl_span(Xs, 0, 0, nil);
        false -> nil
    end,
    case ((Rg =:= nil orelse Rg =:= []) orelse (al_wrap((al_cdr(Rg) - al_car(Rg))) > 65535)) of
        true -> xa_be_x64_peep_label_info_m(Xs, RefM, FlagM, Seen, BackM, PredM, PrevIns);
        false ->
            xa_be_x64_peep_label_info_bs(
                Xs,
                RefM,
                FlagM,
                al_vec(lists:duplicate(al_wrap((al_wrap((al_cdr(Rg) - al_car(Rg))) + 1)), 0)),
                al_car(Rg),
                al_cdr(Rg),
                Seen,
                BackM,
                PredM,
                PrevIns
            )
    end.

%% `(lo . hi)` of the fixnum labels that label instructions of `xs` define, or nil when there are none.
xa_be_x64_peep_def_lbl_span(Xs, Lo, Hi, Found) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Found) of
                true -> al_cons(Lo, Hi);
                false -> nil
            end;
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= 0) andalso is_number(al_car(al_cdr(Ins)))) of
                true ->
                    L = al_car(al_cdr(Ins)),
                    case al_truthy(Found) of
                        true ->
                            xa_be_x64_peep_def_lbl_span(
                                al_cdr(Xs),
                                case (L < Lo) of
                                    true -> L;
                                    false -> Lo
                                end,
                                case (L > Hi) of
                                    true -> L;
                                    false -> Hi
                                end,
                                true
                            );
                        false -> xa_be_x64_peep_def_lbl_span(al_cdr(Xs), L, L, true)
                    end;
                false -> xa_be_x64_peep_def_lbl_span(al_cdr(Xs), Lo, Hi, Found)
            end
    end.

%% xa-be-x64-peep-label-info-m with the passed fixnum labels `lo..hi` marked in slot `l - lo` of `sb`, filled in place
%% (other labels go to the `seen` map).
% local
% !unique: Sb: !i64-vec
% -spec xa_be_x64_peep_label_info_bs(any(), any(), any(), list(integer()), integer(), integer(), any(), any(), any(), any()) -> any().
xa_be_x64_peep_label_info_bs(Xs, RefM, FlagM, Sb, Lo, Hi, Seen, BackM, PredM, PrevIns) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [RefM, FlagM, BackM, PredM];
        false ->
            Ins = al_car(Xs),
            Rest = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> L = al_car(al_cdr(Ins)),
                InP = (is_number(L) andalso (L >= Lo) andalso (L =< Hi)),
                xa_be_x64_peep_label_info_bs(
                    Rest,
                    RefM,
                    case al_truthy(xa_be_x64_peep_flags_dead_next_p(Rest, nil, 8)) of
                        true -> al_put(FlagM, L, true);
                        false -> FlagM
                    end,
                    case al_truthy(InP) of
                        true -> i64_vec_set(Sb, al_wrap((L - Lo)), 1);
                        false -> Sb
                    end,
                    Lo,
                    Hi,
                    case al_truthy(InP) of
                        true -> Seen;
                        false -> al_put(Seen, L, true)
                    end,
                    BackM,
                    PredM,
                    nil
                );
                AlCase_1 when AlCase_1 =:= 51; AlCase_1 =:= 191 -> xa_be_x64_peep_label_info_bs(Rest, RefM, FlagM, Sb, Lo, Hi, Seen, BackM, PredM, PrevIns);
                AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6; AlCase_2 =:= 7; AlCase_2 =:= 8 -> Jcc = (Op =< 6),
                L_1 = case al_truthy(Jcc) of
                    true -> al_nth(2, Ins);
                    false -> al_car(al_cdr(Ins))
                end,
                Pred1 = case al_truthy(xa_be_x64_peep_local_lbl_p(L_1)) of
                    true ->
                        xa_be_x64_peep_note_pred(
                            PredM,
                            L_1,
                            case al_truthy(Jcc) of
                                true -> bad;
                                false -> xa_be_x64_peep_pred_fact(PrevIns)
                            end
                        );
                    false -> PredM
                end,
                SeenP = case (is_number(L_1) andalso (L_1 >= Lo) andalso (L_1 =< Hi)) of
                    true -> (al_at(Sb, al_wrap((L_1 - Lo))) =:= 1);
                    false -> maps:is_key(L_1, Seen)
                end,
                xa_be_x64_peep_label_info_bs(
                    Rest,
                    case maps:is_key(L_1, RefM) of
                        true -> RefM;
                        false -> al_put(RefM, L_1, true)
                    end,
                    FlagM,
                    Sb,
                    Lo,
                    Hi,
                    Seen,
                    case al_truthy(SeenP) of
                        true -> al_put(BackM, L_1, true);
                        false -> BackM
                    end,
                    Pred1,
                    nil
                );
                AlCase_3 when AlCase_3 =:= 15; AlCase_3 =:= 16; AlCase_3 =:= 17; AlCase_3 =:= 47 -> L_2 = case (Op =< 16) of
                    true -> al_nth(2, Ins);
                    false -> al_car(al_cdr(Ins))
                end,
                Pred1_1 = case al_truthy(xa_be_x64_peep_local_lbl_p(L_2)) of
                    true -> xa_be_x64_peep_note_pred(PredM, L_2, bad);
                    false -> PredM
                end,
                xa_be_x64_peep_label_info_bs(
                    Rest,
                    case maps:is_key(L_2, RefM) of
                        true -> RefM;
                        false -> al_put(RefM, L_2, true)
                    end,
                    FlagM,
                    Sb,
                    Lo,
                    Hi,
                    Seen,
                    al_put(BackM, L_2, true),
                    Pred1_1,
                    nil
                );
                _ -> xa_be_x64_peep_label_info_bs(Rest, RefM, FlagM, Sb, Lo, Hi, Seen, BackM, PredM, Ins)
            end
    end.

%% xa-be-x64-peep-label-info-r2 with every passed label in the `seen` map.
% local
xa_be_x64_peep_label_info_m(Xs, RefM, FlagM, Seen, BackM, PredM, PrevIns) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [RefM, FlagM, BackM, PredM];
        false ->
            Ins = al_car(Xs),
            Rest = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> L = al_car(al_cdr(Ins)),
                xa_be_x64_peep_label_info_m(
                    Rest,
                    RefM,
                    case al_truthy(xa_be_x64_peep_flags_dead_next_p(Rest, nil, 8)) of
                        true -> al_put(FlagM, L, true);
                        false -> FlagM
                    end,
                    al_put(Seen, L, true),
                    BackM,
                    PredM,
                    nil
                );
                AlCase_1 when AlCase_1 =:= 51; AlCase_1 =:= 191 -> xa_be_x64_peep_label_info_m(Rest, RefM, FlagM, Seen, BackM, PredM, PrevIns);
                AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6; AlCase_2 =:= 7; AlCase_2 =:= 8 -> Jcc = (Op =< 6),
                L_1 = case al_truthy(Jcc) of
                    true -> al_nth(2, Ins);
                    false -> al_car(al_cdr(Ins))
                end,
                Pred1 = case al_truthy(xa_be_x64_peep_local_lbl_p(L_1)) of
                    true ->
                        xa_be_x64_peep_note_pred(
                            PredM,
                            L_1,
                            case al_truthy(Jcc) of
                                true -> bad;
                                false -> xa_be_x64_peep_pred_fact(PrevIns)
                            end
                        );
                    false -> PredM
                end,
                xa_be_x64_peep_label_info_m(
                    Rest,
                    case maps:is_key(L_1, RefM) of
                        true -> RefM;
                        false -> al_put(RefM, L_1, true)
                    end,
                    FlagM,
                    Seen,
                    case maps:is_key(L_1, Seen) of
                        true -> al_put(BackM, L_1, true);
                        false -> BackM
                    end,
                    Pred1,
                    nil
                );
                AlCase_3 when AlCase_3 =:= 15; AlCase_3 =:= 16; AlCase_3 =:= 17; AlCase_3 =:= 47 -> L_2 = case (Op =< 16) of
                    true -> al_nth(2, Ins);
                    false -> al_car(al_cdr(Ins))
                end,
                Pred1_1 = case al_truthy(xa_be_x64_peep_local_lbl_p(L_2)) of
                    true -> xa_be_x64_peep_note_pred(PredM, L_2, bad);
                    false -> PredM
                end,
                xa_be_x64_peep_label_info_m(
                    Rest,
                    case maps:is_key(L_2, RefM) of
                        true -> RefM;
                        false -> al_put(RefM, L_2, true)
                    end,
                    FlagM,
                    Seen,
                    al_put(BackM, L_2, true),
                    Pred1_1,
                    nil
                );
                _ -> xa_be_x64_peep_label_info_m(Rest, RefM, FlagM, Seen, BackM, PredM, Ins)
            end
    end.

%% Single-pass IR label scan collecting referenced labels, flag-discarding label entries, and backward/indirect
%% targets (`back-m`), returning `(list ref-m flag-m back-m)` so forward-only labels can safely intersect `copy-m`.
xa_be_x64_peep_label_info_ex(Xs, RefM, FlagM, Seen, BackM) ->
    R = xa_be_x64_peep_label_info_r2(Xs, RefM, FlagM, Seen, BackM, #{}, nil),
    [al_nth(0, R), al_nth(1, R), al_nth(2, R)].

%% Collect referenced labels and independently prove which label entries discard incoming flags.
xa_be_x64_peep_label_info(Xs, RefM, FlagM) ->
    R = xa_be_x64_peep_label_info_ex(Xs, RefM, FlagM, #{}, #{}),
    al_cons(al_nth(0, R), al_nth(1, R)).

%% Follow copy-m chains (max 4 hops) to find the canonical GPR holding the same value as r.
xa_be_x64_peep_copy_root(R, CopyM, Fuel) ->
    case ((CopyM =:= nil orelse CopyM =:= []) orelse (Fuel =< 0)) of
        true -> R;
        false ->
            Hit = xa_be_x64_peep_al_get(R, CopyM),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> R;
                false -> xa_be_x64_peep_copy_root(Hit, CopyM, al_wrap((Fuel - 1)))
            end
    end.

%% Substitute READ-ONLY GPR source operands of `ins` using `copy-m` so redundant copies become dead.
%% Never substitutes into destination/RMW operands, never places rsp/r12 in a SIB index, never substitutes rbp
%% (copy-m excludes rsp/rbp), and never rewrites `mov-ripr` to source r11 (far JIT invariant).
xa_be_x64_peep_subst_ins(Ins, CopyM) ->
    case (CopyM =:= nil orelse CopyM =:= []) of
        true -> Ins;
        false ->
            Op = al_car(Ins),
            case Op of
                1 -> D = al_nth(1, Ins),
                S = al_nth(2, Ins),
                S1 = xa_be_x64_peep_copy_root(S, CopyM, 4),
                case (S1 =:= S) of
                    true -> Ins;
                    false -> [1, D, S1]
                end;
                AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 13 -> R = al_nth(1, Ins),
                R1 = xa_be_x64_peep_copy_root(R, CopyM, 4),
                case (R1 =:= R) of
                    true -> Ins;
                    false -> [Op, R1, al_nth(2, Ins)]
                end;
                AlCase_2 when AlCase_2 =:= 22; AlCase_2 =:= 28 -> A = al_nth(1, Ins),
                B = al_nth(2, Ins),
                A1 = xa_be_x64_peep_copy_root(A, CopyM, 4),
                B1 = xa_be_x64_peep_copy_root(B, CopyM, 4),
                case ((A1 =:= A) andalso (B1 =:= B)) of
                    true -> Ins;
                    false -> [Op, A1, B1]
                end;
                AlCase_3 when AlCase_3 =:= 2; AlCase_3 =:= 14; AlCase_3 =:= 38; AlCase_3 =:= 135; AlCase_3 =:= 143; AlCase_3 =:= 245 -> B_1 = al_nth(2, Ins),
                B1_1 = case (B_1 =:= 5) of
                    true -> 5;
                    false -> xa_be_x64_peep_copy_root(B_1, CopyM, 4)
                end,
                case (B1_1 =:= B_1) of
                    true -> Ins;
                    false -> [Op, al_nth(1, Ins), B1_1, al_nth(3, Ins)]
                end;
                AlCase_4 when AlCase_4 =:= 3; AlCase_4 =:= 39; AlCase_4 =:= 136; AlCase_4 =:= 144 -> B_2 = al_nth(1, Ins),
                V = al_nth(3, Ins),
                B1_2 = case (B_2 =:= 5) of
                    true -> 5;
                    false -> xa_be_x64_peep_copy_root(B_2, CopyM, 4)
                end,
                V1 = xa_be_x64_peep_copy_root(V, CopyM, 4),
                case ((B1_2 =:= B_2) andalso (V1 =:= V)) of
                    true -> Ins;
                    false -> [Op, B1_2, al_nth(2, Ins), V1]
                end;
                148 -> B_3 = al_nth(2, Ins),
                Idx = al_nth(3, Ins),
                B1_3 = case (B_3 =:= 5) of
                    true -> 5;
                    false -> xa_be_x64_peep_copy_root(B_3, CopyM, 4)
                end,
                I0 = xa_be_x64_peep_copy_root(Idx, CopyM, 4),
                I1 = case ((I0 band 7) =:= 4) of
                    true -> Idx;
                    false -> I0
                end,
                case ((B1_3 =:= B_3) andalso (I1 =:= Idx)) of
                    true -> Ins;
                    false -> [148, al_nth(1, Ins), B1_3, I1, al_nth(4, Ins), al_nth(5, Ins)]
                end;
                AlCase_5 when AlCase_5 =:= 40; AlCase_5 =:= 42; AlCase_5 =:= 44; AlCase_5 =:= 187; AlCase_5 =:= 120; AlCase_5 =:= 246; AlCase_5 =:= 247 -> B_4 = al_nth(2, Ins),
                Idx_1 = al_nth(3, Ins),
                B1_4 = case (B_4 =:= 5) of
                    true -> 5;
                    false -> xa_be_x64_peep_copy_root(B_4, CopyM, 4)
                end,
                I0_1 = xa_be_x64_peep_copy_root(Idx_1, CopyM, 4),
                I1_1 = case ((I0_1 band 7) =:= 4) of
                    true -> Idx_1;
                    false -> I0_1
                end,
                case ((B1_4 =:= B_4) andalso (I1_1 =:= Idx_1)) of
                    true -> Ins;
                    false ->
                        T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                        case (is_list(T4) andalso T4 =/= []) of
                            true -> [Op, al_nth(1, Ins), B1_4, I1_1, al_car(T4)];
                            false -> [Op, al_nth(1, Ins), B1_4, I1_1]
                        end
                end;
                AlCase_6 when AlCase_6 =:= 41; AlCase_6 =:= 43; AlCase_6 =:= 45; AlCase_6 =:= 188; AlCase_6 =:= 248 -> B_5 = al_nth(1, Ins),
                Idx_2 = al_nth(2, Ins),
                V_1 = al_nth(3, Ins),
                B1_5 = case (B_5 =:= 5) of
                    true -> 5;
                    false -> xa_be_x64_peep_copy_root(B_5, CopyM, 4)
                end,
                I0_2 = xa_be_x64_peep_copy_root(Idx_2, CopyM, 4),
                I1_2 = case ((I0_2 band 7) =:= 4) of
                    true -> Idx_2;
                    false -> I0_2
                end,
                V1_1 = xa_be_x64_peep_copy_root(V_1, CopyM, 4),
                case ((B1_5 =:= B_5) andalso (I1_2 =:= Idx_2) andalso (V1_1 =:= V_1)) of
                    true -> Ins;
                    false ->
                        T4_1 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                        case (is_list(T4_1) andalso T4_1 =/= []) of
                            true -> [Op, B1_5, I1_2, V1_1, al_car(T4_1)];
                            false -> [Op, B1_5, I1_2, V1_1]
                        end
                end;
                AlCase_7 when AlCase_7 =:= 23; AlCase_7 =:= 24; AlCase_7 =:= 25; AlCase_7 =:= 26; AlCase_7 =:= 27; AlCase_7 =:= 37; AlCase_7 =:= 56; AlCase_7 =:= 69; AlCase_7 =:= 78; AlCase_7 =:= 189; AlCase_7 =:= 79; AlCase_7 =:= 92; AlCase_7 =:= 139 -> D_1 = al_nth(1, Ins),
                S_1 = al_nth(2, Ins),
                case ((Op =:= 27) andalso (D_1 =:= S_1)) of
                    true -> Ins;
                    false ->
                        S1_1 = xa_be_x64_peep_copy_root(S_1, CopyM, 4),
                        case (S1_1 =:= S_1) of
                            true -> Ins;
                            false -> [Op, D_1, S1_1]
                        end
                end;
                77 -> S_2 = al_nth(2, Ins),
                S1_2 = xa_be_x64_peep_copy_root(S_2, CopyM, 4),
                case (S1_2 =:= S_2) of
                    true -> Ins;
                    false -> [77, al_nth(1, Ins), S1_2, al_nth(3, Ins)]
                end;
                76 -> S_3 = al_nth(3, Ins),
                S1_3 = xa_be_x64_peep_copy_root(S_3, CopyM, 4),
                case (S1_3 =:= S_3) of
                    true -> Ins;
                    false -> [76, al_nth(1, Ins), al_nth(2, Ins), S1_3]
                end;
                145 -> S_4 = al_nth(3, Ins),
                S1_4 = xa_be_x64_peep_copy_root(S_4, CopyM, 4),
                case (S1_4 =:= S_4) of
                    true -> Ins;
                    false -> [145, al_nth(1, Ins), al_nth(2, Ins), S1_4]
                end;
                71 -> V_2 = al_nth(2, Ins),
                V1_2 = xa_be_x64_peep_copy_root(V_2, CopyM, 4),
                case (V1_2 =:= V_2) of
                    true -> Ins;
                    false -> [71, al_nth(1, Ins), V1_2]
                end;
                17 -> V_3 = al_nth(2, Ins),
                V0 = xa_be_x64_peep_copy_root(V_3, CopyM, 4),
                V1_3 = case (V0 =:= 11) of
                    true -> V_3;
                    false -> V0
                end,
                case (V1_3 =:= V_3) of
                    true -> Ins;
                    false -> [17, al_nth(1, Ins), V1_3]
                end;
                _ -> Ins
            end
    end.

%% Preserve a non-nested base flag fact (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`) across a flag-free def of GPR `d`.
xa_be_x64_peep_base_flags_on_def(Lf, D) ->
    case ((Lf =:= nil orelse Lf =:= []) orelse (al_car(Lf) =:= logic)) of
        true -> nil;
        false ->
            case al_car(Lf) of
                AlCase_1 when AlCase_1 =:= 'cmp-ri'; AlCase_1 =:= 'test-ri' -> case (al_nth(1, Lf) =:= D) of
                    true -> nil;
                    false -> Lf
                end;
                AlCase_2 when AlCase_2 =:= 'cmp-rr'; AlCase_2 =:= 'test-rr' -> case ((al_nth(1, Lf) =:= D) orelse (al_nth(2, Lf) =:= D)) of
                    true -> nil;
                    false -> Lf
                end;
                _ -> nil
            end
    end.

%% Preserve non-logic `last-flags` (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`/`setcc`) across flag-free defs that do not
%% modify any compared register; `'logic` is invalidated to preserve existing `test`-after-`mov` expectations.
xa_be_x64_peep_flags_on_def(LastFlags, D) ->
    case ((LastFlags =:= nil orelse LastFlags =:= []) orelse (al_car(LastFlags) =:= logic)) of
        true -> nil;
        false -> case (al_car(LastFlags) =:= setcc) of
            true -> B1 = xa_be_x64_peep_base_flags_on_def(al_nth(1, LastFlags), D),
            case (al_nth(2, LastFlags) =:= D) of
                true -> B1;
                false -> [setcc, B1, al_nth(2, LastFlags), al_nth(3, LastFlags)]
            end;
            false -> xa_be_x64_peep_base_flags_on_def(LastFlags, D)
        end
    end.

%% Upsert `(r . v)` into `const-m`, removing any prior binding for `r` (and skipping rsp/rbp).
xa_be_x64_peep_const_set(R, V, ConstM) ->
    case ((R =:= 4) orelse (R =:= 5)) of
        true -> ConstM;
        false ->
            al_cons(al_cons(R, V), case (ConstM =:= nil orelse ConstM =:= []) of
    true -> nil;
    false -> xa_be_x64_peep_al_del_const(R, ConstM, nil)
end)
    end.

%% Statically evaluate `(5 cc tgt)` against `last-flags` and `const-m`; returns `'taken`, `'not-taken`, or nil.
xa_be_x64_peep_static_jcc(Cc, LastFlags, ConstM) ->
    Lf = case ((LastFlags =:= nil orelse LastFlags =:= []) orelse (ConstM =:= nil orelse ConstM =:= [])) of
        true -> nil;
        false -> case (al_car(LastFlags) =:= setcc) of
            true -> al_nth(1, LastFlags);
            false -> LastFlags
        end
    end,
    case (Lf =:= nil orelse Lf =:= []) of
        true -> nil;
        false ->
            Tag = al_car(Lf),
            case (((Tag =:= 'test-rr') andalso (al_nth(1, Lf) =:= al_nth(2, Lf))) orelse (Tag =:= logic)) of
                true -> K = xa_be_x64_peep_al_get(
                    case (Tag =:= logic) of
                        true -> al_cdr(Lf);
                        false -> al_nth(1, Lf)
                    end,
                    ConstM
                ),
                case (K =:= nil orelse K =:= []) of
                    true -> nil;
                    false -> case (K =:= 0) of
                        true -> case Cc of
                            "e" -> taken;
                            "ne" -> 'not-taken';
                            _ -> nil
                        end;
                        false -> case ((K =:= nz) orelse (is_number(K) andalso (not (K =:= 0)))) of
                            true -> case Cc of
                                "e" -> 'not-taken';
                                "ne" -> taken;
                                _ -> nil
                            end;
                            false -> nil
                        end
                    end
                end;
                false -> case (Tag =:= 'cmp-ri') of
                    true -> Imm = al_nth(2, Lf),
                    K_1 = xa_be_x64_peep_al_get(al_nth(1, Lf), ConstM),
                    case ((K_1 =:= nz) andalso (Imm =:= 0)) of
                        true -> case Cc of
                            "e" -> 'not-taken';
                            "ne" -> taken;
                            _ -> nil
                        end;
                        false -> case (is_number(K_1) andalso
                            al_truthy(xa_be_x64_i32_fits(K_1)) andalso
                            al_truthy(xa_be_x64_i32_fits(Imm))) of
                            true -> case Cc of
                                "e" -> case (K_1 =:= Imm) of
                                    true -> taken;
                                    false -> 'not-taken'
                                end;
                                "ne" -> case (K_1 =:= Imm) of
                                    true -> 'not-taken';
                                    false -> taken
                                end;
                                "l" -> case (K_1 < Imm) of
                                    true -> taken;
                                    false -> 'not-taken'
                                end;
                                "le" -> case (K_1 =< Imm) of
                                    true -> taken;
                                    false -> 'not-taken'
                                end;
                                "g" -> case (K_1 > Imm) of
                                    true -> taken;
                                    false -> 'not-taken'
                                end;
                                "ge" -> case (K_1 >= Imm) of
                                    true -> taken;
                                    false -> 'not-taken'
                                end;
                                _ -> nil
                            end;
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end
    end.

%% Refine `const-m` along the taken and fallthrough edges of `(5 cc tgt)` using `last-flags` (`cmp-ri`, `test-rr`,
%% `logic`, and `setcc+movzx` boolean flags); returns `(cons taken-const-m fall-const-m)`.
xa_be_x64_peep_branch_consts(Cc, LastFlags, ConstM) ->
    case (LastFlags =:= nil orelse LastFlags =:= []) of
        true -> al_cons(ConstM, ConstM);
        false ->
            IsSc = (al_car(LastFlags) =:= setcc),
            BaseLf = case al_truthy(IsSc) of
                true -> al_nth(1, LastFlags);
                false -> LastFlags
            end,
            Inv = xa_be_x64_invert_cc(Cc),
            Tk0 = case al_truthy(IsSc) of
                true ->
                    Sr = al_nth(2, LastFlags),
                    Scc = al_nth(3, LastFlags),
                    case (Cc =:= Scc) of
                        true -> xa_be_x64_peep_const_set(Sr, 1, ConstM);
                        false -> case (Inv =:= Scc) of
                            true -> xa_be_x64_peep_const_set(Sr, 0, ConstM);
                            false -> ConstM
                        end
                    end;
                false -> ConstM
            end,
            Fl0 = case al_truthy(IsSc) of
                true ->
                    Sr_1 = al_nth(2, LastFlags),
                    Scc_1 = al_nth(3, LastFlags),
                    case (Cc =:= Scc_1) of
                        true -> xa_be_x64_peep_const_set(Sr_1, 0, ConstM);
                        false -> case (Inv =:= Scc_1) of
                            true -> xa_be_x64_peep_const_set(Sr_1, 1, ConstM);
                            false -> ConstM
                        end
                    end;
                false -> ConstM
            end,
            case (BaseLf =:= nil orelse BaseLf =:= []) of
                true -> al_cons(Tk0, Fl0);
                false ->
                    Tag = al_car(BaseLf),
                    case (Tag =:= 'cmp-ri') of
                        true -> R = al_nth(1, BaseLf),
                        Imm = al_nth(2, BaseLf),
                        case (Cc =:= "e") of
                            true -> al_cons(xa_be_x64_peep_const_set(R, Imm, Tk0), case (Imm =:= 0) of
    true -> xa_be_x64_peep_const_set(R, nz, Fl0);
    false -> Fl0
end);
                            false -> case (Cc =:= "ne") of
                                true -> al_cons(case (Imm =:= 0) of
    true -> xa_be_x64_peep_const_set(R, nz, Tk0);
    false -> Tk0
end, xa_be_x64_peep_const_set(R, Imm, Fl0));
                                false -> al_cons(Tk0, Fl0)
                            end
                        end;
                        false -> case (((Tag =:= 'test-rr') andalso (al_nth(1, BaseLf) =:= al_nth(2, BaseLf))) orelse (Tag =:= logic)) of
                            true -> R_1 = case (Tag =:= logic) of
                                true -> al_cdr(BaseLf);
                                false -> al_nth(1, BaseLf)
                            end,
                            case (Cc =:= "e") of
                                true -> al_cons(xa_be_x64_peep_const_set(R_1, 0, Tk0), xa_be_x64_peep_const_set(R_1, nz, Fl0));
                                false -> case (Cc =:= "ne") of
                                    true -> al_cons(xa_be_x64_peep_const_set(R_1, nz, Tk0), xa_be_x64_peep_const_set(R_1, 0, Fl0));
                                    false -> al_cons(Tk0, Fl0)
                                end
                            end;
                            false -> al_cons(Tk0, Fl0)
                        end
                    end
            end
    end.

%% Drop a dead `cmp`/`test` immediately at the head of reversed `acc` after folding a statically not-taken `jcc`,
%% provided RFLAGS is dead in `r1`.
xa_be_x64_peep_trim_dead_cmp(Acc, R1, FlagM) ->
    case ((is_list(Acc) andalso Acc =/= []) andalso
        al_truthy(begin
            Op0 = al_car(al_car(Acc)),
            ((Op0 =:= 10) orelse (Op0 =:= 13) orelse (Op0 =:= 22) orelse (Op0 =:= 28))
        end) andalso
        al_truthy(xa_be_x64_peep_flags_dead_next_p(R1, FlagM, 12))) of
        true -> al_cdr(Acc);
        false -> Acc
    end.

%% Skip unreachable straight-line non-label instructions immediately following a statically folded unconditional jump.
xa_be_x64_peep_skip_dead_to_lbl(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 0) of
            true -> Xs;
            false -> xa_be_x64_peep_skip_dead_to_lbl(al_cdr(Xs))
        end
    end.

%% Recognize complete arithmetic flag overwrites and AIR ABI calls/returns/indirect tailcalls, which pass no flags.
%% Return true if `op` overwrites RFLAGS without reading it (O(1) jump-table dispatch).
xa_be_x64_peep_flag_sink_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 9; AlCase_1 =:= 10; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 13; AlCase_1 =:= 21; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 59; AlCase_1 =:= 60; AlCase_1 =:= 69; AlCase_1 =:= 91; AlCase_1 =:= 163 -> true;
        _ -> nil
    end.

%% Allow straight-line copies and address calculations between a zero and its flag overwrite.
xa_be_x64_peep_flag_transp_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 3; AlCase_1 =:= 4; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 17; AlCase_1 =:= 18; AlCase_1 =:= 19; AlCase_1 =:= 20; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36; AlCase_1 =:= 38; AlCase_1 =:= 39; AlCase_1 =:= 40; AlCase_1 =:= 41; AlCase_1 =:= 42; AlCase_1 =:= 43; AlCase_1 =:= 44; AlCase_1 =:= 187; AlCase_1 =:= 45; AlCase_1 =:= 188; AlCase_1 =:= 51; AlCase_1 =:= 191; AlCase_1 =:= 56; AlCase_1 =:= 70; AlCase_1 =:= 71; AlCase_1 =:= 245; AlCase_1 =:= 246; AlCase_1 =:= 247; AlCase_1 =:= 248; AlCase_1 =:= 79; AlCase_1 =:= 80; AlCase_1 =:= 81; AlCase_1 =:= 92; AlCase_1 =:= 93; AlCase_1 =:= 94; AlCase_1 =:= 95; AlCase_1 =:= 96; AlCase_1 =:= 97; AlCase_1 =:= 98; AlCase_1 =:= 114; AlCase_1 =:= 115; AlCase_1 =:= 120; AlCase_1 =:= 135; AlCase_1 =:= 136; AlCase_1 =:= 141; AlCase_1 =:= 142; AlCase_1 =:= 143; AlCase_1 =:= 144; AlCase_1 =:= 145; AlCase_1 =:= 148; AlCase_1 =:= 150; AlCase_1 =:= 151; AlCase_1 =:= 152; AlCase_1 =:= 168; AlCase_1 =:= 180; AlCase_1 =:= 181; AlCase_1 =:= 192; AlCase_1 =:= 193; AlCase_1 =:= 194; AlCase_1 =:= 195; AlCase_1 =:= 196; AlCase_1 =:= 197; AlCase_1 =:= 198; AlCase_1 =:= 199; AlCase_1 =:= 200; AlCase_1 =:= 201; AlCase_1 =:= 202; AlCase_1 =:= 203; AlCase_1 =:= 204; AlCase_1 =:= 205; AlCase_1 =:= 206; AlCase_1 =:= 208; AlCase_1 =:= 209; AlCase_1 =:= 210; AlCase_1 =:= 211; AlCase_1 =:= 212; AlCase_1 =:= 213; AlCase_1 =:= 214; AlCase_1 =:= 215; AlCase_1 =:= 216; AlCase_1 =:= 217; AlCase_1 =:= 218; AlCase_1 =:= 219; AlCase_1 =:= 220; AlCase_1 =:= 221; AlCase_1 =:= 222; AlCase_1 =:= 223; AlCase_1 =:= 224; AlCase_1 =:= 225; AlCase_1 =:= 226 -> true;
        _ -> nil
    end.

%% Look through a bounded run of transparent instructions or to a separately proven jump target or non-local tailcall.
xa_be_x64_peep_flags_dead_next_p(Rest, FlagM, Fuel) ->
    case ((Rest =:= nil orelse Rest =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Rest),
            Op = al_car(Ins),
            case al_truthy(xa_be_x64_peep_flag_sink_p(Op)) of
                true -> (not al_truthy(xa_peep_nop_p(Ins)));
                false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                    true -> Tgt = al_nth(1, Ins),
                    ((not al_truthy(xa_be_x64_peep_local_lbl_p(Tgt))) orelse
                        ((not (FlagM =:= nil orelse FlagM =:= [])) andalso maps:is_key(Tgt, FlagM)));
                    false -> case al_truthy(xa_be_x64_peep_flag_transp_p(Op)) of
                        true -> xa_be_x64_peep_flags_dead_next_p(al_cdr(Rest), FlagM, al_wrap((Fuel - 1)));
                        false -> nil
                    end
                end
            end
    end.

%% Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
xa_be_x64_peep_leading_lbl_p(Xs, TargetLbl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> case (al_nth(1, Ins) =:= TargetLbl) of
                    true -> true;
                    false -> xa_be_x64_peep_leading_lbl_p(al_cdr(Xs), TargetLbl)
                end;
                false -> case ((Op =:= 51) orelse (Op =:= 191)) of
                    true -> xa_be_x64_peep_leading_lbl_p(al_cdr(Xs), TargetLbl);
                    false -> nil
                end
            end
    end.

%% Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
xa_be_x64_peep_overwrites_gpr_p(Ins1, D) ->
    Op1 = al_car(Ins1),
    case (Op1 =:= 1) of
        true -> ((al_nth(1, Ins1) =:= D) andalso (not (al_nth(2, Ins1) =:= D)));
        false -> case (Op1 =:= 4) of
            true -> (al_nth(1, Ins1) =:= D);
            false -> case (Op1 =:= 2) of
                true -> ((al_nth(1, Ins1) =:= D) andalso (not (al_nth(2, Ins1) =:= D)));
                false -> case (Op1 =:= 14) of
                    true -> ((al_nth(1, Ins1) =:= D) andalso (not (al_nth(2, Ins1) =:= D)));
                    false -> case ((Op1 =:= 27) orelse (Op1 =:= 163)) of
                        true -> ((al_nth(1, Ins1) =:= D) andalso (al_nth(2, Ins1) =:= D));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
xa_be_x64_peep_trim_acc_lbl(Acc, Lbl) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Acc;
        false ->
            P0 = al_car(Acc),
            Op0 = al_car(P0),
            case ((Op0 =:= 7) andalso (al_nth(1, P0) =:= Lbl)) of
                true -> xa_be_x64_peep_trim_acc_lbl(al_cdr(Acc), Lbl);
                false -> case ((Op0 =:= 5) andalso (al_nth(2, P0) =:= Lbl)) of
                    true -> xa_be_x64_peep_trim_acc_lbl(al_cdr(Acc), Lbl);
                    false -> case ((Op0 =:= 7) andalso
                        al_pairp(al_cdr(Acc)) andalso
                        (al_car(al_car(al_cdr(Acc))) =:= 5) andalso
                        (al_nth(2, al_car(al_cdr(Acc))) =:= Lbl) andalso
                        al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, P0)))) of
                        true -> al_cons([5, xa_be_x64_invert_cc(al_nth(1, al_car(al_cdr(Acc)))), al_nth(1, P0)], al_cdr(al_cdr(Acc)));
                        false -> Acc
                    end
                end
            end
    end.

%% Return true if `op` defines a single destination GPR in operand slot 1 (O(1) jump-table dispatch).
xa_be_x64_peep_single_gpr_def_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 4; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 29; AlCase_1 =:= 30; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36; AlCase_1 =:= 37; AlCase_1 =:= 38; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 44; AlCase_1 =:= 187; AlCase_1 =:= 245; AlCase_1 =:= 246; AlCase_1 =:= 247; AlCase_1 =:= 56; AlCase_1 =:= 57; AlCase_1 =:= 58; AlCase_1 =:= 61; AlCase_1 =:= 62; AlCase_1 =:= 67; AlCase_1 =:= 69; AlCase_1 =:= 70; AlCase_1 =:= 77; AlCase_1 =:= 78; AlCase_1 =:= 189; AlCase_1 =:= 80; AlCase_1 =:= 84; AlCase_1 =:= 93; AlCase_1 =:= 120; AlCase_1 =:= 132; AlCase_1 =:= 135; AlCase_1 =:= 137; AlCase_1 =:= 183; AlCase_1 =:= 138; AlCase_1 =:= 207; AlCase_1 =:= 139; AlCase_1 =:= 141; AlCase_1 =:= 143; AlCase_1 =:= 148 -> true;
        _ -> nil
    end.

%% Return true if an x86-64 IR opcode is a bitwise logic op (`and`/`or`/`xor` reg or imm) that sets ZF/SF on its result.
xa_be_x64_peep_logic_op_p(Op) ->
    ((Op =:= 25) orelse
        (Op =:= 26) orelse
        (Op =:= 27) orelse
        (Op =:= 31) orelse
        (Op =:= 32) orelse
        (Op =:= 33)).

%% Return true if an x86-64 IR opcode is an `add`/`sub` reg or imm op that sets flags on its result.
xa_be_x64_peep_addsub_op_p(Op) ->
    ((Op =:= 11) orelse (Op =:= 12) orelse (Op =:= 23) orelse (Op =:= 24)).

%% Fold `(14 r base disp)` + load OR scale-0 `lea-sib` consuming `r` and overwriting `r`.
xa_be_x64_peep_fold_lea_load(Ins, Ins1) ->
    R = al_nth(1, Ins),
    Base = al_nth(2, Ins),
    Disp = al_nth(3, Ins),
    Op1 = al_car(Ins1),
    case (((Op1 =:= 40) orelse
            (Op1 =:= 42) orelse
            (Op1 =:= 44) orelse
            (Op1 =:= 187) orelse
            (Op1 =:= 120) orelse
            (Op1 =:= 246) orelse
            (Op1 =:= 247)) andalso
        (al_nth(1, Ins1) =:= R) andalso
        (al_nth(2, Ins1) =:= R) andalso
        (not (al_nth(3, Ins1) =:= R)) andalso
        al_truthy(xa_be_x64_sib_regs_ok_p(Base, al_nth(3, Ins1)))) of
        true -> T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins1)))),
        Disp2 = case (is_list(T4) andalso T4 =/= []) of
            true -> al_car(T4);
            false -> 0
        end,
        Sum = (Disp + Disp2),
        case (al_truthy(xa_be_x64_i32_fits(Sum)) andalso (not ((Base =:= 5) andalso (Sum < 0)))) of
            true ->
                case (Sum =:= 0) of
                    true -> [Op1, R, Base, al_nth(3, Ins1)];
                    false -> [Op1, R, Base, al_nth(3, Ins1), Sum]
                end;
            false -> nil
        end;
        false -> case (((Op1 =:= 2) orelse (Op1 =:= 38) orelse (Op1 =:= 135) orelse (Op1 =:= 143) orelse (Op1 =:= 245)) andalso
            (al_nth(1, Ins1) =:= R) andalso
            (al_nth(2, Ins1) =:= R)) of
            true -> Sum_1 = (Disp + al_nth(3, Ins1)),
            case (al_truthy(xa_be_x64_i32_fits(Sum_1)) andalso (not ((Base =:= 5) andalso (Sum_1 < 0)))) of
                true -> [Op1, R, Base, Sum_1];
                false -> nil
            end;
            false -> case ((Op1 =:= 148) andalso (al_nth(1, Ins1) =:= R) andalso (al_nth(4, Ins1) =:= 0)) of
                true -> B2 = al_nth(2, Ins1),
                I2 = al_nth(3, Ins1),
                Sum_2 = (Disp + al_nth(5, Ins1)),
                case (not al_truthy(xa_be_x64_i32_fits(Sum_2))) of
                    true -> nil;
                    false -> case ((I2 =:= R) andalso
                        (not (B2 =:= R)) andalso
                        (not ((Base band 7) =:= 4)) andalso
                        (not (((B2 =:= 5) orelse (Base =:= 5)) andalso (Sum_2 < 0)))) of
                        true -> [148, R, B2, Base, 0, Sum_2];
                        false -> case ((B2 =:= R) andalso
                            (not (I2 =:= R)) andalso
                            (not ((I2 band 7) =:= 4)) andalso
                            (not (((Base =:= 5) orelse (I2 =:= 5)) andalso (Sum_2 < 0)))) of
                            true -> [148, R, Base, I2, 0, Sum_2];
                            false -> nil
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Retarget an address calculation copied back to its base when the next instruction kills the temporary.
xa_be_x64_peep_fold_lea_copy(Ins, Rest) ->
    Mv = al_car(Rest),
    Tmp = al_nth(1, Ins),
    Base = al_nth(2, Ins),
    case ((al_car(Mv) =:= 1) andalso
        (al_nth(1, Mv) =:= Base) andalso
        (al_nth(2, Mv) =:= Tmp) andalso
        (not (Base =:= Tmp)) andalso
        (not ((Base =:= 4) orelse (Base =:= 5) orelse (Tmp =:= 4) orelse (Tmp =:= 5))) andalso
        al_pairp(al_cdr(Rest))) of
        true ->
            Kill = al_car(al_cdr(Rest)),
            KOp = al_car(Kill),
            case (((KOp =:= 1) orelse (KOp =:= 4) orelse (KOp =:= 14)) andalso
                (al_nth(1, Kill) =:= Tmp) andalso
                ((KOp =:= 4) orelse (not (al_nth(2, Kill) =:= Tmp)))) of
                true -> [14, Base, Base, al_nth(3, Ins)];
                false -> nil
            end;
        false -> nil
    end.

%% Intersect two alists keyed by integer, keeping only exact `(k . v)` pairs equal in both (`copy-m`/`slot-m`/`const-m`).
xa_be_x64_peep_al_isect(A1, A2, Acc) ->
    case ((A1 =:= nil orelse A1 =:= []) orelse (A2 =:= nil orelse A2 =:= [])) of
        true -> Acc;
        false ->
            P = al_car(A1),
            Hit = xa_be_x64_peep_al_get(al_car(P), A2),
            case ((not (Hit =:= nil orelse Hit =:= [])) andalso (Hit =:= al_cdr(P))) of
                true -> xa_be_x64_peep_al_isect(al_cdr(A1), A2, al_cons(P, Acc));
                false -> xa_be_x64_peep_al_isect(al_cdr(A1), A2, Acc)
            end
    end.

%% Intersect two `copy-m` alists, keeping only exact `(dst . src)` register equalities present in both.
xa_be_x64_peep_copy_isect(Cm1, Cm2, Acc) ->
    xa_be_x64_peep_al_isect(Cm1, Cm2, Acc).

%% Extract the back-edge map from a bare map/nil or the peephole configuration vector.
xa_be_x64_peep_cfg_bm(Cfg) ->
    case (is_tuple(Cfg) andalso element(1, Cfg) =:= al_vec) of
        true -> al_at(Cfg, 0);
        false -> Cfg
    end.

%% Record `(list copy-m slot-m const-m)` along a forward local edge to `tgt` into `edge-cm` (intersecting on join).
xa_be_x64_peep_record_edge_ex(Tgt, CopyM, SlotM, ConstM, BackM, EdgeCm) ->
    Bm = xa_be_x64_peep_cfg_bm(BackM),
    case ((Bm =:= nil orelse Bm =:= []) orelse
        (not al_truthy(xa_be_x64_peep_local_lbl_p(Tgt))) orelse
        maps:is_key(Tgt, Bm)) of
        true -> EdgeCm;
        false ->
            Prev = maps:get(Tgt, EdgeCm, nil),
            case (Prev =:= nil orelse Prev =:= []) of
                true -> al_put(EdgeCm, Tgt, [CopyM, SlotM, ConstM]);
                false -> case (al_null(al_car(Prev)) andalso al_null(al_car(al_cdr(Prev))) andalso al_null(al_nth(2, Prev))) of
                    true -> EdgeCm;
                    false -> al_put(EdgeCm, Tgt, [
    xa_be_x64_peep_al_isect(al_car(Prev), CopyM, nil),
    xa_be_x64_peep_al_isect(al_car(al_cdr(Prev)), SlotM, nil),
    xa_be_x64_peep_al_isect(al_nth(2, Prev), ConstM, nil)
])
                end
            end
    end.

%% Backwards-compatible forward-edge recorder carrying `copy-m` only.
xa_be_x64_peep_record_edge(Tgt, CopyM, BackM, EdgeCm) ->
    xa_be_x64_peep_record_edge_ex(Tgt, CopyM, nil, nil, BackM, EdgeCm).

%% Return true if key `r` is bound in constant-reg alist `al`.
xa_be_x64_peep_al_has_const_p(R, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= R) of
            true -> true;
            false -> xa_be_x64_peep_al_has_const_p(R, al_cdr(Al))
        end
    end.

%% Tail-recursively filter constant-reg binding `r` from `const-m`.
xa_be_x64_peep_al_del_const_loop(R, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            xa_be_x64_peep_al_del_const_loop(
                R,
                al_cdr(Al),
                case (al_car(P) =:= R) of
                    true -> Acc;
                    false -> al_cons(P, Acc)
                end
            )
    end.

%% Remove any constant-reg binding for `r` from `const-m` (zero-alloc when absent).
xa_be_x64_peep_al_del_const(R, Al, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) andalso (not al_truthy(xa_be_x64_peep_al_has_const_p(R, Al)))) of
        true -> Al;
        false -> xa_be_x64_peep_al_del_const_loop(R, Al, Acc)
    end.

%% Return true for single-value AIR runtime helpers guaranteed to return with `gs:[224] == 0`.
xa_be_x64_peep_rt_sv_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case (al_len(Lbl) >= 6) of
                true ->
                    case (al_at(Lbl, 0) =:= 114) of
                        true ->
                            case (al_at(Lbl, 1) =:= 116) of
                                true ->
                                    case (al_at(Lbl, 2) =:= 95) of
                                        true ->
                                            case al_at(Lbl, 3) of
                                                97 -> ((Lbl =:= "rt_add2") orelse (Lbl =:= "rt_add2_fold"));
                                                98 -> ((Lbl =:= "rt_b_vec_ref") orelse
                                                    (Lbl =:= "rt_b_at") orelse
                                                    (Lbl =:= "rt_b_cons") orelse
                                                    (Lbl =:= "rt_b_equal") orelse
                                                    (Lbl =:= "rt_b_bytes_skip_ws") orelse
                                                    (Lbl =:= "rt_b_bytes_find_html_special") orelse
                                                    (Lbl =:= "rt_b_bytes_scan_atom") orelse
                                                    (Lbl =:= "rt_b_bytes_find_byte") orelse
                                                    (Lbl =:= "rt_b_map_get") orelse
                                                    (Lbl =:= "rt_b_map_put") orelse
                                                    (Lbl =:= "rt_b_reverse") orelse
                                                    (Lbl =:= "rt_b_substring"));
                                                99 -> (Lbl =:= "rt_cmp");
                                                100 -> (Lbl =:= "rt_div2");
                                                101 -> (Lbl =:= "rt_equal_bool");
                                                102 -> (Lbl =:= "rt_fbip_reverse");
                                                109 -> ((Lbl =:= "rt_mul2") orelse (Lbl =:= "rt_mod2") orelse (Lbl =:= "rt_mul2_fold"));
                                                110 -> (Lbl =:= "rt_neg");
                                                115 -> ((Lbl =:= "rt_sub2") orelse
                                                    (Lbl =:= "rt_str_append2") orelse
                                                    (Lbl =:= "rt_sub2_fold") orelse
                                                    (Lbl =:= "rt_str_range_to_sym") orelse
                                                    (Lbl =:= "rt_str_range_to_str"));
                                                _ -> nil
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

%% Fold `(148 r base idx sc disp)` (`lea-sib`) + following load `(2/38/135 r r disp2)` into one direct SIB load.
xa_be_x64_peep_fold_leasib_load(Ins, Ins1) ->
    R = al_nth(1, Ins),
    Base = al_nth(2, Ins),
    Idx = al_nth(3, Ins),
    Sc = al_nth(4, Ins),
    Op1 = al_car(Ins1),
    Sop = case ((Op1 =:= 2) andalso (Sc =:= 3)) of
        true -> 44;
        false -> case ((Op1 =:= 2) andalso (Sc =:= 0)) of
            true -> 187;
            false -> case ((Op1 =:= 135) andalso (Sc =:= 2)) of
                true -> 42;
                false -> case ((Op1 =:= 135) andalso (Sc =:= 0)) of
                    true -> 247;
                    false -> case ((Op1 =:= 245) andalso (Sc =:= 0)) of
                        true -> 246;
                        false -> case ((Op1 =:= 38) andalso (Sc =:= 0)) of
                            true -> 40;
                            false -> 0
                        end
                    end
                end
            end
        end
    end,
    case ((not (Sop =:= 0)) andalso
        (al_nth(1, Ins1) =:= R) andalso
        (al_nth(2, Ins1) =:= R) andalso
        al_truthy(xa_be_x64_sib_regs_ok_p(Base, Idx))) of
        true ->
            Sum = (al_nth(5, Ins) + al_nth(3, Ins1)),
            case (al_truthy(xa_be_x64_i32_fits(Sum)) andalso
                (not (((Base =:= 5) orelse (Idx =:= 5)) andalso (Sum < 0)))) of
                true ->
                    case (Sum =:= 0) of
                        true -> [Sop, R, Base, Idx];
                        false -> [Sop, R, Base, Idx, Sum]
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Return true when `(1 d s)` immediately precedes `(7 tgt)`, `(8 tgt)`, or `(0 tgt)` (past markers) whose
%% precomputed `pred-m` entry relies on that copy edge (including post-`subst-ins` `copy-root` sources), so
%% rewriting `(1 d s)` to `(4 d sc)` would break R1 copy tracking.
% local
% -spec xa_be_x64_peep_pred_copy_p(integer(), integer(), any(), any(), any()) -> any().
xa_be_x64_peep_pred_copy_p(D, S, Xs, CopyM, BackM) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse
        (not (is_tuple(BackM) andalso element(1, BackM) =:= al_vec)) orelse
        (al_len(BackM) =< 1)) of
        true -> nil;
        false -> case al_truthy(begin
            Op = al_car(al_car(Xs)),
            ((Op =:= 51) orelse (Op =:= 191))
        end) of
            true -> xa_be_x64_peep_pred_copy_p(D, S, al_cdr(Xs), CopyM, BackM);
            false -> Ins = al_car(Xs),
            Op_1 = al_car(Ins),
            Pm = al_at(BackM, 1),
            case (not (Pm =:= nil orelse Pm =:= [])) of
                true ->
                    case ((Op_1 =:= 7) orelse (Op_1 =:= 8) orelse (Op_1 =:= 0)) of
                        true ->
                            begin
                                Fact = maps:get(al_car(al_cdr(Ins)), Pm, nil),
                                case (is_list(Fact) andalso Fact =/= []) of
                                    true ->
                                        case (al_car(Fact) =:= copy) of
                                            true ->
                                                begin
                                                    Fd = al_car(al_cdr(Fact)),
                                                    Fs = al_cdr(al_cdr(Fact)),
                                                    (((Fd =:= D) andalso ((Fs =:= S) orelse (xa_be_x64_peep_copy_root(Fs, CopyM, 4) =:= S))) orelse
                                                        ((Op_1 =:= 0) andalso
                                                            (Fs =:= D) andalso
                                                            ((Fd =:= S) orelse (xa_be_x64_peep_copy_root(Fd, CopyM, 4) =:= S))))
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
        end
    end.

%% Return true when register `d` feeds a nearby fixnum tag guard (`or`/`test`/`and` with 7) before being
%% overwritten or crossing control flow, so `(1 d s)` keeps its copy link for R1 verification.
% local
% -spec xa_be_x64_peep_feeds_fx_guard_p(integer(), any(), integer()) -> any().
xa_be_x64_peep_feeds_fx_guard_p(D, Xs, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 25) andalso ((al_nth(1, Ins) =:= D) orelse (al_nth(2, Ins) =:= D))) of
                true -> true;
                false -> case (((Op =:= 13) orelse (Op =:= 31)) andalso (al_nth(1, Ins) =:= D) andalso (al_nth(2, Ins) =:= 7)) of
                    true -> true;
                    false -> case ((Op =:= 0) orelse
                        (Op =:= 5) orelse
                        (Op =:= 6) orelse
                        (Op =:= 7) orelse
                        (Op =:= 8) orelse
                        (Op =:= 9) orelse
                        (Op =:= 21) orelse
                        (Op =:= 75) orelse
                        (Op =:= 186)) of
                        true -> nil;
                        false -> case al_truthy(xa_be_x64_peep_overwrites_gpr_p(Ins, D)) of
                            true -> nil;
                            false -> xa_be_x64_peep_feeds_fx_guard_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
                        end
                    end
                end
            end
    end.

%% Forward streaming x86-64 peephole with constant-reg propagation (`const-m`), copy propagation (including
%% exact intersection across forward-only local CFG edges via `back-m`/`edge-cm`), redundant cmp/test/mov/reload/store
%% elimination, 3-op mov+add/lea+add -> lea/lea-sib, lea-sib+load -> SIB load, lea-rip+mov-rm -> mov-rrip, and branch cleanup.
xa_be_x64_peep_run_ex(Xs, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins0 = al_car(Xs),
            Ins = xa_be_x64_peep_subst_ins(Ins0, CopyM),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> xa_be_x64_peep_arm_0(
                    Ins,
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
                AlCase_1 when AlCase_1 =:= 51; AlCase_1 =:= 191 -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                );
                1 -> xa_be_x64_peep_arm_1(
                    Ins,
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
                2 -> xa_be_x64_peep_arm_2(
                    Ins,
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
                _ -> xa_be_x64_peep_run_ex_tail(
                    Ins,
                    Op,
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                )
            end
    end.

%% Dispatch remaining (less-common) opcode arms of `xa-be-x64-peep-run-ex` to keep the main dispatcher under 150 LOC.
xa_be_x64_peep_run_ex_tail(Ins, Op, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    case Op of
        3 -> Base = al_car(al_cdr(Ins)),
        Off = al_nth(2, Ins),
        R = al_nth(3, Ins),
        case (not (Base =:= 5)) of
            true -> Rc = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_get(R, ConstM)
            end,
            Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(-1, ConstM, nil)
            end,
            case (is_number(Rc) andalso al_truthy(xa_be_x64_i32_fits(Rc))) of
                true ->
                    xa_be_x64_peep_run_ex(
                        R1,
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        Km1,
                        LastFlags,
                        BackM,
                        EdgeCm,
                        al_cons([142, Base, Off, Rc], Acc)
                    );
                false ->
                    xa_be_x64_peep_run_ex(
                        R1,
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        Km1,
                        LastFlags,
                        BackM,
                        EdgeCm,
                        al_cons(Ins, Acc)
                    )
            end;
            false -> case ((Off < 0) andalso (Off >= SafeSlotMin)) of
                true -> Cached = case (SlotM =:= nil orelse SlotM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_get(Off, SlotM)
                end,
                case ((not (Cached =:= nil orelse Cached =:= [])) andalso (Cached =:= R)) of
                    true ->
                        xa_be_x64_peep_run_ex(
                            R1,
                            RefM,
                            SafeSlotMin,
                            HasJtblP,
                            CopyM,
                            AndM,
                            SlotM,
                            ConstM,
                            LastFlags,
                            BackM,
                            EdgeCm,
                            Acc
                        );
                    false ->
                        Sm0 = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_slot_overlap(Off, 8, SlotM, nil)
                        end,
                        Sm1 = case (R =:= 5) of
                            true -> Sm0;
                            false -> al_cons(al_cons(Off, R), Sm0)
                        end,
                        xa_be_x64_peep_run_ex(
                            R1,
                            RefM,
                            SafeSlotMin,
                            HasJtblP,
                            CopyM,
                            AndM,
                            Sm1,
                            ConstM,
                            LastFlags,
                            BackM,
                            EdgeCm,
                            al_cons(Ins, Acc)
                        )
                end;
                false -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    nil,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
            end
        end;
        4 -> R_1 = al_car(al_cdr(Ins)),
        Imm = al_nth(2, Ins),
        CurK = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_get(R_1, ConstM)
        end,
        case ((not (CurK =:= nil orelse CurK =:= [])) andalso (CurK =:= Imm)) of
            true ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
            false ->
                Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(R_1, CopyM, nil)
                end,
                Am1 = case (AndM =:= nil orelse AndM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_and(R_1, AndM, nil)
                end,
                Sm1_1 = xa_be_x64_peep_al_xfer_slot_reg(R_1, CopyM, SlotM),
                Km0 = case (ConstM =:= nil orelse ConstM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_const(R_1, ConstM, nil)
                end,
                Km1_1 = case ((R_1 =:= 4) orelse (R_1 =:= 5)) of
                    true -> Km0;
                    false -> al_cons(al_cons(R_1, Imm), Km0)
                end,
                case ((Imm =:= 0) andalso al_truthy(xa_be_x64_peep_flags_dead_next_p(R1, al_cdr(RefM), 8))) of
                    true ->
                        xa_be_x64_peep_run_ex(
                            R1,
                            RefM,
                            SafeSlotMin,
                            HasJtblP,
                            Cm1,
                            Am1,
                            Sm1_1,
                            Km1_1,
                            al_cons(logic, R_1),
                            BackM,
                            EdgeCm,
                            al_cons([163, R_1, R_1], Acc)
                        );
                    false ->
                        xa_be_x64_peep_run_ex(
                            R1,
                            RefM,
                            SafeSlotMin,
                            HasJtblP,
                            Cm1,
                            Am1,
                            Sm1_1,
                            Km1_1,
                            xa_be_x64_peep_flags_on_def(LastFlags, R_1),
                            BackM,
                            EdgeCm,
                            al_cons(Ins, Acc)
                        )
                end
        end;
        5 -> xa_be_x64_peep_arm_5(
            Ins,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        6 -> Ecm1 = xa_be_x64_peep_record_edge_ex(al_nth(2, Ins), CopyM, SlotM, ConstM, BackM, EdgeCm),
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            Ecm1,
            al_cons(Ins, Acc)
        );
        7 -> case al_truthy(xa_be_x64_peep_leading_lbl_p(R1, al_car(al_cdr(Ins)))) of
            true -> xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
            false -> case ((is_list(Acc) andalso Acc =/= []) andalso
                (al_car(al_car(Acc)) =:= 5) andalso
                al_truthy(xa_be_x64_peep_local_lbl_p(al_car(al_cdr(Ins)))) andalso
                al_truthy(xa_be_x64_peep_leading_lbl_p(R1, al_nth(2, al_car(Acc))))) of
                true -> Inv = [5, xa_be_x64_invert_cc(al_nth(1, al_car(Acc))), al_car(al_cdr(Ins))],
                Ecm1_1 = xa_be_x64_peep_record_edge_ex(al_car(al_cdr(Ins)), CopyM, SlotM, ConstM, BackM, EdgeCm),
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    BackM,
                    Ecm1_1,
                    al_cons(Inv, al_cdr(Acc))
                );
                false -> Ecm1_2 = xa_be_x64_peep_record_edge_ex(al_car(al_cdr(Ins)), CopyM, SlotM, ConstM, BackM, EdgeCm),
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    BackM,
                    Ecm1_2,
                    al_cons(Ins, Acc)
                )
            end
        end;
        8 -> Ecm1_3 = xa_be_x64_peep_record_edge_ex(al_car(al_cdr(Ins)), CopyM, SlotM, ConstM, BackM, EdgeCm),
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            nil,
            nil,
            nil,
            nil,
            nil,
            BackM,
            Ecm1_3,
            al_cons(Ins, Acc)
        );
        10 -> R_2 = al_car(al_cdr(Ins)),
        Imm_1 = al_nth(2, Ins),
        case ((not (LastFlags =:= nil orelse LastFlags =:= [])) andalso
            (al_car(LastFlags) =:= 'cmp-ri') andalso
            (al_nth(1, LastFlags) =:= R_2) andalso
            (al_nth(2, LastFlags) =:= Imm_1)) of
            true ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
            false ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    ['cmp-ri', R_2, Imm_1],
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
        end;
        13 -> R_3 = al_car(al_cdr(Ins)),
        Imm_2 = al_nth(2, Ins),
        case ((not (LastFlags =:= nil orelse LastFlags =:= [])) andalso
            (al_car(LastFlags) =:= 'test-ri') andalso
            (al_nth(1, LastFlags) =:= R_3) andalso
            (al_nth(2, LastFlags) =:= Imm_2)) of
            true ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
            false ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    ['test-ri', R_3, Imm_2],
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
        end;
        22 -> A = al_car(al_cdr(Ins)),
        B = al_nth(2, Ins),
        Bc = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_get(B, ConstM)
        end,
        case (is_number(Bc) andalso al_truthy(xa_be_x64_i32_fits(Bc))) of
            true -> xa_be_x64_peep_run_ex(
                al_cons([10, A, Bc], R1),
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
            false -> case ((not (LastFlags =:= nil orelse LastFlags =:= [])) andalso
                (al_car(LastFlags) =:= 'cmp-rr') andalso
                (al_nth(1, LastFlags) =:= A) andalso
                (al_nth(2, LastFlags) =:= B)) of
                true -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
                false -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    ['cmp-rr', A, B],
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
            end
        end;
        28 -> A_1 = al_car(al_cdr(Ins)),
        B_1 = al_nth(2, Ins),
        case ((not (LastFlags =:= nil orelse LastFlags =:= [])) andalso
            (A_1 =:= B_1) andalso
            (al_car(LastFlags) =:= logic) andalso
            (al_cdr(LastFlags) =:= A_1)) of
            true -> xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
            false -> case ((not (LastFlags =:= nil orelse LastFlags =:= [])) andalso
                (al_car(LastFlags) =:= 'test-rr') andalso
                (((al_nth(1, LastFlags) =:= A_1) andalso (al_nth(2, LastFlags) =:= B_1)) orelse
                    ((al_nth(1, LastFlags) =:= B_1) andalso (al_nth(2, LastFlags) =:= A_1)))) of
                true -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
                false -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    ['test-rr', A_1, B_1],
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
            end
        end;
        15 -> R_4 = al_car(al_cdr(Ins)),
        Lbl = al_nth(2, Ins),
        Fold = ((is_list(R1) andalso R1 =/= []) andalso
            (al_car(al_car(R1)) =:= 2) andalso
            (al_nth(1, al_car(R1)) =:= R_4) andalso
            (al_nth(2, al_car(R1)) =:= R_4) andalso
            (al_nth(3, al_car(R1)) =:= 0)),
        Cm1_1 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(R_4, CopyM, nil)
        end,
        Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(R_4, AndM, nil)
        end,
        Sm1_2 = xa_be_x64_peep_al_xfer_slot_reg(R_4, CopyM, SlotM),
        Km1_2 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(R_4, ConstM, nil)
        end,
        Lf1 = xa_be_x64_peep_flags_on_def(LastFlags, R_4),
        xa_be_x64_peep_run_ex(
            case al_truthy(Fold) of
                true -> al_cdr(R1);
                false -> R1
            end,
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1_1,
            Am1_1,
            Sm1_2,
            Km1_2,
            Lf1,
            BackM,
            EdgeCm,
            al_cons(case al_truthy(Fold) of
                true -> [16, R_4, Lbl];
                false -> Ins
            end, Acc)
        );
        14 -> xa_be_x64_peep_arm_14(
            Ins,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        148 -> Fls = case (is_list(R1) andalso R1 =/= []) of
            true -> xa_be_x64_peep_fold_leasib_load(Ins, al_car(R1));
            false -> nil
        end,
        D = case (Fls =:= nil orelse Fls =:= []) of
            true -> al_car(al_cdr(Ins));
            false -> al_nth(1, Fls)
        end,
        Cm1_2 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
        end,
        Am1_2 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
        end,
        Sm1_3 = case ((Fls =:= nil orelse Fls =:= []) andalso ((al_nth(2, Ins) =:= 5) orelse (al_nth(3, Ins) =:= 5))) of
            true -> nil;
            false -> xa_be_x64_peep_al_xfer_slot_reg(D, CopyM, SlotM)
        end,
        Km1_3 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
        end,
        Lf1_1 = xa_be_x64_peep_flags_on_def(LastFlags, D),
        xa_be_x64_peep_run_ex(
            case (Fls =:= nil orelse Fls =:= []) of
                true -> R1;
                false -> al_cdr(R1)
            end,
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1_2,
            Am1_2,
            Sm1_3,
            Km1_3,
            Lf1_1,
            BackM,
            EdgeCm,
            al_cons(case (Fls =:= nil orelse Fls =:= []) of
                true -> Ins;
                false -> Fls
            end, Acc)
        );
        145 -> xa_be_x64_peep_arm_145(
            Ins,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        _ -> xa_be_x64_peep_run_ex_tail_b(
            Ins,
            Op,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        )
    end.

%% Sign-extend an integer immediate `v` to sub-64-bit AIR width `wty` ("i8"/"i16"/"i32"), matching `movsx`
%% (normalizes negative `mod` remainders so negative fixnums and BigInts match 2's-complement bit truncation).
xa_be_x64_fold_trunc_imm(V, Wty) ->
    case (Wty =:= "i8") of
        true -> B = al_mod(V, 256),
        U = case (B < 0) of
            true -> (B + 256);
            false -> B
        end,
        case (U >= 128) of
            true -> (U - 256);
            false -> U
        end;
        false -> case (Wty =:= "i16") of
            true -> B_1 = al_mod(V, 65536),
            U_1 = case (B_1 < 0) of
                true -> (B_1 + 65536);
                false -> B_1
            end,
            case (U_1 >= 32768) of
                true -> (U_1 - 65536);
                false -> U_1
            end;
            false -> case (Wty =:= "i32") of
                true -> B_2 = al_mod(V, 4294967296),
                U_2 = case (B_2 < 0) of
                    true -> (B_2 + 4294967296);
                    false -> B_2
                end,
                case (U_2 >= 2147483648) of
                    true -> (U_2 - 4294967296);
                    false -> U_2
                end;
                false -> V
            end
        end
    end.

%% True when `op` is a narrow memory store whose width (8/16/32) is at most `w`, so it only reads the low bits.
% local
xa_be_x64_peep_narrow_store_p(Op, W) ->
    (((Op =:= 39) andalso (W >= 8)) orelse
        ((Op =:= 144) andalso (W >= 16)) orelse
        ((Op =:= 136) andalso (W >= 32))).

%% True when GPR `d` is neither a multi-value return register (rax/rcx/rdx/r8) nor callee-saved/frame/stack reg.
% local
xa_be_x64_peep_dead_at_ret_p(D) ->
    ((not (D =:= 0)) andalso
        (not (D =:= 1)) andalso
        (not (D =:= 2)) andalso
        (not (D =:= 8)) andalso
        (not (D =:= 3)) andalso
        (not (D =:= 4)) andalso
        (not (D =:= 5)) andalso
        (not (D =:= 12)) andalso
        (not (D =:= 13)) andalso
        (not (D =:= 14)) andalso
        (not (D =:= 15))).

%% True when GPR `d` is immediately dead (overwritten without being read, or function returns with d dead) in `xs`.
% local
% -spec xa_be_x64_peep_dead_after_p(any(), any(), integer()) -> any().
xa_be_x64_peep_dead_after_p(D, Xs, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 21) of
                true -> xa_be_x64_peep_dead_at_ret_p(D);
                false -> case (Op =:= 4) of
                    true -> case (al_car(al_cdr(Ins)) =:= D) of
                        true -> true;
                        false -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
                    end;
                    false -> case (((Op =:= 27) orelse (Op =:= 163)) andalso (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) of
                        true -> case (al_car(al_cdr(Ins)) =:= D) of
                            true -> true;
                            false -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
                        end;
                        false -> case ((Op =:= 1) orelse
                            (Op =:= 2) orelse
                            (Op =:= 14) orelse
                            (Op =:= 38) orelse
                            (Op =:= 135) orelse
                            (Op =:= 143) orelse
                            (Op =:= 245)) of
                            true -> case ((al_car(al_cdr(Ins)) =:= D) andalso (not (al_nth(2, Ins) =:= D))) of
                                true -> true;
                                false -> case (al_nth(2, Ins) =:= D) of
                                    true -> nil;
                                    false -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
                                end
                            end;
                            false -> case ((Op =:= 40) orelse
                                (Op =:= 42) orelse
                                (Op =:= 44) orelse
                                (Op =:= 148) orelse
                                (Op =:= 187) orelse
                                (Op =:= 246) orelse
                                (Op =:= 247)) of
                                true -> case ((al_car(al_cdr(Ins)) =:= D) andalso
                                    (not (al_nth(2, Ins) =:= D)) andalso
                                    (not (al_nth(3, Ins) =:= D))) of
                                    true -> true;
                                    false -> case ((al_nth(2, Ins) =:= D) orelse (al_nth(3, Ins) =:= D)) of
                                        true -> nil;
                                        false -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
                                    end
                                end;
                                false -> case ((Op =:= 10) orelse
                                    (Op =:= 11) orelse
                                    (Op =:= 12) orelse
                                    (Op =:= 13) orelse
                                    (Op =:= 31) orelse
                                    (Op =:= 32) orelse
                                    (Op =:= 33) orelse
                                    (Op =:= 34) orelse
                                    (Op =:= 35) orelse
                                    (Op =:= 36)) of
                                    true -> case ((al_car(al_cdr(Ins)) =:= D) orelse (not is_number(al_nth(2, Ins)))) of
                                        true -> nil;
                                        false -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
                                    end;
                                    false -> case ((Op =:= 39) orelse (Op =:= 136) orelse (Op =:= 144) orelse (Op =:= 3)) of
                                        true -> case ((al_car(al_cdr(Ins)) =:= D) orelse (al_nth(3, Ins) =:= D)) of
                                            true -> nil;
                                            false -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
                                        end;
                                        false -> case (Op =:= 150) of
                                            true -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)));
                                            false -> case (Op =:= 142) of
                                                true -> case (al_car(al_cdr(Ins)) =:= D) of
                                                    true -> nil;
                                                    false -> xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), al_wrap((Fuel - 1)))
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

%% Try to eliminate `(189 d s)` + `(1 r d)` (e.g. `tzcnt rsi, rcx; mov rcx, rsi`) by targeting `r` directly and
%% substituting straight-line uses of `d` -> `r` until `d` dies (ret/overwrite) before `r` is modified.
%% Returns the rewritten tail `(cons (list 189 r s) rest')` or nil.
% local
% -spec xa_be_x64_peep_tzcnt_coal(any(), any(), any(), any(), integer(), any()) -> any().
xa_be_x64_peep_tzcnt_coal(D, S, R, Rest, Fuel, Acc) ->
    case ((Rest =:= nil orelse Rest =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false -> Ins = al_car(Rest),
        Op = al_car(Ins),
        case ((Op =:= 21) andalso al_truthy(xa_be_x64_peep_dead_at_ret_p(D))) of
            true -> xa_rev_prepend(al_cons(Ins, Acc), al_cdr(Rest));
            false -> case ((Op =:= 0) orelse
                (Op =:= 5) orelse
                (Op =:= 6) orelse
                (Op =:= 7) orelse
                (Op =:= 8) orelse
                (Op =:= 9) orelse
                (Op =:= 59) orelse
                (Op =:= 60)) of
                true -> nil;
                false -> case ((Op =:= 4) andalso (not (al_car(al_cdr(Ins)) =:= R))) of
                    true -> case (al_car(al_cdr(Ins)) =:= D) of
                        true -> xa_rev_prepend(Acc, Rest);
                        false -> xa_be_x64_peep_tzcnt_coal(D, S, R, al_cdr(Rest), al_wrap((Fuel - 1)), al_cons(Ins, Acc))
                    end;
                    false -> case (((Op =:= 57) orelse (Op =:= 58) orelse (Op =:= 67)) andalso
                        (not (D =:= 1)) andalso
                        (not (R =:= 1)) andalso
                        (not (al_car(al_cdr(Ins)) =:= R)) andalso
                        (not (al_car(al_cdr(Ins)) =:= D))) of
                        true -> xa_be_x64_peep_tzcnt_coal(D, S, R, al_cdr(Rest), al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                        false -> case (((Op =:= 34) orelse (Op =:= 35) orelse (Op =:= 36) orelse (Op =:= 11) orelse (Op =:= 12)) andalso
                            (not (al_car(al_cdr(Ins)) =:= R)) andalso
                            (not (al_car(al_cdr(Ins)) =:= D))) of
                            true -> xa_be_x64_peep_tzcnt_coal(D, S, R, al_cdr(Rest), al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                            false -> case ((Op =:= 1) andalso (not (al_car(al_cdr(Ins)) =:= R)) andalso (not (al_car(al_cdr(Ins)) =:= D))) of
                                true -> S2 = case (al_nth(2, Ins) =:= D) of
                                    true -> R;
                                    false -> al_nth(2, Ins)
                                end,
                                xa_be_x64_peep_tzcnt_coal(
                                    D,
                                    S,
                                    R,
                                    al_cdr(Rest),
                                    al_wrap((Fuel - 1)),
                                    al_cons([1, al_car(al_cdr(Ins)), S2], Acc)
                                );
                                false -> case (((Op =:= 23) orelse (Op =:= 24) orelse (Op =:= 25) orelse (Op =:= 26) orelse (Op =:= 27)) andalso
                                    (not (al_car(al_cdr(Ins)) =:= R)) andalso
                                    (not (al_car(al_cdr(Ins)) =:= D))) of
                                    true -> S2_1 = case (al_nth(2, Ins) =:= D) of
                                        true -> R;
                                        false -> al_nth(2, Ins)
                                    end,
                                    xa_be_x64_peep_tzcnt_coal(
                                        D,
                                        S,
                                        R,
                                        al_cdr(Rest),
                                        al_wrap((Fuel - 1)),
                                        al_cons([Op, al_car(al_cdr(Ins)), S2_1], Acc)
                                    );
                                    false -> case (((Op =:= 188) orelse (Op =:= 45)) andalso
                                        (not (al_nth(1, Ins) =:= D)) andalso
                                        (not (al_nth(2, Ins) =:= D))) of
                                        true -> Sv = case (al_nth(3, Ins) =:= D) of
                                            true -> R;
                                            false -> al_nth(3, Ins)
                                        end,
                                        Nins = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Ins))))) of
                                            true -> [Op, al_nth(1, Ins), al_nth(2, Ins), Sv, al_nth(4, Ins)];
                                            false -> [Op, al_nth(1, Ins), al_nth(2, Ins), Sv]
                                        end,
                                        xa_be_x64_peep_tzcnt_coal(D, S, R, al_cdr(Rest), al_wrap((Fuel - 1)), al_cons(Nins, Acc));
                                        false -> case ((Op =:= 148) andalso
                                            (not (al_car(al_cdr(Ins)) =:= R)) andalso
                                            (not (al_car(al_cdr(Ins)) =:= D))) of
                                            true -> B = case (al_nth(2, Ins) =:= D) of
                                                true -> R;
                                                false -> al_nth(2, Ins)
                                            end,
                                            Ix = case (al_nth(3, Ins) =:= D) of
                                                true -> R;
                                                false -> al_nth(3, Ins)
                                            end,
                                            case (Ix =:= 4) of
                                                true -> nil;
                                                false ->
                                                    xa_be_x64_peep_tzcnt_coal(
                                                        D,
                                                        S,
                                                        R,
                                                        al_cdr(Rest),
                                                        al_wrap((Fuel - 1)),
                                                        al_cons([148, al_car(al_cdr(Ins)), B, Ix, al_nth(4, Ins), al_nth(5, Ins)], Acc)
                                                    )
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

%% `(145 w d s)` arm: drop redundant movsx before narrow stores (or 8-bit `and 255`) by forwarding `s` directly.
xa_be_x64_peep_arm_145(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    W = al_car(al_cdr(Ins)),
    D = al_nth(2, Ins),
    S = al_nth(3, Ins),
    Sk = xa_be_x64_peep_145_skip(W, D, S, R1, Acc, RefM),
    case (not (Sk =:= nil orelse Sk =:= [])) of
        true -> xa_be_x64_peep_run_ex(
            case (Sk =:= drop2) of
                true -> al_cdr(R1);
                false -> R1
            end,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        false -> case ((is_list(R1) andalso R1 =/= []) andalso
            (not (S =:= 4)) andalso
            (not (S =:= 5)) andalso
            al_truthy(xa_be_x64_peep_narrow_store_p(al_car(al_car(R1)), W)) andalso
            (al_nth(3, al_car(R1)) =:= D) andalso
            (not (al_nth(1, al_car(R1)) =:= D))) of
            true -> StIns = al_car(R1),
            Nst = [al_car(StIns), al_nth(1, StIns), al_nth(2, StIns), S],
            case al_truthy(xa_be_x64_peep_dead_after_p(D, al_cdr(R1), 4)) of
                true ->
                    xa_be_x64_peep_run_ex(
                        al_cons(Nst, al_cdr(R1)),
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        ConstM,
                        LastFlags,
                        BackM,
                        EdgeCm,
                        Acc
                    );
                false ->
                    Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
                    end,
                    Am1 = case (AndM =:= nil orelse AndM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
                    end,
                    Sm1 = xa_be_x64_peep_al_xfer_slot_reg(D, CopyM, SlotM),
                    Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
                    end,
                    Lf1 = xa_be_x64_peep_flags_on_def(LastFlags, D),
                    xa_be_x64_peep_run_ex(
                        al_cons(Nst, al_cdr(R1)),
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        Cm1,
                        Am1,
                        Sm1,
                        Km1,
                        Lf1,
                        BackM,
                        EdgeCm,
                        al_cons(Ins, Acc)
                    )
            end;
            false -> Cm1_1 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
            end,
            Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
            end,
            Sm1_1 = xa_be_x64_peep_al_xfer_slot_reg(D, CopyM, SlotM),
            Km1_1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
            end,
            Lf1_1 = xa_be_x64_peep_flags_on_def(LastFlags, D),
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                Cm1_1,
                Am1_1,
                Sm1_1,
                Km1_1,
                Lf1_1,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            )
        end
    end.

%% `(189 d s)` arm: coalesce `(189 d s)` + `(1 r d)` into `(189 r s)` when `d` dies before `r` changes.
xa_be_x64_peep_arm_189(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    D = al_car(al_cdr(Ins)),
    S = al_nth(2, Ins),
    Coal = case ((is_list(R1) andalso R1 =/= []) andalso
        (al_car(al_car(R1)) =:= 1) andalso
        (al_nth(2, al_car(R1)) =:= D) andalso
        al_truthy(begin
            R = al_car(al_cdr(al_car(R1))),
            ((not (R =:= D)) andalso (not (R =:= 4)) andalso (not (R =:= 5)))
        end)) of
        true -> xa_be_x64_peep_tzcnt_coal(D, S, al_car(al_cdr(al_car(R1))), al_cdr(R1), 12, nil);
        false -> nil
    end,
    case (not (Coal =:= nil orelse Coal =:= [])) of
        true ->
            R_1 = al_car(al_cdr(al_car(R1))),
            Acc0 = case ((is_list(Acc) andalso Acc =/= []) andalso
                (al_car(al_car(Acc)) =:= 163) andalso
                (al_car(al_cdr(al_car(Acc))) =:= D) andalso
                (al_nth(2, al_car(Acc)) =:= D)) of
                true -> al_cdr(Acc);
                false -> Acc
            end,
            Acc1 = case (R_1 =:= S) of
                true -> Acc0;
                false -> al_cons([163, R_1, R_1], Acc0)
            end,
            Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(R_1, xa_be_x64_peep_al_del_copy(D, CopyM, nil), nil)
            end,
            Am1 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_and(R_1, xa_be_x64_peep_al_del_and(D, AndM, nil), nil)
            end,
            Sm1 = case (SlotM =:= nil orelse SlotM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_slot_reg(R_1, xa_be_x64_peep_al_del_slot_reg(D, SlotM, nil), nil)
            end,
            Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(R_1, xa_be_x64_peep_al_del_const(D, ConstM, nil), nil)
            end,
            xa_be_x64_peep_run_ex(
                Coal,
                RefM,
                SafeSlotMin,
                HasJtblP,
                Cm1,
                Am1,
                Sm1,
                Km1,
                nil,
                BackM,
                EdgeCm,
                al_cons([189, R_1, S], Acc1)
            );
        false ->
            Cm1_1 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
            end,
            Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
            end,
            Sm1_1 = case (SlotM =:= nil orelse SlotM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_slot_reg(D, SlotM, nil)
            end,
            Km1_1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
            end,
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                Cm1_1,
                Am1_1,
                Sm1_1,
                Km1_1,
                nil,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            )
    end.

%% Fold `(34 d k)` (`shl d, k`, k in 1..3) + optional `(11 d imm)` / `(14 t d imm)` + optional independent
%% stack reload `(2 tmp 5 off)` + `(148 dst b idx 0 disp2)` into one scaled `lea-sib` `(148 dst b d k disp)`
%% when `d` (and `t`) and flags are dead after the `lea-sib`. Returns `(cons emitted-list rest)` or nil.
% local
xa_be_x64_peep_fold_shl_leasib(Ins, R1, RefM) ->
    D = al_car(al_cdr(Ins)),
    K = al_nth(2, Ins),
    case ((R1 =:= nil orelse R1 =:= []) orelse
        (not is_number(K)) orelse
        (K < 1) orelse
        (K > 3) orelse
        (D =:= 4) orelse
        (D =:= 5)) of
        true -> nil;
        false ->
            Ins1 = al_car(R1),
            Op1 = al_car(Ins1),
            case ((Op1 =:= 148) andalso (al_nth(4, Ins1) =:= 0)) of
                true -> Dst = al_nth(1, Ins1),
                B = al_nth(2, Ins1),
                I = al_nth(3, Ins1),
                Disp = al_nth(5, Ins1),
                Other = case ((I =:= D) andalso (not (B =:= D))) of
                    true -> B;
                    false -> case ((B =:= D) andalso (not (I =:= D))) of
                        true -> I;
                        false -> -1
                    end
                end,
                R2 = al_cdr(R1),
                case ((Other >= 0) andalso
                    (not ((Other =:= 5) andalso (Disp < 0))) andalso
                    ((Dst =:= D) orelse al_truthy(xa_be_x64_peep_dead_after_p(D, R2, 8))) andalso
                    al_truthy(xa_be_x64_peep_flags_dead_next_p(R2, al_cdr(RefM), 16))) of
                    true -> al_cons([[148, Dst, Other, D, K, Disp]], R2);
                    false -> nil
                end;
                false -> case (al_pairp(al_cdr(R1)) andalso
                    (((Op1 =:= 11) andalso (al_car(al_cdr(Ins1)) =:= D)) orelse
                        ((Op1 =:= 14) andalso
                            (al_nth(2, Ins1) =:= D) andalso
                            (not (al_car(al_cdr(Ins1)) =:= 4)) andalso
                            (not (al_car(al_cdr(Ins1)) =:= 5))))) of
                    true -> Treg = al_car(al_cdr(Ins1)),
                    Imm = case (Op1 =:= 11) of
                        true -> al_nth(2, Ins1);
                        false -> al_nth(3, Ins1)
                    end,
                    M1 = al_car(al_cdr(R1)),
                    SkipLd = ((al_car(M1) =:= 2) andalso
                        (al_nth(2, M1) =:= 5) andalso
                        (not (al_car(al_cdr(M1)) =:= D)) andalso
                        (not (al_car(al_cdr(M1)) =:= Treg)) andalso
                        al_pairp(al_cdr(al_cdr(R1))) andalso
                        (al_car(al_car(al_cdr(al_cdr(R1)))) =:= 148)),
                    Ins2 = case al_truthy(SkipLd) of
                        true -> al_car(al_cdr(al_cdr(R1)));
                        false -> M1
                    end,
                    R3 = case al_truthy(SkipLd) of
                        true -> al_cdr(al_cdr(al_cdr(R1)));
                        false -> al_cdr(al_cdr(R1))
                    end,
                    case (not ((al_car(Ins2) =:= 148) andalso (al_nth(4, Ins2) =:= 0))) of
                        true -> nil;
                        false ->
                            Dst_1 = al_nth(1, Ins2),
                            B_1 = al_nth(2, Ins2),
                            I_1 = al_nth(3, Ins2),
                            Sum = (Imm + al_nth(5, Ins2)),
                            Other_1 = case ((I_1 =:= Treg) andalso (not (B_1 =:= Treg)) andalso (not (B_1 =:= D))) of
                                true -> B_1;
                                false -> case ((B_1 =:= Treg) andalso (not (I_1 =:= Treg)) andalso (not (I_1 =:= D))) of
                                    true -> I_1;
                                    false -> -1
                                end
                            end,
                            case ((Other_1 >= 0) andalso
                                al_truthy(xa_be_x64_i32_fits(Sum)) andalso
                                (not ((Other_1 =:= 5) andalso (Sum < 0))) andalso
                                ((not al_truthy(SkipLd)) orelse
                                    ((not (al_car(al_cdr(M1)) =:= Other_1)) andalso (not (al_car(al_cdr(M1)) =:= Dst_1)))) andalso
                                ((Dst_1 =:= D) orelse al_truthy(xa_be_x64_peep_dead_after_p(D, R3, 8))) andalso
                                ((Treg =:= D) orelse
                                    (Dst_1 =:= Treg) orelse
                                    al_truthy(xa_be_x64_peep_dead_after_p(Treg, R3, 8))) andalso
                                al_truthy(xa_be_x64_peep_flags_dead_next_p(R3, al_cdr(RefM), 16))) of
                                true ->
                                    al_cons(case al_truthy(SkipLd) of
    true -> [M1, [148, Dst_1, Other_1, D, K, Sum]];
    false -> [[148, Dst_1, Other_1, D, K, Sum]]
end, R3);
                                false -> nil
                            end
                    end;
                    false -> nil
                end
            end
    end.

%% True when `(31 d 65535)` immediately after `(143 d base disp)` is dead because `d` only feeds a 16-bit/8-bit
%% store `(144/39 sb sd d)` (with `sb != d`) across up to 2 pure address instructions, then `d` and flags are dead.
% local
% -spec xa_be_x64_peep_u16_store_dead_mask_p(any(), any(), any(), integer()) -> any().
xa_be_x64_peep_u16_store_dead_mask_p(D, Xs, RefM, Fuel) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 144) orelse (Op =:= 39)) andalso
                (al_nth(3, Ins) =:= D) andalso
                (not (al_nth(1, Ins) =:= D))) of
                true -> case al_truthy(xa_be_x64_peep_dead_after_p(D, al_cdr(Xs), 10)) of
                    true ->
                        xa_be_x64_peep_flags_dead_next_p(al_cdr(Xs), al_cdr(RefM), 32);
                    false -> nil
                end;
                false -> case (((Op =:= 14) orelse (Op =:= 148)) andalso
                    (not (al_nth(1, Ins) =:= D)) andalso
                    (not (al_nth(2, Ins) =:= D)) andalso
                    ((Op =:= 14) orelse (not (al_nth(3, Ins) =:= D)))) of
                    true -> xa_be_x64_peep_u16_store_dead_mask_p(D, al_cdr(Xs), RefM, al_wrap((Fuel - 1)));
                    false -> nil
                end
            end
    end.

%% `(143 d base disp)` arm: drop dead `(31 d 65535)` mask when `d` only feeds a 16-bit/8-bit store.
% local
xa_be_x64_peep_arm_143(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    D = al_car(al_cdr(Ins)),
    DropMask = case (not (D =:= 4)) of
        true ->
            case (not (D =:= 5)) of
                true ->
                    case (is_list(R1) andalso R1 =/= []) of
                        true ->
                            case (al_car(al_car(R1)) =:= 31) of
                                true ->
                                    case (al_car(al_cdr(al_car(R1))) =:= D) of
                                        true ->
                                            case (al_nth(2, al_car(R1)) =:= 65535) of
                                                true ->
                                                    xa_be_x64_peep_u16_store_dead_mask_p(D, al_cdr(R1), RefM, 3);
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
    Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
        true -> nil;
        false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
    end,
    Am1 = case (AndM =:= nil orelse AndM =:= []) of
        true -> nil;
        false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
    end,
    Sm1 = case (SlotM =:= nil orelse SlotM =:= []) of
        true -> nil;
        false -> xa_be_x64_peep_al_del_slot_reg(D, SlotM, nil)
    end,
    Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
        true -> nil;
        false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
    end,
    Lf1 = xa_be_x64_peep_flags_on_def(LastFlags, D),
    xa_be_x64_peep_run_ex(
        case al_truthy(DropMask) of
            true -> al_cdr(R1);
            false -> R1
        end,
        RefM,
        SafeSlotMin,
        HasJtblP,
        Cm1,
        Am1,
        Sm1,
        Km1,
        Lf1,
        BackM,
        EdgeCm,
        al_cons(Ins, Acc)
    ).

%% `(34 d k)` arm: fold shift + optional add/lea + optional stack reload + scale-0 `lea-sib` into one scaled `lea-sib`.
% local
xa_be_x64_peep_arm_34(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    Fl = xa_be_x64_peep_fold_shl_leasib(Ins, R1, RefM),
    case (not (Fl =:= nil orelse Fl =:= [])) of
        true ->
            xa_be_x64_peep_run_ex(
                xa_append_fast(al_car(Fl), al_cdr(Fl)),
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
        false ->
            D = al_car(al_cdr(Ins)),
            Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
            end,
            Am1 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
            end,
            Sm1 = case (SlotM =:= nil orelse SlotM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_slot_reg(D, SlotM, nil)
            end,
            Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
            end,
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                Cm1,
                Am1,
                Sm1,
                Km1,
                nil,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            )
    end.

%% Continuation of `xa-be-x64-peep-run-ex-tail`: remaining opcode arms.
xa_be_x64_peep_run_ex_tail_b(Ins, Op, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    case Op of
        76 -> D = al_nth(2, Ins),
        Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
        end,
        Am1 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
        end,
        Sm1 = case (SlotM =:= nil orelse SlotM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_slot_reg(D, SlotM, nil)
        end,
        Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
        end,
        Lf1 = xa_be_x64_peep_flags_on_def(LastFlags, D),
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1,
            Am1,
            Sm1,
            Km1,
            Lf1,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc)
        );
        140 -> D_1 = al_nth(2, Ins),
        Cm1_1 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(D_1, CopyM, nil)
        end,
        Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(D_1, AndM, nil)
        end,
        Sm1_1 = case (SlotM =:= nil orelse SlotM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_slot_reg(D_1, SlotM, nil)
        end,
        Km1_1 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(D_1, ConstM, nil)
        end,
        Lf0 = xa_be_x64_peep_flags_on_def(LastFlags, D_1),
        case ((is_list(R1) andalso R1 =/= []) andalso
            (al_car(al_car(R1)) =:= 141) andalso
            (al_nth(1, al_car(R1)) =:= D_1) andalso
            (not (D_1 =:= 4)) andalso
            (not (D_1 =:= 5))) of
            true ->
                xa_be_x64_peep_run_ex(
                    al_cdr(R1),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    Cm1_1,
                    Am1_1,
                    Sm1_1,
                    Km1_1,
                    [setcc, Lf0, D_1, al_car(al_cdr(Ins))],
                    BackM,
                    EdgeCm,
                    [al_car(R1) | al_cons(Ins, Acc)]
                );
            false ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    Cm1_1,
                    Am1_1,
                    Sm1_1,
                    Km1_1,
                    Lf0,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
        end;
        150 -> Off = al_car(al_cdr(Ins)),
        Imm = al_nth(2, Ins),
        case ((Off =:= 224) andalso (Imm =:= 0)) of
            true -> case (not al_null(xa_be_x64_peep_al_get(-1, ConstM))) of
                true ->
                    xa_be_x64_peep_run_ex(
                        R1,
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        ConstM,
                        LastFlags,
                        BackM,
                        EdgeCm,
                        Acc
                    );
                false ->
                    xa_be_x64_peep_run_ex(
                        R1,
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        al_cons(al_cons(-1, true), ConstM),
                        LastFlags,
                        BackM,
                        EdgeCm,
                        al_cons(Ins, Acc)
                    )
            end;
            false -> case ((Off >= 217) andalso (Off =< 231)) of
                true -> Km1_2 = case (ConstM =:= nil orelse ConstM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_const(-1, ConstM, nil)
                end,
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    Km1_2,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                );
                false -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
            end
        end;
        71 -> Off_1 = al_car(al_cdr(Ins)),
        R = al_nth(2, Ins),
        case ((Off_1 =:= 224) andalso
            (not (ConstM =:= nil orelse ConstM =:= [])) andalso
            (xa_be_x64_peep_al_get(R, ConstM) =:= 0)) of
            true -> Km1_3 = case (not al_null(xa_be_x64_peep_al_get(-1, ConstM))) of
                true -> ConstM;
                false -> al_cons(al_cons(-1, true), ConstM)
            end,
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                Km1_3,
                LastFlags,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            );
            false -> case ((Off_1 >= 217) andalso (Off_1 =< 231)) of
                true -> Km1_4 = case (ConstM =:= nil orelse ConstM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_const(-1, ConstM, nil)
                end,
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    Km1_4,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                );
                false -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
            end
        end;
        17 -> Cm1_2 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(11, CopyM, nil)
        end,
        Am1_2 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(11, AndM, nil)
        end,
        Sm1_2 = case (SlotM =:= nil orelse SlotM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_slot_reg(11, SlotM, nil)
        end,
        Km1_5 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(11, ConstM, nil)
        end,
        Lf1_1 = xa_be_x64_peep_flags_on_def(LastFlags, 11),
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1_2,
            Am1_2,
            Sm1_2,
            Km1_5,
            Lf1_1,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc)
        );
        AlCase_1 when AlCase_1 =:= 79; AlCase_1 =:= 94; AlCase_1 =:= 95; AlCase_1 =:= 97; AlCase_1 =:= 114; AlCase_1 =:= 168; AlCase_1 =:= 196; AlCase_1 =:= 197; AlCase_1 =:= 210 -> xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc)
        );
        AlCase_2 when AlCase_2 =:= 41; AlCase_2 =:= 43; AlCase_2 =:= 45; AlCase_2 =:= 188; AlCase_2 =:= 211; AlCase_2 =:= 248 -> Km1_6 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(-1, ConstM, nil)
        end,
        case ((al_car(al_cdr(Ins)) =:= 5) orelse (al_nth(2, Ins) =:= 5)) of
            true ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    nil,
                    Km1_6,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                );
            false ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    Km1_6,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
        end;
        142 -> Base = al_car(al_cdr(Ins)),
        Off_2 = al_nth(2, Ins),
        case (not (Base =:= 5)) of
            true -> Km1_7 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(-1, ConstM, nil)
            end,
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                Km1_7,
                LastFlags,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            );
            false -> case ((Off_2 < 0) andalso (Off_2 >= SafeSlotMin)) of
                true -> Sm1_3 = case (SlotM =:= nil orelse SlotM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_slot_overlap(Off_2, 8, SlotM, nil)
                end,
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    Sm1_3,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                );
                false -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    nil,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
            end
        end;
        AlCase_3 when AlCase_3 =:= 39; AlCase_3 =:= 136; AlCase_3 =:= 144; AlCase_3 =:= 96; AlCase_3 =:= 98; AlCase_3 =:= 115 -> case (not (al_car(al_cdr(Ins)) =:= 5)) of
            true ->
                Km1_8 = case (ConstM =:= nil orelse ConstM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_const(-1, ConstM, nil)
                end,
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    Km1_8,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                );
            false ->
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    nil,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
        end;
        AlCase_4 when AlCase_4 =:= 25; AlCase_4 =:= 26; AlCase_4 =:= 27; AlCase_4 =:= 31; AlCase_4 =:= 32; AlCase_4 =:= 33 -> D_2 = al_car(al_cdr(Ins)),
        Cm1_3 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(D_2, CopyM, nil)
        end,
        Am1_3 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(D_2, AndM, nil)
        end,
        Sm1_4 = case (SlotM =:= nil orelse SlotM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_slot_reg(D_2, SlotM, nil)
        end,
        Zself = ((Op =:= 27) andalso (D_2 =:= al_nth(2, Ins))),
        Km0 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(D_2, ConstM, nil)
        end,
        Km1_9 = case (al_truthy(Zself) andalso (not (D_2 =:= 4)) andalso (not (D_2 =:= 5))) of
            true -> al_cons(al_cons(D_2, 0), Km0);
            false -> Km0
        end,
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1_3,
            Am1_3,
            Sm1_4,
            Km1_9,
            case al_truthy(xa_peep_nop_p(Ins)) of
                true -> nil;
                false -> al_cons(logic, D_2)
            end,
            BackM,
            EdgeCm,
            al_cons(case al_truthy(Zself) of
                true -> [163, D_2, D_2];
                false -> Ins
            end, Acc)
        );
        AlCase_5 when AlCase_5 =:= 11; AlCase_5 =:= 12 -> xa_be_x64_peep_arm_11_12(
            Ins,
            Op,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        143 -> xa_be_x64_peep_arm_143(
            Ins,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        AlCase_6 when AlCase_6 =:= 16; AlCase_6 =:= 38; AlCase_6 =:= 40; AlCase_6 =:= 42; AlCase_6 =:= 44; AlCase_6 =:= 187; AlCase_6 =:= 245; AlCase_6 =:= 246; AlCase_6 =:= 247; AlCase_6 =:= 56; AlCase_6 =:= 70; AlCase_6 =:= 80; AlCase_6 =:= 84; AlCase_6 =:= 93; AlCase_6 =:= 120; AlCase_6 =:= 132; AlCase_6 =:= 135; AlCase_6 =:= 141 -> D_3 = al_car(al_cdr(Ins)),
        Cm1_4 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(D_3, CopyM, nil)
        end,
        Am1_4 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(D_3, AndM, nil)
        end,
        Sm1_5 = case (SlotM =:= nil orelse SlotM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_slot_reg(D_3, SlotM, nil)
        end,
        Km1_10 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(D_3, ConstM, nil)
        end,
        Lf1_2 = xa_be_x64_peep_flags_on_def(LastFlags, D_3),
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1_4,
            Am1_4,
            Sm1_5,
            Km1_10,
            Lf1_2,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc)
        );
        77 -> D_4 = al_car(al_cdr(Ins)),
        S = al_nth(2, Ins),
        Imm_1 = al_nth(3, Ins),
        Sc = case ((not (D_4 =:= 4)) andalso
            (not (D_4 =:= 5)) andalso
            (not (S =:= 4)) andalso
            (not (S =:= 5)) andalso
            (not ((S band 7) =:= 4)) andalso
            al_truthy(xa_be_x64_peep_flags_dead_next_p(R1, al_cdr(RefM), 8))) of
            true -> xa_be_x64_mul_lea_sc(Imm_1);
            false -> 0
        end,
        case (Sc > 0) of
            true ->
                xa_be_x64_peep_run_ex(
                    al_cons([148, D_4, S, S, Sc, 0], R1),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
            false ->
                Cm1_5 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(D_4, CopyM, nil)
                end,
                Am1_5 = case (AndM =:= nil orelse AndM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_and(D_4, AndM, nil)
                end,
                Sm1_6 = xa_be_x64_peep_al_xfer_slot_reg(D_4, CopyM, SlotM),
                Km1_11 = case (ConstM =:= nil orelse ConstM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_const(D_4, ConstM, nil)
                end,
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    Cm1_5,
                    Am1_5,
                    Sm1_6,
                    Km1_11,
                    nil,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
        end;
        189 -> xa_be_x64_peep_arm_189(
            Ins,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        34 -> xa_be_x64_peep_arm_34(
            Ins,
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        AlCase_7 when AlCase_7 =:= 23; AlCase_7 =:= 24; AlCase_7 =:= 29; AlCase_7 =:= 30; AlCase_7 =:= 35; AlCase_7 =:= 36; AlCase_7 =:= 37; AlCase_7 =:= 57; AlCase_7 =:= 58; AlCase_7 =:= 61; AlCase_7 =:= 62; AlCase_7 =:= 67; AlCase_7 =:= 69; AlCase_7 =:= 78; AlCase_7 =:= 137; AlCase_7 =:= 183; AlCase_7 =:= 138; AlCase_7 =:= 207; AlCase_7 =:= 139; AlCase_7 =:= 163 -> D_5 = al_car(al_cdr(Ins)),
        Cm1_6 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(D_5, CopyM, nil)
        end,
        Am1_6 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(D_5, AndM, nil)
        end,
        Sm1_7 = xa_be_x64_peep_al_xfer_slot_reg(D_5, CopyM, SlotM),
        Km0_1 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(D_5, ConstM, nil)
        end,
        Km1_12 = case ((Op =:= 163) andalso
            (D_5 =:= al_nth(2, Ins)) andalso
            (not (D_5 =:= 4)) andalso
            (not (D_5 =:= 5))) of
            true -> al_cons(al_cons(D_5, 0), Km0_1);
            false -> Km0_1
        end,
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1_6,
            Am1_6,
            Sm1_7,
            Km1_12,
            nil,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc)
        );
        9 -> Tgt = al_car(al_cdr(Ins)),
        SvHit = case xa_be_x64_peep_rt_sv_p(Tgt) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case (is_tuple(BackM) andalso element(1, BackM) =:= al_vec) of
                    true ->
                        case (al_len(BackM) > 3) of
                            true ->
                                begin
                                    Svm = al_at(BackM, 3),
                                    ((not (Svm =:= nil orelse Svm =:= [])) andalso maps:is_key(Tgt, Svm))
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
        end,
        Km1_13 = case al_truthy(SvHit) of
            true -> [[-1 | true]];
            false -> nil
        end,
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            nil,
            nil,
            nil,
            Km1_13,
            nil,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc)
        );
        _ -> xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            nil,
            nil,
            nil,
            nil,
            nil,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc)
        )
    end.

%% `(0 lbl)` arm: drop unreferenced local labels and refresh alias/const/slot state at join points from edge records.
xa_be_x64_peep_arm_0(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    Lbl = al_car(al_cdr(Ins)),
    FallP = case (is_list(Acc) andalso Acc =/= []) of
        true ->
            begin
                Pop = al_car(al_car(Acc)),
                (not ((Pop =:= 7) orelse (Pop =:= 8) orelse (Pop =:= 21) orelse (Pop =:= 60)))
            end;
        false -> nil
    end,
    Acc1 = xa_be_x64_peep_trim_acc_lbl(Acc, Lbl),
    Bm = xa_be_x64_peep_cfg_bm(BackM),
    case ((not al_truthy(HasJtblP)) andalso
        al_truthy(xa_be_x64_peep_local_lbl_p(Lbl)) andalso
        (not maps:is_key(Lbl, al_car(RefM)))) of
        true -> xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            al_cons(Ins, Acc1)
        );
        false -> case ((not (Bm =:= nil orelse Bm =:= [])) andalso
            (not maps:is_key(Lbl, Bm)) andalso
            al_truthy(xa_be_x64_peep_local_lbl_p(Lbl)) andalso
            maps:is_key(Lbl, EdgeCm)) of
            true -> Ec = maps:get(Lbl, EdgeCm, nil),
            EcCm = al_nth(0, Ec),
            EcSm = al_nth(1, Ec),
            EcKm = al_nth(2, Ec),
            CmIn = case al_truthy(FallP) of
                true -> xa_be_x64_peep_al_isect(CopyM, EcCm, nil);
                false -> EcCm
            end,
            SmIn = case al_truthy(FallP) of
                true -> xa_be_x64_peep_al_isect(SlotM, EcSm, nil);
                false -> EcSm
            end,
            KmIn = case al_truthy(FallP) of
                true -> xa_be_x64_peep_al_isect(ConstM, EcKm, nil);
                false -> EcKm
            end,
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                CmIn,
                nil,
                SmIn,
                KmIn,
                nil,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc1)
            );
            false -> case ((is_tuple(BackM) andalso element(1, BackM) =:= al_vec) andalso
                al_truthy(xa_be_x64_peep_local_lbl_p(Lbl)) andalso
                (not maps:is_key(Lbl, al_at(BackM, 2)))) of
                true -> Fact = maps:get(Lbl, al_at(BackM, 1), nil),
                Ps = case ((is_list(Fact) andalso Fact =/= []) andalso (al_car(Fact) =:= slot)) of
                    true -> al_cdr(Fact);
                    false -> nil
                end,
                SmIn_1 = case ((is_list(Ps) andalso Ps =/= []) andalso
                    (al_car(Ps) >= SafeSlotMin) andalso
                    ((not al_truthy(FallP)) orelse
                        al_truthy(begin
                            H = xa_be_x64_peep_al_get(al_car(Ps), SlotM),
                            ((not (H =:= nil orelse H =:= [])) andalso (H =:= al_cdr(Ps)))
                        end))) of
                    true -> [Ps];
                    false -> nil
                end,
                Pc = case ((is_list(Fact) andalso Fact =/= []) andalso (al_car(Fact) =:= copy)) of
                    true -> al_cdr(Fact);
                    false -> nil
                end,
                CmIn_1 = case ((is_list(Pc) andalso Pc =/= []) andalso
                    ((not al_truthy(FallP)) orelse
                        al_truthy(begin
                            H1 = xa_be_x64_peep_al_get(al_car(Pc), CopyM),
                            H2 = xa_be_x64_peep_al_get(al_cdr(Pc), CopyM),
                            (((not (H1 =:= nil orelse H1 =:= [])) andalso (H1 =:= al_cdr(Pc))) orelse
                                ((not (H2 =:= nil orelse H2 =:= [])) andalso (H2 =:= al_car(Pc))))
                        end))) of
                    true -> [Pc];
                    false -> nil
                end,
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CmIn_1,
                    nil,
                    SmIn_1,
                    nil,
                    nil,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc1)
                );
                false -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    nil,
                    nil,
                    nil,
                    nil,
                    nil,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc1)
                )
            end
        end
    end.

%% `(1 d s)` mov-rr arm: see earlier commit for full behavior comment.
xa_be_x64_peep_arm_1(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    D = al_car(al_cdr(Ins)),
    S = al_nth(2, Ins),
    Sc = case (ConstM =:= nil orelse ConstM =:= []) of
        true -> nil;
        false -> xa_be_x64_peep_al_get(S, ConstM)
    end,
    Fcl = case ((is_list(R1) andalso R1 =/= []) andalso
        (not (D =:= 4)) andalso
        (not (D =:= 5)) andalso
        (not (D =:= S))) of
        true -> xa_be_x64_peep_fold_lea_load([14, D, S, 0], al_car(R1));
        false -> nil
    end,
    Cs = case (Fcl =:= nil orelse Fcl =:= []) of
        true -> xa_be_x64_peep_try_comm_swap(D, S, R1, RefM);
        false -> nil
    end,
    case (D =:= S) of
        true -> xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        false -> case (not (Fcl =:= nil orelse Fcl =:= [])) of
            true -> xa_be_x64_peep_run_ex(
                al_cons(Fcl, al_cdr(R1)),
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
            false -> case (not (Cs =:= nil orelse Cs =:= [])) of
                true -> xa_be_x64_peep_run_ex(
                    al_cons(Cs, al_cdr(al_cdr(R1))),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
                false -> case ((not (D =:= 4)) andalso
                    (not (D =:= 5)) andalso
                    (not (D =:= 11)) andalso
                    (not (S =:= 4)) andalso
                    (not (S =:= 5)) andalso
                    (not (S =:= 11)) andalso
                    (not (D =:= S)) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(al_car(R1)) =:= 2) andalso
                    (al_car(al_cdr(al_car(R1))) =:= 11) andalso
                    (al_nth(2, al_car(R1)) =:= 5) andalso
                    al_pairp(al_cdr(R1)) andalso
                    al_truthy(begin
                        I2 = al_car(al_cdr(R1)),
                        case ((al_car(I2) =:= 23) orelse
                            (al_car(I2) =:= 25) orelse
                            (al_car(I2) =:= 26) orelse
                            (al_car(I2) =:= 27) orelse
                            (al_car(I2) =:= 37)) of
                            true ->
                                case (al_car(al_cdr(I2)) =:= D) of
                                    true ->
                                        case (al_nth(2, I2) =:= 11) of
                                            true ->
                                                xa_be_x64_peep_dead_after_p(11, al_cdr(al_cdr(R1)), 10);
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end)) of
                    true -> Ld = al_car(R1),
                    Alu = al_car(al_cdr(R1)),
                    R3 = al_cdr(al_cdr(R1)),
                    xa_be_x64_peep_run_ex(
                        [[2, D, 5, al_nth(3, Ld)] | al_cons([al_car(Alu), D, S], R3)],
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        ConstM,
                        LastFlags,
                        BackM,
                        EdgeCm,
                        Acc
                    );
                    false -> case ((S =:= 11) andalso
                        (not (D =:= 4)) andalso
                        (not (D =:= 5)) andalso
                        (not (D =:= 11)) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        (al_car(al_car(R1)) =:= 33) andalso
                        (al_nth(1, al_car(R1)) =:= D) andalso
                        al_pairp(al_cdr(R1)) andalso
                        (al_car(al_car(al_cdr(R1))) =:= 190) andalso
                        al_truthy(begin
                            Rmw = al_car(al_cdr(R1)),
                            case (al_nth(3, Rmw) =:= D) of
                                true ->
                                    case (not (al_nth(1, Rmw) =:= D)) of
                                        true ->
                                            case (not (al_nth(2, Rmw) =:= D)) of
                                                true ->
                                                    case (not (al_nth(1, Rmw) =:= 11)) of
                                                        true ->
                                                            case (not (al_nth(2, Rmw) =:= 11)) of
                                                                true ->
                                                                    case al_truthy(xa_be_x64_peep_dead_after_p(D, al_cdr(al_cdr(R1)), 6)) of
                                                                        true ->
                                                                            xa_be_x64_peep_dead_after_p(11, al_cdr(al_cdr(R1)), 6);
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
                            end
                        end)) of
                        true -> XorI = al_car(R1),
                        Rmw_1 = al_car(al_cdr(R1)),
                        Nxor = [33, 11, al_nth(2, XorI)],
                        Nrmw = [190, al_nth(1, Rmw_1), al_nth(2, Rmw_1), 11, al_nth(4, Rmw_1), al_nth(5, Rmw_1)],
                        xa_be_x64_peep_run_ex(
                            [Nxor | al_cons(Nrmw, al_cdr(al_cdr(R1)))],
                            RefM,
                            SafeSlotMin,
                            HasJtblP,
                            CopyM,
                            AndM,
                            SlotM,
                            ConstM,
                            LastFlags,
                            BackM,
                            EdgeCm,
                            Acc
                        );
                        false -> case ((not (D =:= 4)) andalso
                            (not (D =:= 5)) andalso
                            (is_list(R1) andalso R1 =/= []) andalso
                            al_truthy(xa_be_x64_peep_overwrites_gpr_p(al_car(R1), D))) of
                            true -> xa_be_x64_peep_run_ex(
                                R1,
                                RefM,
                                SafeSlotMin,
                                HasJtblP,
                                CopyM,
                                AndM,
                                SlotM,
                                ConstM,
                                LastFlags,
                                BackM,
                                EdgeCm,
                                Acc
                            );
                            false -> case ((is_list(R1) andalso R1 =/= []) andalso
                                (al_car(al_car(R1)) =:= 31) andalso
                                (al_nth(1, al_car(R1)) =:= D)) of
                                true -> Ins1 = al_car(R1),
                                Imm = al_nth(2, Ins1),
                                R2 = al_cdr(R1),
                                CurAnd = case (AndM =:= nil orelse AndM =:= []) of
                                    true -> nil;
                                    false -> xa_be_x64_peep_al_get(D, AndM)
                                end,
                                NextCmpP = case (not (CurAnd =:= nil orelse CurAnd =:= [])) of
                                    true ->
                                        case (al_car(CurAnd) =:= S) of
                                            true ->
                                                case (al_cdr(CurAnd) =:= Imm) of
                                                    true ->
                                                        case (is_list(R2) andalso R2 =/= []) of
                                                            true ->
                                                                begin
                                                                    Op2 = al_car(al_car(R2)),
                                                                    (((Op2 =:= 10) andalso (al_nth(1, al_car(R2)) =:= D)) orelse
                                                                        ((Op2 =:= 22) andalso ((al_nth(1, al_car(R2)) =:= D) orelse (al_nth(2, al_car(R2)) =:= D))))
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                case al_truthy(NextCmpP) of
                                    true ->
                                        xa_be_x64_peep_run_ex(
                                            R2,
                                            RefM,
                                            SafeSlotMin,
                                            HasJtblP,
                                            CopyM,
                                            AndM,
                                            SlotM,
                                            ConstM,
                                            nil,
                                            BackM,
                                            EdgeCm,
                                            Acc
                                        );
                                    false ->
                                        Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                                            true -> nil;
                                            false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
                                        end,
                                        Am1 = al_cons([D | al_cons(S, Imm)], case (AndM =:= nil orelse AndM =:= []) of
    true -> nil;
    false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
end),
                                        Sm1 = xa_be_x64_peep_al_xfer_slot_reg(D, CopyM, SlotM),
                                        Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                                            true -> nil;
                                            false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
                                        end,
                                        xa_be_x64_peep_run_ex(
                                            R2,
                                            RefM,
                                            SafeSlotMin,
                                            HasJtblP,
                                            Cm1,
                                            Am1,
                                            Sm1,
                                            Km1,
                                            al_cons(logic, D),
                                            BackM,
                                            EdgeCm,
                                            [Ins1 | al_cons(Ins, Acc)]
                                        )
                                end;
                                false -> case ((not (CopyM =:= nil orelse CopyM =:= [])) andalso
                                    al_truthy(begin
                                        C1 = xa_be_x64_peep_al_get(D, CopyM),
                                        C2 = xa_be_x64_peep_al_get(S, CopyM),
                                        (((not (C1 =:= nil orelse C1 =:= [])) andalso (C1 =:= S)) orelse
                                            ((not (C2 =:= nil orelse C2 =:= [])) andalso (C2 =:= D)))
                                    end)) of
                                    true -> xa_be_x64_peep_run_ex(
                                        R1,
                                        RefM,
                                        SafeSlotMin,
                                        HasJtblP,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        ConstM,
                                        LastFlags,
                                        BackM,
                                        EdgeCm,
                                        Acc
                                    );
                                    false -> case ((not (D =:= 4)) andalso
                                        (not (D =:= 5)) andalso
                                        is_number(Sc) andalso
                                        al_truthy(xa_be_x64_i32_fits(Sc)) andalso
                                        (not al_truthy(xa_be_x64_peep_feeds_fx_guard_p(D, R1, 4))) andalso
                                        (not al_truthy(xa_be_x64_peep_pred_copy_p(D, S, R1, CopyM, BackM)))) of
                                        true -> xa_be_x64_peep_run_ex(
                                            al_cons([4, D, Sc], R1),
                                            RefM,
                                            SafeSlotMin,
                                            HasJtblP,
                                            CopyM,
                                            AndM,
                                            SlotM,
                                            ConstM,
                                            LastFlags,
                                            BackM,
                                            EdgeCm,
                                            Acc
                                        );
                                        false -> case ((not (D =:= 4)) andalso
                                            (not (S =:= 4)) andalso
                                            (not (D =:= 5)) andalso
                                            (not (S =:= 5)) andalso
                                            (is_list(R1) andalso R1 =/= []) andalso
                                            ((al_car(al_car(R1)) =:= 11) orelse (al_car(al_car(R1)) =:= 12)) andalso
                                            (al_nth(1, al_car(R1)) =:= D) andalso
                                            al_truthy(begin
                                                Disp = case (al_car(al_car(R1)) =:= 11) of
                                                    true -> al_nth(2, al_car(R1));
                                                    false -> al_wrap((0 - al_nth(2, al_car(R1))))
                                                end,
                                                case al_truthy(xa_be_x64_i32_fits(Disp)) of
                                                    true ->
                                                        xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 16);
                                                    false -> nil
                                                end
                                            end)) of
                                            true -> Disp_1 = case (al_car(al_car(R1)) =:= 11) of
                                                true -> al_nth(2, al_car(R1));
                                                false -> al_wrap((0 - al_nth(2, al_car(R1))))
                                            end,
                                            case (Disp_1 =:= 0) of
                                                true ->
                                                    xa_be_x64_peep_run_ex(
                                                        al_cons(Ins, al_cdr(R1)),
                                                        RefM,
                                                        SafeSlotMin,
                                                        HasJtblP,
                                                        CopyM,
                                                        AndM,
                                                        SlotM,
                                                        ConstM,
                                                        LastFlags,
                                                        BackM,
                                                        EdgeCm,
                                                        Acc
                                                    );
                                                false ->
                                                    CmPost = case (CopyM =:= nil orelse CopyM =:= []) of
                                                        true -> nil;
                                                        false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
                                                    end,
                                                    xa_be_x64_peep_run_ex(
                                                        al_cons([14, D, S, Disp_1], al_cdr(R1)),
                                                        RefM,
                                                        SafeSlotMin,
                                                        HasJtblP,
                                                        CmPost,
                                                        AndM,
                                                        SlotM,
                                                        ConstM,
                                                        LastFlags,
                                                        BackM,
                                                        EdgeCm,
                                                        Acc
                                                    )
                                            end;
                                            false -> case ((not (D =:= 4)) andalso
                                                (not (S =:= 4)) andalso
                                                (not (D =:= 5)) andalso
                                                (not (S =:= 5)) andalso
                                                (is_list(R1) andalso R1 =/= []) andalso
                                                (al_car(al_car(R1)) =:= 23) andalso
                                                (al_nth(1, al_car(R1)) =:= D) andalso
                                                al_truthy(begin
                                                    RawR2 = al_nth(2, al_car(R1)),
                                                    CmD = case (CopyM =:= nil orelse CopyM =:= []) of
                                                        true -> nil;
                                                        false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
                                                    end,
                                                    R2_1 = xa_be_x64_peep_copy_root(RawR2, CmD, 4),
                                                    case (not (RawR2 =:= D)) of
                                                        true ->
                                                            case (not (R2_1 =:= D)) of
                                                                true ->
                                                                    case (not (R2_1 =:= 4)) of
                                                                        true ->
                                                                            case (not (R2_1 =:= 5)) of
                                                                                true ->
                                                                                    case ((not ((R2_1 band 7) =:= 4)) orelse (not ((S band 7) =:= 4))) of
                                                                                        true ->
                                                                                            xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8);
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end
                                                end)) of
                                                true -> CmD_1 = case (CopyM =:= nil orelse CopyM =:= []) of
                                                    true -> nil;
                                                    false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
                                                end,
                                                R2_2 = xa_be_x64_peep_copy_root(al_nth(2, al_car(R1)), CmD_1, 4),
                                                Swp = ((R2_2 band 7) =:= 4),
                                                Lb = case al_truthy(Swp) of
                                                    true -> R2_2;
                                                    false -> S
                                                end,
                                                Li = case al_truthy(Swp) of
                                                    true -> S;
                                                    false -> R2_2
                                                end,
                                                xa_be_x64_peep_run_ex(
                                                    al_cons([148, D, Lb, Li, 0, 0], al_cdr(R1)),
                                                    RefM,
                                                    SafeSlotMin,
                                                    HasJtblP,
                                                    CopyM,
                                                    AndM,
                                                    SlotM,
                                                    ConstM,
                                                    LastFlags,
                                                    BackM,
                                                    EdgeCm,
                                                    Acc
                                                );
                                                false -> case ((not (D =:= 4)) andalso
                                                    (not (S =:= 4)) andalso
                                                    (not (D =:= 5)) andalso
                                                    (not (S =:= 5)) andalso
                                                    (not ((S band 7) =:= 4)) andalso
                                                    (is_list(R1) andalso R1 =/= []) andalso
                                                    (al_car(al_car(R1)) =:= 34) andalso
                                                    (al_nth(1, al_car(R1)) =:= D) andalso
                                                    (al_nth(2, al_car(R1)) =:= 1) andalso
                                                    al_truthy(xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8))) of
                                                    true -> xa_be_x64_peep_run_ex(
                                                        al_cons([148, D, S, S, 0, 0], al_cdr(R1)),
                                                        RefM,
                                                        SafeSlotMin,
                                                        HasJtblP,
                                                        CopyM,
                                                        AndM,
                                                        SlotM,
                                                        ConstM,
                                                        LastFlags,
                                                        BackM,
                                                        EdgeCm,
                                                        Acc
                                                    );
                                                    false -> Cm0 = case (CopyM =:= nil orelse CopyM =:= []) of
                                                        true -> nil;
                                                        false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
                                                    end,
                                                    Cm1_1 = case ((D =:= 4) orelse (D =:= 5) orelse (S =:= 4) orelse (S =:= 5)) of
                                                        true -> Cm0;
                                                        false -> al_cons(al_cons(D, S), Cm0)
                                                    end,
                                                    Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
                                                        true -> nil;
                                                        false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
                                                    end,
                                                    Sm1_1 = xa_be_x64_peep_al_xfer_slot_reg(D, CopyM, SlotM),
                                                    Km1_1 = case (ConstM =:= nil orelse ConstM =:= []) of
                                                        true -> nil;
                                                        false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
                                                    end,
                                                    Lf1 = xa_be_x64_peep_flags_on_def(LastFlags, D),
                                                    xa_be_x64_peep_run_ex(
                                                        R1,
                                                        RefM,
                                                        SafeSlotMin,
                                                        HasJtblP,
                                                        Cm1_1,
                                                        Am1_1,
                                                        Sm1_1,
                                                        Km1_1,
                                                        Lf1,
                                                        BackM,
                                                        EdgeCm,
                                                        al_cons(Ins, Acc)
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
    end.

%% `(2 r base off)` load arm.
xa_be_x64_peep_arm_2(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    R = al_car(al_cdr(Ins)),
    Base = al_nth(2, Ins),
    Off = al_nth(3, Ins),
    SpP = ((Base =:= 5) andalso (Off < 0) andalso (Off >= SafeSlotMin)),
    Cached = case (al_truthy(SpP) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
        true -> xa_be_x64_peep_al_get(Off, SlotM);
        false -> nil
    end,
    case ((not (Cached =:= nil orelse Cached =:= [])) andalso (Cached =:= R)) of
        true -> xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            LastFlags,
            BackM,
            EdgeCm,
            Acc
        );
        false -> case (not (Cached =:= nil orelse Cached =:= [])) of
            true -> xa_be_x64_peep_run_ex(
                al_cons([1, R, Cached], R1),
                RefM,
                SafeSlotMin,
                HasJtblP,
                CopyM,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
            false -> Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(R, CopyM, nil)
            end,
            Am1 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_and(R, AndM, nil)
            end,
            Sm0 = xa_be_x64_peep_al_xfer_slot_reg(
                R,
                CopyM,
                case (al_truthy(SpP) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                    true -> xa_be_x64_peep_al_del_slot_off(Off, SlotM, nil);
                    false -> SlotM
                end
            ),
            Sm1 = case (al_truthy(SpP) andalso (not (R =:= 5))) of
                true -> al_cons(al_cons(Off, R), Sm0);
                false -> Sm0
            end,
            Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(R, ConstM, nil)
            end,
            Lf1 = xa_be_x64_peep_flags_on_def(LastFlags, R),
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                Cm1,
                Am1,
                Sm1,
                Km1,
                Lf1,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            )
        end
    end.

%% `(5 cc tgt)` jcc arm.
xa_be_x64_peep_arm_5(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    Cc = al_car(al_cdr(Ins)),
    Tgt = al_nth(2, Ins),
    JtblFnP = case HasJtblP of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case case (is_tuple(BackM) andalso element(1, BackM) =:= al_vec) of
                true ->
                    case (al_len(BackM) > 2) of
                        true ->
                            begin
                                R0 = al_at(BackM, 2),
                                ((not (R0 =:= nil orelse R0 =:= [])) andalso (al_len(R0) > 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    ((is_tuple(BackM) andalso element(1, BackM) =:= al_vec) andalso
                        (al_len(BackM) > 4) andalso
                        (not al_null(al_at(BackM, 4))))
            end
    end,
    StJcc = case ((not al_truthy(JtblFnP)) andalso al_truthy(xa_be_x64_peep_local_lbl_p(Tgt))) of
        true -> xa_be_x64_peep_static_jcc(Cc, LastFlags, ConstM);
        false -> nil
    end,
    case (StJcc =:= 'not-taken') of
        true -> Acc1 = xa_be_x64_peep_trim_dead_cmp(Acc, R1, al_cdr(RefM)),
        xa_be_x64_peep_run_ex(
            R1,
            RefM,
            SafeSlotMin,
            HasJtblP,
            CopyM,
            AndM,
            SlotM,
            ConstM,
            case (Acc1 =:= Acc) of
                true -> LastFlags;
                false -> nil
            end,
            BackM,
            EdgeCm,
            Acc1
        );
        false -> case (StJcc =:= taken) of
            true -> case al_truthy(xa_be_x64_peep_leading_lbl_p(R1, Tgt)) of
                true ->
                    xa_be_x64_peep_run_ex(
                        R1,
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        ConstM,
                        LastFlags,
                        BackM,
                        EdgeCm,
                        Acc
                    );
                false ->
                    Ecm1 = xa_be_x64_peep_record_edge_ex(Tgt, CopyM, SlotM, ConstM, BackM, EdgeCm),
                    xa_be_x64_peep_run_ex(
                        xa_be_x64_peep_skip_dead_to_lbl(R1),
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        nil,
                        nil,
                        nil,
                        nil,
                        nil,
                        BackM,
                        Ecm1,
                        al_cons([7, Tgt], Acc)
                    )
            end;
            false -> R1s = case al_truthy(HasJtblP) of
                true -> R1;
                false -> xa_be_x64_peep_skip_unref_lbls(R1, RefM)
            end,
            case al_truthy(xa_be_x64_peep_leading_lbl_p(R1, Tgt)) of
                true -> xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    LastFlags,
                    BackM,
                    EdgeCm,
                    Acc
                );
                false -> case ((is_list(R1s) andalso R1s =/= []) andalso
                    (al_car(al_car(R1s)) =:= 7) andalso
                    al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(R1s)))) andalso
                    al_truthy(xa_be_x64_peep_leading_lbl_p(al_cdr(R1s), Tgt))) of
                    true -> Bc = xa_be_x64_peep_branch_consts(Cc, LastFlags, ConstM),
                    TkKm = al_car(Bc),
                    FlKm = al_cdr(Bc),
                    Tgt2 = al_nth(1, al_car(R1s)),
                    Inv = [5, xa_be_x64_invert_cc(Cc), Tgt2],
                    DropInv = xa_be_x64_peep_leading_lbl_p(al_cdr(R1s), Tgt2),
                    Ecm1_1 = case al_truthy(DropInv) of
                        true -> EdgeCm;
                        false -> xa_be_x64_peep_record_edge_ex(Tgt2, CopyM, SlotM, FlKm, BackM, EdgeCm)
                    end,
                    xa_be_x64_peep_run_ex(
                        al_cdr(R1s),
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        case al_truthy(DropInv) of
                            true -> ConstM;
                            false -> TkKm
                        end,
                        LastFlags,
                        BackM,
                        Ecm1_1,
                        case al_truthy(DropInv) of
                            true -> Acc;
                            false -> al_cons(Inv, Acc)
                        end
                    );
                    false -> Bc_1 = xa_be_x64_peep_branch_consts(Cc, LastFlags, ConstM),
                    TkKm_1 = al_car(Bc_1),
                    FlKm_1 = al_cdr(Bc_1),
                    Ecm1_2 = xa_be_x64_peep_record_edge_ex(Tgt, CopyM, SlotM, TkKm_1, BackM, EdgeCm),
                    xa_be_x64_peep_run_ex(
                        R1,
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CopyM,
                        AndM,
                        SlotM,
                        FlKm_1,
                        LastFlags,
                        BackM,
                        Ecm1_2,
                        al_cons(Ins, Acc)
                    )
                end
            end
        end
    end.

%% `(14 d base disp)` lea-disp arm.
xa_be_x64_peep_arm_14(Ins, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    Folded = case (is_list(R1) andalso R1 =/= []) of
        true ->
            case xa_be_x64_peep_fold_lea_copy(Ins, R1) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_be_x64_peep_fold_lea_load(Ins, al_car(R1))
            end;
        false -> nil
    end,
    case (not (Folded =:= nil orelse Folded =:= [])) of
        true -> R = al_nth(1, Folded),
        Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_copy(R, CopyM, nil)
        end,
        Am1 = case (AndM =:= nil orelse AndM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_and(R, AndM, nil)
        end,
        FpEsc = ((al_car(Folded) =:= 148) andalso ((al_nth(2, Folded) =:= 5) orelse (al_nth(3, Folded) =:= 5))),
        Sm1 = case al_truthy(FpEsc) of
            true -> nil;
            false -> xa_be_x64_peep_al_xfer_slot_reg(R, CopyM, SlotM)
        end,
        Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
            true -> nil;
            false -> xa_be_x64_peep_al_del_const(R, ConstM, nil)
        end,
        Lf1 = xa_be_x64_peep_flags_on_def(LastFlags, R),
        xa_be_x64_peep_run_ex(
            al_cdr(R1),
            RefM,
            SafeSlotMin,
            HasJtblP,
            Cm1,
            Am1,
            Sm1,
            Km1,
            Lf1,
            BackM,
            EdgeCm,
            al_cons(Folded, Acc)
        );
        false -> case ((is_list(R1) andalso R1 =/= []) andalso
            al_truthy(begin
                D = al_car(al_cdr(Ins)),
                Base = al_nth(2, Ins),
                Ins1 = al_car(R1),
                case (not (D =:= 4)) of
                    true ->
                        case (not (D =:= 5)) of
                            true ->
                                case (not (Base =:= 4)) of
                                    true ->
                                        case (not (Base =:= 5)) of
                                            true ->
                                                case ((al_car(Ins1) =:= 11) orelse (al_car(Ins1) =:= 12)) of
                                                    true ->
                                                        case (al_nth(1, Ins1) =:= D) of
                                                            true ->
                                                                begin
                                                                    Sum = (al_nth(3, Ins) + case (al_car(Ins1) =:= 11) of
                true -> al_nth(2, Ins1);
                false -> al_wrap((0 - al_nth(2, Ins1)))
            end),
                                                                    case al_truthy(xa_be_x64_i32_fits(Sum)) of
                                                                        true ->
                                                                            xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8);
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
                    false -> nil
                end
            end)) of
            true -> D_1 = al_car(al_cdr(Ins)),
            Base_1 = al_nth(2, Ins),
            Ins1_1 = al_car(R1),
            Sum_1 = (al_nth(3, Ins) + case (al_car(Ins1_1) =:= 11) of
    true -> al_nth(2, Ins1_1);
    false -> al_wrap((0 - al_nth(2, Ins1_1)))
end),
            case ((Sum_1 =:= 0) andalso (D_1 =:= Base_1)) of
                true -> xa_be_x64_peep_run_ex(
                    al_cdr(R1),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    nil,
                    BackM,
                    EdgeCm,
                    Acc
                );
                false -> case (Sum_1 =:= 0) of
                    true -> CmPost = case (CopyM =:= nil orelse CopyM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_copy(D_1, CopyM, nil)
                    end,
                    xa_be_x64_peep_run_ex(
                        al_cons([1, D_1, Base_1], al_cdr(R1)),
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CmPost,
                        AndM,
                        SlotM,
                        ConstM,
                        nil,
                        BackM,
                        EdgeCm,
                        Acc
                    );
                    false -> CmPost_1 = case (CopyM =:= nil orelse CopyM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_copy(D_1, CopyM, nil)
                    end,
                    xa_be_x64_peep_run_ex(
                        al_cons([14, D_1, Base_1, Sum_1], al_cdr(R1)),
                        RefM,
                        SafeSlotMin,
                        HasJtblP,
                        CmPost_1,
                        AndM,
                        SlotM,
                        ConstM,
                        nil,
                        BackM,
                        EdgeCm,
                        Acc
                    )
                end
            end;
            false -> case ((is_list(R1) andalso R1 =/= []) andalso
                (al_car(al_car(R1)) =:= 23) andalso
                (al_nth(1, al_car(R1)) =:= al_car(al_cdr(Ins))) andalso
                al_truthy(begin
                    D_2 = al_car(al_cdr(Ins)),
                    Base_2 = al_nth(2, Ins),
                    RawR2 = al_nth(2, al_car(R1)),
                    CmD = case (CopyM =:= nil orelse CopyM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_copy(D_2, CopyM, nil)
                    end,
                    R2 = xa_be_x64_peep_copy_root(RawR2, CmD, 4),
                    case (not (D_2 =:= 4)) of
                        true ->
                            case (not (D_2 =:= 5)) of
                                true ->
                                    case (not (Base_2 =:= 4)) of
                                        true ->
                                            case (not (Base_2 =:= 5)) of
                                                true ->
                                                    case (not (RawR2 =:= D_2)) of
                                                        true ->
                                                            case (not (R2 =:= D_2)) of
                                                                true ->
                                                                    case (not (R2 =:= 4)) of
                                                                        true ->
                                                                            case (not (R2 =:= 5)) of
                                                                                true ->
                                                                                    case ((not ((R2 band 7) =:= 4)) orelse (not ((Base_2 band 7) =:= 4))) of
                                                                                        true ->
                                                                                            xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8);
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
                            end;
                        false -> nil
                    end
                end)) of
                true -> D_3 = al_car(al_cdr(Ins)),
                Base_3 = al_nth(2, Ins),
                CmD_1 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(D_3, CopyM, nil)
                end,
                R2_1 = xa_be_x64_peep_copy_root(al_nth(2, al_car(R1)), CmD_1, 4),
                Swp = ((R2_1 band 7) =:= 4),
                Lb = case al_truthy(Swp) of
                    true -> R2_1;
                    false -> Base_3
                end,
                Li = case al_truthy(Swp) of
                    true -> Base_3;
                    false -> R2_1
                end,
                xa_be_x64_peep_run_ex(
                    al_cons([148, D_3, Lb, Li, 0, al_nth(3, Ins)], al_cdr(R1)),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CmD_1,
                    AndM,
                    SlotM,
                    ConstM,
                    nil,
                    BackM,
                    EdgeCm,
                    Acc
                );
                false -> D_4 = al_car(al_cdr(Ins)),
                Cm1_1 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(D_4, CopyM, nil)
                end,
                Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_and(D_4, AndM, nil)
                end,
                Sm1_1 = case ((al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) < 0)) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_xfer_slot_reg(D_4, CopyM, SlotM)
                end,
                Km1_1 = case (ConstM =:= nil orelse ConstM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_const(D_4, ConstM, nil)
                end,
                Lf1_1 = xa_be_x64_peep_flags_on_def(LastFlags, D_4),
                xa_be_x64_peep_run_ex(
                    R1,
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    Cm1_1,
                    Am1_1,
                    Sm1_1,
                    Km1_1,
                    Lf1_1,
                    BackM,
                    EdgeCm,
                    al_cons(Ins, Acc)
                )
            end
        end
    end.

%% `(11 d k)` / `(12 d k)` add-ri/sub-ri arm.
xa_be_x64_peep_arm_11_12(Ins, Op, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    D = al_car(al_cdr(Ins)),
    DRoot = case ((CopyM =:= nil orelse CopyM =:= []) orelse (D =:= 4) orelse (D =:= 5)) of
        true -> D;
        false -> xa_be_x64_peep_copy_root(D, CopyM, 4)
    end,
    Disp0 = case (Op =:= 11) of
        true -> al_nth(2, Ins);
        false -> al_wrap((0 - al_nth(2, Ins)))
    end,
    case ((not (D =:= 4)) andalso
        (not (D =:= 5)) andalso
        (is_list(R1) andalso R1 =/= []) andalso
        ((al_car(al_car(R1)) =:= 11) orelse (al_car(al_car(R1)) =:= 12)) andalso
        (al_nth(1, al_car(R1)) =:= D) andalso
        al_truthy(begin
            Op1 = al_car(al_car(R1)),
            D2 = case (Op1 =:= 11) of
                true -> al_nth(2, al_car(R1));
                false -> al_wrap((0 - al_nth(2, al_car(R1))))
            end,
            Delta = al_wrap((Disp0 + D2)),
            case (Delta >= -2147483647) of
                true ->
                    case (Delta =< 2147483647) of
                        true ->
                            xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8);
                        false -> nil
                    end;
                false -> nil
            end
        end)) of
        true -> Op1_1 = al_car(al_car(R1)),
        D2_1 = case (Op1_1 =:= 11) of
            true -> al_nth(2, al_car(R1));
            false -> al_wrap((0 - al_nth(2, al_car(R1))))
        end,
        Delta_1 = al_wrap((Disp0 + D2_1)),
        case (Delta_1 =:= 0) of
            true ->
                xa_be_x64_peep_run_ex(
                    al_cdr(R1),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    nil,
                    BackM,
                    EdgeCm,
                    Acc
                );
            false ->
                Folded = case (Delta_1 > 0) of
                    true -> [11, D, Delta_1];
                    false -> [12, D, al_wrap((0 - Delta_1))]
                end,
                xa_be_x64_peep_run_ex(
                    al_cons(Folded, al_cdr(R1)),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    nil,
                    BackM,
                    EdgeCm,
                    Acc
                )
        end;
        false -> case ((not (DRoot =:= D)) andalso
            (not (DRoot =:= 4)) andalso
            (not (DRoot =:= 5)) andalso
            (not (Disp0 =:= 0)) andalso
            al_truthy(xa_be_x64_i32_fits(Disp0)) andalso
            al_truthy(xa_be_x64_peep_flags_dead_next_p(R1, al_cdr(RefM), 8))) of
            true -> CmPost = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
            end,
            xa_be_x64_peep_run_ex(
                al_cons([14, D, DRoot, Disp0], R1),
                RefM,
                SafeSlotMin,
                HasJtblP,
                CmPost,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
            false -> Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
            end,
            Am1 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
            end,
            Sm1 = xa_be_x64_peep_al_xfer_slot_reg(D, CopyM, SlotM),
            Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
            end,
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                Cm1,
                Am1,
                Sm1,
                Km1,
                nil,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            )
        end
    end.

%% Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`.
xa_be_x64_peep_run(Xs, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, Acc) ->
    xa_be_x64_peep_run_ex(
        Xs,
        RefM,
        SafeSlotMin,
        HasJtblP,
        CopyM,
        AndM,
        SlotM,
        nil,
        LastFlags,
        nil,
        nil,
        Acc
    ).

%% Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
xa_be_x64_fn_has_jtbl_or_fp_p(Blks, I, N, HasSw, HasFp) ->
    case (I >= N) of
        true -> al_cons(HasSw, HasFp);
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Tm = xa_air_blk_term(Blk),
            Sw1 = case HasSw of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "switch"))
            end,
            Fp1 = case HasFp of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(Blk), 0, xa_air_v_ninsts(xa_air_blk_insts(Blk)))
            end,
            xa_be_x64_fn_has_jtbl_or_fp_p(Blks, al_wrap((I + 1)), N, Sw1, Fp1)
    end.

%% Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers.
xa_be_x64_blk_has_fp_get_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            Op = xa_air_inst_op(xa_air_v_inst_at(Insts, I)),
            ((Op =:= 'l.fp.get') orelse (Op =:= "l.fp.get"))
        end) of
            true -> true;
            false -> xa_be_x64_blk_has_fp_get_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`.
xa_be_x64_peep_collect_data_lbls(DNew, DOld, RefM) ->
    case ((DNew =:= nil orelse DNew =:= []) orelse (DNew =:= DOld)) of
        true -> RefM;
        false ->
            It = al_car(DNew),
            case ((is_list(It) andalso It =/= []) andalso (al_car(It) =:= 47)) of
                true ->
                    L = al_nth(1, It),
                    xa_be_x64_peep_collect_data_lbls(
                        al_cdr(DNew),
                        DOld,
                        case maps:is_key(L, RefM) of
                            true -> RefM;
                            false -> al_put(RefM, L, true)
                        end
                    );
                false -> xa_be_x64_peep_collect_data_lbls(al_cdr(DNew), DOld, RefM)
            end
    end.

%% Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`.
xa_be_x64_collect_blk_arities(Insts, I, N, FnLblMap, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> case is_atom(Op0) of
                    true -> al_str(Op0);
                    false -> al_str(Op0)
                end
            end,
            case ((al_len(Op) > 0) andalso
                (al_at(Op, 0) =:= 99) andalso
                ((Op =:= "call") orelse (Op =:= "call.u"))) of
                true ->
                    Cname = xa_air_v_callee_name(xa_air_inst_args(Ins)),
                    H = case ((Cname =:= nil orelse Cname =:= []) orelse (FnLblMap =:= nil orelse FnLblMap =:= [])) of
                        true -> nil;
                        false -> maps:get(Cname, FnLblMap, nil)
                    end,
                    case ((not (H =:= nil orelse H =:= [])) andalso
                        is_number(al_nth(2, H)) andalso
                        (al_nth(2, H) >= 0) andalso
                        (al_nth(2, H) =< 5)) of
                        true ->
                            xa_be_x64_collect_blk_arities(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                FnLblMap,
                                al_put(M, al_nth(0, H), al_nth(2, H))
                            );
                        false -> xa_be_x64_collect_blk_arities(Insts, al_wrap((I + 1)), N, FnLblMap, M)
                    end;
                false -> xa_be_x64_collect_blk_arities(Insts, al_wrap((I + 1)), N, FnLblMap, M)
            end
    end.

%% Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function.
xa_be_x64_collect_fn_arities(Blks, I, N, FnLblMap, M) ->
    case ((I >= N) orelse (FnLblMap =:= nil orelse FnLblMap =:= [])) of
        true -> M;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_be_x64_collect_blk_arities(Insts, 0, xa_air_v_ninsts(Insts), FnLblMap, M),
            Tm = xa_air_blk_term(Blk),
            case (Tm =:= nil orelse Tm =:= []) of
                true -> xa_be_x64_collect_fn_arities(Blks, al_wrap((I + 1)), N, FnLblMap, M1);
                false ->
                    Top0 = xa_air_term_op(Tm),
                    Top = case is_list(Top0) of
                        true -> Top0;
                        false -> case is_atom(Top0) of
                            true -> al_str(Top0);
                            false -> al_str(Top0)
                        end
                    end,
                    case ((al_len(Top) > 0) andalso
                        (al_at(Top, 0) =:= 116) andalso
                        ((Top =:= "tailcall") orelse (Top =:= "tailcall.u"))) of
                        true ->
                            Cname = xa_air_v_callee_name(xa_air_term_args(Tm)),
                            H = case (Cname =:= nil orelse Cname =:= []) of
                                true -> nil;
                                false -> maps:get(Cname, FnLblMap, nil)
                            end,
                            case ((not (H =:= nil orelse H =:= [])) andalso
                                is_number(al_nth(2, H)) andalso
                                (al_nth(2, H) >= 0) andalso
                                (al_nth(2, H) =< 5)) of
                                true ->
                                    xa_be_x64_collect_fn_arities(
                                        Blks,
                                        al_wrap((I + 1)),
                                        N,
                                        FnLblMap,
                                        al_put(M1, al_nth(0, H), al_nth(2, H))
                                    );
                                false -> xa_be_x64_collect_fn_arities(Blks, al_wrap((I + 1)), N, FnLblMap, M1)
                            end;
                        false -> xa_be_x64_collect_fn_arities(Blks, al_wrap((I + 1)), N, FnLblMap, M1)
                    end
            end
    end.

%% Frame facts `fr` for xa-air-ra-resolve-parcopy-fp: nil when the function has SIMD values (their 16-byte XMM moves
%% go through the frame scratch), else `(list "xmm15")` when the RA target reserves the free FP scratch `xmm15` (SysV
%% and Android x86-64), or `(list nil)` (Win64, where `xmm15` is callee-saved and only `r11` may break FP cycles).
xa_be_x64_parcopy_fpo(Fr) ->
    case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_xmm_free_p(Fr, 15)) of
            true -> ["xmm15"];
            false -> [nil]
        end
    end.

%% Resolves the x86-64 parallel copy `pairs` of a call, entry, result or syscall setup with the frame facts of `fr`, so
%% its cycles break through registers instead of frame scratch slots (xa-air-ra-resolve-parcopy-fp).
xa_be_x64_resolve_parcopy_fr(Pairs, Fr) ->
    xa_air_ra_resolve_parcopy_fp(Pairs, "r11", xa_be_x64_parcopy_fpo(Fr)).

%% Count all references (branches, jumps, calls, RIP-relative loads/stores, jump-table `.quad`) to each label.
% local
xa_be_x64_ext_lbl_refs(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 15) orelse (Op =:= 16) orelse (Op =:= 180)) of
                true -> L = al_nth(2, Ins),
                xa_be_x64_ext_lbl_refs(
                    al_cdr(Xs),
                    al_put(M, L, al_wrap((case maps:is_key(L, M) of
                        true -> maps:get(L, M, nil);
                        false -> 0
                    end + 1)))
                );
                false -> case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9) orelse (Op =:= 17) orelse (Op =:= 47)) of
                    true -> L_1 = al_nth(1, Ins),
                    xa_be_x64_ext_lbl_refs(
                        al_cdr(Xs),
                        al_put(M, L_1, al_wrap((case maps:is_key(L_1, M) of
                            true -> maps:get(L_1, M, nil);
                            false -> 0
                        end + 1)))
                    );
                    false -> xa_be_x64_ext_lbl_refs(al_cdr(Xs), M)
                end
            end
    end.

%% True when `xs` contains an indirect register jump (`op 60` `jmp-r`), so CFG/label passes fail closed.
% local
xa_be_x64_ext_has_indirect_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 60) of
            true -> true;
            false -> xa_be_x64_ext_has_indirect_p(al_cdr(Xs))
        end
    end.

%% Convert unsigned 16-bit constant `k` (`0..65535`) to its sign-extended 64-bit value.
% local
xa_be_x64_ext_sext16(K) ->
    case (K >= 32768) of
        true -> (K - 65536);
        false -> K
    end.

%% True when `ins` is a straight-line op that neither reads nor writes GPR `r` (safe inside a u16-skip prefix).
% local
xa_be_x64_ext_indep_ins_p(Ins, R) ->
    Op = al_car(Ins),
    case ((Op =:= 51) orelse (Op =:= 191)) of
        true -> true;
        false -> case ((Op =:= 1) orelse
            (Op =:= 2) orelse
            (Op =:= 14) orelse
            (Op =:= 22) orelse
            (Op =:= 26) orelse
            (Op =:= 28) orelse
            (Op =:= 38) orelse
            (Op =:= 135) orelse
            (Op =:= 143) orelse
            (Op =:= 245)) of
            true -> ((not (al_car(al_cdr(Ins)) =:= R)) andalso (not (al_nth(2, Ins) =:= R)));
            false -> case ((Op =:= 4) orelse (Op =:= 10) orelse (Op =:= 31) orelse (Op =:= 141)) of
                true -> (not (al_car(al_cdr(Ins)) =:= R));
                false -> case (Op =:= 140) of
                    true -> (not (al_nth(2, Ins) =:= R));
                    false -> nil
                end
            end
        end
    end.

%% Skip an `r`-independent prefix before `(10 r K)` allowing forward join labels `(0 L)` whose every reference in
%% `lrc-m` originates inside the skipped prefix (zero external predecessors). Returns `(cons rev-prefix tail)` or nil.
% local
% -spec xa_be_x64_ext_skip_u16(any(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_be_x64_ext_skip_u16(R, Xs, LtM, LrcM, InM, PendM, Fuel, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 10) andalso (al_car(al_cdr(Ins)) =:= R)) of
                true -> case (al_len(PendM) =:= 0) of
                    true -> al_cons(Acc, Xs);
                    false -> nil
                end;
                false -> case (Op =:= 0) of
                    true -> L = al_nth(1, Ins),
                    case (maps:is_key(L, InM) andalso
                        (maps:get(L, InM, nil) =:= case maps:is_key(L, LrcM) of
                            true -> maps:get(L, LrcM, nil);
                            false -> 0
                        end)) of
                        true ->
                            xa_be_x64_ext_skip_u16(
                                R,
                                al_cdr(Xs),
                                LtM,
                                LrcM,
                                InM,
                                case maps:is_key(L, PendM) of
                                    true -> maps:remove(L, PendM);
                                    false -> PendM
                                end,
                                al_wrap((Fuel - 1)),
                                al_cons(Ins, Acc)
                            );
                        false -> nil
                    end;
                    false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> L_1 = al_nth(2, Ins),
                        In1 = al_put(InM, L_1, al_wrap((case maps:is_key(L_1, InM) of
    true -> maps:get(L_1, InM, nil);
    false -> 0
end + 1))),
                        DeadP = xa_be_x64_pp_dead_at_tgt_p(R, L_1, LtM, true),
                        P1 = case al_truthy(DeadP) of
                            true -> PendM;
                            false -> al_put(PendM, L_1, true)
                        end,
                        xa_be_x64_ext_skip_u16(R, al_cdr(Xs), LtM, LrcM, In1, P1, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                        false -> case al_truthy(xa_be_x64_ext_indep_ins_p(Ins, R)) of
                            true -> xa_be_x64_ext_skip_u16(R, al_cdr(Xs), LtM, LrcM, InM, PendM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Fold `(143 r b d) (31 r 65535)` across an internal-only join prefix into signed 16-bit equality `cmp`s.
% local
xa_be_x64_ext_try_u16_join(Ins, R1, LtM, LrcM) ->
    R = al_car(al_cdr(Ins)),
    case ((R =:= 4) orelse
        (R =:= 5) orelse
        (R1 =:= nil orelse R1 =:= []) orelse
        (not (al_car(al_car(R1)) =:= 31)) orelse
        (not (al_car(al_cdr(al_car(R1))) =:= R)) orelse
        (not (al_nth(2, al_car(R1)) =:= 65535)) orelse
        al_null(al_cdr(R1)) orelse
        (not al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16)))) of
        true -> nil;
        false ->
            Sk = xa_be_x64_ext_skip_u16(R, al_cdr(R1), LtM, LrcM, #{}, #{}, 28, nil),
            case (Sk =:= nil orelse Sk =:= []) of
                true -> nil;
                false ->
                    PreRev = al_car(Sk),
                    C2 = al_cdr(Sk),
                    Ci = al_car(C2),
                    case (not ((al_car(Ci) =:= 10) andalso
                        (al_car(al_cdr(Ci)) =:= R) andalso
                        is_number(al_nth(2, Ci)) andalso
                        (al_nth(2, Ci) >= 0) andalso
                        (al_nth(2, Ci) =< 65535) andalso
                        al_pairp(al_cdr(C2)) andalso
                        ((al_car(al_car(al_cdr(C2))) =:= 5) orelse (al_car(al_car(al_cdr(C2))) =:= 6)) andalso
                        ((al_car(al_cdr(al_car(al_cdr(C2)))) =:= "e") orelse
                            (al_car(al_cdr(al_car(al_cdr(C2)))) =:= "ne")) andalso
                        al_truthy(xa_be_x64_pp_dead_at_tgt_p(R, al_nth(2, al_car(al_cdr(C2))), LtM, true)) andalso
                        al_truthy(xa_be_x64_pp_flags_dead_p(maps:get(al_nth(2, al_car(al_cdr(C2))), LtM, nil), 16)))) of
                        true -> nil;
                        false ->
                            Sk1 = xa_be_x64_ext_sext16(al_nth(2, Ci)),
                            J1 = al_car(al_cdr(C2)),
                            R3 = al_cdr(al_cdr(C2)),
                            Mid = xa_append_fast(PreRev, [Ins]),
                            case (al_truthy(xa_be_x64_pp_overwrites_soon_p(R, R3, LtM, 12)) andalso
                                al_truthy(xa_be_x64_pp_flags_dead_p(R3, 16))) of
                                true -> al_cons([J1 | al_cons([10, R, Sk1], Mid)], R3);
                                false -> case ((is_list(R3) andalso R3 =/= []) andalso
                                    (al_car(al_car(R3)) =:= 10) andalso
                                    (al_car(al_cdr(al_car(R3))) =:= R) andalso
                                    is_number(al_nth(2, al_car(R3))) andalso
                                    (al_nth(2, al_car(R3)) >= 0) andalso
                                    (al_nth(2, al_car(R3)) =< 65535) andalso
                                    al_pairp(al_cdr(R3)) andalso
                                    ((al_car(al_car(al_cdr(R3))) =:= 5) orelse (al_car(al_car(al_cdr(R3))) =:= 6)) andalso
                                    ((al_car(al_cdr(al_car(al_cdr(R3)))) =:= "e") orelse
                                        (al_car(al_cdr(al_car(al_cdr(R3)))) =:= "ne")) andalso
                                    al_truthy(xa_be_x64_pp_dead_at_tgt_p(R, al_nth(2, al_car(al_cdr(R3))), LtM, true)) andalso
                                    al_truthy(xa_be_x64_pp_flags_dead_p(maps:get(al_nth(2, al_car(al_cdr(R3))), LtM, nil), 16)) andalso
                                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(al_cdr(R3)), 16)) andalso
                                    al_truthy(xa_be_x64_pp_overwrites_soon_p(R, al_cdr(al_cdr(R3)), LtM, 16))) of
                                    true -> al_cons([al_car(al_cdr(R3)) | [[10, R, xa_be_x64_ext_sext16(al_nth(2, al_car(R3)))] | [J1 | al_cons([10, R, Sk1], Mid)]]], al_cdr(al_cdr(R3)));
                                    false -> nil
                                end
                            end
                    end
            end
    end.

%% Scan from `(143 r1 b1 d1) (31 r1 65535)` to a matching `(143 r2 b2 d2) (31 r2 65535) (22 r1/r2) (jcc e/ne)`
%% rewriting any intermediate `(10 r1 K) (140 e/ne t)` to signed `sext16(K)` and dropping both `and 0xffff` masks.
% local
% -spec xa_be_x64_ext_scan_u16_pair(any(), any(), any(), integer(), any()) -> any().
xa_be_x64_ext_scan_u16_pair(R1, Xs, LtM, Fuel, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rest = al_cdr(Xs),
            case ((Op =:= 143) andalso
                (not (al_car(al_cdr(Ins)) =:= R1)) andalso
                (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                (not (al_nth(2, Ins) =:= R1)) andalso
                (is_list(Rest) andalso Rest =/= []) andalso
                (al_car(al_car(Rest)) =:= 31) andalso
                (al_car(al_cdr(al_car(Rest))) =:= al_car(al_cdr(Ins))) andalso
                (al_nth(2, al_car(Rest)) =:= 65535) andalso
                al_pairp(al_cdr(Rest)) andalso
                (al_car(al_car(al_cdr(Rest))) =:= 22) andalso
                al_pairp(al_cdr(al_cdr(Rest))) andalso
                ((al_car(al_car(al_cdr(al_cdr(Rest)))) =:= 5) orelse
                    (al_car(al_car(al_cdr(al_cdr(Rest)))) =:= 6)) andalso
                ((al_car(al_cdr(al_car(al_cdr(al_cdr(Rest))))) =:= "e") orelse
                    (al_car(al_cdr(al_car(al_cdr(al_cdr(Rest))))) =:= "ne"))) of
                true -> R2 = al_car(al_cdr(Ins)),
                Cmpi = al_car(al_cdr(Rest)),
                Jcc = al_car(al_cdr(al_cdr(Rest))),
                Tail = al_cdr(al_cdr(al_cdr(Rest))),
                Ca = al_car(al_cdr(Cmpi)),
                Cb = al_nth(2, Cmpi),
                case ((((Ca =:= R1) andalso (Cb =:= R2)) orelse ((Ca =:= R2) andalso (Cb =:= R1))) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(Tail, 16)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(maps:get(al_nth(2, Jcc), LtM, nil), 16)) andalso
                    al_truthy(xa_be_x64_pp_dead_at_tgt_p(R1, al_nth(2, Jcc), LtM, true)) andalso
                    al_truthy(xa_be_x64_pp_dead_at_tgt_p(R2, al_nth(2, Jcc), LtM, true)) andalso
                    al_truthy(xa_be_x64_pp_overwrites_soon_p(R1, Tail, LtM, 16)) andalso
                    al_truthy(xa_be_x64_pp_overwrites_soon_p(R2, Tail, LtM, 16))) of
                    true -> al_cons([Jcc | [Cmpi | al_cons(Ins, Acc)]], Tail);
                    false -> nil
                end;
                false -> case ((Op =:= 10) andalso
                    (al_car(al_cdr(Ins)) =:= R1) andalso
                    is_number(al_nth(2, Ins)) andalso
                    (al_nth(2, Ins) >= 0) andalso
                    (al_nth(2, Ins) =< 65535) andalso
                    (is_list(Rest) andalso Rest =/= []) andalso
                    (al_car(al_car(Rest)) =:= 140) andalso
                    ((al_car(al_cdr(al_car(Rest))) =:= "e") orelse (al_car(al_cdr(al_car(Rest))) =:= "ne")) andalso
                    (not (al_nth(2, al_car(Rest)) =:= R1)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(Rest), 16))) of
                    true -> xa_be_x64_ext_scan_u16_pair(
                        R1,
                        al_cdr(Rest),
                        LtM,
                        al_wrap((Fuel - 2)),
                        [al_car(Rest) | al_cons([10, R1, xa_be_x64_ext_sext16(al_nth(2, Ins))], Acc)]
                    );
                    false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                        al_truthy(xa_be_x64_pp_dead_at_tgt_p(R1, al_nth(2, Ins), LtM, true))) of
                        true -> xa_be_x64_ext_scan_u16_pair(R1, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                        false -> case al_truthy(xa_be_x64_ext_indep_ins_p(Ins, R1)) of
                            true -> xa_be_x64_ext_scan_u16_pair(R1, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Try folding paired `movswq + and 65535` equality comparisons (`r1 == r2`) without either 65535 mask.
% local
xa_be_x64_ext_try_u16_pair(Ins, R1, LtM) ->
    R = al_car(al_cdr(Ins)),
    case ((R =:= 4) orelse
        (R =:= 5) orelse
        (R1 =:= nil orelse R1 =:= []) orelse
        (not (al_car(al_car(R1)) =:= 31)) orelse
        (not (al_car(al_cdr(al_car(R1))) =:= R)) orelse
        (not (al_nth(2, al_car(R1)) =:= 65535)) orelse
        al_null(al_cdr(R1)) orelse
        (not al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16)))) of
        true -> nil;
        false -> xa_be_x64_ext_scan_u16_pair(R, al_cdr(R1), LtM, 24, [Ins])
    end.

%% Fold `(148 tmp b i 0 d0)` (`lea [b+i+d0]`) into indexed 64-bit/8-bit load/store `(187/188/40/41)` when `tmp` dies.
% local
xa_be_x64_ext_try_lea_mem(Ins, R1, LtM) ->
    case ((R1 =:= nil orelse R1 =:= []) orelse (not (al_nth(4, Ins) =:= 0))) of
        true -> nil;
        false ->
            Tmp = al_nth(1, Ins),
            B = al_nth(2, Ins),
            Ix = al_nth(3, Ins),
            D0 = al_nth(5, Ins),
            I1 = al_car(R1),
            Op1 = al_car(I1),
            R2 = al_cdr(R1),
            case ((Tmp =:= 4) orelse (Tmp =:= 5) orelse (Ix =:= 4)) of
                true -> nil;
                false -> case ((Op1 =:= 38) andalso
                    (al_nth(2, I1) =:= Tmp) andalso
                    (not (Tmp =:= B)) andalso
                    (not (Tmp =:= Ix)) andalso
                    (not (al_car(al_cdr(I1)) =:= Tmp)) andalso
                    (not (al_car(al_cdr(I1)) =:= B)) andalso
                    (not (al_car(al_cdr(I1)) =:= Ix)) andalso
                    (is_list(R2) andalso R2 =/= []) andalso
                    (al_car(al_car(R2)) =:= 34) andalso
                    (al_car(al_cdr(al_car(R2))) =:= al_car(al_cdr(I1))) andalso
                    al_pairp(al_cdr(R2)) andalso
                    (al_car(al_car(al_cdr(R2))) =:= 38) andalso
                    (al_car(al_cdr(al_car(al_cdr(R2)))) =:= Tmp) andalso
                    (al_nth(2, al_car(al_cdr(R2))) =:= Tmp) andalso
                    al_truthy(xa_be_x64_i32_fits((D0 + al_nth(3, I1)))) andalso
                    al_truthy(xa_be_x64_i32_fits((D0 + al_nth(3, al_car(al_cdr(R2)))))) andalso
                    (not ((B =:= 5) andalso
                        (((D0 + al_nth(3, I1)) < 0) orelse ((D0 + al_nth(3, al_car(al_cdr(R2)))) < 0))))) of
                    true -> al_cons([
    [40, Tmp, B, Ix, (D0 + al_nth(3, al_car(al_cdr(R2))))],
    al_car(R2),
    [40, al_car(al_cdr(I1)), B, Ix, (D0 + al_nth(3, I1))]
], al_cdr(al_cdr(R2)));
                    false -> case (((Op1 =:= 2) orelse (Op1 =:= 38)) andalso
                        (al_nth(2, I1) =:= Tmp) andalso
                        al_truthy(xa_be_x64_i32_fits((D0 + al_nth(3, I1)))) andalso
                        (not ((B =:= 5) andalso ((D0 + al_nth(3, I1)) < 0))) andalso
                        ((al_car(al_cdr(I1)) =:= Tmp) orelse
                            al_truthy(xa_be_x64_pp_overwrites_soon_p(Tmp, R2, LtM, 12)))) of
                        true -> al_cons([
    [
        case (Op1 =:= 2) of
            true -> 187;
            false -> 40
        end,
        al_car(al_cdr(I1)),
        B,
        Ix,
        (D0 + al_nth(3, I1))
    ]
], R2);
                        false -> case (((Op1 =:= 3) orelse (Op1 =:= 39)) andalso
                            (al_nth(1, I1) =:= Tmp) andalso
                            (not (al_nth(3, I1) =:= Tmp)) andalso
                            al_truthy(xa_be_x64_i32_fits((D0 + al_nth(2, I1)))) andalso
                            (not ((B =:= 5) andalso ((D0 + al_nth(2, I1)) < 0))) andalso
                            al_truthy(xa_be_x64_pp_overwrites_soon_p(Tmp, R2, LtM, 12))) of
                            true -> al_cons([
    [
        case (Op1 =:= 3) of
            true -> 188;
            false -> 41
        end,
        B,
        Ix,
        al_nth(3, I1),
        (D0 + al_nth(2, I1))
    ]
], R2);
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Linear pass for extended u16-mask elision and `lea` + indexed load/store folding.
% local
xa_be_x64_ext_u16_lea_loop(Xs, LtM, LrcM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 143) andalso (not al_null(xa_be_x64_ext_try_u16_join(Ins, R1, LtM, LrcM)))) of
                true -> M = xa_be_x64_ext_try_u16_join(Ins, R1, LtM, LrcM),
                xa_be_x64_ext_u16_lea_loop(al_cdr(M), LtM, LrcM, (al_car(M) ++ Acc));
                false -> case ((Op =:= 148) andalso (not al_null(xa_be_x64_ext_try_lea_mem(Ins, R1, LtM)))) of
                    true -> M_1 = xa_be_x64_ext_try_lea_mem(Ins, R1, LtM),
                    xa_be_x64_ext_u16_lea_loop(al_cdr(M_1), LtM, LrcM, (al_car(M_1) ++ Acc));
                    false -> xa_be_x64_ext_u16_lea_loop(R1, LtM, LrcM, al_cons(Ins, Acc))
                end
            end
    end.

%% Second linear pass for paired `movswq + and 65535` equality comparisons (after internal-join u16 folding).
% local
xa_be_x64_ext_u16_pair_loop(Xs, LtM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 143) andalso (not al_null(xa_be_x64_ext_try_u16_pair(Ins, R1, LtM)))) of
                true ->
                    M = xa_be_x64_ext_try_u16_pair(Ins, R1, LtM),
                    xa_be_x64_ext_u16_pair_loop(al_cdr(M), LtM, (al_car(M) ++ Acc));
                false -> xa_be_x64_ext_u16_pair_loop(R1, LtM, al_cons(Ins, Acc))
            end
    end.

%% Bitmask of GPRs overwritten by `ins` (65535 for calls/unknown ops so range facts stay conservative).
% local
xa_be_x64_ext_def_mask(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 3; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 10; AlCase_1 =:= 13; AlCase_1 =:= 18; AlCase_1 =:= 20; AlCase_1 =:= 21; AlCase_1 =:= 22; AlCase_1 =:= 28; AlCase_1 =:= 39; AlCase_1 =:= 41; AlCase_1 =:= 43; AlCase_1 =:= 45; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 71; AlCase_1 =:= 75; AlCase_1 =:= 136; AlCase_1 =:= 142; AlCase_1 =:= 144; AlCase_1 =:= 186; AlCase_1 =:= 188; AlCase_1 =:= 190; AlCase_1 =:= 191; AlCase_1 =:= 210; AlCase_1 =:= 211; AlCase_1 =:= 248 -> 0;
        17 -> 2048;
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 2; AlCase_2 =:= 4; AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 14; AlCase_2 =:= 15; AlCase_2 =:= 16; AlCase_2 =:= 19; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33; AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36; AlCase_2 =:= 37; AlCase_2 =:= 38; AlCase_2 =:= 40; AlCase_2 =:= 42; AlCase_2 =:= 44; AlCase_2 =:= 56; AlCase_2 =:= 57; AlCase_2 =:= 58; AlCase_2 =:= 61; AlCase_2 =:= 62; AlCase_2 =:= 67; AlCase_2 =:= 69; AlCase_2 =:= 70; AlCase_2 =:= 77; AlCase_2 =:= 78; AlCase_2 =:= 80; AlCase_2 =:= 84; AlCase_2 =:= 93; AlCase_2 =:= 120; AlCase_2 =:= 132; AlCase_2 =:= 135; AlCase_2 =:= 137; AlCase_2 =:= 138; AlCase_2 =:= 207; AlCase_2 =:= 139; AlCase_2 =:= 141; AlCase_2 =:= 143; AlCase_2 =:= 148; AlCase_2 =:= 163; AlCase_2 =:= 183; AlCase_2 =:= 187; AlCase_2 =:= 189; AlCase_2 =:= 245; AlCase_2 =:= 246; AlCase_2 =:= 247 -> al_wrap((1 bsl (al_nth(1, Ins) band 63)));
        AlCase_3 when AlCase_3 =:= 76; AlCase_3 =:= 140; AlCase_3 =:= 145 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        52 -> 4;
        AlCase_4 when AlCase_4 =:= 63; AlCase_4 =:= 64; AlCase_4 =:= 65; AlCase_4 =:= 66; AlCase_4 =:= 238 -> 5;
        _ -> 65535
    end.

%% Clear bit `r` from a 16-bit GPR mask.
% local
xa_be_x64_ext_clr(M, R) ->
    (M band (65535 bxor al_wrap((1 bsl (R band 63))))).

%% Update straight-line `(u8 . (u16 . lo))` value-range bitmasks across `ins` (reset at labels/calls).
% local
xa_be_x64_ext_step_u16m(Ins, U8, U16, Lo) ->
    Op = al_car(Ins),
    case ((Op =:= 0) orelse (Op =:= 9) orelse (Op =:= 59) orelse (Op =:= 60)) of
        true -> [0, 0, 0];
        false -> case ((Op =:= 38) orelse (Op =:= 40)) of
            true -> B = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
            [(U8 bor B), (U16 bor B), (Lo bor B)];
            false -> case ((Op =:= 31) andalso
                is_number(al_nth(2, Ins)) andalso
                (al_nth(2, Ins) >= 0) andalso
                (al_nth(2, Ins) =< 65535)) of
                true -> D = al_car(al_cdr(Ins)),
                B_1 = al_wrap((1 bsl (D band 63))),
                K = al_nth(2, Ins),
                [
                    case (K =< 255) of
                        true -> (U8 bor B_1);
                        false -> xa_be_x64_ext_clr(U8, D)
                    end,
                    (U16 bor B_1),
                    case (K =< 60000) of
                        true -> (Lo bor B_1);
                        false -> xa_be_x64_ext_clr(Lo, D)
                    end
                ];
                false -> case ((Op =:= 34) andalso
                    (al_nth(2, Ins) =:= 8) andalso
                    (not ((U8 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                    true -> D_1 = al_car(al_cdr(Ins)),
                    B_2 = al_wrap((1 bsl (D_1 band 63))),
                    [xa_be_x64_ext_clr(U8, D_1), (U16 bor B_2), xa_be_x64_ext_clr(Lo, D_1)];
                    false -> case ((Op =:= 25) andalso
                        (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0)) andalso
                        (not ((U16 band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0))) of
                        true -> D_2 = al_car(al_cdr(Ins)),
                        [xa_be_x64_ext_clr(U8, D_2), (U16 bor al_wrap((1 bsl (D_2 band 63)))), xa_be_x64_ext_clr(Lo, D_2)];
                        false -> case ((Op =:= 33) andalso
                            (al_nth(2, Ins) =:= 65535) andalso
                            (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                            true -> D_3 = al_car(al_cdr(Ins)),
                            [xa_be_x64_ext_clr(U8, D_3), (U16 bor al_wrap((1 bsl (D_3 band 63)))), xa_be_x64_ext_clr(Lo, D_3)];
                            false -> case ((Op =:= 32) andalso
                                is_number(al_nth(2, Ins)) andalso
                                (al_nth(2, Ins) >= 0) andalso
                                (al_nth(2, Ins) =< 65535) andalso
                                (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                                true -> D_4 = al_car(al_cdr(Ins)),
                                [xa_be_x64_ext_clr(U8, D_4), (U16 bor al_wrap((1 bsl (D_4 band 63)))), xa_be_x64_ext_clr(Lo, D_4)];
                                false -> case (Op =:= 1) of
                                    true -> D_5 = al_car(al_cdr(Ins)),
                                    S = al_nth(2, Ins),
                                    Bd = al_wrap((1 bsl (D_5 band 63))),
                                    Bs = al_wrap((1 bsl (S band 63))),
                                    [
                                        case ((U8 band Bs) =:= 0) of
                                            true -> xa_be_x64_ext_clr(U8, D_5);
                                            false -> (U8 bor Bd)
                                        end,
                                        case ((U16 band Bs) =:= 0) of
                                            true -> xa_be_x64_ext_clr(U16, D_5);
                                            false -> (U16 bor Bd)
                                        end,
                                        case ((Lo band Bs) =:= 0) of
                                            true -> xa_be_x64_ext_clr(Lo, D_5);
                                            false -> (Lo bor Bd)
                                        end
                                    ];
                                    false -> case ((Op =:= 14) andalso
                                        is_number(al_nth(3, Ins)) andalso
                                        (al_nth(3, Ins) >= 0) andalso
                                        (al_nth(3, Ins) =< 4096) andalso
                                        (not ((Lo band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0))) of
                                        true -> D_6 = al_car(al_cdr(Ins)),
                                        B_3 = al_wrap((1 bsl (D_6 band 63))),
                                        [xa_be_x64_ext_clr(U8, D_6), (U16 bor B_3), xa_be_x64_ext_clr(Lo, D_6)];
                                        false -> Km = (65535 bxor xa_be_x64_ext_def_mask(Ins)),
                                        [(U8 band Km), (U16 band Km), (Lo band Km)]
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Fold 16-bit byte-swap `(shr v 8) | ((shl v 8) & 0xff00)` into `(1 a v) (138 a) (35 a 16)` when `v` is proven u16.
% local
xa_be_x64_ext_bs16_loop(Xs, LtM, Lrc, U8, U16, Lo, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 28) andalso
                (al_car(al_cdr(Ins)) =:= al_nth(2, Ins)) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                (al_car(al_cdr(al_car(R1))) =:= "s") andalso
                al_pairp(al_cdr(R1)) andalso
                (al_car(al_car(al_cdr(R1))) =:= 10) andalso
                (al_car(al_cdr(al_car(al_cdr(R1)))) =:= al_car(al_cdr(Ins))) andalso
                is_number(al_nth(2, al_car(al_cdr(R1)))) andalso
                (al_nth(2, al_car(al_cdr(R1))) >= 0) andalso
                (al_nth(2, al_car(al_cdr(R1))) =< 60000) andalso
                al_pairp(al_cdr(al_cdr(R1))) andalso
                ((al_car(al_car(al_cdr(al_cdr(R1)))) =:= 5) orelse (al_car(al_car(al_cdr(al_cdr(R1)))) =:= 6)) andalso
                (al_car(al_cdr(al_car(al_cdr(al_cdr(R1))))) =:= "g")) of
                true -> B = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
                xa_be_x64_ext_bs16_loop(
                    al_cdr(al_cdr(al_cdr(R1))),
                    LtM,
                    Lrc,
                    U8,
                    (U16 bor B),
                    (Lo bor B),
                    [al_car(al_cdr(al_cdr(R1))) | [al_car(al_cdr(R1)) | [al_car(R1) | al_cons(Ins, Acc)]]]
                );
                false -> case ((Op =:= 10) andalso
                    is_number(al_nth(2, Ins)) andalso
                    (al_nth(2, Ins) >= 65535) andalso
                    (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0)) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                    (al_car(al_cdr(al_car(R1))) =:= "a") andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16))) of
                    true -> xa_be_x64_ext_bs16_loop(al_cdr(R1), LtM, Lrc, U8, U16, Lo, Acc);
                    false -> case ((Op =:= 56) andalso
                        (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                        (not al_null(xa_be_x64_ext_match_csum_fold(Ins, R1, Lrc)))) of
                        true -> Mf = xa_be_x64_ext_match_csum_fold(Ins, R1, Lrc),
                        Res = al_nth(0, Mf),
                        Oth = al_nth(1, Mf),
                        HasCl = al_nth(4, Mf),
                        xa_be_x64_ext_bs16_loop(
                            al_nth(2, Mf),
                            LtM,
                            Lrc,
                            case al_truthy(HasCl) of
                                true -> 0;
                                false -> xa_be_x64_ext_clr(xa_be_x64_ext_clr(U8, Res), Oth)
                            end,
                            case al_truthy(HasCl) of
                                true -> al_wrap((1 bsl (Res band 63)));
                                false -> (xa_be_x64_ext_clr(U16, Oth) bor al_wrap((1 bsl (Res band 63))))
                            end,
                            case al_truthy(HasCl) of
                                true -> 0;
                                false -> xa_be_x64_ext_clr(xa_be_x64_ext_clr(Lo, Res), Oth)
                            end,
                            (al_nth(3, Mf) ++ Acc)
                        );
                        false -> case ((Op =:= 1) andalso
                            (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                            (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                            (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                            (not ((U16 band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0)) andalso
                            (is_list(R1) andalso R1 =/= []) andalso
                            (al_car(R1) =:= [35, al_car(al_cdr(Ins)), 8]) andalso
                            al_pairp(al_cdr(R1)) andalso
                            (al_car(al_cdr(R1)) =:= [34, al_nth(2, Ins), 8]) andalso
                            al_pairp(al_cdr(al_cdr(R1))) andalso
                            (al_car(al_cdr(al_cdr(R1))) =:= [31, al_nth(2, Ins), 65280]) andalso
                            al_pairp(al_cdr(al_cdr(al_cdr(R1)))) andalso
                            (al_car(al_cdr(al_cdr(al_cdr(R1)))) =:= [25, al_car(al_cdr(Ins)), al_nth(2, Ins)]) andalso
                            al_truthy(xa_be_x64_pp_overwrites_soon_p(al_nth(2, Ins), al_cdr(al_cdr(al_cdr(al_cdr(R1)))), LtM, 20)) andalso
                            al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(al_cdr(al_cdr(al_cdr(R1)))), 16))) of
                            true -> A = al_car(al_cdr(Ins)),
                            V = al_nth(2, Ins),
                            xa_be_x64_ext_bs16_loop(
                                al_cdr(al_cdr(al_cdr(al_cdr(R1)))),
                                LtM,
                                Lrc,
                                xa_be_x64_ext_clr(U8, A),
                                (U16 bor al_wrap((1 bsl (A band 63)))),
                                xa_be_x64_ext_clr(Lo, A),
                                [[35, A, 16] | [[138, A] | al_cons([1, A, V], Acc)]]
                            );
                            false -> case ((Op =:= 1) andalso
                                (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                                (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                                (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                                (not ((U16 band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0)) andalso
                                (is_list(R1) andalso R1 =/= []) andalso
                                (al_car(R1) =:= [35, al_car(al_cdr(Ins)), 8]) andalso
                                al_pairp(al_cdr(R1)) andalso
                                (al_car(al_car(al_cdr(R1))) =:= 1) andalso
                                (al_nth(2, al_car(al_cdr(R1))) =:= al_nth(2, Ins)) andalso
                                al_truthy(begin
                                    A_1 = al_car(al_cdr(Ins)),
                                    V_1 = al_nth(2, Ins),
                                    B_1 = al_car(al_cdr(al_car(al_cdr(R1)))),
                                    R3 = al_cdr(al_cdr(R1)),
                                    case (not (B_1 =:= A_1)) of
                                        true ->
                                            case (not (B_1 =:= V_1)) of
                                                true ->
                                                    case (not (B_1 =:= 4)) of
                                                        true ->
                                                            case (not (B_1 =:= 5)) of
                                                                true ->
                                                                    case (is_list(R3) andalso R3 =/= []) of
                                                                        true ->
                                                                            case (al_car(R3) =:= [34, B_1, 8]) of
                                                                                true ->
                                                                                    case al_pairp(al_cdr(R3)) of
                                                                                        true ->
                                                                                            case (al_car(al_cdr(R3)) =:= [31, B_1, 65280]) of
                                                                                                true ->
                                                                                                    case al_pairp(al_cdr(al_cdr(R3))) of
                                                                                                        true ->
                                                                                                            case (al_car(al_cdr(al_cdr(R3))) =:= [25, A_1, B_1]) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_x64_pp_overwrites_soon_p(B_1, al_cdr(al_cdr(al_cdr(R3))), LtM, 20)) of
                                                                                                                        true ->
                                                                                                                            xa_be_x64_pp_flags_dead_p(al_cdr(al_cdr(al_cdr(R3))), 16);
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
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                                end)) of
                                true -> A_2 = al_car(al_cdr(Ins)),
                                V_2 = al_nth(2, Ins),
                                Tail = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                                xa_be_x64_ext_bs16_loop(
                                    Tail,
                                    LtM,
                                    Lrc,
                                    xa_be_x64_ext_clr(U8, A_2),
                                    (U16 bor al_wrap((1 bsl (A_2 band 63)))),
                                    xa_be_x64_ext_clr(Lo, A_2),
                                    [[35, A_2, 16] | [[138, A_2] | al_cons([1, A_2, V_2], Acc)]]
                                );
                                false -> St = xa_be_x64_ext_step_u16m(Ins, U8, U16, Lo),
                                xa_be_x64_ext_bs16_loop(
                                    R1,
                                    LtM,
                                    Lrc,
                                    al_nth(0, St),
                                    al_nth(1, St),
                                    al_nth(2, St),
                                    al_cons(Ins, Acc)
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Match 4-instruction 16-bit fold step `(1 dst src) (31 dst 65535) (35 src 16) (23 dst src)`; returns `(rev-4 . tail)`.
% local
xa_be_x64_ext_match_f16(Xs, Dst, Src) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso
        (al_car(Xs) =:= [1, Dst, Src]) andalso
        al_pairp(al_cdr(Xs)) andalso
        (al_car(al_cdr(Xs)) =:= [31, Dst, 65535]) andalso
        al_pairp(al_cdr(al_cdr(Xs))) andalso
        (al_car(al_cdr(al_cdr(Xs))) =:= [35, Src, 16]) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Xs)))) andalso
        (al_car(al_cdr(al_cdr(al_cdr(Xs)))) =:= [23, Dst, Src])) of
        true -> al_cons([al_car(al_cdr(al_cdr(al_cdr(Xs)))), al_car(al_cdr(al_cdr(Xs))), al_car(al_cdr(Xs)), al_car(Xs)], al_cdr(al_cdr(al_cdr(al_cdr(Xs)))));
        false -> nil
    end.

%% Match full 64->16-bit 1's-complement fold `(56 d s) (35 s 32) (23 d s)` + 3x `f16` steps (+ optional `xor 0xffff`
%% and single-reference `jne L; mov s, 65535; (0 L)` clamp). Returns `(list res other tail rev has-cl)` or nil.
% local
xa_be_x64_ext_match_csum_fold(Ins, R1, Lrc) ->
    D = al_car(al_cdr(Ins)),
    S = al_nth(2, Ins),
    case (not ((is_list(R1) andalso R1 =/= []) andalso
        (al_car(R1) =:= [35, S, 32]) andalso
        al_pairp(al_cdr(R1)) andalso
        (al_car(al_cdr(R1)) =:= [23, D, S]))) of
        true -> nil;
        false ->
            P0 = [al_car(al_cdr(R1)), al_car(R1), Ins],
            M1 = xa_be_x64_ext_match_f16(al_cdr(al_cdr(R1)), S, D),
            case (M1 =:= nil orelse M1 =:= []) of
                true -> nil;
                false ->
                    M2 = xa_be_x64_ext_match_f16(al_cdr(M1), D, S),
                    case (M2 =:= nil orelse M2 =:= []) of
                        true -> nil;
                        false ->
                            M3 = xa_be_x64_ext_match_f16(al_cdr(M2), S, D),
                            case (M3 =:= nil orelse M3 =:= []) of
                                true -> nil;
                                false ->
                                    Acc0 = (al_car(M3) ++ (al_car(M2) ++ (al_car(M1) ++ P0))),
                                    T0 = al_cdr(M3),
                                    HasX = ((is_list(T0) andalso T0 =/= []) andalso (al_car(T0) =:= [33, S, 65535])),
                                    Acc1 = case al_truthy(HasX) of
                                        true -> al_cons(al_car(T0), Acc0);
                                        false -> Acc0
                                    end,
                                    T1 = case al_truthy(HasX) of
                                        true -> al_cdr(T0);
                                        false -> T0
                                    end,
                                    HasCl = case al_truthy(HasX) of
                                        true ->
                                            ((is_list(T1) andalso T1 =/= []) andalso
                                                ((al_car(al_car(T1)) =:= 5) orelse (al_car(al_car(T1)) =:= 6)) andalso
                                                (al_car(al_cdr(al_car(T1))) =:= "ne") andalso
                                                al_pairp(al_cdr(T1)) andalso
                                                (al_car(al_cdr(T1)) =:= [4, S, 65535]) andalso
                                                al_pairp(al_cdr(al_cdr(T1))) andalso
                                                (al_car(al_cdr(al_cdr(T1))) =:= [0, al_nth(2, al_car(T1))]) andalso
                                                (case maps:is_key(al_nth(2, al_car(T1)), Lrc) of
                                                    true -> maps:get(al_nth(2, al_car(T1)), Lrc, nil);
                                                    false -> 0
                                                end =:= 1));
                                        false -> nil
                                    end,
                                    case al_truthy(HasCl) of
                                        true ->
                                            [
                                                S,
                                                D,
                                                al_cdr(al_cdr(al_cdr(T1))),
                                                [al_car(al_cdr(al_cdr(T1))) | [al_car(al_cdr(T1)) | al_cons(al_car(T1), Acc1)]],
                                                true
                                            ];
                                        false -> [S, D, T1, Acc1, nil]
                                    end
                            end
                    end
            end
    end.

%% Fold `(4 m 4294967295)` (`0xffffffff`) followed by 1..2 32-bit zero-extension masks (`(1 d s) (26 d m)` and/or
%% `(26 m s2)`) into zero-extending 32-bit `mov r32, r32` (`56`), dropping `(4 m 0xffffffff)` when `m` dies.
% local
xa_be_x64_ext_try_zext32(Ins, R1, LtM) ->
    M = al_car(al_cdr(Ins)),
    case ((M =:= 4) orelse
        (M =:= 5) orelse
        (not (al_nth(2, Ins) =:= 4294967295)) orelse
        (R1 =:= nil orelse R1 =:= [])) of
        true -> nil;
        false ->
            I1 = al_car(R1),
            R2 = al_cdr(R1),
            case ((al_car(I1) =:= 1) andalso
                (not (al_car(al_cdr(I1)) =:= M)) andalso
                (not (al_nth(2, I1) =:= M)) andalso
                (not (al_car(al_cdr(I1)) =:= 4)) andalso
                (not (al_car(al_cdr(I1)) =:= 5)) andalso
                (is_list(R2) andalso R2 =/= []) andalso
                (al_car(al_car(R2)) =:= 26) andalso
                (al_car(al_cdr(al_car(R2))) =:= al_car(al_cdr(I1))) andalso
                (al_nth(2, al_car(R2)) =:= M) andalso
                al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R2), 16))) of
                true -> D = al_car(al_cdr(I1)),
                S = al_nth(2, I1),
                Tail = al_cdr(R2),
                P2 = xa_be_x64_ext_scan_zext32_second(M, Tail, LtM, 4, nil),
                case (not (P2 =:= nil orelse P2 =:= [])) of
                    true -> al_cons(xa_append_fast(al_car(P2), [[56, D, S]]), al_cdr(P2));
                    false -> case al_truthy(xa_be_x64_pp_overwrites_soon_p(M, Tail, LtM, 12)) of
                        true -> al_cons([[56, D, S]], Tail);
                        false -> nil
                    end
                end;
                false -> case ((al_car(I1) =:= 26) andalso
                    (al_car(al_cdr(I1)) =:= M) andalso
                    (not (al_nth(2, I1) =:= M)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(R2, 16))) of
                    true -> al_cons([[56, M, al_nth(2, I1)]], R2);
                    false -> nil
                end
            end
    end.

%% Scan up to `fuel` `m`-free instructions for `(26 m s2)` (flags dead afterward) to replace with `(56 m s2)`.
% local
% -spec xa_be_x64_ext_scan_zext32_second(any(), any(), any(), integer(), any()) -> any().
xa_be_x64_ext_scan_zext32_second(M, Xs, LtM, Fuel, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rest = al_cdr(Xs),
            case ((Op =:= 26) andalso
                (al_car(al_cdr(Ins)) =:= M) andalso
                (not (al_nth(2, Ins) =:= M)) andalso
                al_truthy(xa_be_x64_pp_flags_dead_p(Rest, 16))) of
                true -> al_cons(al_cons([56, M, al_nth(2, Ins)], Acc), Rest);
                false -> case (((Op =:= 35) orelse (Op =:= 34) orelse (Op =:= 36) orelse (Op =:= 11) orelse (Op =:= 12)) andalso
                    (not (al_car(al_cdr(Ins)) =:= M))) of
                    true -> xa_be_x64_ext_scan_zext32_second(M, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                    false -> case (((Op =:= 23) orelse (Op =:= 24) orelse (Op =:= 25) orelse (Op =:= 27) orelse (Op =:= 1)) andalso
                        (not (al_car(al_cdr(Ins)) =:= M)) andalso
                        (not (al_nth(2, Ins) =:= M))) of
                        true -> xa_be_x64_ext_scan_zext32_second(M, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                        false -> nil
                    end
                end
            end
    end.

%% Fold `(4 m 0xffffffff)` + `and` into `(56 d s)` and drop local duplicate `(22 a b) (5/6 cc trap)` bounds checks.
% local
xa_be_x64_ext_zext_dup_loop(Xs, LtM, PA, PB, PCc, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 4) andalso (not al_null(xa_be_x64_ext_try_zext32(Ins, R1, LtM)))) of
                true -> M = xa_be_x64_ext_try_zext32(Ins, R1, LtM),
                xa_be_x64_ext_zext_dup_loop(al_cdr(M), LtM, -1, -1, "", (al_car(M) ++ Acc));
                false -> case ((Op =:= 22) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                    al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, al_car(R1)), LtM))) of
                    true -> A = al_car(al_cdr(Ins)),
                    B = al_nth(2, Ins),
                    Cc = al_car(al_cdr(al_car(R1))),
                    case ((A =:= PA) andalso
                        (B =:= PB) andalso
                        (Cc =:= PCc) andalso
                        al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16))) of
                        true -> xa_be_x64_ext_zext_dup_loop(al_cdr(R1), LtM, PA, PB, PCc, Acc);
                        false -> xa_be_x64_ext_zext_dup_loop(al_cdr(R1), LtM, A, B, Cc, [al_car(R1) | al_cons(Ins, Acc)])
                    end;
                    false -> case ((Op =:= 0) orelse
                        (Op =:= 5) orelse
                        (Op =:= 6) orelse
                        (Op =:= 7) orelse
                        (Op =:= 8) orelse
                        (Op =:= 9) orelse
                        (Op =:= 21) orelse
                        (Op =:= 59) orelse
                        (Op =:= 60)) of
                        true -> xa_be_x64_ext_zext_dup_loop(R1, LtM, -1, -1, "", al_cons(Ins, Acc));
                        false -> Dm = xa_be_x64_ext_def_mask(Ins),
                        Keep = ((PA >= 0) andalso
                            ((Dm band al_wrap((1 bsl (PA band 63)))) =:= 0) andalso
                            ((Dm band al_wrap((1 bsl (PB band 63)))) =:= 0)),
                        xa_be_x64_ext_zext_dup_loop(
                            R1,
                            LtM,
                            case al_truthy(Keep) of
                                true -> PA;
                                false -> -1
                            end,
                            case al_truthy(Keep) of
                                true -> PB;
                                false -> -1
                            end,
                            case al_truthy(Keep) of
                                true -> PCc;
                                false -> ""
                            end,
                            al_cons(Ins, Acc)
                        )
                    end
                end
            end
    end.

%% Extended post-liveness micro-peepholes for `single-ret-p` functions (u16-join/pair, lea+mem, bs16, zext32, dup-cmp).
%% Fails closed if the function contains any indirect register jump (`op 60`).
xa_be_x64_pp_ext_pass(Ir) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse al_truthy(xa_be_x64_ext_has_indirect_p(Ir))) of
        true -> Ir;
        false ->
            Lt1 = xa_be_x64_pp_lbl_tails(Ir, #{}),
            Lrc1 = xa_be_x64_ext_lbl_refs(Ir, #{}),
            Ir1 = xa_be_x64_ext_u16_lea_loop(Ir, Lt1, Lrc1, nil),
            Lt2 = xa_be_x64_pp_lbl_tails(Ir1, #{}),
            Ir2 = xa_be_x64_ext_u16_pair_loop(Ir1, Lt2, nil),
            Lt3 = xa_be_x64_pp_lbl_tails(Ir2, #{}),
            Lrc3 = xa_be_x64_ext_lbl_refs(Ir2, #{}),
            Ir3 = xa_be_x64_ext_bs16_loop(Ir2, Lt3, Lrc3, 0, 0, 0, nil),
            Lt4 = xa_be_x64_pp_lbl_tails(Ir3, #{}),
            xa_be_x64_ext_zext_dup_loop(Ir3, Lt4, -1, -1, "", nil)
    end.

%% Mark every `[rbp+off]` slot touched by non-64-bit, address-taking, or overlapping accesses as ineligible.
%% Fails closed (`nil`) if any body op writes `rbp`/`rsp` or reads/escapes `rbp` (5) or `rsp` (4) outside epilogue.
% local
xa_be_x64_sp_scan_rbp(Xs, BadM, OffsM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(BadM, OffsM);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5)) of
                true -> case ((al_car(al_cdr(Ins)) =:= 5) orelse (al_car(al_cdr(Ins)) =:= 4)) of
                    true -> nil;
                    false ->
                        Off = al_nth(3, Ins),
                        xa_be_x64_sp_scan_rbp(
                            al_cdr(Xs),
                            case ((Off >= -8) orelse (not ((Off band 7) =:= 0))) of
                                true -> al_put(BadM, Off, true);
                                false -> BadM
                            end,
                            al_put(OffsM, Off, al_wrap((case maps:is_key(Off, OffsM) of
                                true -> maps:get(Off, OffsM, nil);
                                false -> 0
                            end + 1)))
                        )
                end;
                false -> case (((Op =:= 3) orelse (Op =:= 142)) andalso (al_nth(1, Ins) =:= 5)) of
                    true -> case ((Op =:= 3) andalso ((al_nth(3, Ins) =:= 5) orelse (al_nth(3, Ins) =:= 4))) of
                        true -> nil;
                        false ->
                            Off_1 = al_nth(2, Ins),
                            xa_be_x64_sp_scan_rbp(
                                al_cdr(Xs),
                                case ((Off_1 >= -8) orelse (not ((Off_1 band 7) =:= 0))) of
                                    true -> al_put(BadM, Off_1, true);
                                    false -> BadM
                                end,
                                al_put(OffsM, Off_1, al_wrap((case maps:is_key(Off_1, OffsM) of
                                    true -> maps:get(Off_1, OffsM, nil);
                                    false -> 0
                                end + 1)))
                            )
                    end;
                    false -> case ((Ins =:= [18, 5]) orelse
                        (Ins =:= [19, 5]) orelse
                        (Ins =:= [1, 5, 4]) orelse
                        (Ins =:= [1, 4, 5])) of
                        true -> xa_be_x64_sp_scan_rbp(al_cdr(Xs), BadM, OffsM);
                        false -> case (al_truthy(xa_be_x64_sp_mentions_reg_p(Ins, 5)) orelse
                            al_truthy(xa_be_x64_sp_mentions_reg_p(Ins, 4))) of
                            true -> nil;
                            false -> xa_be_x64_sp_scan_rbp(al_cdr(Xs), BadM, OffsM)
                        end
                    end
                end
            end
    end.

%% True when `ins` uses GPR `r` in any explicit operand position (conservative `t` on unknown ops).
% local
xa_be_x64_sp_mentions_reg_p(Ins, R) ->
    Op = al_car(Ins),
    case ((Op =:= 0) orelse
        (Op =:= 5) orelse
        (Op =:= 6) orelse
        (Op =:= 7) orelse
        (Op =:= 8) orelse
        (Op =:= 9) orelse
        (Op =:= 20) orelse
        (Op =:= 21) orelse
        (Op =:= 50) orelse
        (Op =:= 51) orelse
        (Op =:= 52) orelse
        (Op =:= 75) orelse
        (Op =:= 186) orelse
        (Op =:= 191)) of
        true -> nil;
        false -> case ((Op =:= 1) orelse
            (Op =:= 2) orelse
            (Op =:= 14) orelse
            (Op =:= 22) orelse
            (Op =:= 23) orelse
            (Op =:= 24) orelse
            (Op =:= 25) orelse
            (Op =:= 26) orelse
            (Op =:= 27) orelse
            (Op =:= 28) orelse
            (Op =:= 29) orelse
            (Op =:= 30) orelse
            (Op =:= 37) orelse
            (Op =:= 38) orelse
            (Op =:= 56) orelse
            (Op =:= 69) orelse
            (Op =:= 77) orelse
            (Op =:= 78) orelse
            (Op =:= 135) orelse
            (Op =:= 139) orelse
            (Op =:= 143) orelse
            (Op =:= 245) orelse
            (Op =:= 163) orelse
            (Op =:= 189)) of
            true -> ((al_nth(1, Ins) =:= R) orelse (al_nth(2, Ins) =:= R));
            false -> case ((Op =:= 3) orelse
                (Op =:= 39) orelse
                (Op =:= 72) orelse
                (Op =:= 73) orelse
                (Op =:= 74) orelse
                (Op =:= 136) orelse
                (Op =:= 144)) of
                true -> ((al_nth(1, Ins) =:= R) orelse (al_nth(3, Ins) =:= R));
                false -> case ((Op =:= 4) orelse
                    (Op =:= 10) orelse
                    (Op =:= 11) orelse
                    (Op =:= 12) orelse
                    (Op =:= 13) orelse
                    (Op =:= 15) orelse
                    (Op =:= 16) orelse
                    (Op =:= 18) orelse
                    (Op =:= 19) orelse
                    (Op =:= 31) orelse
                    (Op =:= 32) orelse
                    (Op =:= 33) orelse
                    (Op =:= 34) orelse
                    (Op =:= 35) orelse
                    (Op =:= 36) orelse
                    (Op =:= 57) orelse
                    (Op =:= 58) orelse
                    (Op =:= 61) orelse
                    (Op =:= 62) orelse
                    (Op =:= 63) orelse
                    (Op =:= 64) orelse
                    (Op =:= 65) orelse
                    (Op =:= 66) orelse
                    (Op =:= 238) orelse
                    (Op =:= 67) orelse
                    (Op =:= 70) orelse
                    (Op =:= 137) orelse
                    (Op =:= 138) orelse
                    (Op =:= 207) orelse
                    (Op =:= 141) orelse
                    (Op =:= 142) orelse
                    (Op =:= 183)) of
                    true -> (al_nth(1, Ins) =:= R);
                    false -> case ((Op =:= 40) orelse
                        (Op =:= 41) orelse
                        (Op =:= 42) orelse
                        (Op =:= 43) orelse
                        (Op =:= 44) orelse
                        (Op =:= 45) orelse
                        (Op =:= 120) orelse
                        (Op =:= 148) orelse
                        (Op =:= 187) orelse
                        (Op =:= 188) orelse
                        (Op =:= 190) orelse
                        (Op =:= 246) orelse
                        (Op =:= 247) orelse
                        (Op =:= 248)) of
                        true -> ((al_nth(1, Ins) =:= R) orelse (al_nth(2, Ins) =:= R) orelse (al_nth(3, Ins) =:= R));
                        false -> case ((Op =:= 76) orelse (Op =:= 145)) of
                            true -> ((al_nth(2, Ins) =:= R) orelse (al_nth(3, Ins) =:= R));
                            false -> case ((Op =:= 17) orelse (Op =:= 140)) of
                                true -> (al_nth(2, Ins) =:= R);
                                false -> true
                            end
                        end
                    end
                end
            end
        end
    end.

%% Index instructions into a vector and map each local label `(0 L)` to its vector index.
% local
xa_be_x64_sp_index_ir(Xs, Idx, LblM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(al_apply(vec, lists:reverse(Acc)), LblM);
        false ->
            Ins = al_car(Xs),
            Lm1 = case (al_car(Ins) =:= 0) of
                true -> al_put(LblM, al_nth(1, Ins), Idx);
                false -> LblM
            end,
            xa_be_x64_sp_index_ir(al_cdr(Xs), al_wrap((Idx + 1)), Lm1, al_cons(Ins, Acc))
    end.

%% Count definitions of each callee-saved GPR (`3, 12, 13, 14, 15`) across `v` (outside prologue/epilogue saves and direct calls).
% local
xa_be_x64_sp_cs_defs(V, I, N, SaveOffM, CntM, IdxM) ->
    case (I >= N) of
        true -> al_cons(CntM, IdxM);
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= 9) orelse
                ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso maps:is_key(al_nth(3, Ins), SaveOffM))) of
                true -> xa_be_x64_sp_cs_defs(V, al_wrap((I + 1)), N, SaveOffM, CntM, IdxM);
                false ->
                    Dm = (xa_be_x64_ext_def_mask(Ins) band 61448),
                    case (Dm =:= 0) of
                        true -> xa_be_x64_sp_cs_defs(V, al_wrap((I + 1)), N, SaveOffM, CntM, IdxM);
                        false ->
                            C1 = xa_be_x64_sp_add_cs_bits(Dm, CntM, [3, 12, 13, 14, 15]),
                            Ix1 = xa_be_x64_sp_set_cs_idx(Dm, I, IdxM, [3, 12, 13, 14, 15]),
                            xa_be_x64_sp_cs_defs(V, al_wrap((I + 1)), N, SaveOffM, C1, Ix1)
                    end
            end
    end.

%% Increment def counts for callee-saved regs set in bitmask `dm`.
% local
xa_be_x64_sp_add_cs_bits(Dm, M, Rs) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> M;
        false ->
            R = al_car(Rs),
            xa_be_x64_sp_add_cs_bits(
                Dm,
                case ((Dm band al_wrap((1 bsl (R band 63)))) =:= 0) of
                    true -> M;
                    false ->
                        al_put(M, R, al_wrap((case maps:is_key(R, M) of
                    true -> maps:get(R, M, nil);
                    false -> 0
                end + 1)))
                end,
                al_cdr(Rs)
            )
    end.

%% Record instruction index `i` for callee-saved regs set in bitmask `dm`.
% local
xa_be_x64_sp_set_cs_idx(Dm, I, M, Rs) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> M;
        false ->
            R = al_car(Rs),
            xa_be_x64_sp_set_cs_idx(
                Dm,
                I,
                case ((Dm band al_wrap((1 bsl (R band 63)))) =:= 0) of
                    true -> M;
                    false -> al_put(M, R, I)
                end,
                al_cdr(Rs)
            )
    end.

%% Exact 2-state `(idx . dirty)` BFS from `store-idx + 1` proving zero writes to callee-saved reg `xreg` occur on
%% any CFG path from `store-idx` to any load `(2 _ 5 off)` (stopping at re-definition `store-idx`, `ret`, or traps).
% local
xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Work, Vis) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> true;
        false ->
            St = al_car(Work),
            I = al_car(St),
            Dirty = al_cdr(St),
            Key = (al_wrap((I bsl 1)) bor Dirty),
            Rest = al_cdr(Work),
            case ((I < 0) orelse (I >= N) orelse (I =:= StoreIdx) orelse maps:is_key(Key, Vis)) of
                true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis);
                false -> Vis1 = al_put(Vis, Key, true),
                Ins = al_at(V, I),
                Op = al_car(Ins),
                case ((Dirty =:= 1) andalso
                    (Op =:= 2) andalso
                    (al_nth(2, Ins) =:= 5) andalso
                    (al_nth(3, Ins) =:= Off)) of
                    true -> nil;
                    false -> case ((Op =:= 60) orelse
                        (Op =:= 59) orelse
                        (Op =:= 46) orelse
                        (Op =:= 47) orelse
                        (Op =:= 48) orelse
                        (Op =:= 49)) of
                        true -> nil;
                        false -> case (Op =:= 21) of
                            true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis1);
                            false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                                true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis1);
                                false -> case ((Op =:= 9) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                                    true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis1);
                                    false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                        true -> Tgt = case maps:is_key(al_nth(1, Ins), LblM) of
                                            true -> maps:get(al_nth(1, Ins), LblM, nil);
                                            false -> -1
                                        end,
                                        case (Tgt < 0) of
                                            true -> nil;
                                            false -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, al_cons(al_cons(Tgt, Dirty), Rest), Vis1)
                                        end;
                                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                            true -> Tgt_1 = al_nth(2, Ins),
                                            case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                                                true -> xa_be_x64_sp_x_clean_p(
                                                    V,
                                                    N,
                                                    LblM,
                                                    StoreIdx,
                                                    Off,
                                                    Xreg,
                                                    al_cons(al_cons(al_wrap((I + 1)), Dirty), Rest),
                                                    Vis1
                                                );
                                                false -> case maps:is_key(Tgt_1, LblM) of
                                                    true -> xa_be_x64_sp_x_clean_p(
                                                        V,
                                                        N,
                                                        LblM,
                                                        StoreIdx,
                                                        Off,
                                                        Xreg,
                                                        [al_cons(maps:get(Tgt_1, LblM, nil), Dirty) | al_cons(al_cons(al_wrap((I + 1)), Dirty), Rest)],
                                                        Vis1
                                                    );
                                                    false -> nil
                                                end
                                            end;
                                            false -> WritesX = ((not (Op =:= 9)) andalso
                                                (not ((xa_be_x64_ext_def_mask(Ins) band al_wrap((1 bsl (Xreg band 63)))) =:= 0))),
                                            D1 = case al_truthy(WritesX) of
                                                true -> 1;
                                                false -> Dirty
                                            end,
                                            xa_be_x64_sp_x_clean_p(
                                                V,
                                                N,
                                                LblM,
                                                StoreIdx,
                                                Off,
                                                Xreg,
                                                al_cons(al_cons(al_wrap((I + 1)), D1), Rest),
                                                Vis1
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

%% Inspect spill slot `off` in body vector `v`: returns `(list kind store-idx base-r x-r disp)` where `kind` is
%% `'remat` (delete store, emit `lea disp(base-r, x-r, 1)`) or `'fold` (fold `base-r` into store), or nil.
% local
xa_be_x64_sp_check_add_slot(V, N, LblM, LtM, Off, CsCnt, CsIdx) ->
    St = xa_be_x64_sp_scan_slot_uses(V, 0, N, LtM, Off, -1, 0, -1, 0),
    case ((St =:= nil orelse St =:= []) orelse
        (not (al_nth(1, St) =:= 1)) orelse
        (al_nth(3, St) =< 0) orelse
        (al_nth(2, St) < 0)) of
        true -> nil;
        false ->
            Sidx = al_nth(0, St),
            BaseR = al_nth(2, St),
            case ((Sidx =< 0) orelse
                (not (case maps:is_key(BaseR, CsCnt) of
                    true -> maps:get(BaseR, CsCnt, nil);
                    false -> 0
                end =:= 1)) orelse
                (maps:get(BaseR, CsIdx, nil) >= Sidx)) of
                true -> nil;
                false ->
                    Sins = al_at(V, Sidx),
                    Pins = al_at(V, al_wrap((Sidx - 1))),
                    case (not ((al_car(Sins) =:= 3) andalso
                        (al_nth(1, Sins) =:= 5) andalso
                        (al_nth(2, Sins) =:= Off) andalso
                        (al_car(Pins) =:= 14) andalso
                        (al_car(al_cdr(Pins)) =:= al_nth(3, Sins)) andalso
                        (not (al_nth(2, Pins) =:= 4)) andalso
                        (not (al_nth(2, Pins) =:= 5)) andalso
                        (not (al_nth(2, Pins) =:= BaseR)) andalso
                        (not (al_car(al_cdr(Pins)) =:= 4)) andalso
                        (not (al_car(al_cdr(Pins)) =:= 5)) andalso
                        al_truthy(xa_be_x64_i32_fits(al_nth(3, Pins))) andalso
                        al_truthy(xa_be_x64_pp_overwrites_soon_p(
                            al_nth(3, Sins),
                            xa_be_x64_sp_vec_tail(V, al_wrap((Sidx + 1)), N, nil),
                            LtM,
                            32
                        )))) of
                        true -> nil;
                        false ->
                            Xr = al_nth(2, Pins),
                            Disp = al_nth(3, Pins),
                            case (((Xr =:= 3) orelse (Xr =:= 12) orelse (Xr =:= 13) orelse (Xr =:= 14) orelse (Xr =:= 15)) andalso
                                al_truthy(xa_be_x64_sp_x_clean_p(V, N, LblM, Sidx, Off, Xr, [al_cons(al_wrap((Sidx + 1)), 0)], #{}))) of
                                true -> [remat, Sidx, BaseR, Xr, Disp];
                                false -> case (al_nth(3, St) >= 2) of
                                    true -> [fold, Sidx, BaseR, Xr, Disp];
                                    false -> nil
                                end
                            end
                    end
            end
    end.

%% Build a short tail list of up to 40 instructions from `v` starting at `i` for dead-register/flag checks.
% local
xa_be_x64_sp_vec_tail(V, I, N, Acc) ->
    case ((I >= N) orelse (xa_list_len(Acc) >= 40)) of
        true -> lists:reverse(Acc);
        false -> xa_be_x64_sp_vec_tail(V, al_wrap((I + 1)), N, al_cons(al_at(V, I), Acc))
    end.

%% Scan all stores and loads of `[rbp+off]` in `v`, verifying every load is `(2 d 5 off) (23 d B)` with same `B`.
% local
xa_be_x64_sp_scan_slot_uses(V, I, N, LtM, Off, Sidx, Scnt, BaseR, Lcnt) ->
    case (I >= N) of
        true -> [Sidx, Scnt, BaseR, Lcnt];
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= 3) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                true -> xa_be_x64_sp_scan_slot_uses(V, al_wrap((I + 1)), N, LtM, Off, I, al_wrap((Scnt + 1)), BaseR, Lcnt);
                false -> case ((Op =:= 142) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                    true -> nil;
                    false -> case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) =:= Off)) of
                        true -> case (al_wrap((I + 1)) >= N) of
                            true -> nil;
                            false ->
                                Nxt = al_at(V, al_wrap((I + 1))),
                                D = al_car(al_cdr(Ins)),
                                B = al_nth(2, Nxt),
                                case ((al_car(Nxt) =:= 23) andalso
                                    (al_car(al_cdr(Nxt)) =:= D) andalso
                                    (not (B =:= D)) andalso
                                    ((B =:= 3) orelse (B =:= 12) orelse (B =:= 13) orelse (B =:= 14) orelse (B =:= 15)) andalso
                                    ((BaseR < 0) orelse (BaseR =:= B)) andalso
                                    al_truthy(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 2)), N, nil), 40))) of
                                    true -> xa_be_x64_sp_scan_slot_uses(V, al_wrap((I + 2)), N, LtM, Off, Sidx, Scnt, B, al_wrap((Lcnt + 1)));
                                    false -> nil
                                end
                        end;
                        false -> xa_be_x64_sp_scan_slot_uses(V, al_wrap((I + 1)), N, LtM, Off, Sidx, Scnt, BaseR, Lcnt)
                    end
                end
            end
    end.

%% Collect eligible `'remat` / `'fold` plans across candidate spill offsets `ks` (`off -> plan`).
% local
xa_be_x64_sp_collect_add_plans(Ks, BadM, CsFloor, V, N, LblM, LtM, CsCnt, CsIdx, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Off = al_car(Ks),
            case ((Off >= CsFloor) orelse maps:is_key(Off, BadM)) of
                true -> xa_be_x64_sp_collect_add_plans(al_cdr(Ks), BadM, CsFloor, V, N, LblM, LtM, CsCnt, CsIdx, Acc);
                false ->
                    Pl = xa_be_x64_sp_check_add_slot(V, N, LblM, LtM, Off, CsCnt, CsIdx),
                    xa_be_x64_sp_collect_add_plans(
                        al_cdr(Ks),
                        BadM,
                        CsFloor,
                        V,
                        N,
                        LblM,
                        LtM,
                        CsCnt,
                        CsIdx,
                        case (Pl =:= nil orelse Pl =:= []) of
                            true -> Acc;
                            false -> al_put(Acc, Off, Pl)
                        end
                    )
            end
    end.

%% Apply `'remat` and `'fold` plans (`off -> (list kind sidx base-r xr disp)`) to `v`, returning rewritten IR list.
% local
xa_be_x64_sp_apply_add_plans(V, I, N, Plans, SidxM, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case maps:is_key(al_wrap((I + 1)), SidxM) of
                true -> Pl = maps:get(al_wrap((I + 1)), SidxM, nil),
                Kind = al_nth(0, Pl),
                Sins = al_at(V, al_wrap((I + 1))),
                case (Kind =:= remat) of
                    true -> xa_be_x64_sp_apply_add_plans(V, al_wrap((I + 2)), N, Plans, SidxM, Acc);
                    false ->
                        xa_be_x64_sp_apply_add_plans(
                            V,
                            al_wrap((I + 2)),
                            N,
                            Plans,
                            SidxM,
                            [Sins | al_cons([148, al_car(al_cdr(Ins)), al_nth(2, Pl), al_nth(3, Pl), 0, al_nth(4, Pl)], Acc)]
                        )
                end;
                false -> case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso maps:is_key(al_nth(3, Ins), Plans)) of
                    true -> Pl_1 = maps:get(al_nth(3, Ins), Plans, nil),
                    Kind_1 = al_nth(0, Pl_1),
                    D = al_car(al_cdr(Ins)),
                    case (Kind_1 =:= remat) of
                        true ->
                            xa_be_x64_sp_apply_add_plans(
                                V,
                                al_wrap((I + 2)),
                                N,
                                Plans,
                                SidxM,
                                al_cons([148, D, al_nth(2, Pl_1), al_nth(3, Pl_1), 0, al_nth(4, Pl_1)], Acc)
                            );
                        false -> xa_be_x64_sp_apply_add_plans(V, al_wrap((I + 2)), N, Plans, SidxM, al_cons(Ins, Acc))
                    end;
                    false -> xa_be_x64_sp_apply_add_plans(V, al_wrap((I + 1)), N, Plans, SidxM, al_cons(Ins, Acc))
                end
            end
    end.

%% Index `plans` by `sidx -> plan` for O(1) lookup at `(sidx - 1)`.
% local
xa_be_x64_sp_plans_by_sidx(Ks, Plans, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Pl = maps:get(al_car(Ks), Plans, nil),
            xa_be_x64_sp_plans_by_sidx(al_cdr(Ks), Plans, al_put(Acc, al_nth(1, Pl), Pl))
    end.

%% Rematerialize or base-fold single-def `[rbp+off]` spills whose every load immediately adds an entry-constant GPR.
% local
xa_be_x64_remat_add_spills(Ir) ->
    Sp = xa_be_x64_fcs_split_pro(Ir, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Ir;
        false ->
            Saves = al_nth(1, Sp),
            Sm = xa_be_x64_fcs_save_maps(Saves, #{}, #{}),
            CsFloor = xa_be_x64_sp_min_off(Saves, -8),
            Scan = xa_be_x64_sp_scan_rbp(al_nth(2, Sp), #{}, #{}),
            case (Scan =:= nil orelse Scan =:= []) of
                true -> Ir;
                false ->
                    Ix = xa_be_x64_sp_index_ir(al_nth(2, Sp), 0, #{}, nil),
                    V = al_car(Ix),
                    LblM = al_cdr(Ix),
                    N = al_len(V),
                    LtM = xa_be_x64_pp_lbl_tails(al_nth(2, Sp), #{}),
                    Cd = xa_be_x64_sp_cs_defs(V, 0, N, al_cdr(Sm), #{}, #{}),
                    Plans = xa_be_x64_sp_collect_add_plans(
                        maps:keys(al_cdr(Scan)),
                        al_car(Scan),
                        CsFloor,
                        V,
                        N,
                        LblM,
                        LtM,
                        al_car(Cd),
                        al_cdr(Cd),
                        #{}
                    ),
                    case (al_len(Plans) =:= 0) of
                        true -> Ir;
                        false ->
                            SidxM = xa_be_x64_sp_plans_by_sidx(maps:keys(Plans), Plans, #{}),
                            Nb = xa_be_x64_sp_apply_add_plans(V, 0, N, Plans, SidxM, nil),
                            xa_rev_prepend(al_nth(0, Sp), Nb)
                    end
            end
    end.

%% Minimum negative rbp offset among prologue `saves`, or `cur` when empty.
% local
xa_be_x64_sp_min_off(Saves, Cur) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> Cur;
        false ->
            O = al_car(al_car(Saves)),
            xa_be_x64_sp_min_off(
                al_cdr(Saves),
                case (O < Cur) of
                    true -> O;
                    false -> Cur
                end
            )
    end.

%% Extract `(hdr . sub-k)` from reversed prologue prefix `pro-rev`, or nil when not an NHR `sub rsp, K` prologue.
% local
xa_be_x64_sp_pro_nhr_info(ProRev, Hdr, SubK) ->
    case (ProRev =:= nil orelse ProRev =:= []) of
        true ->
            case (is_number(Hdr) andalso
                ((Hdr band -256) =:= 1515870720) andalso
                is_number(SubK) andalso
                (SubK >= 48)) of
                true -> al_cons(Hdr, SubK);
                false -> nil
            end;
        false ->
            Ins = al_car(ProRev),
            Op = al_car(Ins),
            case (Op =:= 20) of
                true -> xa_be_x64_sp_pro_nhr_info(al_cdr(ProRev), al_nth(1, Ins), SubK);
                false -> case ((Op =:= 12) andalso (al_nth(1, Ins) =:= 4) andalso is_number(al_nth(2, Ins))) of
                    true -> xa_be_x64_sp_pro_nhr_info(al_cdr(ProRev), Hdr, al_nth(2, Ins));
                    false -> xa_be_x64_sp_pro_nhr_info(al_cdr(ProRev), Hdr, SubK)
                end
            end
    end.

%% Verify every `(21)` (`ret`) in framed body `xs` is directly preceded by `(1 4 5) (19 5)`, with zero indirect jumps
%% (`op 60`) and zero external non-noreturn `op 7`/`8` tail-jumps.
% local
xa_be_x64_sp_all_framed_rets_p(Xs, LblM, Prev2, Prev1) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 60) of
                true -> nil;
                false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso
                    (not maps:is_key(al_nth(1, Ins), LblM)) andalso
                    (not al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins))))) of
                    true -> nil;
                    false -> case ((Op =:= 21) andalso (not ((Prev2 =:= [1, 4, 5]) andalso (Prev1 =:= [19, 5])))) of
                        true -> nil;
                        false -> xa_be_x64_sp_all_framed_rets_p(al_cdr(Xs), LblM, Prev1, Ins)
                    end
                end
            end
    end.

%% BFS from index 0 proving zero load `(2 _ 5 off)` is reachable before a store `(3/142 5 off _)`.
%% Fails closed on indirect control flow (`op 59`/`60`) or inline data (`46..49`).
% local
xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Work, Vis) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> true;
        false ->
            I = al_car(Work),
            Rest = al_cdr(Work),
            case ((I < 0) orelse (I >= N) orelse maps:is_key(I, Vis)) of
                true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis);
                false -> Vis1 = al_put(Vis, I, true),
                Ins = al_at(V, I),
                Op = al_car(Ins),
                case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) =:= Off)) of
                    true -> nil;
                    false -> case ((Op =:= 60) orelse
                        (Op =:= 59) orelse
                        (Op =:= 46) orelse
                        (Op =:= 47) orelse
                        (Op =:= 48) orelse
                        (Op =:= 49)) of
                        true -> nil;
                        false -> case (((Op =:= 3) orelse (Op =:= 142)) andalso
                            (al_nth(1, Ins) =:= 5) andalso
                            (al_nth(2, Ins) =:= Off)) of
                            true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis1);
                            false -> case (Op =:= 21) of
                                true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis1);
                                false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                                    al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                                    true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis1);
                                    false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                        true -> Tgt = case maps:is_key(al_nth(1, Ins), LblM) of
                                            true -> maps:get(al_nth(1, Ins), LblM, nil);
                                            false -> -1
                                        end,
                                        case (Tgt < 0) of
                                            true -> nil;
                                            false -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, al_cons(Tgt, Rest), Vis1)
                                        end;
                                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                            true -> Tgt_1 = al_nth(2, Ins),
                                            case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                                                true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                                false -> case maps:is_key(Tgt_1, LblM) of
                                                    true -> xa_be_x64_sp_def_before_use_p(
                                                        V,
                                                        N,
                                                        LblM,
                                                        Off,
                                                        [maps:get(Tgt_1, LblM, nil) | al_cons(al_wrap((I + 1)), Rest)],
                                                        Vis1
                                                    );
                                                    false -> nil
                                                end
                                            end;
                                            false -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, al_cons(al_wrap((I + 1)), Rest), Vis1)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% First unused 8-byte save slot in `(-16 -24 -32 -40 -48)` absent from `used-offs` and within `sub-k`.
% local
xa_be_x64_sp_free_save_slot(Cands, UsedOffs, MinOff) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false -> case ((al_car(Cands) >= MinOff) andalso (not maps:is_key(al_car(Cands), UsedOffs))) of
            true -> al_car(Cands);
            false -> xa_be_x64_sp_free_save_slot(al_cdr(Cands), UsedOffs, MinOff)
        end
    end.

%% Pick the highest-access clean spill slot `off < -48` with `>= 4` accesses and def-before-use proven.
% local
xa_be_x64_sp_pick_hot_slot(Ks, BadM, OffsM, V, N, LblM, BestOff, BestCnt) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> BestOff;
        false ->
            Off = al_car(Ks),
            Cnt = maps:get(Off, OffsM, nil),
            case ((Off < -48) andalso
                (not maps:is_key(Off, BadM)) andalso
                (Cnt >= 4) andalso
                (Cnt > BestCnt) andalso
                al_truthy(xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, [0], #{}))) of
                true -> xa_be_x64_sp_pick_hot_slot(al_cdr(Ks), BadM, OffsM, V, N, LblM, Off, Cnt);
                false -> xa_be_x64_sp_pick_hot_slot(al_cdr(Ks), BadM, OffsM, V, N, LblM, BestOff, BestCnt)
            end
    end.

%% Rewrite body replacing `[rbp+off]` accesses with free callee-saved GPR `reg` and inserting `(2 reg 5 save-off)`
%% before every `(1 4 5) (19 5) (21)` epilogue.
% local
xa_be_x64_sp_rewrite_body(Xs, Off, Reg, SaveOff, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Ins =:= [1, 4, 5]) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_cdr(Xs)) =:= [19, 5]) andalso
                al_pairp(al_cdr(al_cdr(Xs))) andalso
                (al_car(al_cdr(al_cdr(Xs))) =:= [21])) of
                true -> xa_be_x64_sp_rewrite_body(
                    al_cdr(al_cdr(al_cdr(Xs))),
                    Off,
                    Reg,
                    SaveOff,
                    [[21] | [[19, 5] | [[1, 4, 5] | al_cons([2, Reg, 5, SaveOff], Acc)]]]
                );
                false -> case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) =:= Off)) of
                    true -> D = al_car(al_cdr(Ins)),
                    xa_be_x64_sp_rewrite_body(
                        al_cdr(Xs),
                        Off,
                        Reg,
                        SaveOff,
                        case (D =:= Reg) of
                            true -> Acc;
                            false -> al_cons([1, D, Reg], Acc)
                        end
                    );
                    false -> case ((Op =:= 3) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                        true -> S = al_nth(3, Ins),
                        xa_be_x64_sp_rewrite_body(
                            al_cdr(Xs),
                            Off,
                            Reg,
                            SaveOff,
                            case (S =:= Reg) of
                                true -> Acc;
                                false -> al_cons([1, Reg, S], Acc)
                            end
                        );
                        false -> case ((Op =:= 142) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                            true -> K = al_nth(3, Ins),
                            xa_be_x64_sp_rewrite_body(
                                al_cdr(Xs),
                                Off,
                                Reg,
                                SaveOff,
                                al_cons(case ((K =:= 0) andalso al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(Xs), 16))) of
                                    true -> [163, Reg, Reg];
                                    false -> [4, Reg, K]
                                end, Acc)
                            );
                            false -> xa_be_x64_sp_rewrite_body(al_cdr(Xs), Off, Reg, SaveOff, al_cons(Ins, Acc))
                        end
                    end
                end
            end
    end.

%% Patch reversed prologue prefix updating `(20 hdr)` to `new-hdr` and appending `(3 5 save-off reg)`.
% local
xa_be_x64_sp_patch_pro(ProRev, NewHdr, SaveOff, Reg, Acc) ->
    case (ProRev =:= nil orelse ProRev =:= []) of
        true -> al_cons([3, 5, SaveOff, Reg], lists:reverse(Acc));
        false ->
            Ins = al_car(ProRev),
            xa_be_x64_sp_patch_pro(
                al_cdr(ProRev),
                NewHdr,
                SaveOff,
                Reg,
                al_cons(case (al_car(Ins) =:= 20) of
                    true -> [20, NewHdr];
                    false -> Ins
                end, Acc)
            )
    end.

%% Map GPR id in `{3, 12, 13, 14, 15}` to its NHR name string.
% local
xa_be_x64_sp_cs_name(R) ->
    case (R =:= 3) of
        true -> "rbx";
        false -> case (R =:= 12) of
            true -> "r12";
            false -> case (R =:= 13) of
                true -> "r13";
                false -> case (R =:= 14) of
                    true -> "r14";
                    false -> case (R =:= 15) of
                        true -> "r15";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Convert prologue `(off . r)` saves plus `(save-off . reg)` to `(reg-name . off)` pairs for `xa-be-x64-nhr-hdr-tag`.
% local
xa_be_x64_sp_saves_to_named(Saves, Acc) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> Acc;
        false ->
            Sv = al_car(Saves),
            xa_be_x64_sp_saves_to_named(
                al_cdr(Saves),
                al_cons(al_cons(xa_be_x64_sp_cs_name(al_cdr(Sv)), al_car(Sv)), Acc)
            )
    end.

%% Cleanup immediate register copies introduced by spill promotion into `reg` (e.g. `mov reg, r11; mov [b+d], r11`).
% local
xa_be_x64_sp_cleanup_reg(Xs, Reg, LtM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 2) andalso
                (not (al_car(al_cdr(Ins)) =:= Reg)) andalso
                (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                (al_car(R1) =:= [1, Reg, al_car(al_cdr(Ins))]) andalso
                al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(Ins)), al_cdr(R1), LtM, 12))) of
                true -> xa_be_x64_sp_cleanup_reg(
                    al_cdr(R1),
                    Reg,
                    LtM,
                    al_cons([2, Reg, al_nth(2, Ins), al_nth(3, Ins)], Acc)
                );
                false -> case ((Ins =:= [1, 11, Reg]) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(al_car(R1)) =:= 3) andalso
                    (al_nth(3, al_car(R1)) =:= 11) andalso
                    (not (al_nth(1, al_car(R1)) =:= 11)) andalso
                    al_truthy(xa_be_x64_pp_overwrites_soon_p(11, al_cdr(R1), LtM, 12))) of
                    true -> xa_be_x64_sp_cleanup_reg(
                        al_cdr(R1),
                        Reg,
                        LtM,
                        al_cons([3, al_nth(1, al_car(R1)), al_nth(2, al_car(R1)), Reg], Acc)
                    );
                    false -> case ((Op =:= 1) andalso
                        (al_nth(2, Ins) =:= Reg) andalso
                        (not (al_car(al_cdr(Ins)) =:= Reg)) andalso
                        (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                        (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        ((al_car(al_car(R1)) =:= 23) orelse (al_car(al_car(R1)) =:= 11)) andalso
                        (al_car(al_cdr(al_car(R1))) =:= al_car(al_cdr(Ins))) andalso
                        ((al_car(al_car(R1)) =:= 11) orelse (not (al_nth(2, al_car(R1)) =:= al_car(al_cdr(Ins))))) andalso
                        al_pairp(al_cdr(R1)) andalso
                        (al_car(al_cdr(R1)) =:= [1, Reg, al_car(al_cdr(Ins))]) andalso
                        al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(Ins)), al_cdr(al_cdr(R1)), LtM, 12))) of
                        true -> xa_be_x64_sp_cleanup_reg(
                            al_cdr(al_cdr(R1)),
                            Reg,
                            LtM,
                            al_cons([al_car(al_car(R1)), Reg, al_nth(2, al_car(R1))], Acc)
                        );
                        false -> xa_be_x64_sp_cleanup_reg(R1, Reg, LtM, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Find the first completely unused callee-saved GPR in `cands` absent from `used-mask`.
% local
xa_be_x64_sp_find_free_cs(Cands, UsedMask) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false -> case ((UsedMask band al_wrap((1 bsl (al_car(Cands) band 63)))) =:= 0) of
            true -> al_car(Cands);
            false -> xa_be_x64_sp_find_free_cs(al_cdr(Cands), UsedMask)
        end
    end.

%% Collect bitmask of callee-saved GPRs referenced in framed body `xs` (ignoring frame-pointer push/pop/mov).
% local
xa_be_x64_sp_used_cs_mask(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Xs),
            case ((Ins =:= [18, 5]) orelse
                (Ins =:= [19, 5]) orelse
                (Ins =:= [1, 5, 4]) orelse
                (Ins =:= [1, 4, 5]) orelse
                (al_car(Ins) =:= 20)) of
                true -> xa_be_x64_sp_used_cs_mask(al_cdr(Xs), Acc);
                false -> xa_be_x64_sp_used_cs_mask(al_cdr(Xs), (Acc bor xa_be_x64_crf_ins_cs_mask(Ins)))
            end
    end.

%% Collect bitmask of callee-saved GPRs already saved in prologue `saves` (`(off . reg)` pairs).
% local
xa_be_x64_sp_saves_mask(Saves, Acc) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> Acc;
        false -> xa_be_x64_sp_saves_mask(al_cdr(Saves), (Acc bor al_wrap((1 bsl (al_cdr(al_car(Saves)) band 63)))))
    end.

%% Promote the hottest clean def-before-use `[rbp+off]` spill slot into a completely unused NHR callee-saved GPR.
% local
xa_be_x64_promote_one_spill(Ir) ->
    Sp = xa_be_x64_fcs_split_pro(Ir, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Ir;
        false ->
            ProRev = al_nth(0, Sp),
            Saves = al_nth(1, Sp),
            Body = al_nth(2, Sp),
            NhrInfo = xa_be_x64_sp_pro_nhr_info(ProRev, nil, nil),
            Ix = xa_be_x64_sp_index_ir(Body, 0, #{}, nil),
            case ((NhrInfo =:= nil orelse NhrInfo =:= []) orelse
                (not al_truthy(xa_be_x64_sp_all_framed_rets_p(Body, al_cdr(Ix), nil, nil)))) of
                true -> Ir;
                false ->
                    UsedCs = xa_be_x64_sp_used_cs_mask(Body, xa_be_x64_sp_saves_mask(Saves, 0)),
                    FreeR = xa_be_x64_sp_find_free_cs([13, 12, 3, 14, 15], UsedCs),
                    case (FreeR =:= nil orelse FreeR =:= []) of
                        true -> Ir;
                        false ->
                            Scan = xa_be_x64_sp_scan_rbp(Body, #{}, #{}),
                            case (Scan =:= nil orelse Scan =:= []) of
                                true -> Ir;
                                false ->
                                    Sm = xa_be_x64_fcs_save_maps(Saves, #{}, #{}),
                                    UsedOffs = xa_be_x64_sp_merge_keys(maps:keys(al_cdr(Scan)), al_cdr(Sm)),
                                    SaveOff = xa_be_x64_sp_free_save_slot([-16, -24, -32, -40, -48], UsedOffs, al_wrap((-8 - al_cdr(NhrInfo)))),
                                    case (SaveOff =:= nil orelse SaveOff =:= []) of
                                        true -> Ir;
                                        false ->
                                            HotOff = xa_be_x64_sp_pick_hot_slot(
                                                maps:keys(al_cdr(Scan)),
                                                al_car(Scan),
                                                al_cdr(Scan),
                                                al_car(Ix),
                                                al_len(al_car(Ix)),
                                                al_cdr(Ix),
                                                nil,
                                                0
                                            ),
                                            case (HotOff =:= nil orelse HotOff =:= []) of
                                                true -> Ir;
                                                false ->
                                                    Nsaves = al_cons(al_cons(SaveOff, FreeR), Saves),
                                                    NewHdr = xa_be_x64_nhr_hdr_tag(xa_be_x64_sp_saves_to_named(Nsaves, nil)),
                                                    NproRev = xa_be_x64_sp_patch_pro(ProRev, NewHdr, SaveOff, FreeR, nil),
                                                    Nb0 = xa_be_x64_sp_rewrite_body(Body, HotOff, FreeR, SaveOff, nil),
                                                    Nb1 = xa_be_x64_sp_cleanup_reg(Nb0, FreeR, xa_be_x64_pp_lbl_tails(Nb0, #{}), nil),
                                                    xa_rev_prepend(NproRev, Nb1)
                                            end
                                    end
                            end
                    end
            end
    end.

%% Insert every key of list `ks` into map `m` with value `t`.
% local
xa_be_x64_sp_merge_keys(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xa_be_x64_sp_merge_keys(al_cdr(Ks), al_put(M, al_car(Ks), true))
    end.

%% Maximum numeric local label in `xs` (used to mint guaranteed-fresh local labels without `cmod`).
% local
xa_be_x64_sp_max_lbl(Xs, Cur) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cur;
        false ->
            Ins = al_car(Xs),
            xa_be_x64_sp_max_lbl(
                al_cdr(Xs),
                case ((al_car(Ins) =:= 0) andalso is_number(al_nth(1, Ins)) andalso (al_nth(1, Ins) > Cur)) of
                    true -> al_nth(1, Ins);
                    false -> Cur
                end
            )
    end.

%% True when `xs` starts with a straight-line noreturn trap jump/call `(5/6 "ne" L_trap)` where `L_trap` jumps
%% directly to a noreturn runtime trap (`rt_prim_oob`, etc.).
% local
xa_be_x64_sp_trap_lbl_p(Lbl, LtM) ->
    case al_truthy(xa_be_x64_noreturn_rt_p(Lbl)) of
        true -> true;
        false -> case (not maps:is_key(Lbl, LtM)) of
            true -> nil;
            false -> Tail = maps:get(Lbl, LtM, nil),
            case (is_list(Tail) andalso Tail =/= []) of
                true ->
                    case ((al_car(al_car(Tail)) =:= 7) orelse (al_car(al_car(Tail)) =:= 9)) of
                        true ->
                            xa_be_x64_noreturn_rt_p(al_nth(1, al_car(Tail)));
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Bitmask of callee-saved GPRs in `rs` whose total non-epilogue def count in `cs-cnt` is exactly 1.
% local
xa_be_x64_sp_single_cs_mask(CsCnt, Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false ->
            R = al_car(Rs),
            xa_be_x64_sp_single_cs_mask(
                CsCnt,
                al_cdr(Rs),
                case (maps:is_key(R, CsCnt) andalso (maps:get(R, CsCnt, nil) =:= 1)) of
                    true -> (Acc bor al_wrap((1 bsl (R band 63))));
                    false -> Acc
                end
            )
    end.

%% Collect `(cs . mask)` alignment checks `(13 r K) (5/6 "ne" L_trap)` proven in the straight-line entry block
%% ONLY after `cs`'s unique def (`single-m`) has already executed (`seen-def`), or via an unmodified `src -> cs` copy.
% local
xa_be_x64_sp_entry_tests(Xs, LtM, SingleM, SeenDef, SrcOfCs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (Op =:= 0) of
                true -> Acc;
                false -> case ((Op =:= 1) andalso
                    (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                    (not ((SingleM band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                    true -> Cs = al_car(al_cdr(Ins)),
                    Src = al_nth(2, Ins),
                    Cb = al_wrap((1 bsl (Cs band 63))),
                    Sm1 = al_put(xa_be_x64_sp_drop_src_map(maps:keys(SrcOfCs), Cb, SrcOfCs), Src, Cs),
                    xa_be_x64_sp_entry_tests(R1, LtM, SingleM, (SeenDef bor Cb), Sm1, Acc);
                    false -> case ((Op =:= 13) andalso
                        is_number(al_nth(2, Ins)) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                        (al_car(al_cdr(al_car(R1))) =:= "ne") andalso
                        al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, al_car(R1)), LtM))) of
                        true -> R = al_car(al_cdr(Ins)),
                        K = al_nth(2, Ins),
                        Cs_1 = case (not ((SeenDef band al_wrap((1 bsl (R band 63)))) =:= 0)) of
                            true -> R;
                            false -> case maps:is_key(R, SrcOfCs) of
                                true -> maps:get(R, SrcOfCs, nil);
                                false -> -1
                            end
                        end,
                        xa_be_x64_sp_entry_tests(
                            al_cdr(R1),
                            LtM,
                            SingleM,
                            SeenDef,
                            SrcOfCs,
                            case (Cs_1 >= 0) of
                                true ->
                                    al_put(Acc, Cs_1, (case maps:is_key(Cs_1, Acc) of
                                true -> maps:get(Cs_1, Acc, nil);
                                false -> 0
                            end bor K));
                                false -> Acc
                            end
                        );
                        false -> case ((Op =:= 7) orelse
                            (Op =:= 8) orelse
                            (Op =:= 9) orelse
                            (Op =:= 21) orelse
                            (Op =:= 59) orelse
                            (Op =:= 60)) of
                            true -> Acc;
                            false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                                (not al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, Ins), LtM)))) of
                                true -> Acc;
                                false -> Dm = xa_be_x64_ext_def_mask(Ins),
                                xa_be_x64_sp_entry_tests(
                                    R1,
                                    LtM,
                                    SingleM,
                                    (SeenDef bor (Dm band SingleM)),
                                    xa_be_x64_sp_drop_src_map(maps:keys(SrcOfCs), Dm, SrcOfCs),
                                    Acc
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Drop any `src -> cs` entry in `m` whose `src` register is overwritten by `dm`.
% local
xa_be_x64_sp_drop_src_map(Ks, Dm, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            xa_be_x64_sp_drop_src_map(
                al_cdr(Ks),
                Dm,
                case ((Dm band al_wrap((1 bsl (K band 63)))) =:= 0) of
                    true -> M;
                    false -> maps:remove(K, M)
                end
            )
    end.

%% Drop dominated redundant `(13 cs K) (5/6 "ne" L_trap)` alignment checks after entry when `(proven & K) == K`.
% local
xa_be_x64_sp_drop_dom_tests(Xs, LtM, Proven, SeenLbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (Op =:= 0) of
                true -> xa_be_x64_sp_drop_dom_tests(R1, LtM, Proven, true, al_cons(Ins, Acc));
                false -> case (al_truthy(SeenLbl) andalso
                    (Op =:= 13) andalso
                    maps:is_key(al_car(al_cdr(Ins)), Proven) andalso
                    is_number(al_nth(2, Ins)) andalso
                    ((maps:get(al_car(al_cdr(Ins)), Proven, nil) band al_nth(2, Ins)) =:= al_nth(2, Ins)) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                    (al_car(al_cdr(al_car(R1))) =:= "ne") andalso
                    al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, al_car(R1)), LtM)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16))) of
                    true -> xa_be_x64_sp_drop_dom_tests(al_cdr(R1), LtM, Proven, SeenLbl, Acc);
                    false -> xa_be_x64_sp_drop_dom_tests(R1, LtM, Proven, SeenLbl, al_cons(Ins, Acc))
                end
            end
    end.

%% Eliminate redundant post-entry `(test cs, K; jne trap)` checks already proved in the straight-line entry block.
% local
xa_be_x64_drop_entry_dom_tests(Ir) ->
    Sp = xa_be_x64_fcs_split_pro(Ir, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Ir;
        false ->
            Body = al_nth(2, Sp),
            Sm = xa_be_x64_fcs_save_maps(al_nth(1, Sp), #{}, #{}),
            Ix = xa_be_x64_sp_index_ir(Body, 0, #{}, nil),
            Cd = xa_be_x64_sp_cs_defs(al_car(Ix), 0, al_len(al_car(Ix)), al_cdr(Sm), #{}, #{}),
            SingleM = xa_be_x64_sp_single_cs_mask(al_car(Cd), [3, 12, 13, 14, 15], 0),
            LtM = xa_be_x64_pp_lbl_tails(Body, #{}),
            Proven = xa_be_x64_sp_entry_tests(Body, LtM, SingleM, 0, #{}, #{}),
            case (al_len(Proven) =:= 0) of
                true -> Ir;
                false -> xa_rev_prepend(al_nth(0, Sp), xa_be_x64_sp_drop_dom_tests(Body, LtM, Proven, nil, nil))
            end
    end.

%% True when `(0 lbl)` appears somewhere ahead in `xs` (ensures forward-only diamond threading).
% local
xa_be_x64_sp_lbl_ahead_p(Lbl, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Xs)) =:= 0) andalso (al_nth(1, al_car(Xs)) =:= Lbl)) of
            true -> true;
            false -> xa_be_x64_sp_lbl_ahead_p(Lbl, al_cdr(Xs))
        end
    end.

%% Thread a fast-path diamond branch `(1 d1 A) (24 d1 B) (31 d1 M) (3 5 off B) (10 d1 K) (5 "l" L_join)` past
%% `L_join`'s identical re-test `(0 L_join) (1 d2 A) (2 tmp 5 off) (24 d2 tmp) (31 d2 M) (10 d2 K) (5 "ge" L_full)`
%% directly to a fresh label right after `(5 "ge" L_full)` when `d2`, `tmp`, and flags die afterward.
% local
xa_be_x64_sp_thread_diamond(Xs, LtM, NextLbl, InsM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 0) andalso maps:is_key(al_nth(1, Ins), InsM)) of
                true -> Nlbl = maps:get(al_nth(1, Ins), InsM, nil),
                I1 = al_car(R1),
                I2 = al_car(al_cdr(R1)),
                I3 = al_car(al_cdr(al_cdr(R1))),
                I4 = al_car(al_cdr(al_cdr(al_cdr(R1)))),
                I5 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                I6 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))),
                Tail = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))),
                xa_be_x64_sp_thread_diamond(
                    Tail,
                    LtM,
                    NextLbl,
                    maps:remove(al_nth(1, Ins), InsM),
                    [[0, Nlbl] | [I6 | [I5 | [I4 | [I3 | [I2 | [I1 | al_cons(Ins, Acc)]]]]]]]
                );
                false -> case ((Op =:= 1) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(al_car(R1)) =:= 24) andalso
                    (al_car(al_cdr(al_car(R1))) =:= al_car(al_cdr(Ins))) andalso
                    al_pairp(al_cdr(R1)) andalso
                    (al_car(al_car(al_cdr(R1))) =:= 31) andalso
                    (al_car(al_cdr(al_car(al_cdr(R1)))) =:= al_car(al_cdr(Ins))) andalso
                    al_pairp(al_cdr(al_cdr(R1))) andalso
                    (al_car(al_car(al_cdr(al_cdr(R1)))) =:= 3) andalso
                    (al_nth(1, al_car(al_cdr(al_cdr(R1)))) =:= 5) andalso
                    (al_nth(3, al_car(al_cdr(al_cdr(R1)))) =:= al_nth(2, al_car(R1))) andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(R1)))) andalso
                    (al_car(al_car(al_cdr(al_cdr(al_cdr(R1))))) =:= 10) andalso
                    (al_car(al_cdr(al_car(al_cdr(al_cdr(al_cdr(R1)))))) =:= al_car(al_cdr(Ins))) andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(R1))))) andalso
                    ((al_car(al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))) =:= 5) orelse
                        (al_car(al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))) =:= 6)) andalso
                    (al_car(al_cdr(al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1))))))) =:= "l")) of
                    true -> A = al_nth(2, Ins),
                    B = al_nth(2, al_car(R1)),
                    M = al_nth(2, al_car(al_cdr(R1))),
                    Off = al_nth(2, al_car(al_cdr(al_cdr(R1)))),
                    K = al_nth(2, al_car(al_cdr(al_cdr(al_cdr(R1))))),
                    Jcc = al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                    Ljoin = al_nth(2, Jcc),
                    Jt = case ((not (A =:= B)) andalso
                        (not (A =:= al_car(al_cdr(Ins)))) andalso
                        (not (B =:= al_car(al_cdr(Ins)))) andalso
                        (not (A =:= 5)) andalso
                        (not (B =:= 5)) andalso
                        (not maps:is_key(Ljoin, InsM)) andalso
                        maps:is_key(Ljoin, LtM) andalso
                        al_truthy(xa_be_x64_sp_lbl_ahead_p(Ljoin, al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))))) of
                        true -> maps:get(Ljoin, LtM, nil);
                        false -> nil
                    end,
                    case ((is_list(Jt) andalso Jt =/= []) andalso
                        al_pairp(al_cdr(Jt)) andalso
                        al_pairp(al_cdr(al_cdr(Jt))) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(Jt)))) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Jt))))) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Jt)))))) andalso
                        al_truthy(begin
                            T1 = al_car(Jt),
                            T2 = al_car(al_cdr(Jt)),
                            T3 = al_car(al_cdr(al_cdr(Jt))),
                            T4 = al_car(al_cdr(al_cdr(al_cdr(Jt)))),
                            T5 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(Jt))))),
                            T6 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Jt)))))),
                            After = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Jt)))))),
                            case (al_car(T1) =:= 1) of
                                true ->
                                    case (al_nth(2, T1) =:= A) of
                                        true ->
                                            case (al_car(T2) =:= 2) of
                                                true ->
                                                    case (al_nth(2, T2) =:= 5) of
                                                        true ->
                                                            case (al_nth(3, T2) =:= Off) of
                                                                true ->
                                                                    case (not (al_car(al_cdr(T2)) =:= al_car(al_cdr(T1)))) of
                                                                        true ->
                                                                            case (al_car(T3) =:= 24) of
                                                                                true ->
                                                                                    case (al_car(al_cdr(T3)) =:= al_car(al_cdr(T1))) of
                                                                                        true ->
                                                                                            case (al_nth(2, T3) =:= al_car(al_cdr(T2))) of
                                                                                                true ->
                                                                                                    case (al_car(T4) =:= 31) of
                                                                                                        true ->
                                                                                                            case (al_car(al_cdr(T4)) =:= al_car(al_cdr(T1))) of
                                                                                                                true ->
                                                                                                                    case (al_nth(2, T4) =:= M) of
                                                                                                                        true ->
                                                                                                                            case (al_car(T5) =:= 10) of
                                                                                                                                true ->
                                                                                                                                    case (al_car(al_cdr(T5)) =:= al_car(al_cdr(T1))) of
                                                                                                                                        true ->
                                                                                                                                            case (al_nth(2, T5) =:= K) of
                                                                                                                                                true ->
                                                                                                                                                    case ((al_car(T6) =:= 5) orelse (al_car(T6) =:= 6)) of
                                                                                                                                                        true ->
                                                                                                                                                            case (al_car(al_cdr(T6)) =:= "ge") of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(T1)), After, LtM, 16)) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(T2)), After, LtM, 16)) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    xa_be_x64_pp_flags_dead_p(After, 16);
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
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                        end)) of
                        true ->
                            Nlbl_1 = NextLbl,
                            xa_be_x64_sp_thread_diamond(
                                al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                                LtM,
                                al_wrap((NextLbl + 1)),
                                al_put(InsM, Ljoin, Nlbl_1),
                                [[al_car(Jcc), "l", Nlbl_1] | [al_car(al_cdr(al_cdr(al_cdr(R1)))) | [al_car(al_cdr(al_cdr(R1))) | [al_car(al_cdr(R1)) | [al_car(R1) | al_cons(Ins, Acc)]]]]]
                            );
                        false -> xa_be_x64_sp_thread_diamond(R1, LtM, NextLbl, InsM, al_cons(Ins, Acc))
                    end;
                    false -> xa_be_x64_sp_thread_diamond(R1, LtM, NextLbl, InsM, al_cons(Ins, Acc))
                end
            end
    end.

%% Exact CFG BFS proving GPR `r` is never read before being overwritten or returned from index `start` in `v`.
%% Fails closed on indirect control flow (`op 59`/`60`), inline data (`46..49`), and non-scratch regs at `ret`.
% local
xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Work, Vis) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> true;
        false ->
            I = al_car(Work),
            Rest = al_cdr(Work),
            case ((I < 0) orelse (I >= N) orelse maps:is_key(I, Vis)) of
                true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis);
                false -> Vis1 = al_put(Vis, I, true),
                Ins = al_at(V, I),
                Op = al_car(Ins),
                case ((Op =:= 60) orelse
                    (Op =:= 59) orelse
                    (Op =:= 46) orelse
                    (Op =:= 47) orelse
                    (Op =:= 48) orelse
                    (Op =:= 49)) of
                    true -> nil;
                    false -> case (Op =:= 21) of
                        true -> case ((R =:= 10) orelse (R =:= 11)) of
                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                            false -> nil
                        end;
                        false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                            al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                            false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                true -> Tgt = case maps:is_key(al_nth(1, Ins), LblM) of
                                    true -> maps:get(al_nth(1, Ins), LblM, nil);
                                    false -> -1
                                end,
                                case (Tgt < 0) of
                                    true -> nil;
                                    false -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(Tgt, Rest), Vis1)
                                end;
                                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                    true -> Tgt_1 = al_nth(2, Ins),
                                    case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                                        true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                        false -> case maps:is_key(Tgt_1, LblM) of
                                            true -> xa_be_x64_sp_reg_dead_bfs(
                                                V,
                                                N,
                                                LblM,
                                                R,
                                                SaveOffM,
                                                [maps:get(Tgt_1, LblM, nil) | al_cons(al_wrap((I + 1)), Rest)],
                                                Vis1
                                            );
                                            false -> nil
                                        end
                                    end;
                                    false -> case (Op =:= 9) of
                                        true -> case ((R =:= 3) orelse (R =:= 12) orelse (R =:= 13) orelse (R =:= 14) orelse (R =:= 15)) of
                                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                            false -> nil
                                        end;
                                        false -> case (((Op =:= 1) orelse
                                                (Op =:= 2) orelse
                                                (Op =:= 14) orelse
                                                (Op =:= 38) orelse
                                                (Op =:= 135) orelse
                                                (Op =:= 143) orelse
                                                (Op =:= 245)) andalso
                                            (al_car(al_cdr(Ins)) =:= R) andalso
                                            (not (al_nth(2, Ins) =:= R))) of
                                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                            false -> case (((Op =:= 40) orelse
                                                    (Op =:= 42) orelse
                                                    (Op =:= 44) orelse
                                                    (Op =:= 120) orelse
                                                    (Op =:= 148) orelse
                                                    (Op =:= 187) orelse
                                                    (Op =:= 246) orelse
                                                    (Op =:= 247)) andalso
                                                (al_car(al_cdr(Ins)) =:= R) andalso
                                                (not (al_nth(2, Ins) =:= R)) andalso
                                                (not (al_nth(3, Ins) =:= R))) of
                                                true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                                false -> case ((Op =:= 4) andalso (al_car(al_cdr(Ins)) =:= R)) of
                                                    true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                                    false -> case (((Op =:= 27) orelse (Op =:= 163)) andalso
                                                        (al_car(al_cdr(Ins)) =:= R) andalso
                                                        (al_nth(2, Ins) =:= R)) of
                                                        true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                                        false -> case ((Ins =:= [1, 4, 5]) orelse (Ins =:= [19, 5])) of
                                                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                                            false -> case (not ((xa_be_x64_crf_ins_cs_mask(Ins) band al_wrap((1 bsl (R band 63)))) =:= 0)) of
                                                                true -> nil;
                                                                false -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1)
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

%% Fold `(148 r B X 0 D1) (142 r 0 0) (11 X D2) (163 c c) (148 r X B 0 0) (136 r 0 c)` into `(136 r (D2-D1) c)`
%% using exact CFG deadness for callee-saved `X`, plus local duplicate `[rbp+off]` reload and `add+lea` folding.
%% Clause (b) requires non-nil `bad-m` (proving zero `rbp`/`rsp` escapes) and `off` absent from `bad-m`.
% local
xa_be_x64_sp_post_polish(V, I, N, LblM, LtM, BadM, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= 148) andalso
                (al_nth(4, Ins) =:= 0) andalso
                (al_wrap((I + 5)) < N) andalso
                al_truthy(begin
                    R = al_car(al_cdr(Ins)),
                    B = al_nth(2, Ins),
                    X = al_nth(3, Ins),
                    D1 = al_nth(5, Ins),
                    St1 = al_at(V, al_wrap((I + 1))),
                    Addi = al_at(V, al_wrap((I + 2))),
                    Zro = al_at(V, al_wrap((I + 3))),
                    Lea2 = al_at(V, al_wrap((I + 4))),
                    St2 = al_at(V, al_wrap((I + 5))),
                    case (al_car(St1) =:= 142) of
                        true ->
                            case (al_nth(1, St1) =:= R) of
                                true ->
                                    case (al_nth(2, St1) =:= 0) of
                                        true ->
                                            case (al_car(Addi) =:= 11) of
                                                true ->
                                                    case (al_car(al_cdr(Addi)) =:= X) of
                                                        true ->
                                                            case (al_car(Zro) =:= 163) of
                                                                true ->
                                                                    case (al_car(al_cdr(Zro)) =:= al_nth(2, Zro)) of
                                                                        true ->
                                                                            case (not (al_car(al_cdr(Zro)) =:= R)) of
                                                                                true ->
                                                                                    case (al_car(Lea2) =:= 148) of
                                                                                        true ->
                                                                                            case (al_car(al_cdr(Lea2)) =:= R) of
                                                                                                true ->
                                                                                                    case (al_nth(4, Lea2) =:= 0) of
                                                                                                        true ->
                                                                                                            case (al_nth(5, Lea2) =:= 0) of
                                                                                                                true ->
                                                                                                                    case (((al_nth(2, Lea2) =:= X) andalso (al_nth(3, Lea2) =:= B)) orelse
                                                                                                                        ((al_nth(2, Lea2) =:= B) andalso (al_nth(3, Lea2) =:= X))) of
                                                                                                                        true ->
                                                                                                                            case (al_car(St2) =:= 136) of
                                                                                                                                true ->
                                                                                                                                    case (al_nth(1, St2) =:= R) of
                                                                                                                                        true ->
                                                                                                                                            case (al_nth(2, St2) =:= 0) of
                                                                                                                                                true ->
                                                                                                                                                    case (al_nth(3, St2) =:= al_car(al_cdr(Zro))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (not (R =:= B)) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (not (R =:= X)) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case ((X =:= 3) orelse (X =:= 12) orelse (X =:= 13) orelse (X =:= 14) orelse (X =:= 15)) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xa_be_x64_i32_fits((al_nth(2, Addi) - D1))) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xa_be_x64_sp_reg_dead_bfs(V, N, LblM, X, nil, [al_wrap((I + 6))], #{})) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 6)), N, nil), 16);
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
                    end
                end)) of
                true -> R_1 = al_car(al_cdr(Ins)),
                D1_1 = al_nth(5, Ins),
                St1_1 = al_at(V, al_wrap((I + 1))),
                D2 = al_nth(2, al_at(V, al_wrap((I + 2)))),
                Zro_1 = al_at(V, al_wrap((I + 3))),
                xa_be_x64_sp_post_polish(
                    V,
                    al_wrap((I + 6)),
                    N,
                    LblM,
                    LtM,
                    BadM,
                    [[136, R_1, (D2 - D1_1), al_car(al_cdr(Zro_1))] | [Zro_1 | [St1_1 | al_cons(Ins, Acc)]]]
                );
                false -> case ((not (BadM =:= nil orelse BadM =:= [])) andalso
                    (Op =:= 2) andalso
                    (al_nth(2, Ins) =:= 5) andalso
                    (al_wrap((I + 5)) < N) andalso
                    al_truthy(begin
                        D = al_car(al_cdr(Ins)),
                        Off = al_nth(3, Ins),
                        I1 = al_at(V, al_wrap((I + 1))),
                        I2 = al_at(V, al_wrap((I + 2))),
                        I3 = al_at(V, al_wrap((I + 3))),
                        I4 = al_at(V, al_wrap((I + 4))),
                        I5 = al_at(V, al_wrap((I + 5))),
                        case (not maps:is_key(Off, BadM)) of
                            true ->
                                case (not (D =:= 11)) of
                                    true ->
                                        case (not (D =:= 4)) of
                                            true ->
                                                case (not (D =:= 5)) of
                                                    true ->
                                                        case (al_car(I1) =:= 31) of
                                                            true ->
                                                                case (al_car(al_cdr(I1)) =:= D) of
                                                                    true ->
                                                                        case (al_car(I2) =:= 2) of
                                                                            true ->
                                                                                case (al_nth(2, I2) =:= 5) of
                                                                                    true ->
                                                                                        case (not (al_car(al_cdr(I2)) =:= D)) of
                                                                                            true ->
                                                                                                case (not (al_car(al_cdr(I2)) =:= 11)) of
                                                                                                    true ->
                                                                                                        case (al_car(I3) =:= 148) of
                                                                                                            true ->
                                                                                                                case (al_car(al_cdr(I3)) =:= 11) of
                                                                                                                    true ->
                                                                                                                        case (al_nth(3, I3) =:= D) of
                                                                                                                            true ->
                                                                                                                                case (not (al_nth(2, I3) =:= D)) of
                                                                                                                                    true ->
                                                                                                                                        case (not (al_nth(2, I3) =:= 4)) of
                                                                                                                                            true ->
                                                                                                                                                case (not (al_nth(2, I3) =:= 5)) of
                                                                                                                                                    true ->
                                                                                                                                                        case (not (al_nth(2, I3) =:= 11)) of
                                                                                                                                                            true ->
                                                                                                                                                                case (al_car(I4) =:= 144) of
                                                                                                                                                                    true ->
                                                                                                                                                                        case (al_nth(1, I4) =:= 11) of
                                                                                                                                                                            true ->
                                                                                                                                                                                case (al_nth(3, I4) =:= al_car(al_cdr(I2))) of
                                                                                                                                                                                    true ->
                                                                                                                                                                                        case (I5 =:= Ins) of
                                                                                                                                                                                            true ->
                                                                                                                                                                                                xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 6)), N, nil), 16);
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
                        end
                    end)) of
                    true -> D_1 = al_car(al_cdr(Ins)),
                    I1_1 = al_at(V, al_wrap((I + 1))),
                    I2_1 = al_at(V, al_wrap((I + 2))),
                    I3_1 = al_at(V, al_wrap((I + 3))),
                    I4_1 = al_at(V, al_wrap((I + 4))),
                    xa_be_x64_sp_post_polish(
                        V,
                        al_wrap((I + 6)),
                        N,
                        LblM,
                        LtM,
                        BadM,
                        [I4_1 | [[148, 11, al_nth(2, I3_1), 11, al_nth(4, I3_1), al_nth(5, I3_1)] | [I2_1 | [[31, 11, al_nth(2, I1_1)] | [[1, 11, D_1] | al_cons(Ins, Acc)]]]]]
                    );
                    false -> case ((Op =:= 11) andalso
                        (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                        (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                        (not al_null(xa_be_x64_sp_try_add_lea_fold(V, I, N, LtM)))) of
                        true -> M = xa_be_x64_sp_try_add_lea_fold(V, I, N, LtM),
                        xa_be_x64_sp_post_polish(V, al_cdr(M), N, LblM, LtM, BadM, (al_car(M) ++ Acc));
                        false -> xa_be_x64_sp_post_polish(V, al_wrap((I + 1)), N, LblM, LtM, BadM, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Scan up to 5 `r`-free ops after `(11 r imm1)` for `(148 r b r 0 imm2)` (folding `imm1` into the `lea` disp).
% local
xa_be_x64_sp_try_add_lea_fold(V, I, N, LtM) ->
    Ins = al_at(V, I),
    R = al_car(al_cdr(Ins)),
    Imm1 = al_nth(2, Ins),
    case (not al_truthy(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 1)), N, nil), 16))) of
        true -> nil;
        false -> xa_be_x64_sp_scan_add_lea(V, al_wrap((I + 1)), N, R, Imm1, LtM, 5, nil)
    end.

%% Helper walk for `xa-be-x64-sp-try-add-lea-fold`.
% local
% -spec xa_be_x64_sp_scan_add_lea(any(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_be_x64_sp_scan_add_lea(V, J, N, R, Imm1, LtM, Fuel, Acc) ->
    case ((J >= N) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_at(V, J),
            Op = al_car(Ins),
            case ((Op =:= 148) andalso
                (al_car(al_cdr(Ins)) =:= R) andalso
                (al_nth(4, Ins) =:= 0) andalso
                (((al_nth(3, Ins) =:= R) andalso (not (al_nth(2, Ins) =:= R))) orelse
                    ((al_nth(2, Ins) =:= R) andalso (not (al_nth(3, Ins) =:= R)))) andalso
                al_truthy(begin
                    B = case (al_nth(3, Ins) =:= R) of
                        true -> al_nth(2, Ins);
                        false -> al_nth(3, Ins)
                    end,
                    D2 = (Imm1 + al_nth(5, Ins)),
                    case al_truthy(xa_be_x64_i32_fits(D2)) of
                        true ->
                            (not ((B =:= 5) andalso (D2 < 0)));
                        false -> nil
                    end
                end)) of
                true -> B_1 = case (al_nth(3, Ins) =:= R) of
                    true -> al_nth(2, Ins);
                    false -> al_nth(3, Ins)
                end,
                al_cons(al_cons([148, R, B_1, R, 0, (Imm1 + al_nth(5, Ins))], Acc), al_wrap((J + 1)));
                false -> case (((Op =:= 4) orelse (Op =:= 10) orelse (Op =:= 11) orelse (Op =:= 12)) andalso
                    (not (al_car(al_cdr(Ins)) =:= R))) of
                    true -> xa_be_x64_sp_scan_add_lea(
                        V,
                        al_wrap((J + 1)),
                        N,
                        R,
                        Imm1,
                        LtM,
                        al_wrap((Fuel - 1)),
                        al_cons(Ins, Acc)
                    );
                    false -> case ((Op =:= 22) andalso (not (al_car(al_cdr(Ins)) =:= R)) andalso (not (al_nth(2, Ins) =:= R))) of
                        true -> xa_be_x64_sp_scan_add_lea(
                            V,
                            al_wrap((J + 1)),
                            N,
                            R,
                            Imm1,
                            LtM,
                            al_wrap((Fuel - 1)),
                            al_cons(Ins, Acc)
                        );
                        false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, Ins), LtM))) of
                            true -> xa_be_x64_sp_scan_add_lea(
                                V,
                                al_wrap((J + 1)),
                                N,
                                R,
                                Imm1,
                                LtM,
                                al_wrap((Fuel - 1)),
                                al_cons(Ins, Acc)
                            );
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Framed `no-tc`+`noguard` spill optimization: base-add remat/fold, free NHR cs promotion, redundant diamond threading,
%% entry-dominated alignment-check elision, and post-polish (dead-cs lea-delta, dup-reload, add+lea).
%% Fails closed if `ir` contains any indirect register jump (`op 60`).
xa_be_x64_framed_raw_opt(Ir, AllowP) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse
        (not al_truthy(AllowP)) orelse
        al_truthy(xa_be_x64_ext_has_indirect_p(Ir))) of
        true -> Ir;
        false ->
            Ir1 = xa_be_x64_remat_add_spills(Ir),
            Ir2 = xa_be_x64_promote_one_spill(Ir1),
            Ir3 = xa_be_x64_drop_entry_dom_tests(Ir2),
            Lt = xa_be_x64_pp_lbl_tails(Ir3, #{}),
            Mx = al_wrap((xa_be_x64_sp_max_lbl(Ir3, 100000) + 1)),
            Ir4 = xa_be_x64_sp_thread_diamond(Ir3, Lt, Mx, #{}, nil),
            Sp4 = xa_be_x64_fcs_split_pro(Ir4, nil),
            Sc4 = case (Sp4 =:= nil orelse Sp4 =:= []) of
                true -> nil;
                false -> xa_be_x64_sp_scan_rbp(al_nth(2, Sp4), #{}, #{})
            end,
            Bad4 = case (Sc4 =:= nil orelse Sc4 =:= []) of
                true -> nil;
                false -> al_car(Sc4)
            end,
            Ix = xa_be_x64_sp_index_ir(Ir4, 0, #{}, nil),
            Lt4 = xa_be_x64_pp_lbl_tails(Ir4, #{}),
            xa_be_x64_sp_post_polish(al_car(Ix), 0, al_len(al_car(Ix)), al_cdr(Ix), Lt4, Bad4, nil)
    end.

%% Fold `(23 d s)` (`add d, s`) into a directly following `[d+disp]` load or store as a scale-1 SIB op when `d` and flags die.
xa_be_x64_lv_fold_add_sib(D, S, O0, L0) ->
    case ((D =:= 4) orelse
        (D =:= 5) orelse
        (S =:= 4) orelse
        (S =:= 5) orelse
        (not ((L0 band 65536) =:= 0))) of
        true -> nil;
        false ->
            Op0 = al_car(O0),
            DDead = ((L0 band al_wrap((1 bsl (D band 63)))) =:= 0),
            case (((Op0 =:= 11) orelse (Op0 =:= 12)) andalso
                (al_nth(1, O0) =:= D) andalso
                al_truthy(begin
                    Dp = case (Op0 =:= 11) of
                        true -> al_nth(2, O0);
                        false -> al_wrap((0 - al_nth(2, O0)))
                    end,
                    xa_be_x64_i32_fits(Dp)
                end)) of
                true -> [
                    148,
                    D,
                    D,
                    S,
                    0,
                    case (Op0 =:= 11) of
                        true -> al_nth(2, O0);
                        false -> al_wrap((0 - al_nth(2, O0)))
                    end
                ];
                false -> case ((Op0 =:= 14) andalso
                    (al_nth(2, O0) =:= D) andalso
                    ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                    (not (al_nth(1, O0) =:= 4)) andalso
                    (not (al_nth(1, O0) =:= 5)) andalso
                    al_truthy(xa_be_x64_i32_fits(al_nth(3, O0)))) of
                    true -> [148, al_nth(1, O0), D, S, 0, al_nth(3, O0)];
                    false -> case (((Op0 =:= 2) orelse (Op0 =:= 38)) andalso
                        (al_nth(2, O0) =:= D) andalso
                        ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                        al_truthy(xa_be_x64_i32_fits(al_nth(3, O0)))) of
                        true -> Nop = case (Op0 =:= 2) of
                            true -> 187;
                            false -> 40
                        end,
                        Dp_1 = al_nth(3, O0),
                        case (Dp_1 =:= 0) of
                            true -> [Nop, al_nth(1, O0), D, S];
                            false -> [Nop, al_nth(1, O0), D, S, Dp_1]
                        end;
                        false -> case (((Op0 =:= 3) orelse (Op0 =:= 39)) andalso
                            (al_nth(1, O0) =:= D) andalso
                            al_truthy(DDead) andalso
                            (not (al_nth(3, O0) =:= D)) andalso
                            al_truthy(xa_be_x64_i32_fits(al_nth(2, O0)))) of
                            true -> Nop_1 = case (Op0 =:= 3) of
                                true -> 188;
                                false -> 41
                            end,
                            Dp_2 = al_nth(2, O0),
                            case (Dp_2 =:= 0) of
                                true -> [Nop_1, D, S, al_nth(3, O0)];
                                false -> [Nop_1, D, S, al_nth(3, O0), Dp_2]
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Fold `(34 a k)` (k in 1..3) into following `(23 d b)`, `(148 d b i 0 disp)`, or (k=3) `(187/188)` scaled SIB op.
xa_be_x64_lv_fold_shl_add(A, K, O0, L0) ->
    case ((not is_number(K)) orelse
        (K < 1) orelse
        (K > 3) orelse
        (A =:= 4) orelse
        (A =:= 5) orelse
        (not ((L0 band 65536) =:= 0))) of
        true -> nil;
        false ->
            Op0 = al_car(O0),
            Ad = ((L0 band al_wrap((1 bsl (A band 63)))) =:= 0),
            case (Op0 =:= 23) of
                true -> D = al_nth(1, O0),
                B = al_nth(2, O0),
                case ((D =:= 4) orelse (D =:= 5) orelse (B =:= 4) orelse (B =:= 5) orelse (D =:= B)) of
                    true -> nil;
                    false -> case (D =:= A) of
                        true -> [148, A, B, A, K, 0];
                        false -> case ((B =:= A) andalso al_truthy(Ad)) of
                            true -> [148, D, D, A, K, 0];
                            false -> nil
                        end
                    end
                end;
                false -> case ((Op0 =:= 148) andalso
                    (al_nth(4, O0) =:= 0) andalso
                    ((al_nth(1, O0) =:= A) orelse al_truthy(Ad))) of
                    true -> B_1 = al_nth(2, O0),
                    Ix = al_nth(3, O0),
                    Other = case ((Ix =:= A) andalso (not (B_1 =:= A))) of
                        true -> B_1;
                        false -> case ((B_1 =:= A) andalso (not (Ix =:= A))) of
                            true -> Ix;
                            false -> -1
                        end
                    end,
                    case ((Other < 0) orelse (Other =:= 5)) of
                        true -> nil;
                        false -> [148, al_nth(1, O0), Other, A, K, al_nth(5, O0)]
                    end;
                    false -> case ((K =:= 3) andalso (Op0 =:= 187) andalso ((al_nth(1, O0) =:= A) orelse al_truthy(Ad))) of
                        true -> B_2 = al_nth(2, O0),
                        Ix_1 = al_nth(3, O0),
                        Dp = xa_idx_disp(O0),
                        Other_1 = case ((Ix_1 =:= A) andalso (not (B_2 =:= A))) of
                            true -> B_2;
                            false -> case ((B_2 =:= A) andalso (not (Ix_1 =:= A))) of
                                true -> Ix_1;
                                false -> -1
                            end
                        end,
                        case ((Other_1 < 0) orelse (Other_1 =:= 5)) of
                            true -> nil;
                            false -> case (Dp =:= 0) of
                                true -> [44, al_nth(1, O0), Other_1, A];
                                false -> [44, al_nth(1, O0), Other_1, A, Dp]
                            end
                        end;
                        false -> case ((K =:= 3) andalso (Op0 =:= 188) andalso al_truthy(Ad) andalso (not (al_nth(3, O0) =:= A))) of
                            true -> B_3 = al_nth(1, O0),
                            Ix_2 = al_nth(2, O0),
                            Dp_1 = xa_idx_disp(O0),
                            Other_2 = case ((Ix_2 =:= A) andalso (not (B_3 =:= A))) of
                                true -> B_3;
                                false -> case ((B_3 =:= A) andalso (not (Ix_2 =:= A))) of
                                    true -> Ix_2;
                                    false -> -1
                                end
                            end,
                            case ((Other_2 < 0) orelse (Other_2 =:= 5)) of
                                true -> nil;
                                false -> case (Dp_1 =:= 0) of
                                    true -> [45, Other_2, A, al_nth(3, O0)];
                                    false -> [45, Other_2, A, al_nth(3, O0), Dp_1]
                                end
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Fold `(148 d b idx sc disp1)` into a directly following displacement add/lea or matching-scale SIB load/store.
xa_be_x64_lv_fold_leasib(Ins, O0, L0) ->
    D = al_nth(1, Ins),
    B = al_nth(2, Ins),
    Ix = al_nth(3, Ins),
    Sc = al_nth(4, Ins),
    Dp1 = al_nth(5, Ins),
    Op0 = al_car(O0),
    DDead = ((L0 band al_wrap((1 bsl (D band 63)))) =:= 0),
    case ((B =:= 5) orelse (Ix =:= 4) orelse (Ix =:= 5)) of
        true -> nil;
        false -> case (((Op0 =:= 11) orelse (Op0 =:= 12)) andalso
            (al_nth(1, O0) =:= D) andalso
            ((L0 band 65536) =:= 0)) of
            true -> Sum = (Dp1 + case (Op0 =:= 11) of
    true -> al_nth(2, O0);
    false -> al_wrap((0 - al_nth(2, O0)))
end),
            case al_truthy(xa_be_x64_i32_fits(Sum)) of
                true -> [148, D, B, Ix, Sc, Sum];
                false -> nil
            end;
            false -> case ((Op0 =:= 14) andalso
                (al_nth(2, O0) =:= D) andalso
                ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                (not (al_nth(1, O0) =:= 4)) andalso
                (not (al_nth(1, O0) =:= 5)) andalso
                al_truthy(xa_be_x64_i32_fits((Dp1 + al_nth(3, O0))))) of
                true -> [148, al_nth(1, O0), B, Ix, Sc, (Dp1 + al_nth(3, O0))];
                false -> case (((Op0 =:= 2) orelse (Op0 =:= 38) orelse (Op0 =:= 135) orelse (Op0 =:= 245)) andalso
                    (al_nth(2, O0) =:= D) andalso
                    ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                    al_truthy(xa_be_x64_i32_fits((Dp1 + al_nth(3, O0))))) of
                    true -> Sum_1 = (Dp1 + al_nth(3, O0)),
                    Nop = case ((Op0 =:= 2) andalso (Sc =:= 3)) of
                        true -> 44;
                        false -> case ((Op0 =:= 2) andalso (Sc =:= 0)) of
                            true -> 187;
                            false -> case ((Op0 =:= 38) andalso (Sc =:= 0)) of
                                true -> 40;
                                false -> case ((Op0 =:= 245) andalso (Sc =:= 0)) of
                                    true -> 246;
                                    false -> case ((Op0 =:= 135) andalso (Sc =:= 2)) of
                                        true -> 42;
                                        false -> case ((Op0 =:= 135) andalso (Sc =:= 0)) of
                                            true -> 247;
                                            false -> 0
                                        end
                                    end
                                end
                            end
                        end
                    end,
                    case (Nop =:= 0) of
                        true -> nil;
                        false -> case (Sum_1 =:= 0) of
                            true -> [Nop, al_nth(1, O0), B, Ix];
                            false -> [Nop, al_nth(1, O0), B, Ix, Sum_1]
                        end
                    end;
                    false -> case (((Op0 =:= 3) orelse (Op0 =:= 39) orelse (Op0 =:= 136)) andalso
                        (al_nth(1, O0) =:= D) andalso
                        al_truthy(DDead) andalso
                        (not (al_nth(3, O0) =:= D)) andalso
                        al_truthy(xa_be_x64_i32_fits((Dp1 + al_nth(2, O0))))) of
                        true -> Sum_2 = (Dp1 + al_nth(2, O0)),
                        Nop_1 = case ((Op0 =:= 3) andalso (Sc =:= 3)) of
                            true -> 45;
                            false -> case ((Op0 =:= 3) andalso (Sc =:= 0)) of
                                true -> 188;
                                false -> case ((Op0 =:= 39) andalso (Sc =:= 0)) of
                                    true -> 41;
                                    false -> case ((Op0 =:= 136) andalso (Sc =:= 2)) of
                                        true -> 43;
                                        false -> case ((Op0 =:= 136) andalso (Sc =:= 0)) of
                                            true -> 248;
                                            false -> 0
                                        end
                                    end
                                end
                            end
                        end,
                        case (Nop_1 =:= 0) of
                            true -> nil;
                            false -> case (Sum_2 =:= 0) of
                                true -> [Nop_1, B, Ix, al_nth(3, O0)];
                                false -> [Nop_1, B, Ix, al_nth(3, O0), Sum_2]
                            end
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Match 1..2 consecutive integer `jcc` ops whose targets keep `r` dead for `shl`+`cmp` chain elision.
% local
xa_be_x64_lv_shl_cmp_jccs(R, Xs, Ls, LblToBid, LiveInM, Jn, Acc) ->
    case ((Jn > 0) andalso
        (is_list(Xs) andalso Xs =/= []) andalso
        al_truthy(begin
            X = al_car(Xs),
            case ((al_car(X) =:= 5) orelse (al_car(X) =:= 6)) of
                true ->
                    case al_truthy(xa_be_x64_invertible_cc_p(al_nth(1, X))) of
                        true ->
                            begin
                                Tin = xa_be_x64_lv_tgt_in(al_nth(2, X), LblToBid, LiveInM),
                                ((Tin >= 0) andalso ((Tin band al_wrap((1 bsl (R band 63)))) =:= 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end)) of
        true ->
            xa_be_x64_lv_shl_cmp_jccs(
                R,
                al_cdr(Xs),
                al_cdr(Ls),
                LblToBid,
                LiveInM,
                al_wrap((Jn - 1)),
                al_cons(al_car(Xs), Acc)
            );
        false -> [Acc, Xs, Ls]
    end.

%% Match 1..8 `(10 r K_i)` + `jcc` comparisons right after zero-extended load + `shl r, k` (k in 1..3) with `r` dead at
%% every exit, returning `(list rev-rewritten live-after tail-out tail-lives)` or nil.
xa_be_x64_lv_shl_cmp_chain(R, K, Mask, Xs, Ls, LblToBid, LiveInM, N, Acc) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Lx = al_car(Ls),
            case ((al_car(X) =:= 10) andalso
                (al_nth(1, X) =:= R) andalso
                al_truthy(begin
                    Imm = al_nth(2, X),
                    (is_number(Imm) andalso (Imm >= 0) andalso ((Imm band Mask) =:= 0))
                end)) of
                true ->
                    Ncmp = [10, R, (al_nth(2, X) bsr (K band 63))],
                    case ((Lx band al_wrap((1 bsl (R band 63)))) =:= 0) of
                        true ->
                            case (al_null(al_cdr(Xs)) orelse
                                (not ((al_car(al_car(al_cdr(Xs))) =:= 5) orelse (al_car(al_car(al_cdr(Xs))) =:= 6))) orelse
                                al_truthy(xa_be_x64_invertible_cc_p(al_nth(1, al_car(al_cdr(Xs)))))) of
                                true -> [al_cons(Ncmp, Acc), Lx, al_cdr(Xs), al_cdr(Ls)];
                                false -> nil
                            end;
                        false ->
                            Jr = xa_be_x64_lv_shl_cmp_jccs(R, al_cdr(Xs), al_cdr(Ls), LblToBid, LiveInM, 2, al_cons(Ncmp, Acc)),
                            case (al_nth(1, Jr) =:= al_cdr(Xs)) of
                                true -> nil;
                                false ->
                                    xa_be_x64_lv_shl_cmp_chain(
                                        R,
                                        K,
                                        Mask,
                                        al_nth(1, Jr),
                                        al_nth(2, Jr),
                                        LblToBid,
                                        LiveInM,
                                        al_wrap((N - 1)),
                                        al_nth(0, Jr)
                                    )
                            end
                    end;
                false -> nil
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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

