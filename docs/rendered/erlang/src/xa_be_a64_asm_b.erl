% [Alien pure view (erlang) | 46 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_a64_peep_branch_select/3, xa_be_a64_peep_al_isect/3, xa_be_a64_peep_const_isect/3, xa_be_a64_peep_al_has_key_p/2, xa_be_a64_peep_al_del_key_loop/3, xa_be_a64_peep_al_del_key/2, xa_be_a64_peep_kt_kill/2, xa_be_a64_peep_kt_set/4, xa_be_a64_peep_tag_keep_cs/2, xa_be_a64_peep_kt_bl/1, xa_be_a64_peep_regs1617_ue_loop/4, xa_be_a64_peep_reg_ue_p/3, xa_be_a64_peep_x16_ue_p/2, xa_be_a64_peep_x16_dead_tail_p/3, xa_be_a64_peep_eval_cmp_cc/3, xa_be_a64_peep_range_skip_b/2, xa_be_a64_peep_fold_range/6, xa_be_a64_peep_record_edge/10, xa_be_a64_peep_refine_bcond/4, xa_be_a64_peep_run_r6/15, xa_be_a64_peep_run_loop/16, xa_be_a64_peep_run/11, xa_be_a64_peep_gbit/1, xa_be_a64_str_pfx_loop/4, xa_be_a64_str_pfx_p/2, xa_be_a64_peep_aligned8_lbl_p/1, xa_be_a64_peep_noreturn_trap_p/1, xa_be_a64_peep_bl_use/4, xa_be_a64_peep_live_ud/4, xa_be_a64_peep_pure_dce_p/1, xa_be_a64_peep_retargetable_p/1, xa_be_a64_peep_split_blks_ex/14, xa_be_a64_peep_split_blks/13]).

%% Test whether static data label `lbl` names an immutable startup-initialized `.data` constant safe to read speculatively.
% local
xa_be_a64_peep_const_data_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case case (al_len(Lbl) >= 5) of
                true ->
                    begin
                        P5 = al_sub(Lbl, 0, 5),
                        ((P5 =:= "xsym_") orelse (P5 =:= "xstr_") orelse (P5 =:= "xbig_"))
                    end;
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((al_len(Lbl) >= 3) andalso (al_sub(Lbl, 0, 3) =:= "xq_"))
            end;
        false -> nil
    end.

%% Return the destination GPR `d` (`0..28`, `d != 16`) if `ins` is a pure non-faulting non-flag-setting op reading no `x16`, else `-1`.
% local
xa_be_a64_peep_csel_op_dst(Ins) ->
    Op = al_car(Ins),
    D = al_nth(1, Ins),
    case (not (is_number(D) andalso (D >= 0) andalso (D =< 28) andalso (not (D =:= 16)))) of
        true -> -1;
        false ->
            case Op of
                AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add' -> D;
                'adr-ldr-x' -> case al_truthy(xa_be_a64_peep_const_data_lbl_p(al_nth(2, Ins))) of
                    true -> D;
                    false -> -1
                end;
                AlCase_2 when AlCase_2 =:= 'mov-rr'; AlCase_2 =:= 'neg-r'; AlCase_2 =:= 'mvn-r'; AlCase_2 =:= 'add-i'; AlCase_2 =:= 'sub-i'; AlCase_2 =:= 'add-i12'; AlCase_2 =:= 'sub-i12'; AlCase_2 =:= 'and-bm'; AlCase_2 =:= 'orr-bm'; AlCase_2 =:= 'eor-bm'; AlCase_2 =:= ubfm; AlCase_2 =:= sbfm -> S = al_nth(2, Ins),
                case ((S >= 0) andalso (S < 31) andalso (not (S =:= 16))) of
                    true -> D;
                    false -> -1
                end;
                AlCase_3 when AlCase_3 =:= 'add-r'; AlCase_3 =:= 'sub-r'; AlCase_3 =:= 'and-r'; AlCase_3 =:= 'orr-r'; AlCase_3 =:= 'eor-r'; AlCase_3 =:= 'bic-r'; AlCase_3 =:= 'orn-r'; AlCase_3 =:= 'add-r-lsl'; AlCase_3 =:= 'sub-r-lsl' -> A = al_nth(2, Ins),
                B = al_nth(3, Ins),
                case ((A >= 0) andalso
                    (A < 31) andalso
                    (not (A =:= 16)) andalso
                    (B >= 0) andalso
                    (B < 31) andalso
                    (not (B =:= 16))) of
                    true -> D;
                    false -> -1
                end;
                _ -> -1
            end
    end.

%% Classify a pure `csel` diamond arm as `'zero`, `'one`, `'neg1`, `(cons 'reg s)`, or `'op`.
% local
xa_be_a64_peep_csel_kind(Ins) ->
    Op = al_car(Ins),
    case ((Op =:= movz) andalso (al_nth(3, Ins) =:= 0) andalso (al_nth(2, Ins) =:= 0)) of
        true -> zero;
        false -> case ((Op =:= movz) andalso (al_nth(3, Ins) =:= 0) andalso (al_nth(2, Ins) =:= 1)) of
            true -> one;
            false -> case ((Op =:= movn) andalso (al_nth(3, Ins) =:= 0) andalso (al_nth(2, Ins) =:= 0)) of
                true -> neg1;
                false -> case (Op =:= 'mov-rr') of
                    true -> al_cons(reg, al_nth(2, Ins));
                    false -> op
                end
            end
        end
    end.

%% Rewrite the destination GPR of a `csel-op-dst`-verified instruction to `nd` (`16`).
% local
xa_be_a64_peep_csel_retgt(Ins, Nd) ->
    [al_car(Ins) | al_cons(Nd, al_cdr(al_cdr(Ins)))].

%% Build a branchless `csel`/`csinc`/`csinv`/`cset` sequence computing `ins-t` when `cc` holds else `ins-f` into `d`, or nil.
% local
xa_be_a64_peep_csel_pair(D, InsT, InsF, Cc, X16Dead) ->
    Kt = xa_be_a64_peep_csel_kind(InsT),
    Kf = xa_be_a64_peep_csel_kind(InsF),
    Inv = xa_be_a64_invert_cc(Cc),
    case (Inv =:= nil orelse Inv =:= []) of
        true -> nil;
        false -> case ((Kt =:= one) andalso (Kf =:= zero)) of
            true -> [[cset, D, Cc]];
            false -> case ((Kt =:= zero) andalso (Kf =:= one)) of
                true -> [[cset, D, Inv]];
                false -> case ((Kt =:= neg1) andalso (Kf =:= zero)) of
                    true -> [[csinv, D, 31, 31, Inv]];
                    false -> case ((Kt =:= zero) andalso (Kf =:= neg1)) of
                        true -> [[csinv, D, 31, 31, Cc]];
                        false -> case ((is_list(Kt) andalso Kt =/= []) andalso (is_list(Kf) andalso Kf =/= [])) of
                            true -> [[csel, D, al_cdr(Kt), al_cdr(Kf), Cc]];
                            false -> case ((is_list(Kt) andalso Kt =/= []) andalso (Kf =:= zero)) of
                                true -> [[csel, D, al_cdr(Kt), 31, Cc]];
                                false -> case ((Kt =:= zero) andalso (is_list(Kf) andalso Kf =/= [])) of
                                    true -> [[csel, D, 31, al_cdr(Kf), Cc]];
                                    false -> case ((is_list(Kt) andalso Kt =/= []) andalso (Kf =:= one)) of
                                        true -> [[csinc, D, al_cdr(Kt), 31, Cc]];
                                        false -> case ((Kt =:= one) andalso (is_list(Kf) andalso Kf =/= [])) of
                                            true -> [[csinc, D, al_cdr(Kf), 31, Inv]];
                                            false -> case ((is_list(Kt) andalso Kt =/= []) andalso (Kf =:= neg1)) of
                                                true -> [[csinv, D, al_cdr(Kt), 31, Cc]];
                                                false -> case ((Kt =:= neg1) andalso (is_list(Kf) andalso Kf =/= [])) of
                                                    true -> [[csinv, D, al_cdr(Kf), 31, Inv]];
                                                    false -> case (Kf =:= zero) of
                                                        true -> [InsT, [csel, D, D, 31, Cc]];
                                                        false -> case (Kt =:= zero) of
                                                            true -> [InsF, [csel, D, 31, D, Cc]];
                                                            false -> case (Kf =:= one) of
                                                                true -> [InsT, [csinc, D, D, 31, Cc]];
                                                                false -> case (Kt =:= one) of
                                                                    true -> [InsF, [csinc, D, D, 31, Inv]];
                                                                    false -> case (Kf =:= neg1) of
                                                                        true -> [InsT, [csinv, D, D, 31, Cc]];
                                                                        false -> case (Kt =:= neg1) of
                                                                            true -> [InsF, [csinv, D, D, 31, Inv]];
                                                                            false -> case (is_list(Kf) andalso Kf =/= []) of
                                                                                true -> case (not (al_cdr(Kf) =:= D)) of
                                                                                    true -> [InsT, [csel, D, D, al_cdr(Kf), Cc]];
                                                                                    false -> case al_truthy(X16Dead) of
                                                                                        true -> [xa_be_a64_peep_csel_retgt(InsT, 16), [csel, D, 16, al_cdr(Kf), Cc]];
                                                                                        false -> nil
                                                                                    end
                                                                                end;
                                                                                false -> case (is_list(Kt) andalso Kt =/= []) of
                                                                                    true -> case (not (al_cdr(Kt) =:= D)) of
                                                                                        true -> [InsF, [csel, D, al_cdr(Kt), D, Cc]];
                                                                                        false -> case al_truthy(X16Dead) of
                                                                                            true -> [xa_be_a64_peep_csel_retgt(InsF, 16), [csel, D, al_cdr(Kt), 16, Cc]];
                                                                                            false -> nil
                                                                                        end
                                                                                    end;
                                                                                    false -> case al_truthy(X16Dead) of
                                                                                        true -> [xa_be_a64_peep_csel_retgt(InsT, 16), InsF, [csel, D, 16, D, Cc]];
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

%% Fold zero-scratch skip-1 conditional updates and full 4/5-instruction non-faulting diamonds (`bcond`, `cbz`/`cbnz`,
%% `tbz`/`tbnz`) into branchless `csel`/`csinc`/`csinv`/`cset` sequences while strictly preserving NZCV, `x16` hygiene, and refcounts.
% local
xa_be_a64_peep_fold_select_ex(Br, R1, Tgt, RefM, BackM, FlagM, X16OkP) ->
    Op = al_car(Br),
    case (R1 =:= nil orelse R1 =:= []) of
        true -> nil;
        false -> case ((Op =:= bcond) andalso al_truthy(xa_be_a64_peep_leading_lbl_p(al_cdr(R1), Tgt))) of
            true -> Sel0 = xa_be_a64_peep_branch_select(Br, R1, Tgt),
            case (Sel0 =:= nil orelse Sel0 =:= []) of
                true -> nil;
                false -> al_cons([Sel0], al_cdr(R1))
            end;
            false -> case (al_truthy(xa_be_a64_peep_local_lbl_p(Tgt)) andalso
                (maps:get(Tgt, RefM, nil) =:= 1) andalso
                (not maps:is_key(Tgt, BackM)) andalso
                al_pairp(al_cdr(R1)) andalso
                (al_car(al_car(al_cdr(R1))) =:= b) andalso
                al_pairp(al_cdr(al_cdr(R1))) andalso
                (al_car(al_car(al_cdr(al_cdr(R1)))) =:= lbl) andalso
                (al_nth(1, al_car(al_cdr(al_cdr(R1)))) =:= Tgt) andalso
                al_pairp(al_cdr(al_cdr(al_cdr(R1))))) of
                true -> InsF = al_car(R1),
                Lj = al_nth(1, al_car(al_cdr(R1))),
                R3 = al_cdr(al_cdr(al_cdr(R1))),
                InsT = al_car(R3),
                Tail = al_cdr(R3),
                case ((Tgt =:= Lj) orelse (not al_truthy(xa_be_a64_peep_leading_lbl_p(Tail, Lj)))) of
                    true -> nil;
                    false ->
                        D = xa_be_a64_peep_csel_op_dst(InsF),
                        case ((D < 0) orelse (not (xa_be_a64_peep_csel_op_dst(InsT) =:= D))) of
                            true -> nil;
                            false ->
                                CondOk = case (Op =:= bcond) of
                                    true -> case (xa_be_a64_cc_code(al_nth(1, Br)) < 14) of
                                        true -> al_cons(nil, al_nth(1, Br));
                                        false -> nil
                                    end;
                                    false -> case ((Op =:= cbz) orelse (Op =:= cbnz)) of
                                        true -> R = al_nth(1, Br),
                                        case ((R >= 0) andalso
                                            (R =< 28) andalso
                                            (not (R =:= 16)) andalso
                                            al_truthy(xa_be_a64_peep_flags_dead_next_p(Tail, FlagM, 16))) of
                                            true ->
                                                al_cons(['cmp-i', R, 0], case (Op =:= cbz) of
    true -> "eq";
    false -> "ne"
end);
                                            false -> nil
                                        end;
                                        false -> case ((Op =:= tbz) orelse (Op =:= tbnz)) of
                                            true -> R_1 = al_nth(1, Br),
                                            Bit = al_nth(2, Br),
                                            case ((R_1 >= 0) andalso
                                                (R_1 =< 28) andalso
                                                (not (R_1 =:= 16)) andalso
                                                (Bit >= 0) andalso
                                                (Bit =< 63) andalso
                                                al_truthy(xa_be_a64_peep_flags_dead_next_p(Tail, FlagM, 16))) of
                                                true ->
                                                    al_cons(['tst-bm', R_1, (al_wrap((64 - Bit)) band 63), 0], case (Op =:= tbz) of
    true -> "eq";
    false -> "ne"
end);
                                                false -> nil
                                            end;
                                            false -> nil
                                        end
                                    end
                                end,
                                case (CondOk =:= nil orelse CondOk =:= []) of
                                    true -> nil;
                                    false ->
                                        PreCmp = al_car(CondOk),
                                        Cc = al_cdr(CondOk),
                                        X16Dead = xa_be_a64_peep_x16_dead_tail_p(Tail, X16OkP, 12),
                                        Seq = xa_be_a64_peep_csel_pair(D, InsT, InsF, Cc, X16Dead),
                                        case (Seq =:= nil orelse Seq =:= []) of
                                            true -> nil;
                                            false ->
                                                al_cons(case (PreCmp =:= nil orelse PreCmp =:= []) of
    true -> Seq;
    false -> al_cons(PreCmp, Seq)
end, Tail)
                                        end
                                end
                        end
                end;
                false -> nil
            end
        end
    end.

%% Replace a branch over one register-only assignment with the corresponding conditional select.
%% The fallthrough assignment is not an independent entry point; the join label and NZCV stay intact.
xa_be_a64_peep_branch_select(Br, Rest, Tgt) ->
    case ((al_car(Br) =:= bcond) andalso
        (is_list(Rest) andalso Rest =/= []) andalso
        al_truthy(xa_be_a64_peep_leading_lbl_p(al_cdr(Rest), Tgt)) andalso
        (xa_be_a64_cc_code(al_nth(1, Br)) < 14)) of
        true ->
            Ins = al_car(Rest),
            Op = al_car(Ins),
            D = al_nth(1, Ins),
            S = al_nth(2, Ins),
            Cc = al_nth(1, Br),
            case Op of
                AlCase_1 when AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= 'add-i' -> case ((D < 31) andalso (S < 31) andalso ((not (Op =:= 'add-i')) orelse (al_nth(3, Ins) =:= 1))) of
                    true ->
                        [
                            case Op of
                                'mov-rr' -> csel;
                                'neg-r' -> csneg;
                                'mvn-r' -> csinv;
                                _ -> csinc
                            end,
                            D,
                            D,
                            S,
                            Cc
                        ];
                    false -> nil
                end;
                AlCase_2 when AlCase_2 =:= movn; AlCase_2 =:= movz -> case ((D < 31) andalso
                    (al_nth(3, Ins) =:= 0) andalso
                    ((S =:= 0) orelse ((Op =:= movz) andalso (S =:= 1)))) of
                    true ->
                        [
                            case (Op =:= movn) of
                                true -> csinv;
                                false -> case (S =:= 1) of
                                    true -> csinc;
                                    false -> csel
                                end
                            end,
                            D,
                            D,
                            31,
                            Cc
                        ];
                    false -> nil
                end;
                _ -> nil
            end;
        false -> nil
    end.

%% Exact key-value intersection of two association lists `a1` and `a2`.
xa_be_a64_peep_al_isect(A1, A2, Acc) ->
    case ((A1 =:= nil orelse A1 =:= []) orelse (A2 =:= nil orelse A2 =:= [])) of
        true -> Acc;
        false ->
            P = al_car(A1),
            Hit = xa_be_a64_peep_al_get(al_car(P), A2),
            case ((not (Hit =:= nil orelse Hit =:= [])) andalso (Hit =:= al_cdr(P))) of
                true -> xa_be_a64_peep_al_isect(al_cdr(A1), A2, al_cons(P, Acc));
                false -> xa_be_a64_peep_al_isect(al_cdr(A1), A2, Acc)
            end
    end.

%% Intersect two constant-fact alists `(reg . int|'nz)`, preserving exact constants and joining distinct non-zero facts to `'nz`.
xa_be_a64_peep_const_isect(C1, C2, Acc) ->
    case ((C1 =:= nil orelse C1 =:= []) orelse (C2 =:= nil orelse C2 =:= [])) of
        true -> Acc;
        false ->
            P = al_car(C1),
            K = al_car(P),
            V1 = al_cdr(P),
            V2 = xa_be_a64_peep_al_get(K, C2),
            case (V2 =:= nil orelse V2 =:= []) of
                true -> xa_be_a64_peep_const_isect(al_cdr(C1), C2, Acc);
                false -> case (V1 =:= V2) of
                    true -> xa_be_a64_peep_const_isect(al_cdr(C1), C2, al_cons(P, Acc));
                    false -> case (((V1 =:= nz) orelse (is_number(V1) andalso (not (V1 =:= 0)))) andalso
                        ((V2 =:= nz) orelse (is_number(V2) andalso (not (V2 =:= 0))))) of
                        true -> xa_be_a64_peep_const_isect(al_cdr(C1), C2, al_cons(al_cons(K, nz), Acc));
                        false -> xa_be_a64_peep_const_isect(al_cdr(C1), C2, Acc)
                    end
                end
            end
    end.

%% Read-only key presence check for single-key alists (`const-m`, `tag-m`).
xa_be_a64_peep_al_has_key_p(K, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= K) of
            true -> true;
            false -> xa_be_a64_peep_al_has_key_p(K, al_cdr(Al))
        end
    end.

%% Tail-recursive single-key filter for `const-m`/`tag-m`.
xa_be_a64_peep_al_del_key_loop(K, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            case (al_car(P) =:= K) of
                true -> xa_be_a64_peep_al_del_key_loop(K, al_cdr(Al), Acc);
                false -> xa_be_a64_peep_al_del_key_loop(K, al_cdr(Al), al_cons(P, Acc))
            end
    end.

%% Remove key `k` from a single-key alist without allocating when `k` is absent.
xa_be_a64_peep_al_del_key(K, Al) ->
    case ((Al =:= nil orelse Al =:= []) orelse (not al_truthy(xa_be_a64_peep_al_has_key_p(K, Al)))) of
        true -> Al;
        false -> xa_be_a64_peep_al_del_key_loop(K, Al, nil)
    end.

%% Kill GPR `d` from `(const-m . tag-m)` pair `kt`.
xa_be_a64_peep_kt_kill(D, Kt) ->
    case ((D >= 31) orelse (al_null(al_car(Kt)) andalso al_null(al_cdr(Kt)))) of
        true -> Kt;
        false -> al_cons(xa_be_a64_peep_al_del_key(D, al_car(Kt)), xa_be_a64_peep_al_del_key(D, al_cdr(Kt)))
    end.

%% Kill `d` and optionally bind `(d . cval)` in `const-m` and `(d . tval)` in `tag-m`.
xa_be_a64_peep_kt_set(D, Cval, Tval, Kt) ->
    case (D >= 31) of
        true -> Kt;
        false ->
            C0 = xa_be_a64_peep_al_del_key(D, al_car(Kt)),
            T0 = xa_be_a64_peep_al_del_key(D, al_cdr(Kt)),
            C1 = case (Cval =:= nil orelse Cval =:= []) of
                true -> C0;
                false -> al_cons(al_cons(D, Cval), C0)
            end,
            T1 = case (Tval =:= nil orelse Tval =:= []) of
                true -> T0;
                false -> al_cons(al_cons(D, Tval), T0)
            end,
            al_cons(C1, T1)
    end.

%% Filter `tag-m` across a call (`bl`): callee-saved `x19..x25` preserve their low 3 tag bits even across copying GC.
xa_be_a64_peep_tag_keep_cs(Tm, Acc) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> Acc;
        false ->
            P = al_car(Tm),
            R = al_car(P),
            case ((R >= 19) andalso (R =< 25)) of
                true -> xa_be_a64_peep_tag_keep_cs(al_cdr(Tm), al_cons(P, Acc));
                false -> xa_be_a64_peep_tag_keep_cs(al_cdr(Tm), Acc)
            end
    end.

%% Update `(const-m . tag-m)` across a `bl` call (clearing `const-m` and caller-saved `tag-m`, preserving callee-saved `tag-m`).
xa_be_a64_peep_kt_bl(Kt) ->
    case al_null(al_cdr(Kt)) of
        true -> [nil];
        false -> al_cons(nil, xa_be_a64_peep_tag_keep_cs(al_cdr(Kt), nil))
    end.

%% Single-pass check returning bitmask of whether `x16` (bit 0) and/or `x17` (bit 1) are upward-exposed after any label in `xs`.
xa_be_a64_peep_regs1617_ue_loop(Xs, In16, In17, Ue) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ue =:= 3)) of
        true -> Ue;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= lbl) of
                true -> xa_be_a64_peep_regs1617_ue_loop(al_cdr(Xs), ((Ue band 1) =:= 0), ((Ue band 2) =:= 0), Ue);
                false -> case ((not al_truthy(In16)) andalso (not al_truthy(In17))) of
                    true -> xa_be_a64_peep_regs1617_ue_loop(al_cdr(Xs), nil, nil, Ue);
                    false -> case ((Op =:= bl) orelse (Op =:= ret) orelse (Op =:= brk)) of
                        true -> xa_be_a64_peep_regs1617_ue_loop(al_cdr(Xs), nil, nil, Ue);
                        false -> case ((Op =:= b) orelse
                            (Op =:= 'b-far') orelse
                            (Op =:= bcond) orelse
                            (Op =:= 'bcond-far') orelse
                            (Op =:= 'stp-pre') orelse
                            (Op =:= 'ldp-post') orelse
                            (Op =:= nop)) of
                            true -> xa_be_a64_peep_regs1617_ue_loop(al_cdr(Xs), In16, In17, Ue);
                            false -> case ((Op =:= cbz) orelse
                                (Op =:= cbnz) orelse
                                (Op =:= 'cbz-far') orelse
                                (Op =:= 'cbnz-far') orelse
                                (Op =:= tbz) orelse
                                (Op =:= tbnz) orelse
                                (Op =:= 'tbz-far') orelse
                                (Op =:= 'tbnz-far')) of
                                true -> R = al_car(al_cdr(Ins)),
                                U16 = case al_truthy(In16) of true -> (R =:= 16); false -> nil end,
                                U17 = case al_truthy(In17) of true -> (R =:= 17); false -> nil end,
                                Ue1 = (Ue bor (case al_truthy(U16) of
    true -> 1;
    false -> 0
end bor case al_truthy(U17) of
    true -> 2;
    false -> 0
end)),
                                xa_be_a64_peep_regs1617_ue_loop(
                                    al_cdr(Xs),
                                    case al_truthy(In16) of true -> (not al_truthy(U16)); false -> nil end,
                                    case al_truthy(In17) of true -> (not al_truthy(U17)); false -> nil end,
                                    Ue1
                                );
                                false -> N16 = case (not al_truthy(In16)) of
                                    true -> nil;
                                    false -> case al_truthy(xa_be_a64_peep_kills_gpr_p(Ins, 16)) of
                                        true -> nil;
                                        false -> case al_truthy(xa_be_a64_peep_not_reads_gpr_p(Ins, 16)) of
                                            true -> true;
                                            false -> ue
                                        end
                                    end
                                end,
                                N17 = case (not al_truthy(In17)) of
                                    true -> nil;
                                    false -> case al_truthy(xa_be_a64_peep_kills_gpr_p(Ins, 17)) of
                                        true -> nil;
                                        false -> case al_truthy(xa_be_a64_peep_not_reads_gpr_p(Ins, 17)) of
                                            true -> true;
                                            false -> ue
                                        end
                                    end
                                end,
                                Ue1_1 = (Ue bor (case (N16 =:= ue) of
    true -> 1;
    false -> 0
end bor case (N17 =:= ue) of
    true -> 2;
    false -> 0
end)),
                                xa_be_a64_peep_regs1617_ue_loop(al_cdr(Xs), (N16 =:= true), (N17 =:= true), Ue1_1)
                            end
                        end
                    end
                end
            end
    end.

%% Check whether GPR `reg` (`16` or `17`) is ever upward-exposed (read before written) after any label in `xs`.
xa_be_a64_peep_reg_ue_p(Xs, Reg, InBlk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= lbl) of
                true -> xa_be_a64_peep_reg_ue_p(al_cdr(Xs), Reg, true);
                false -> case (not al_truthy(InBlk)) of
                    true -> xa_be_a64_peep_reg_ue_p(al_cdr(Xs), Reg, nil);
                    false -> case (al_truthy(xa_be_a64_peep_kills_gpr_p(Ins, Reg)) orelse
                        (Op =:= bl) orelse
                        (Op =:= ret) orelse
                        (Op =:= brk)) of
                        true -> xa_be_a64_peep_reg_ue_p(al_cdr(Xs), Reg, nil);
                        false -> case ((Op =:= b) orelse
                            (Op =:= 'b-far') orelse
                            (Op =:= bcond) orelse
                            (Op =:= 'bcond-far') orelse
                            (Op =:= 'stp-pre') orelse
                            (Op =:= 'ldp-post') orelse
                            (Op =:= nop)) of
                            true -> xa_be_a64_peep_reg_ue_p(al_cdr(Xs), Reg, InBlk);
                            false -> case ((Op =:= cbz) orelse
                                (Op =:= cbnz) orelse
                                (Op =:= 'cbz-far') orelse
                                (Op =:= 'cbnz-far') orelse
                                (Op =:= tbz) orelse
                                (Op =:= tbnz) orelse
                                (Op =:= 'tbz-far') orelse
                                (Op =:= 'tbnz-far')) of
                                true -> case (al_nth(1, Ins) =:= Reg) of
                                    true -> true;
                                    false -> xa_be_a64_peep_reg_ue_p(al_cdr(Xs), Reg, InBlk)
                                end;
                                false -> case al_truthy(xa_be_a64_peep_not_reads_gpr_p(Ins, Reg)) of
                                    true -> xa_be_a64_peep_reg_ue_p(al_cdr(Xs), Reg, InBlk);
                                    false -> true
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Check whether `x16` is ever upward-exposed (read before written) after any label in `xs`.
xa_be_a64_peep_x16_ue_p(Xs, InBlk) ->
    xa_be_a64_peep_reg_ue_p(Xs, 16, InBlk).

%% Prove `x16` is dead in straight-line `tail` (assuming `x16-ok-p` proves `x16` is never upward-exposed at any label).
xa_be_a64_peep_x16_dead_tail_p(Xs, X16OkP, Fuel) ->
    case (not al_truthy(X16OkP)) of
        true -> nil;
        false -> case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
            true -> nil;
            false -> Ins = al_car(Xs),
            Op = al_car(Ins),
            case (al_truthy(xa_be_a64_peep_kills_gpr_p(Ins, 16)) orelse
                (Op =:= lbl) orelse
                (Op =:= b) orelse
                (Op =:= 'b-far') orelse
                (Op =:= bl) orelse
                (Op =:= ret) orelse
                (Op =:= brk)) of
                true -> true;
                false -> case ((Op =:= bcond) orelse
                    (Op =:= 'bcond-far') orelse
                    (Op =:= 'stp-pre') orelse
                    (Op =:= 'ldp-post') orelse
                    (Op =:= nop)) of
                    true -> xa_be_a64_peep_x16_dead_tail_p(al_cdr(Xs), X16OkP, al_wrap((Fuel - 1)));
                    false -> case ((Op =:= cbz) orelse
                        (Op =:= cbnz) orelse
                        (Op =:= 'cbz-far') orelse
                        (Op =:= 'cbnz-far') orelse
                        (Op =:= tbz) orelse
                        (Op =:= tbnz) orelse
                        (Op =:= 'tbz-far') orelse
                        (Op =:= 'tbnz-far')) of
                        true -> case (al_nth(1, Ins) =:= 16) of
                            true -> nil;
                            false -> xa_be_a64_peep_x16_dead_tail_p(al_cdr(Xs), X16OkP, al_wrap((Fuel - 1)))
                        end;
                        false -> case al_truthy(xa_be_a64_peep_not_reads_gpr_p(Ins, 16)) of
                            true -> xa_be_a64_peep_x16_dead_tail_p(al_cdr(Xs), X16OkP, al_wrap((Fuel - 1)));
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Statically evaluate `cmp c, imm` (`0 <= imm <= 4095`, signed fixnum `c`) under ARMv8 condition `cc`; returns `'t`, `'f`, or `'unk`.
xa_be_a64_peep_eval_cmp_cc(Cc, C, Imm) ->
    case ((Cc =:= "eq") orelse (Cc =:= "e")) of
        true -> case (C =:= Imm) of
            true -> true;
            false -> f
        end;
        false -> case (Cc =:= "ne") of
            true -> case (not (C =:= Imm)) of
                true -> true;
                false -> f
            end;
            false -> case ((Cc =:= "lt") orelse (Cc =:= "l")) of
                true -> case (C < Imm) of
                    true -> true;
                    false -> f
                end;
                false -> case (Cc =:= "ge") of
                    true -> case (C >= Imm) of
                        true -> true;
                        false -> f
                    end;
                    false -> case (Cc =:= "le") of
                        true -> case (C =< Imm) of
                            true -> true;
                            false -> f
                        end;
                        false -> case ((Cc =:= "gt") orelse (Cc =:= "g")) of
                            true -> case (C > Imm) of
                                true -> true;
                                false -> f
                            end;
                            false -> case ((Cc =:= "cc") orelse (Cc =:= "lo") orelse (Cc =:= "b")) of
                                true -> case ((C >= 0) andalso (C < Imm)) of
                                    true -> true;
                                    false -> f
                                end;
                                false -> case ((Cc =:= "cs") orelse (Cc =:= "hs") orelse (Cc =:= "ae")) of
                                    true -> case ((C < 0) orelse (C >= Imm)) of
                                        true -> true;
                                        false -> f
                                    end;
                                    false -> case ((Cc =:= "ls") orelse (Cc =:= "be")) of
                                        true -> case ((C >= 0) andalso (C =< Imm)) of
                                            true -> true;
                                            false -> f
                                        end;
                                        false -> case ((Cc =:= "hi") orelse (Cc =:= "a")) of
                                            true -> case ((C < 0) orelse (C > Imm)) of
                                                true -> true;
                                                false -> f
                                            end;
                                            false -> unk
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

%% Skip an optional `(b L_out)` before leading `(lbl L_out)` so un-inverted `b.le L_in; b L_out; L_out:` matches range fusion.
xa_be_a64_peep_range_skip_b(Tail, LOut) ->
    case ((is_list(Tail) andalso Tail =/= []) andalso
        (al_car(al_car(Tail)) =:= b) andalso
        (al_nth(1, al_car(Tail)) =:= LOut) andalso
        al_truthy(xa_be_a64_peep_leading_lbl_p(al_cdr(Tail), LOut))) of
        true -> al_cdr(Tail);
        false -> Tail
    end.

%% Try signed range-check fusion on `(cmp-i r lo)` + `r1` with active `copy-m` substitution on the second compare
%% (handling direct `b.lt L_out`, un-inverted `b.ge L_mid; b L_out; L_mid:`, closed `[lo, hi]`, and half-open `[lo, hi)`):
%% 1) `cmp r, lo; b.lt L_out; cmp r, hi; b.le L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.ls L_in`
%% 2) `cmp r, lo; b.lt L_out; cmp r, hi; b.gt L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.hi L_out`
%% 3) `cmp r, lo; b.lt L_out; cmp r, hi; b.lt L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.cc L_in`
%% 4) `cmp r, lo; b.lt L_out; cmp r, hi; b.ge L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.cs L_out`
%% Valid for all 64-bit signed `r` when `0 <= lo <= hi <= 4095` (`lo < hi` for half-open), NZCV flags and `x16` are dead.
% local
xa_be_a64_peep_fold_range_cm(R, Lo, R1, RefM, FlagM, X16OkP, CopyM) ->
    case ((not al_truthy(X16OkP)) orelse
        (R < 0) orelse
        (R > 28) orelse
        (R =:= 16) orelse
        (Lo < 0) orelse
        (Lo > 4095) orelse
        (not ((is_list(R1) andalso R1 =/= []) andalso
            al_pairp(al_cdr(R1)) andalso
            al_pairp(al_cdr(al_cdr(R1)))))) of
        true -> nil;
        false ->
            B1 = al_car(R1),
            S1 = case ((al_car(B1) =:= bcond) andalso ((al_nth(1, B1) =:= "lt") orelse (al_nth(1, B1) =:= "l"))) of
                true -> al_cons(al_nth(2, B1), al_cdr(R1));
                false -> case ((al_car(B1) =:= bcond) andalso
                    (al_nth(1, B1) =:= "ge") andalso
                    (al_car(al_nth(1, R1)) =:= b) andalso
                    (al_car(al_nth(2, R1)) =:= lbl) andalso
                    (al_nth(1, al_nth(2, R1)) =:= al_nth(2, B1)) andalso
                    (maps:get(al_nth(2, B1), RefM, nil) =:= 1)) of
                    true -> al_cons(al_nth(1, al_nth(1, R1)), al_cdr(al_cdr(al_cdr(R1))));
                    false -> nil
                end
            end,
            case ((S1 =:= nil orelse S1 =:= []) orelse
                (not (al_pairp(al_cdr(S1)) andalso al_pairp(al_cdr(al_cdr(S1)))))) of
                true -> nil;
                false ->
                    LOut = al_car(S1),
                    After1 = al_cdr(S1),
                    C2 = al_car(After1),
                    B2 = al_nth(1, After1),
                    Tail0 = al_cdr(al_cdr(After1)),
                    case ((al_car(C2) =:= 'cmp-i') andalso
                        (xa_be_a64_peep_cp_reg(al_nth(1, C2), CopyM) =:= R) andalso
                        al_truthy(begin
                            Hi = al_nth(2, C2),
                            ((Hi >= Lo) andalso (Hi =< 4095))
                        end) andalso
                        (al_car(B2) =:= bcond)) of
                        true ->
                            Hi_1 = al_nth(2, C2),
                            Cc2 = al_nth(1, B2),
                            LTgt = al_nth(2, B2),
                            Tail1 = xa_be_a64_peep_range_skip_b(Tail0, LOut),
                            case ((Cc2 =:= "le") andalso
                                al_truthy(xa_be_a64_peep_leading_lbl_p(Tail1, LOut)) andalso
                                al_truthy(xa_be_a64_peep_flags_dead_both_p(Tail1, LTgt, FlagM)) andalso
                                al_truthy(xa_be_a64_peep_x16_dead_tail_p(Tail1, X16OkP, 12))) of
                                true -> [['sub-i', 16, R, Lo] | [['cmp-i', 16, al_wrap((Hi_1 - Lo))] | al_cons([bcond, "ls", LTgt], Tail1)]];
                                false -> case (((Cc2 =:= "gt") orelse (Cc2 =:= "g")) andalso
                                    (LTgt =:= LOut) andalso
                                    al_truthy(xa_be_a64_peep_flags_dead_both_p(Tail0, LOut, FlagM)) andalso
                                    al_truthy(xa_be_a64_peep_x16_dead_tail_p(Tail0, X16OkP, 12))) of
                                    true -> [['sub-i', 16, R, Lo] | [['cmp-i', 16, al_wrap((Hi_1 - Lo))] | al_cons([bcond, "hi", LOut], Tail0)]];
                                    false -> case ((Hi_1 > Lo) andalso
                                        ((Cc2 =:= "lt") orelse (Cc2 =:= "l")) andalso
                                        al_truthy(xa_be_a64_peep_leading_lbl_p(Tail1, LOut)) andalso
                                        al_truthy(xa_be_a64_peep_flags_dead_both_p(Tail1, LTgt, FlagM)) andalso
                                        al_truthy(xa_be_a64_peep_x16_dead_tail_p(Tail1, X16OkP, 12))) of
                                        true -> [['sub-i', 16, R, Lo] | [['cmp-i', 16, al_wrap((Hi_1 - Lo))] | al_cons([bcond, "cc", LTgt], Tail1)]];
                                        false -> case ((Hi_1 > Lo) andalso
                                            (Cc2 =:= "ge") andalso
                                            (LTgt =:= LOut) andalso
                                            al_truthy(xa_be_a64_peep_flags_dead_both_p(Tail0, LOut, FlagM)) andalso
                                            al_truthy(xa_be_a64_peep_x16_dead_tail_p(Tail0, X16OkP, 12))) of
                                            true -> [['sub-i', 16, R, Lo] | [['cmp-i', 16, al_wrap((Hi_1 - Lo))] | al_cons([bcond, "cs", LOut], Tail0)]];
                                            false -> nil
                                        end
                                    end
                                end
                            end;
                        false -> nil
                    end
            end
    end.

%% Public wrapper for signed range-check fusion with empty `copy-m`.
xa_be_a64_peep_fold_range(R, Lo, R1, RefM, FlagM, X16OkP) ->
    xa_be_a64_peep_fold_range_cm(R, Lo, R1, RefM, FlagM, X16OkP, nil).

%% Record/intersect forward-only incoming edge state `(copy and slot ext const tag csig mvclr)` at local label `tgt`.
%% Strip `x16`/`x17` from every register-tracked map to preserve strict intra-block scratch register discipline.
xa_be_a64_peep_record_edge(Tgt, CopyM, AndM, SlotM, ExtM, Kt, CmpSig, MvclrP, BackM, EdgeM) ->
    case ((not al_truthy(xa_be_a64_peep_local_lbl_p(Tgt))) orelse maps:is_key(Tgt, BackM)) of
        true -> EdgeM;
        false ->
            Cm0 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_a64_peep_al_del_copy(17, xa_be_a64_peep_al_del_copy(16, CopyM, nil), nil)
            end,
            Am0 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_a64_peep_al_del_and(17, xa_be_a64_peep_al_del_and(16, AndM, nil), nil)
            end,
            Sm0 = case (SlotM =:= nil orelse SlotM =:= []) of
                true -> nil;
                false -> xa_be_a64_peep_al_del_slot_reg(17, xa_be_a64_peep_al_del_slot_reg(16, SlotM, nil), nil)
            end,
            Em0 = case (ExtM =:= nil orelse ExtM =:= []) of
                true -> nil;
                false -> xa_be_a64_peep_al_del_ext(17, xa_be_a64_peep_al_del_ext(16, ExtM, nil), nil)
            end,
            Kc0 = xa_be_a64_peep_al_del_key(17, xa_be_a64_peep_al_del_key(16, al_car(Kt))),
            Kt0 = xa_be_a64_peep_al_del_key(17, xa_be_a64_peep_al_del_key(16, al_cdr(Kt))),
            Cs0 = xa_be_a64_peep_csig_kill(17, xa_be_a64_peep_csig_kill(16, CmpSig)),
            case (not maps:is_key(Tgt, EdgeM)) of
                true -> al_put(EdgeM, Tgt, [Cm0, Am0, Sm0, Em0, Kc0, Kt0, Cs0, MvclrP]);
                false ->
                    Prev = maps:get(Tgt, EdgeM, nil),
                    al_put(EdgeM, Tgt, [
    xa_be_a64_peep_al_isect(al_nth(0, Prev), Cm0, nil),
    xa_be_a64_peep_al_isect(al_nth(1, Prev), Am0, nil),
    xa_be_a64_peep_al_isect(al_nth(2, Prev), Sm0, nil),
    xa_be_a64_peep_al_isect(al_nth(3, Prev), Em0, nil),
    xa_be_a64_peep_const_isect(al_nth(4, Prev), Kc0, nil),
    xa_be_a64_peep_al_isect(al_nth(5, Prev), Kt0, nil),
    case (al_nth(6, Prev) =:= Cs0) of
        true -> Cs0;
        false -> nil
    end,
    case al_truthy(al_nth(7, Prev)) of true -> MvclrP; false -> nil end
])
            end
    end.

%% Derive branch-sensitive `(taken-kt . fall-kt)` for `(bcond cc tgt)` using `cmp-sig` and `and-m`.
xa_be_a64_peep_refine_bcond(Cc, CmpSig, AndM, Kt) ->
    case (CmpSig =:= nil orelse CmpSig =:= []) of
        true -> al_cons(Kt, Kt);
        false ->
            Ci = al_nth(0, CmpSig),
            Cop = al_car(Ci),
            case ((Cop =:= 'cmp-i') andalso (al_nth(1, Ci) < 31)) of
                true -> R = al_nth(1, Ci),
                Imm = al_nth(2, Ci),
                AmHit = case ((Imm >= 0) andalso (Imm =< 7) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                    true -> xa_be_a64_peep_al_get(R, AndM);
                    false -> nil
                end,
                TagBase = case ((is_list(AmHit) andalso AmHit =/= []) andalso
                    (al_nth(1, AmHit) =:= 'and-bm') andalso
                    (al_nth(2, AmHit) =:= 0) andalso
                    (al_nth(3, AmHit) =:= 2)) of
                    true -> al_nth(0, AmHit);
                    false -> -1
                end,
                EqKt0 = xa_be_a64_peep_kt_set(R, Imm, (Imm band 7), Kt),
                EqKt = case (TagBase >= 0) of
                    true -> xa_be_a64_peep_kt_set(TagBase, xa_be_a64_peep_al_get(TagBase, al_car(EqKt0)), Imm, EqKt0);
                    false -> EqKt0
                end,
                NeKt = case ((Imm =:= 0) andalso al_null(xa_be_a64_peep_al_get(R, al_car(Kt)))) of
                    true -> xa_be_a64_peep_kt_set(R, nz, xa_be_a64_peep_al_get(R, al_cdr(Kt)), Kt);
                    false -> Kt
                end,
                case ((Cc =:= "eq") orelse (Cc =:= "e")) of
                    true -> al_cons(EqKt, NeKt);
                    false -> case (Cc =:= "ne") of
                        true -> al_cons(NeKt, EqKt);
                        false -> al_cons(Kt, Kt)
                    end
                end;
                false -> case ((Cop =:= 'tst-bm') andalso
                    (al_nth(1, Ci) < 31) andalso
                    (al_nth(2, Ci) =:= 0) andalso
                    (al_nth(3, Ci) =:= 2)) of
                    true -> R_1 = al_nth(1, Ci),
                    ZKt = xa_be_a64_peep_kt_set(R_1, xa_be_a64_peep_al_get(R_1, al_car(Kt)), 0, Kt),
                    case ((Cc =:= "eq") orelse (Cc =:= "e")) of
                        true -> al_cons(ZKt, Kt);
                        false -> case (Cc =:= "ne") of
                            true -> al_cons(Kt, ZKt);
                            false -> al_cons(Kt, Kt)
                        end
                    end;
                    false -> al_cons(Kt, Kt)
                end
            end
    end.

%% Single-pass O(n) forward AArch64 peephole optimizer with forward-edge state intersection (`edge-m`),
%% branch-sensitive `const-m`/`tag-m` propagation, static branch folding, signed range-check fusion,
%% `[x28+224]` clear tracking, and `fpd-env` x29-derived alias tracking.
%% `cfg` is `(vec ref-m flag-m ret1-m back-m sv-m x16-ok-p)`.
xa_be_a64_peep_run_r6(Xs, Cfg, SafeSlotMin, FpdEnv, Fpd, CopyM, AndM, SlotM0, QslotM0, ExtM, Kt, CmpSig, MvclrP, EdgeM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins0 = al_car(Xs),
            Ins = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> Ins0;
                false -> xa_be_a64_peep_copy_prop(Ins0, CopyM)
            end,
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            FpdHit = case (not (Fpd =:= 0)) of true -> xa_be_a64_peep_fpd_store_hit_p(Ins, Fpd); false -> nil end,
            SlotM = case al_truthy(FpdHit) of
                true -> nil;
                false -> SlotM0
            end,
            QslotM = case al_truthy(FpdHit) of
                true -> nil;
                false -> QslotM0
            end,
            Fpd1 = case (FpdEnv =:= nil orelse FpdEnv =:= []) of
                true -> 0;
                false -> xa_be_a64_peep_fpd_step(Ins, Fpd, FpdEnv, SafeSlotMin)
            end,
            case Op of
                lbl -> Lbl = al_car(al_cdr(Ins)),
                RefM = al_at(Cfg, 0),
                BackM = al_at(Cfg, 3),
                FallP = ((Acc =:= nil orelse Acc =:= []) orelse
                    (not al_truthy(case al_car(al_car(Acc)) of
                        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= ret; AlCase_1 =:= brk; AlCase_1 =:= br -> true;
                        _ -> nil
                    end))),
                Acc1 = xa_be_a64_peep_trim_acc_lbl(Acc, Lbl),
                case (al_truthy(xa_be_a64_peep_local_lbl_p(Lbl)) andalso (not maps:is_key(Lbl, RefM))) of
                    true -> xa_be_a64_peep_run_r6(
                        R1,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc1
                    );
                    false -> case (al_truthy(xa_be_a64_peep_local_lbl_p(Lbl)) andalso
                        (not maps:is_key(Lbl, BackM)) andalso
                        maps:is_key(Lbl, EdgeM)) of
                        true -> Ec = maps:get(Lbl, EdgeM, nil),
                        CmIn = case al_truthy(FallP) of
                            true -> xa_be_a64_peep_al_isect(CopyM, al_nth(0, Ec), nil);
                            false -> al_nth(0, Ec)
                        end,
                        AmIn = case al_truthy(FallP) of
                            true -> xa_be_a64_peep_al_isect(AndM, al_nth(1, Ec), nil);
                            false -> al_nth(1, Ec)
                        end,
                        SmIn = case al_truthy(FallP) of
                            true -> xa_be_a64_peep_al_isect(SlotM, al_nth(2, Ec), nil);
                            false -> al_nth(2, Ec)
                        end,
                        EmIn = case al_truthy(FallP) of
                            true -> xa_be_a64_peep_al_isect(ExtM, al_nth(3, Ec), nil);
                            false -> al_nth(3, Ec)
                        end,
                        KcIn = case al_truthy(FallP) of
                            true -> xa_be_a64_peep_const_isect(al_car(Kt), al_nth(4, Ec), nil);
                            false -> al_nth(4, Ec)
                        end,
                        KtIn = case al_truthy(FallP) of
                            true -> xa_be_a64_peep_al_isect(al_cdr(Kt), al_nth(5, Ec), nil);
                            false -> al_nth(5, Ec)
                        end,
                        CsIn = case al_truthy(FallP) of
                            true ->
                                case (CmpSig =:= al_nth(6, Ec)) of
                                    true -> CmpSig;
                                    false -> nil
                                end;
                            false -> al_nth(6, Ec)
                        end,
                        MvIn = case al_truthy(FallP) of
                            true -> case al_truthy(MvclrP) of true -> al_nth(7, Ec); false -> nil end;
                            false -> al_nth(7, Ec)
                        end,
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CmIn,
                            AmIn,
                            SmIn,
                            nil,
                            EmIn,
                            al_cons(KcIn, KtIn),
                            CsIn,
                            MvIn,
                            EdgeM,
                            al_cons(Ins, Acc1)
                        );
                        false -> xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            nil,
                            nil,
                            nil,
                            nil,
                            nil,
                            [nil],
                            nil,
                            nil,
                            EdgeM,
                            al_cons(Ins, Acc1)
                        )
                    end
                end;
                'mov-rr' -> D = al_car(al_cdr(Ins)),
                S = al_nth(2, Ins),
                Fmo = case ((D < 31) andalso
                    (S < 31) andalso
                    (not (D =:= 29)) andalso
                    (not (D =:= S)) andalso
                    (is_list(R1) andalso R1 =/= [])) of
                    true ->
                        F0 = xa_be_a64_peep_fold_mov_op(D, S, al_car(R1)),
                        case (not (F0 =:= nil orelse F0 =:= [])) of
                            true -> F0;
                            false -> xa_be_a64_peep_fold_mov_mem(D, S, al_car(R1), al_cdr(R1))
                        end;
                    false -> nil
                end,
                Fmc = case ((Fmo =:= nil orelse Fmo =:= []) andalso
                    (D < 31) andalso
                    (S < 31) andalso
                    (not (D =:= 29)) andalso
                    (not (D =:= S))) of
                    true -> xa_be_a64_peep_fold_mov_cmp_br(D, S, R1, al_at(Cfg, 2));
                    false -> nil
                end,
                case (D =:= S) of
                    true -> xa_be_a64_peep_run_r6(
                        R1,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc
                    );
                    false -> case (not (Fmo =:= nil orelse Fmo =:= [])) of
                        true -> xa_be_a64_peep_run_r6(
                            al_cons(Fmo, al_cdr(R1)),
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                        false -> case (not (Fmc =:= nil orelse Fmc =:= [])) of
                            true -> xa_be_a64_peep_run_r6(
                                Fmc,
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                CopyM,
                                AndM,
                                SlotM,
                                QslotM,
                                ExtM,
                                Kt,
                                CmpSig,
                                MvclrP,
                                EdgeM,
                                Acc
                            );
                            false -> case ((D < 31) andalso
                                (not (D =:= 29)) andalso
                                (is_list(R1) andalso R1 =/= []) andalso
                                al_truthy(xa_be_a64_peep_kills_gpr_p(al_car(R1), D))) of
                                true -> xa_be_a64_peep_run_r6(
                                    R1,
                                    Cfg,
                                    SafeSlotMin,
                                    FpdEnv,
                                    Fpd1,
                                    CopyM,
                                    AndM,
                                    SlotM,
                                    QslotM,
                                    ExtM,
                                    Kt,
                                    CmpSig,
                                    MvclrP,
                                    EdgeM,
                                    Acc
                                );
                                false -> case ((D < 31) andalso
                                    (S < 31) andalso
                                    (not (CopyM =:= nil orelse CopyM =:= [])) andalso
                                    al_truthy(begin
                                        C1 = xa_be_a64_peep_al_get(D, CopyM),
                                        C2 = xa_be_a64_peep_al_get(S, CopyM),
                                        (((not (C1 =:= nil orelse C1 =:= [])) andalso (C1 =:= S)) orelse
                                            ((not (C2 =:= nil orelse C2 =:= [])) andalso (C2 =:= D)))
                                    end)) of
                                    true -> xa_be_a64_peep_run_r6(
                                        R1,
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        QslotM,
                                        ExtM,
                                        Kt,
                                        CmpSig,
                                        MvclrP,
                                        EdgeM,
                                        Acc
                                    );
                                    false -> case ((D < 31) andalso (S < 31)) of
                                        true -> Cm1 = al_cons(al_cons(D, S), case (CopyM =:= nil orelse CopyM =:= []) of
    true -> nil;
    false -> xa_be_a64_peep_al_del_copy(D, CopyM, nil)
end),
                                        Am1 = case (AndM =:= nil orelse AndM =:= []) of
                                            true -> nil;
                                            false -> xa_be_a64_peep_al_del_and(D, AndM, nil)
                                        end,
                                        FpRef = (S =:= 29),
                                        Sm1 = case al_truthy(FpRef) of
                                            true -> nil;
                                            false -> case (SlotM =:= nil orelse SlotM =:= []) of
                                                true -> nil;
                                                false -> xa_be_a64_peep_al_del_slot_reg(D, SlotM, nil)
                                            end
                                        end,
                                        Qsm1 = case al_truthy(FpRef) of
                                            true -> nil;
                                            false -> QslotM
                                        end,
                                        Sext = case (ExtM =:= nil orelse ExtM =:= []) of
                                            true -> nil;
                                            false -> xa_be_a64_peep_al_get(S, ExtM)
                                        end,
                                        Em0 = case (ExtM =:= nil orelse ExtM =:= []) of
                                            true -> nil;
                                            false -> xa_be_a64_peep_al_del_ext(D, ExtM, nil)
                                        end,
                                        Em1 = case (Sext =:= nil orelse Sext =:= []) of
                                            true -> Em0;
                                            false -> al_cons(al_cons(D, Sext), Em0)
                                        end,
                                        Sc = case al_null(al_car(Kt)) of
                                            true -> nil;
                                            false -> xa_be_a64_peep_al_get(S, al_car(Kt))
                                        end,
                                        St = case al_null(al_cdr(Kt)) of
                                            true -> nil;
                                            false -> xa_be_a64_peep_al_get(S, al_cdr(Kt))
                                        end,
                                        Kt1 = xa_be_a64_peep_kt_set(D, Sc, St, Kt),
                                        Cs1 = xa_be_a64_peep_csig_kill(D, CmpSig),
                                        xa_be_a64_peep_run_r6(
                                            R1,
                                            Cfg,
                                            SafeSlotMin,
                                            FpdEnv,
                                            Fpd1,
                                            Cm1,
                                            Am1,
                                            Sm1,
                                            Qsm1,
                                            Em1,
                                            Kt1,
                                            Cs1,
                                            MvclrP,
                                            EdgeM,
                                            al_cons(Ins, Acc)
                                        );
                                        false -> xa_be_a64_peep_run_r6(
                                            R1,
                                            Cfg,
                                            SafeSlotMin,
                                            FpdEnv,
                                            Fpd1,
                                            nil,
                                            nil,
                                            nil,
                                            nil,
                                            nil,
                                            [nil],
                                            nil,
                                            nil,
                                            EdgeM,
                                            al_cons(Ins, Acc)
                                        )
                                    end
                                end
                            end
                        end
                    end
                end;
                b -> Tgt = al_car(al_cdr(Ins)),
                BackM_1 = al_at(Cfg, 3),
                case al_truthy(xa_be_a64_peep_leading_lbl_p(R1, Tgt)) of
                    true -> xa_be_a64_peep_run_r6(
                        R1,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc
                    );
                    false -> case ((is_list(Acc) andalso Acc =/= []) andalso
                        al_truthy(begin
                            Op0 = al_car(al_car(Acc)),
                            case ((Op0 =:= bcond) orelse
                                (Op0 =:= cbz) orelse
                                (Op0 =:= cbnz) orelse
                                (Op0 =:= tbz) orelse
                                (Op0 =:= tbnz)) of
                                true ->
                                    xa_be_a64_peep_leading_lbl_p(R1, xa_be_a64_peep_br_tgt(al_car(Acc)));
                                false -> nil
                            end
                        end)) of
                        true -> Inv = xa_be_a64_peep_invert_br(al_car(Acc), Tgt),
                        Em1_1 = xa_be_a64_peep_record_edge(Tgt, CopyM, AndM, SlotM, ExtM, Kt, CmpSig, MvclrP, BackM_1, EdgeM),
                        case (not (Inv =:= nil orelse Inv =:= [])) of
                            true ->
                                xa_be_a64_peep_run_r6(
                                    R1,
                                    Cfg,
                                    SafeSlotMin,
                                    FpdEnv,
                                    Fpd1,
                                    nil,
                                    nil,
                                    nil,
                                    nil,
                                    nil,
                                    [nil],
                                    nil,
                                    nil,
                                    Em1_1,
                                    al_cons(Inv, al_cdr(Acc))
                                );
                            false ->
                                xa_be_a64_peep_run_r6(
                                    R1,
                                    Cfg,
                                    SafeSlotMin,
                                    FpdEnv,
                                    Fpd1,
                                    nil,
                                    nil,
                                    nil,
                                    nil,
                                    nil,
                                    [nil],
                                    nil,
                                    nil,
                                    Em1_1,
                                    al_cons(Ins, Acc)
                                )
                        end;
                        false -> Em1_2 = xa_be_a64_peep_record_edge(Tgt, CopyM, AndM, SlotM, ExtM, Kt, CmpSig, MvclrP, BackM_1, EdgeM),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            nil,
                            nil,
                            nil,
                            nil,
                            nil,
                            [nil],
                            nil,
                            nil,
                            Em1_2,
                            al_cons(Ins, Acc)
                        )
                    end
                end;
                _ -> xa_be_a64_peep_run_r6_g2(
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    CopyM,
                    AndM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc,
                    Ins,
                    R1,
                    Op,
                    SlotM,
                    QslotM,
                    Fpd1
                )
            end
    end.

%% Dispatch group 2 of `xa-be-a64-peep-run-r6` covering the `bcond cbz cbnz tbz tbnz` arm, split out to
%% respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g3`.
% local
xa_be_a64_peep_run_r6_g2(Cfg, SafeSlotMin, FpdEnv, CopyM, AndM, ExtM, Kt, CmpSig, MvclrP, EdgeM, Acc, Ins, R1, Op, SlotM, QslotM, Fpd1) ->
    case Op of
        AlCase_1 when AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz -> Tgt = xa_be_a64_peep_br_tgt(Ins),
        RefM = al_at(Cfg, 0),
        FlagM = al_at(Cfg, 1),
        R1s = xa_be_a64_peep_skip_unref_lbls(R1, RefM),
        BackM = al_at(Cfg, 3),
        SelectEx = xa_be_a64_peep_fold_select_ex(Ins, R1, Tgt, RefM, BackM, FlagM, al_at(Cfg, 5)),
        Stat = case ((Op =:= cbz) orelse (Op =:= cbnz)) of
            true -> Cv = case al_null(al_car(Kt)) of
                true -> nil;
                false -> xa_be_a64_peep_al_get(al_nth(1, Ins), al_car(Kt))
            end,
            case (Cv =:= nil orelse Cv =:= []) of
                true -> unk;
                false -> case (Cv =:= 0) of
                    true -> case (Op =:= cbz) of
                        true -> true;
                        false -> f
                    end;
                    false -> case (Op =:= cbz) of
                        true -> f;
                        false -> true
                    end
                end
            end;
            false -> case ((Op =:= tbz) orelse (Op =:= tbnz)) of
                true -> R = al_nth(1, Ins),
                Bit = al_nth(2, Ins),
                Cv_1 = case al_null(al_car(Kt)) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_get(R, al_car(Kt))
                end,
                Tv = case ((Bit =< 2) andalso (not al_null(al_cdr(Kt)))) of
                    true -> xa_be_a64_peep_al_get(R, al_cdr(Kt));
                    false -> nil
                end,
                case (is_number(Cv_1) andalso ((Bit =< 59) orelse (Bit =:= 63))) of
                    true -> SetP = case (Bit =:= 63) of
                        true -> (Cv_1 < 0);
                        false -> (not ((Cv_1 band al_wrap((1 bsl (Bit band 63)))) =:= 0))
                    end,
                    case (Op =:= tbnz) of
                        true -> case al_truthy(SetP) of
                            true -> true;
                            false -> f
                        end;
                        false -> case al_truthy(SetP) of
                            true -> f;
                            false -> true
                        end
                    end;
                    false -> case (not (Tv =:= nil orelse Tv =:= [])) of
                        true -> SetP_1 = (not ((Tv band al_wrap((1 bsl (Bit band 63)))) =:= 0)),
                        case (Op =:= tbnz) of
                            true -> case al_truthy(SetP_1) of
                                true -> true;
                                false -> f
                            end;
                            false -> case al_truthy(SetP_1) of
                                true -> f;
                                false -> true
                            end
                        end;
                        false -> unk
                    end
                end;
                false -> case ((Op =:= bcond) andalso
                    (not (CmpSig =:= nil orelse CmpSig =:= [])) andalso
                    (al_car(al_nth(0, CmpSig)) =:= 'cmp-i')) of
                    true -> Ci = al_nth(0, CmpSig),
                    R_1 = al_nth(1, Ci),
                    Imm = al_nth(2, Ci),
                    Cc = al_nth(1, Ins),
                    Cv_2 = case al_null(al_car(Kt)) of
                        true -> nil;
                        false -> xa_be_a64_peep_al_get(R_1, al_car(Kt))
                    end,
                    Tv_1 = case al_null(al_cdr(Kt)) of
                        true -> nil;
                        false -> xa_be_a64_peep_al_get(R_1, al_cdr(Kt))
                    end,
                    case is_number(Cv_2) of
                        true -> xa_be_a64_peep_eval_cmp_cc(Cc, Cv_2, Imm);
                        false -> case ((Cv_2 =:= nz) andalso (Imm =:= 0) andalso ((Cc =:= "eq") orelse (Cc =:= "e"))) of
                            true -> f;
                            false -> case ((Cv_2 =:= nz) andalso (Imm =:= 0) andalso (Cc =:= "ne")) of
                                true -> true;
                                false -> case ((not (Tv_1 =:= nil orelse Tv_1 =:= [])) andalso
                                    (not ((Imm band 7) =:= Tv_1)) andalso
                                    ((Cc =:= "eq") orelse (Cc =:= "e"))) of
                                    true -> f;
                                    false -> case ((not (Tv_1 =:= nil orelse Tv_1 =:= [])) andalso
                                        (not ((Imm band 7) =:= Tv_1)) andalso
                                        (Cc =:= "ne")) of
                                        true -> true;
                                        false -> unk
                                    end
                                end
                            end
                        end
                    end;
                    false -> unk
                end
            end
        end,
        case (Stat =:= f) of
            true -> xa_be_a64_peep_run_r6(
                R1,
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                MvclrP,
                EdgeM,
                Acc
            );
            false -> case (Stat =:= true) of
                true -> xa_be_a64_peep_run_r6(
                    al_cons([b, Tgt], R1),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
                false -> case (not (SelectEx =:= nil orelse SelectEx =:= [])) of
                    true -> xa_be_a64_peep_run_r6(
                        xa_append_fast(al_car(SelectEx), al_cdr(SelectEx)),
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc
                    );
                    false -> case al_truthy(xa_be_a64_peep_leading_lbl_p(R1, Tgt)) of
                        true -> xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                        false -> case ((is_list(R1s) andalso R1s =/= []) andalso
                            (al_car(al_car(R1s)) =:= b) andalso
                            al_truthy(xa_be_a64_peep_leading_lbl_p(al_cdr(R1s), Tgt))) of
                            true -> Tgt2 = al_nth(1, al_car(R1s)),
                            Inv = xa_be_a64_peep_invert_br(Ins, Tgt2),
                            case (not (Inv =:= nil orelse Inv =:= [])) of
                                true ->
                                    case al_truthy(xa_be_a64_peep_leading_lbl_p(al_cdr(R1s), Tgt2)) of
                                        true ->
                                            xa_be_a64_peep_run_r6(
                                                al_cdr(R1s),
                                                Cfg,
                                                SafeSlotMin,
                                                FpdEnv,
                                                Fpd1,
                                                CopyM,
                                                AndM,
                                                SlotM,
                                                QslotM,
                                                ExtM,
                                                Kt,
                                                CmpSig,
                                                MvclrP,
                                                EdgeM,
                                                Acc
                                            );
                                        false ->
                                            xa_be_a64_peep_run_r6(
                                                al_cons(Inv, al_cdr(R1s)),
                                                Cfg,
                                                SafeSlotMin,
                                                FpdEnv,
                                                Fpd1,
                                                CopyM,
                                                AndM,
                                                SlotM,
                                                QslotM,
                                                ExtM,
                                                Kt,
                                                CmpSig,
                                                MvclrP,
                                                EdgeM,
                                                Acc
                                            )
                                    end;
                                false ->
                                    Em1 = xa_be_a64_peep_record_edge(Tgt, CopyM, AndM, SlotM, ExtM, Kt, CmpSig, MvclrP, BackM, EdgeM),
                                    xa_be_a64_peep_run_r6(
                                        R1,
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        QslotM,
                                        ExtM,
                                        Kt,
                                        CmpSig,
                                        MvclrP,
                                        Em1,
                                        al_cons(Ins, Acc)
                                    )
                            end;
                            false -> RefPr = case (Op =:= cbz) of
                                true -> R_2 = al_nth(1, Ins),
                                al_cons(xa_be_a64_peep_kt_set(R_2, 0, 0, Kt), case al_null(xa_be_a64_peep_al_get(R_2, al_car(Kt))) of
    true -> xa_be_a64_peep_kt_set(R_2, nz, xa_be_a64_peep_al_get(R_2, al_cdr(Kt)), Kt);
    false -> Kt
end);
                                false -> case (Op =:= cbnz) of
                                    true -> R_3 = al_nth(1, Ins),
                                    al_cons(case al_null(xa_be_a64_peep_al_get(R_3, al_car(Kt))) of
    true -> xa_be_a64_peep_kt_set(R_3, nz, xa_be_a64_peep_al_get(R_3, al_cdr(Kt)), Kt);
    false -> Kt
end, xa_be_a64_peep_kt_set(R_3, 0, 0, Kt));
                                    false -> case (Op =:= bcond) of
                                        true -> xa_be_a64_peep_refine_bcond(al_nth(1, Ins), CmpSig, AndM, Kt);
                                        false -> al_cons(Kt, Kt)
                                    end
                                end
                            end,
                            Em1_1 = xa_be_a64_peep_record_edge(
                                Tgt,
                                CopyM,
                                AndM,
                                SlotM,
                                ExtM,
                                al_car(RefPr),
                                CmpSig,
                                MvclrP,
                                BackM,
                                EdgeM
                            ),
                            xa_be_a64_peep_run_r6(
                                R1,
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                CopyM,
                                AndM,
                                SlotM,
                                QslotM,
                                ExtM,
                                al_cdr(RefPr),
                                CmpSig,
                                MvclrP,
                                Em1_1,
                                al_cons(Ins, Acc)
                            )
                        end
                    end
                end
            end
        end;
        _ -> xa_be_a64_peep_run_r6_g3(
            Cfg,
            SafeSlotMin,
            FpdEnv,
            CopyM,
            AndM,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            Acc,
            Ins,
            R1,
            Op,
            SlotM,
            QslotM,
            Fpd1
        )
    end.

%% Dispatch group 3 of `xa-be-a64-peep-run-r6` covering the `cmp-i` through `cmp-r tst-r cmp-r-lsl cmp-r-lsr cmp-r...` arms, split out to
%% respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g4`.
% local
xa_be_a64_peep_run_r6_g3(Cfg, SafeSlotMin, FpdEnv, CopyM, AndM, ExtM, Kt, CmpSig, MvclrP, EdgeM, Acc, Ins, R1, Op, SlotM, QslotM, Fpd1) ->
    case Op of
        'cmp-i' -> R = al_car(al_cdr(Ins)),
        Imm = al_nth(2, Ins),
        FlagM = al_at(Cfg, 1),
        NextBcond = ((is_list(R1) andalso R1 =/= []) andalso (al_car(al_car(R1)) =:= bcond)),
        StBr = case (al_truthy(NextBcond) andalso
            (R < 31) andalso
            ((not al_null(al_car(Kt))) orelse (not al_null(al_cdr(Kt))))) of
            true ->
                Cv = case al_null(al_car(Kt)) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_get(R, al_car(Kt))
                end,
                Tv = case al_null(al_cdr(Kt)) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_get(R, al_cdr(Kt))
                end,
                case ((not (Cv =:= nil orelse Cv =:= [])) orelse (not (Tv =:= nil orelse Tv =:= []))) of
                    true ->
                        Cc1 = al_nth(1, al_car(R1)),
                        Raw = case is_number(Cv) of
                            true -> xa_be_a64_peep_eval_cmp_cc(Cc1, Cv, Imm);
                            false -> case ((Cv =:= nz) andalso (Imm =:= 0) andalso ((Cc1 =:= "eq") orelse (Cc1 =:= "e"))) of
                                true -> f;
                                false -> case ((Cv =:= nz) andalso (Imm =:= 0) andalso (Cc1 =:= "ne")) of
                                    true -> true;
                                    false -> case ((not (Tv =:= nil orelse Tv =:= [])) andalso
                                        (not ((Imm band 7) =:= Tv)) andalso
                                        ((Cc1 =:= "eq") orelse (Cc1 =:= "e"))) of
                                        true -> f;
                                        false -> case ((not (Tv =:= nil orelse Tv =:= [])) andalso (not ((Imm band 7) =:= Tv)) andalso (Cc1 =:= "ne")) of
                                            true -> true;
                                            false -> unk
                                        end
                                    end
                                end
                            end
                        end,
                        case ((Raw =:= f) andalso al_truthy(xa_be_a64_peep_flags_dead_next_p(al_cdr(R1), FlagM, 16))) of
                            true -> f;
                            false -> case ((Raw =:= true) andalso
                                al_truthy(begin
                                    Btgt = al_nth(2, al_car(R1)),
                                    ((not al_truthy(xa_be_a64_peep_local_lbl_p(Btgt))) orelse maps:is_key(Btgt, FlagM))
                                end)) of
                                true -> true;
                                false -> unk
                            end
                        end;
                    false -> unk
                end;
            false -> unk
        end,
        Rng = case (al_truthy(NextBcond) andalso (StBr =:= unk)) of
            true -> xa_be_a64_peep_fold_range_cm(R, Imm, R1, al_at(Cfg, 0), FlagM, al_at(Cfg, 5), CopyM);
            false -> nil
        end,
        case (StBr =:= f) of
            true -> xa_be_a64_peep_run_r6(
                al_cdr(R1),
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                MvclrP,
                EdgeM,
                Acc
            );
            false -> case (StBr =:= true) of
                true -> xa_be_a64_peep_run_r6(
                    al_cons([b, al_nth(2, al_car(R1))], al_cdr(R1)),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
                false -> case (not (Rng =:= nil orelse Rng =:= [])) of
                    true -> xa_be_a64_peep_run_r6(
                        Rng,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc
                    );
                    false -> case ((Imm =:= 0) andalso
                        (R < 31) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        (al_car(al_car(R1)) =:= bcond) andalso
                        al_truthy(begin
                            Cc1_1 = al_nth(1, al_car(R1)),
                            ((Cc1_1 =:= "eq") orelse
                                (Cc1_1 =:= "e") orelse
                                (Cc1_1 =:= "ne") orelse
                                (Cc1_1 =:= "lt") orelse
                                (Cc1_1 =:= "l") orelse
                                (Cc1_1 =:= "ge") orelse
                                (Cc1_1 =:= "ls") orelse
                                (Cc1_1 =:= "be") orelse
                                (Cc1_1 =:= "hi") orelse
                                (Cc1_1 =:= "a") orelse
                                (Cc1_1 =:= "cc") orelse
                                (Cc1_1 =:= "lo") orelse
                                (Cc1_1 =:= "b") orelse
                                (Cc1_1 =:= "cs") orelse
                                (Cc1_1 =:= "hs") orelse
                                (Cc1_1 =:= "ae"))
                        end)) of
                        true -> Cc1_2 = al_nth(1, al_car(R1)),
                        Tgt1 = al_nth(2, al_car(R1)),
                        case ((Cc1_2 =:= "cc") orelse (Cc1_2 =:= "lo") orelse (Cc1_2 =:= "b")) of
                            true -> case al_truthy(xa_be_a64_peep_flags_dead_next_p(al_cdr(R1), FlagM, 16)) of
                                true ->
                                    xa_be_a64_peep_run_r6(
                                        al_cdr(R1),
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        QslotM,
                                        ExtM,
                                        Kt,
                                        CmpSig,
                                        MvclrP,
                                        EdgeM,
                                        Acc
                                    );
                                false ->
                                    xa_be_a64_peep_run_r6(
                                        R1,
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        QslotM,
                                        ExtM,
                                        Kt,
                                        [Ins, R, -1],
                                        MvclrP,
                                        EdgeM,
                                        al_cons(Ins, Acc)
                                    )
                            end;
                            false -> case ((Cc1_2 =:= "cs") orelse (Cc1_2 =:= "hs") orelse (Cc1_2 =:= "ae")) of
                                true -> case ((not al_truthy(xa_be_a64_peep_local_lbl_p(Tgt1))) orelse maps:is_key(Tgt1, FlagM)) of
                                    true ->
                                        xa_be_a64_peep_run_r6(
                                            al_cons([b, Tgt1], al_cdr(R1)),
                                            Cfg,
                                            SafeSlotMin,
                                            FpdEnv,
                                            Fpd1,
                                            CopyM,
                                            AndM,
                                            SlotM,
                                            QslotM,
                                            ExtM,
                                            Kt,
                                            CmpSig,
                                            MvclrP,
                                            EdgeM,
                                            Acc
                                        );
                                    false ->
                                        xa_be_a64_peep_run_r6(
                                            R1,
                                            Cfg,
                                            SafeSlotMin,
                                            FpdEnv,
                                            Fpd1,
                                            CopyM,
                                            AndM,
                                            SlotM,
                                            QslotM,
                                            ExtM,
                                            Kt,
                                            [Ins, R, -1],
                                            MvclrP,
                                            EdgeM,
                                            al_cons(Ins, Acc)
                                        )
                                end;
                                false -> case al_truthy(xa_be_a64_peep_flags_dead_both_p(al_cdr(R1), Tgt1, FlagM)) of
                                    true -> Br1 = case ((Cc1_2 =:= "eq") orelse (Cc1_2 =:= "e") orelse (Cc1_2 =:= "ls") orelse (Cc1_2 =:= "be")) of
                                        true -> [cbz, R, Tgt1];
                                        false -> case ((Cc1_2 =:= "ne") orelse (Cc1_2 =:= "hi") orelse (Cc1_2 =:= "a")) of
                                            true -> [cbnz, R, Tgt1];
                                            false -> case ((Cc1_2 =:= "lt") orelse (Cc1_2 =:= "l")) of
                                                true -> [tbnz, R, 63, Tgt1];
                                                false -> [tbz, R, 63, Tgt1]
                                            end
                                        end
                                    end,
                                    xa_be_a64_peep_run_r6(
                                        al_cons(Br1, al_cdr(R1)),
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        QslotM,
                                        ExtM,
                                        Kt,
                                        CmpSig,
                                        MvclrP,
                                        EdgeM,
                                        Acc
                                    );
                                    false -> xa_be_a64_peep_run_r6(
                                        R1,
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        QslotM,
                                        ExtM,
                                        Kt,
                                        [Ins, R, -1],
                                        MvclrP,
                                        EdgeM,
                                        al_cons(Ins, Acc)
                                    )
                                end
                            end
                        end;
                        false -> case ((not (CmpSig =:= nil orelse CmpSig =:= [])) andalso (al_nth(0, CmpSig) =:= Ins)) of
                            true -> xa_be_a64_peep_run_r6(
                                R1,
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                CopyM,
                                AndM,
                                SlotM,
                                QslotM,
                                ExtM,
                                Kt,
                                CmpSig,
                                MvclrP,
                                EdgeM,
                                Acc
                            );
                            false -> xa_be_a64_peep_run_r6(
                                R1,
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                CopyM,
                                AndM,
                                SlotM,
                                QslotM,
                                ExtM,
                                Kt,
                                [Ins, R, -1],
                                MvclrP,
                                EdgeM,
                                al_cons(Ins, Acc)
                            )
                        end
                    end
                end
            end
        end;
        'tst-bm' -> case ((al_nth(3, Ins) =:= 0) andalso
            (al_car(al_cdr(Ins)) < 31) andalso
            (is_list(R1) andalso R1 =/= []) andalso
            (al_car(al_car(R1)) =:= bcond) andalso
            ((al_nth(1, al_car(R1)) =:= "eq") orelse (al_nth(1, al_car(R1)) =:= "ne")) andalso
            al_truthy(xa_be_a64_peep_flags_dead_both_p(al_cdr(R1), al_nth(2, al_car(R1)), al_at(Cfg, 1)))) of
            true -> Tb = [
                case (al_nth(1, al_car(R1)) =:= "eq") of
                    true -> tbz;
                    false -> tbnz
                end,
                al_nth(1, Ins),
                (al_wrap((64 - al_nth(2, Ins))) band 63),
                al_nth(2, al_car(R1))
            ],
            xa_be_a64_peep_run_r6(
                al_cons(Tb, al_cdr(R1)),
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                MvclrP,
                EdgeM,
                Acc
            );
            false -> case ((not (CmpSig =:= nil orelse CmpSig =:= [])) andalso (al_nth(0, CmpSig) =:= Ins)) of
                true -> xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
                false -> xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    [Ins, al_nth(1, Ins), -1],
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
            end
        end;
        AlCase_1 when AlCase_1 =:= 'cmn-i'; AlCase_1 =:= 'cmp-i12'; AlCase_1 =:= 'cmn-i12'; AlCase_1 =:= 'tst-bm0' -> case ((not (CmpSig =:= nil orelse CmpSig =:= [])) andalso (al_nth(0, CmpSig) =:= Ins)) of
            true ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
            false ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    [Ins, al_nth(1, Ins), -1],
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
        end;
        AlCase_2 when AlCase_2 =:= 'cmp-r'; AlCase_2 =:= 'tst-r'; AlCase_2 =:= 'cmp-r-lsl'; AlCase_2 =:= 'cmp-r-lsr'; AlCase_2 =:= 'cmp-r-asr'; AlCase_2 =:= 'tst-r-lsl'; AlCase_2 =:= 'tst-r-lsr'; AlCase_2 =:= 'tst-r-asr' -> case ((not (CmpSig =:= nil orelse CmpSig =:= [])) andalso (al_nth(0, CmpSig) =:= Ins)) of
            true ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
            false ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    [Ins, al_nth(1, Ins), al_nth(2, Ins)],
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
        end;
        _ -> xa_be_a64_peep_run_r6_g4(
            Cfg,
            SafeSlotMin,
            FpdEnv,
            CopyM,
            AndM,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            Acc,
            Ins,
            R1,
            Op,
            SlotM,
            QslotM,
            Fpd1
        )
    end.

%% Dispatch group 4 of `xa-be-a64-peep-run-r6` covering the `add-i sub-i` through `ubfm sbfm` arms, split out to
%% respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g5`.
% local
xa_be_a64_peep_run_r6_g4(Cfg, SafeSlotMin, FpdEnv, CopyM, AndM, ExtM, Kt, CmpSig, MvclrP, EdgeM, Acc, Ins, R1, Op, SlotM, QslotM, Fpd1) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i' -> Retgt = xa_be_a64_peep_try_retarget(Ins, R1),
        case ((al_nth(1, Ins) =:= al_nth(2, Ins)) andalso (al_nth(3, Ins) =:= 0)) of
            true -> xa_be_a64_peep_run_r6(
                R1,
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                MvclrP,
                EdgeM,
                Acc
            );
            false -> case (not (Retgt =:= nil orelse Retgt =:= [])) of
                true -> xa_be_a64_peep_run_r6(
                    al_cons(Retgt, al_cdr(R1)),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
                false -> Aa = case (is_list(R1) andalso R1 =/= []) of
                    true -> xa_be_a64_peep_fold_add_add(Ins, al_car(R1));
                    false -> nil
                end,
                case (Aa =:= nop) of
                    true -> xa_be_a64_peep_run_r6(
                        al_cdr(R1),
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc
                    );
                    false -> case (not (Aa =:= nil orelse Aa =:= [])) of
                        true -> xa_be_a64_peep_run_r6(
                            al_cons(Aa, al_cdr(R1)),
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                        false -> Folded = case (is_list(R1) andalso R1 =/= []) of
                            true -> xa_be_a64_peep_fold_add_load(Ins, al_car(R1));
                            false -> nil
                        end,
                        case (not (Folded =:= nil orelse Folded =:= [])) of
                            true ->
                                xa_be_a64_peep_run_r6(
                                    al_cons(Folded, al_cdr(R1)),
                                    Cfg,
                                    SafeSlotMin,
                                    FpdEnv,
                                    Fpd1,
                                    CopyM,
                                    AndM,
                                    SlotM,
                                    QslotM,
                                    ExtM,
                                    Kt,
                                    CmpSig,
                                    MvclrP,
                                    EdgeM,
                                    Acc
                                );
                            false ->
                                D = al_nth(1, Ins),
                                Rn = al_nth(2, Ins),
                                Imm = al_nth(3, Ins),
                                Sig = case ((D < 31) andalso (Rn < 31) andalso (not (D =:= Rn)) andalso (not (Rn =:= 29))) of
                                    true -> [Rn, Op, Imm];
                                    false -> nil
                                end,
                                Cur = case ((Sig =:= nil orelse Sig =:= []) orelse (AndM =:= nil orelse AndM =:= [])) of
                                    true -> nil;
                                    false -> xa_be_a64_peep_al_get(D, AndM)
                                end,
                                case ((not (Sig =:= nil orelse Sig =:= [])) andalso (Cur =:= Sig)) of
                                    true ->
                                        xa_be_a64_peep_run_r6(
                                            R1,
                                            Cfg,
                                            SafeSlotMin,
                                            FpdEnv,
                                            Fpd1,
                                            CopyM,
                                            AndM,
                                            SlotM,
                                            QslotM,
                                            ExtM,
                                            Kt,
                                            CmpSig,
                                            MvclrP,
                                            EdgeM,
                                            Acc
                                        );
                                    false ->
                                        Cm1 = case ((D < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
                                            true -> xa_be_a64_peep_al_del_copy(D, CopyM, nil);
                                            false -> CopyM
                                        end,
                                        Am0 = case ((D < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                                            true -> xa_be_a64_peep_al_del_and(D, AndM, nil);
                                            false -> AndM
                                        end,
                                        Am1 = case (Sig =:= nil orelse Sig =:= []) of
                                            true -> Am0;
                                            false -> al_cons(al_cons(D, Sig), Am0)
                                        end,
                                        Em1 = case ((D < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
                                            true -> xa_be_a64_peep_al_del_ext(D, ExtM, nil);
                                            false -> ExtM
                                        end,
                                        FpRef = (Rn =:= 29),
                                        Sm1 = case al_truthy(FpRef) of
                                            true -> nil;
                                            false -> case ((D < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                                                true -> xa_be_a64_peep_al_del_slot_reg(D, SlotM, nil);
                                                false -> SlotM
                                            end
                                        end,
                                        Qsm1 = case al_truthy(FpRef) of
                                            true -> nil;
                                            false -> QslotM
                                        end,
                                        Kt1 = xa_be_a64_peep_kt_kill(D, Kt),
                                        Cs1 = xa_be_a64_peep_csig_kill(D, CmpSig),
                                        xa_be_a64_peep_run_r6(
                                            R1,
                                            Cfg,
                                            SafeSlotMin,
                                            FpdEnv,
                                            Fpd1,
                                            Cm1,
                                            Am1,
                                            Sm1,
                                            Qsm1,
                                            Em1,
                                            Kt1,
                                            Cs1,
                                            MvclrP,
                                            EdgeM,
                                            al_cons(Ins, Acc)
                                        )
                                end
                        end
                    end
                end
            end
        end;
        AlCase_2 when AlCase_2 =:= ubfm; AlCase_2 =:= sbfm -> D_1 = al_nth(1, Ins),
        Rn_1 = al_nth(2, Ins),
        Immr = al_nth(3, Ins),
        Imms = al_nth(4, Ins),
        IsLsl = ((Op =:= ubfm) andalso (Immr >= 1) andalso (Imms =:= al_wrap((Immr - 1)))),
        LslK = case al_truthy(IsLsl) of
            true -> al_wrap((64 - Immr));
            false -> 0
        end,
        Retgt_1 = xa_be_a64_peep_try_retarget(Ins, R1),
        ShAlu = case ((Retgt_1 =:= nil orelse Retgt_1 =:= []) andalso (is_list(R1) andalso R1 =/= [])) of
            true -> xa_be_a64_peep_fold_shift_alu_ex(Ins, al_car(R1), al_cdr(R1));
            false -> nil
        end,
        case (not (Retgt_1 =:= nil orelse Retgt_1 =:= [])) of
            true -> xa_be_a64_peep_run_r6(
                al_cons(Retgt_1, al_cdr(R1)),
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                MvclrP,
                EdgeM,
                Acc
            );
            false -> case ((Immr =:= 0) andalso
                (D_1 < 31) andalso
                (Rn_1 < 31) andalso
                (not (ExtM =:= nil orelse ExtM =:= [])) andalso
                al_truthy(xa_be_a64_peep_ext_redundant_p(xa_be_a64_peep_al_get(Rn_1, ExtM), (Op =:= sbfm), Imms))) of
                true -> case (D_1 =:= Rn_1) of
                    true ->
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                    false ->
                        xa_be_a64_peep_run_r6(
                            al_cons(['mov-rr', D_1, Rn_1], R1),
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        )
                end;
                false -> case (al_truthy(IsLsl) andalso
                    (D_1 < 31) andalso
                    (Rn_1 < 31) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(al_car(R1)) =:= 'and-bm') andalso
                    (al_nth(1, al_car(R1)) < 31) andalso
                    (al_nth(2, al_car(R1)) =:= D_1) andalso
                    (al_nth(3, al_car(R1)) >= 1) andalso
                    (al_nth(4, al_car(R1)) =:= al_wrap((al_nth(3, al_car(R1)) - 1))) andalso
                    (al_wrap((64 - al_nth(3, al_car(R1)))) =< LslK)) of
                    true -> D2 = al_nth(1, al_car(R1)),
                    xa_be_a64_peep_run_r6(
                        case (D2 =:= D_1) of
                            true -> al_cons(Ins, al_cdr(R1));
                            false -> [Ins | al_cons(['mov-rr', D2, D_1], al_cdr(R1))]
                        end,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc
                    );
                    false -> case (al_truthy(IsLsl) andalso
                        (D_1 < 31) andalso
                        (Rn_1 < 31) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        ((al_car(al_car(R1)) =:= sbfm) orelse (al_car(al_car(R1)) =:= ubfm)) andalso
                        (al_nth(1, al_car(R1)) =:= D_1) andalso
                        (al_nth(2, al_car(R1)) =:= D_1) andalso
                        (al_nth(3, al_car(R1)) >= LslK) andalso
                        (al_nth(4, al_car(R1)) =:= 63)) of
                        true -> xa_be_a64_peep_run_r6(
                            al_cons([al_car(al_car(R1)), D_1, Rn_1, al_wrap((al_nth(3, al_car(R1)) - LslK)), al_wrap((63 - LslK))], al_cdr(R1)),
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                        false -> case ((Op =:= sbfm) andalso
                            (Imms =:= 63) andalso
                            (D_1 < 31) andalso
                            (Rn_1 < 31) andalso
                            (is_list(R1) andalso R1 =/= []) andalso
                            (al_car(al_car(R1)) =:= sbfm) andalso
                            (al_nth(1, al_car(R1)) =:= D_1) andalso
                            (al_nth(2, al_car(R1)) =:= D_1) andalso
                            (al_nth(3, al_car(R1)) =:= 0) andalso
                            (al_wrap((Immr + al_nth(4, al_car(R1)))) =< 63)) of
                            true -> xa_be_a64_peep_run_r6(
                                al_cons([sbfm, D_1, Rn_1, Immr, al_wrap((Immr + al_nth(4, al_car(R1))))], al_cdr(R1)),
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                CopyM,
                                AndM,
                                SlotM,
                                QslotM,
                                ExtM,
                                Kt,
                                CmpSig,
                                MvclrP,
                                EdgeM,
                                Acc
                            );
                            false -> case (((Op =:= ubfm) orelse (Op =:= sbfm)) andalso
                                (Imms =:= 63) andalso
                                (D_1 < 31) andalso
                                (Rn_1 < 31) andalso
                                (is_list(R1) andalso R1 =/= []) andalso
                                (al_car(al_car(R1)) =:= 'and-bm') andalso
                                (al_nth(1, al_car(R1)) =:= D_1) andalso
                                (al_nth(2, al_car(R1)) =:= D_1) andalso
                                (al_nth(3, al_car(R1)) =:= 0) andalso
                                (al_wrap((Immr + al_nth(4, al_car(R1)))) =< 63)) of
                                true -> xa_be_a64_peep_run_r6(
                                    al_cons([ubfm, D_1, Rn_1, Immr, al_wrap((Immr + al_nth(4, al_car(R1))))], al_cdr(R1)),
                                    Cfg,
                                    SafeSlotMin,
                                    FpdEnv,
                                    Fpd1,
                                    CopyM,
                                    AndM,
                                    SlotM,
                                    QslotM,
                                    ExtM,
                                    Kt,
                                    CmpSig,
                                    MvclrP,
                                    EdgeM,
                                    Acc
                                );
                                false -> case (not (ShAlu =:= nil orelse ShAlu =:= [])) of
                                    true -> xa_be_a64_peep_run_r6(
                                        al_cons(ShAlu, al_cdr(R1)),
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        CopyM,
                                        AndM,
                                        SlotM,
                                        QslotM,
                                        ExtM,
                                        Kt,
                                        CmpSig,
                                        MvclrP,
                                        EdgeM,
                                        Acc
                                    );
                                    false -> Cm1_1 = case ((D_1 < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
                                        true -> xa_be_a64_peep_al_del_copy(D_1, CopyM, nil);
                                        false -> CopyM
                                    end,
                                    Am1_1 = case ((D_1 < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                                        true -> xa_be_a64_peep_al_del_and(D_1, AndM, nil);
                                        false -> AndM
                                    end,
                                    Sm1_1 = case ((D_1 < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                                        true -> xa_be_a64_peep_al_del_slot_reg(D_1, SlotM, nil);
                                        false -> SlotM
                                    end,
                                    Em0 = case ((D_1 < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
                                        true -> xa_be_a64_peep_al_del_ext(D_1, ExtM, nil);
                                        false -> ExtM
                                    end,
                                    Em1_1 = case ((Immr =:= 0) andalso (D_1 < 31)) of
                                        true ->
                                            al_cons([D_1 | al_cons(case (Op =:= sbfm) of
    true -> sext;
    false -> zext
end, Imms)], Em0);
                                        false -> Em0
                                    end,
                                    Kt1_1 = case (al_truthy(IsLsl) andalso (LslK >= 3)) of
                                        true -> xa_be_a64_peep_kt_set(D_1, nil, 0, Kt);
                                        false -> xa_be_a64_peep_kt_kill(D_1, Kt)
                                    end,
                                    Cs1_1 = xa_be_a64_peep_csig_kill(D_1, CmpSig),
                                    xa_be_a64_peep_run_r6(
                                        R1,
                                        Cfg,
                                        SafeSlotMin,
                                        FpdEnv,
                                        Fpd1,
                                        Cm1_1,
                                        Am1_1,
                                        Sm1_1,
                                        QslotM,
                                        Em1_1,
                                        Kt1_1,
                                        Cs1_1,
                                        MvclrP,
                                        EdgeM,
                                        al_cons(Ins, Acc)
                                    )
                                end
                            end
                        end
                    end
                end
            end
        end;
        _ -> xa_be_a64_peep_run_r6_g5(
            Cfg,
            SafeSlotMin,
            FpdEnv,
            CopyM,
            AndM,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            Acc,
            Ins,
            R1,
            Op,
            SlotM,
            QslotM,
            Fpd1
        )
    end.

%% Dispatch group 5 of `xa-be-a64-peep-run-r6` covering the `and-bm and-bm0` through `cmp-sp cmp-r-asr63 ccmp-i fcmp-d fcmp-s` arms, split out to
%% respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g6`.
% local
xa_be_a64_peep_run_r6_g5(Cfg, SafeSlotMin, FpdEnv, CopyM, AndM, ExtM, Kt, CmpSig, MvclrP, EdgeM, Acc, Ins, R1, Op, SlotM, QslotM, Fpd1) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0' -> D = al_nth(1, Ins),
        Rn = al_nth(2, Ins),
        Immr = al_nth(3, Ins),
        Imms = al_nth(4, Ins),
        Retgt = xa_be_a64_peep_try_retarget(Ins, R1),
        case (not (Retgt =:= nil orelse Retgt =:= [])) of
            true -> xa_be_a64_peep_run_r6(
                al_cons(Retgt, al_cdr(R1)),
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                MvclrP,
                EdgeM,
                Acc
            );
            false -> case ((Op =:= 'and-bm') andalso
                (Immr =:= 0) andalso
                (D < 31) andalso
                (Rn < 31) andalso
                (not (ExtM =:= nil orelse ExtM =:= [])) andalso
                al_truthy(xa_be_a64_peep_ext_redundant_p(xa_be_a64_peep_al_get(Rn, ExtM), nil, Imms))) of
                true -> case (D =:= Rn) of
                    true ->
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                    false ->
                        xa_be_a64_peep_run_r6(
                            al_cons(['mov-rr', D, Rn], R1),
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        )
                end;
                false -> case ((D < 31) andalso (Rn < 31)) of
                    true -> Sig = [Rn, Op, Immr, Imms],
                    Cur = case (AndM =:= nil orelse AndM =:= []) of
                        true -> nil;
                        false -> xa_be_a64_peep_al_get(D, AndM)
                    end,
                    case (Cur =:= Sig) of
                        true ->
                            xa_be_a64_peep_run_r6(
                                R1,
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                CopyM,
                                AndM,
                                SlotM,
                                QslotM,
                                ExtM,
                                Kt,
                                CmpSig,
                                MvclrP,
                                EdgeM,
                                Acc
                            );
                        false ->
                            Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                                true -> nil;
                                false -> xa_be_a64_peep_al_del_copy(D, CopyM, nil)
                            end,
                            Am0 = case (AndM =:= nil orelse AndM =:= []) of
                                true -> nil;
                                false -> xa_be_a64_peep_al_del_and(D, AndM, nil)
                            end,
                            Am1 = case (D =:= Rn) of
                                true -> Am0;
                                false -> al_cons(al_cons(D, Sig), Am0)
                            end,
                            Sm1 = case (SlotM =:= nil orelse SlotM =:= []) of
                                true -> nil;
                                false -> xa_be_a64_peep_al_del_slot_reg(D, SlotM, nil)
                            end,
                            Em0 = case (ExtM =:= nil orelse ExtM =:= []) of
                                true -> nil;
                                false -> xa_be_a64_peep_al_del_ext(D, ExtM, nil)
                            end,
                            Em1 = case ((Op =:= 'and-bm') andalso (Immr =:= 0)) of
                                true -> al_cons([D | al_cons(zext, Imms)], Em0);
                                false -> Em0
                            end,
                            Rt = case ((Op =:= 'and-bm') andalso (Immr =:= 0) andalso (Imms =:= 2) andalso (not al_null(al_cdr(Kt)))) of
                                true -> xa_be_a64_peep_al_get(Rn, al_cdr(Kt));
                                false -> nil
                            end,
                            Kt1 = case (not (Rt =:= nil orelse Rt =:= [])) of
                                true -> xa_be_a64_peep_kt_set(D, Rt, Rt, Kt);
                                false -> xa_be_a64_peep_kt_kill(D, Kt)
                            end,
                            Cs1 = xa_be_a64_peep_csig_kill(D, CmpSig),
                            xa_be_a64_peep_run_r6(
                                R1,
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                Cm1,
                                Am1,
                                Sm1,
                                QslotM,
                                Em1,
                                Kt1,
                                Cs1,
                                MvclrP,
                                EdgeM,
                                al_cons(Ins, Acc)
                            )
                    end;
                    false -> case (D < 31) of
                        true -> Cm1_1 = case (CopyM =:= nil orelse CopyM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_del_copy(D, CopyM, nil)
                        end,
                        Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_del_and(D, AndM, nil)
                        end,
                        Sm1_1 = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_del_slot_reg(D, SlotM, nil)
                        end,
                        Em0_1 = case (ExtM =:= nil orelse ExtM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_del_ext(D, ExtM, nil)
                        end,
                        Em1_1 = case ((Op =:= 'and-bm') andalso (Immr =:= 0)) of
                            true -> al_cons([D | al_cons(zext, Imms)], Em0_1);
                            false -> Em0_1
                        end,
                        Kt1_1 = xa_be_a64_peep_kt_kill(D, Kt),
                        Cs1_1 = xa_be_a64_peep_csig_kill(D, CmpSig),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            Cm1_1,
                            Am1_1,
                            Sm1_1,
                            QslotM,
                            Em1_1,
                            Kt1_1,
                            Cs1_1,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        );
                        false -> xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        )
                    end
                end
            end
        end;
        mul -> Retgt_1 = xa_be_a64_peep_try_retarget(Ins, R1),
        Ma = case ((Retgt_1 =:= nil orelse Retgt_1 =:= []) andalso (is_list(R1) andalso R1 =/= [])) of
            true -> xa_be_a64_peep_fold_mul_add(Ins, al_car(R1));
            false -> nil
        end,
        case (not (Retgt_1 =:= nil orelse Retgt_1 =:= [])) of
            true -> xa_be_a64_peep_run_r6(
                al_cons(Retgt_1, al_cdr(R1)),
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                MvclrP,
                EdgeM,
                Acc
            );
            false -> case (not (Ma =:= nil orelse Ma =:= [])) of
                true -> xa_be_a64_peep_run_r6(
                    al_cons(Ma, al_cdr(R1)),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
                false -> D_1 = al_nth(1, Ins),
                Cm1_2 = case ((D_1 < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
                    true -> xa_be_a64_peep_al_del_copy(D_1, CopyM, nil);
                    false -> CopyM
                end,
                Am1_2 = case ((D_1 < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                    true -> xa_be_a64_peep_al_del_and(D_1, AndM, nil);
                    false -> AndM
                end,
                Sm1_2 = case ((D_1 < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                    true -> xa_be_a64_peep_al_del_slot_reg(D_1, SlotM, nil);
                    false -> SlotM
                end,
                Em1_2 = case ((D_1 < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
                    true -> xa_be_a64_peep_al_del_ext(D_1, ExtM, nil);
                    false -> ExtM
                end,
                Kt1_2 = xa_be_a64_peep_kt_kill(D_1, Kt),
                Cs1_2 = xa_be_a64_peep_csig_kill(D_1, CmpSig),
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    Cm1_2,
                    Am1_2,
                    Sm1_2,
                    QslotM,
                    Em1_2,
                    Kt1_2,
                    Cs1_2,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
            end
        end;
        'ldur-x' -> Retgt_2 = xa_be_a64_peep_try_retarget(Ins, R1),
        case (not (Retgt_2 =:= nil orelse Retgt_2 =:= [])) of
            true ->
                xa_be_a64_peep_run_r6(
                    al_cons(Retgt_2, al_cdr(R1)),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
            false ->
                Rt_1 = al_nth(1, Ins),
                Rn_1 = al_nth(2, Ins),
                Off = al_nth(3, Ins),
                case ((Rn_1 =:= 29) andalso (Rt_1 < 31) andalso (Off < 0) andalso (Off >= SafeSlotMin)) of
                    true ->
                        Cached = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_get(Off, SlotM)
                        end,
                        case ((not (Cached =:= nil orelse Cached =:= [])) andalso (Cached =:= Rt_1)) of
                            true -> xa_be_a64_peep_run_r6(
                                R1,
                                Cfg,
                                SafeSlotMin,
                                FpdEnv,
                                Fpd1,
                                CopyM,
                                AndM,
                                SlotM,
                                QslotM,
                                ExtM,
                                Kt,
                                CmpSig,
                                MvclrP,
                                EdgeM,
                                Acc
                            );
                            false -> case (not (Cached =:= nil orelse Cached =:= [])) of
                                true -> xa_be_a64_peep_run_r6(
                                    al_cons(['mov-rr', Rt_1, Cached], R1),
                                    Cfg,
                                    SafeSlotMin,
                                    FpdEnv,
                                    Fpd1,
                                    CopyM,
                                    AndM,
                                    SlotM,
                                    QslotM,
                                    ExtM,
                                    Kt,
                                    CmpSig,
                                    MvclrP,
                                    EdgeM,
                                    Acc
                                );
                                false -> Cm1_3 = case (CopyM =:= nil orelse CopyM =:= []) of
                                    true -> nil;
                                    false -> xa_be_a64_peep_al_del_copy(Rt_1, CopyM, nil)
                                end,
                                Am1_3 = case (AndM =:= nil orelse AndM =:= []) of
                                    true -> nil;
                                    false -> xa_be_a64_peep_al_del_and(Rt_1, AndM, nil)
                                end,
                                Sm0 = case (SlotM =:= nil orelse SlotM =:= []) of
                                    true -> nil;
                                    false -> xa_be_a64_peep_al_del_slot_reg(Rt_1, xa_be_a64_peep_al_del_slot_off(Off, SlotM, nil), nil)
                                end,
                                Sm1_3 = case (Rt_1 =:= 29) of
                                    true -> Sm0;
                                    false -> al_cons(al_cons(Off, Rt_1), Sm0)
                                end,
                                Em1_3 = case (ExtM =:= nil orelse ExtM =:= []) of
                                    true -> nil;
                                    false -> xa_be_a64_peep_al_del_ext(Rt_1, ExtM, nil)
                                end,
                                Kt1_3 = xa_be_a64_peep_kt_kill(Rt_1, Kt),
                                Cs1_3 = xa_be_a64_peep_csig_kill(Rt_1, CmpSig),
                                xa_be_a64_peep_run_r6(
                                    R1,
                                    Cfg,
                                    SafeSlotMin,
                                    FpdEnv,
                                    Fpd1,
                                    Cm1_3,
                                    Am1_3,
                                    Sm1_3,
                                    QslotM,
                                    Em1_3,
                                    Kt1_3,
                                    Cs1_3,
                                    MvclrP,
                                    EdgeM,
                                    al_cons(Ins, Acc)
                                )
                            end
                        end;
                    false ->
                        Cm1_4 = case ((Rt_1 < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
                            true -> xa_be_a64_peep_al_del_copy(Rt_1, CopyM, nil);
                            false -> CopyM
                        end,
                        Am1_4 = case ((Rt_1 < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                            true -> xa_be_a64_peep_al_del_and(Rt_1, AndM, nil);
                            false -> AndM
                        end,
                        Sm1_4 = case ((Rt_1 < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                            true -> xa_be_a64_peep_al_del_slot_reg(Rt_1, SlotM, nil);
                            false -> SlotM
                        end,
                        Em1_4 = case ((Rt_1 < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
                            true -> xa_be_a64_peep_al_del_ext(Rt_1, ExtM, nil);
                            false -> ExtM
                        end,
                        Kt1_4 = xa_be_a64_peep_kt_kill(Rt_1, Kt),
                        Cs1_4 = xa_be_a64_peep_csig_kill(Rt_1, CmpSig),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            Cm1_4,
                            Am1_4,
                            Sm1_4,
                            QslotM,
                            Em1_4,
                            Kt1_4,
                            Cs1_4,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        )
                end
        end;
        'stur-x' -> Rt_2 = al_nth(1, Ins),
        Rn_2 = al_nth(2, Ins),
        Off_1 = al_nth(3, Ins),
        case (not (Rn_2 =:= 29)) of
            true -> xa_be_a64_peep_run_r6(
                R1,
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                nil,
                EdgeM,
                al_cons(Ins, Acc)
            );
            false -> case ((Off_1 < 0) andalso (Off_1 >= SafeSlotMin)) of
                true -> Cached_1 = case (SlotM =:= nil orelse SlotM =:= []) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_get(Off_1, SlotM)
                end,
                case ((Rt_2 < 31) andalso
                    (not (Cached_1 =:= nil orelse Cached_1 =:= [])) andalso
                    (Cached_1 =:= Rt_2)) of
                    true ->
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                    false ->
                        Sm0_1 = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_del_slot_overlap(Off_1, 8, SlotM, nil)
                        end,
                        Sm1_5 = case ((Rt_2 < 31) andalso (not (Rt_2 =:= 29))) of
                            true -> al_cons(al_cons(Off_1, Rt_2), Sm0_1);
                            false -> Sm0_1
                        end,
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            Sm1_5,
                            nil,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        )
                end;
                false -> xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    nil,
                    nil,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
            end
        end;
        'ldur-q' -> Rt_3 = al_nth(1, Ins),
        Rn_3 = al_nth(2, Ins),
        Off_2 = al_nth(3, Ins),
        case ((Rn_3 =:= 29) andalso (Off_2 < 0) andalso (Off_2 >= SafeSlotMin)) of
            true ->
                Cached_2 = case (QslotM =:= nil orelse QslotM =:= []) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_get(Off_2, QslotM)
                end,
                case ((not (Cached_2 =:= nil orelse Cached_2 =:= [])) andalso (Cached_2 =:= Rt_3)) of
                    true -> xa_be_a64_peep_run_r6(
                        R1,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        MvclrP,
                        EdgeM,
                        Acc
                    );
                    false -> case (not (Cached_2 =:= nil orelse Cached_2 =:= [])) of
                        true -> Qsm1 = xa_be_a64_peep_al_del_slot_reg(Rt_3, QslotM, nil),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            Qsm1,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            al_cons(['v-mov', Rt_3, Cached_2], Acc)
                        );
                        false -> Qsm0 = case (QslotM =:= nil orelse QslotM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_del_slot_reg(Rt_3, xa_be_a64_peep_al_del_slot_off(Off_2, QslotM, nil), nil)
                        end,
                        Qsm1_1 = al_cons(al_cons(Off_2, Rt_3), Qsm0),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            Qsm1_1,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        )
                    end
                end;
            false ->
                Qsm1_2 = case (QslotM =:= nil orelse QslotM =:= []) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_del_slot_reg(Rt_3, QslotM, nil)
                end,
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    Qsm1_2,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
        end;
        'stur-q' -> Rt_4 = al_nth(1, Ins),
        Rn_4 = al_nth(2, Ins),
        Off_3 = al_nth(3, Ins),
        case (not (Rn_4 =:= 29)) of
            true -> xa_be_a64_peep_run_r6(
                R1,
                Cfg,
                SafeSlotMin,
                FpdEnv,
                Fpd1,
                CopyM,
                AndM,
                SlotM,
                QslotM,
                ExtM,
                Kt,
                CmpSig,
                nil,
                EdgeM,
                al_cons(Ins, Acc)
            );
            false -> case ((Off_3 < 0) andalso (Off_3 >= SafeSlotMin)) of
                true -> Cached_3 = case (QslotM =:= nil orelse QslotM =:= []) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_get(Off_3, QslotM)
                end,
                case ((not (Cached_3 =:= nil orelse Cached_3 =:= [])) andalso (Cached_3 =:= Rt_4)) of
                    true ->
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                    false ->
                        Qsm0_1 = case (QslotM =:= nil orelse QslotM =:= []) of
                            true -> nil;
                            false -> xa_be_a64_peep_al_del_slot_overlap(Off_3, 16, QslotM, nil)
                        end,
                        Qsm1_3 = al_cons(al_cons(Off_3, Rt_4), Qsm0_1),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            nil,
                            Qsm1_3,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        )
                end;
                false -> xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    nil,
                    nil,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
            end
        end;
        AlCase_2 when AlCase_2 =:= 'cmp-sp'; AlCase_2 =:= 'cmp-r-asr63'; AlCase_2 =:= 'ccmp-i'; AlCase_2 =:= 'fcmp-d'; AlCase_2 =:= 'fcmp-s' -> xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            CopyM,
            AndM,
            SlotM,
            QslotM,
            ExtM,
            Kt,
            nil,
            MvclrP,
            EdgeM,
            al_cons(Ins, Acc)
        );
        _ -> xa_be_a64_peep_run_r6_g6(
            Cfg,
            SafeSlotMin,
            FpdEnv,
            CopyM,
            AndM,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            Acc,
            Ins,
            R1,
            Op,
            SlotM,
            QslotM,
            Fpd1
        )
    end.

%% Dispatch group 6 of `xa-be-a64-peep-run-r6` covering the `bcond-far cbz-far cbnz-far tbz-far tb...` through `add-r add-r-lsl` arms, split out to
%% respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g7`.
% local
xa_be_a64_peep_run_r6_g6(Cfg, SafeSlotMin, FpdEnv, CopyM, AndM, ExtM, Kt, CmpSig, MvclrP, EdgeM, Acc, Ins, R1, Op, SlotM, QslotM, Fpd1) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'bcond-far'; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= 'tbnz-far' -> xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            CopyM,
            AndM,
            SlotM,
            QslotM,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            al_cons(Ins, Acc)
        );
        AlCase_2 when AlCase_2 =:= 'ldr-d'; AlCase_2 =:= 'ldur-d'; AlCase_2 =:= 'ldr-s'; AlCase_2 =:= 'ldur-s'; AlCase_2 =:= 'ldr-q'; AlCase_2 =:= 'ldr-rd'; AlCase_2 =:= 'ldr-rs'; AlCase_2 =:= 'ldr-rq'; AlCase_2 =:= 'fadd-d'; AlCase_2 =:= 'fsub-d'; AlCase_2 =:= 'fmul-d'; AlCase_2 =:= 'fdiv-d'; AlCase_2 =:= 'fsqrt-d'; AlCase_2 =:= 'fmadd-d'; AlCase_2 =:= 'fmsub-d'; AlCase_2 =:= 'fcsel-d'; AlCase_2 =:= 'fmov-dd'; AlCase_2 =:= 'fmov-dx'; AlCase_2 =:= 'scvtf-dx'; AlCase_2 =:= 'fadd-s'; AlCase_2 =:= 'fsub-s'; AlCase_2 =:= 'fmul-s'; AlCase_2 =:= 'fdiv-s'; AlCase_2 =:= 'fsqrt-s'; AlCase_2 =:= 'fmadd-s'; AlCase_2 =:= 'fmsub-s'; AlCase_2 =:= 'fcvt-ds'; AlCase_2 =:= 'fcvt-sd'; AlCase_2 =:= 'fmov-ss'; AlCase_2 =:= 'fmov-sx'; AlCase_2 =:= 'fcvt-sh'; AlCase_2 =:= 'fcvt-hs'; AlCase_2 =:= 'v-fcvtl-h'; AlCase_2 =:= 'v-fcvtl2-h'; AlCase_2 =:= 'v-fcvtn-h'; AlCase_2 =:= 'v-fcvtn2-h'; AlCase_2 =:= 'cnt-8b'; AlCase_2 =:= 'addv-8b'; AlCase_2 =:= 'v-mov'; AlCase_2 =:= 'v-fcvtl'; AlCase_2 =:= 'v-fcvtl2'; AlCase_2 =:= 'v-sxtl'; AlCase_2 =:= 'v-addp-d'; AlCase_2 =:= 'v-faddp-d'; AlCase_2 =:= 'v-dup-s'; AlCase_2 =:= 'v-dup-d'; AlCase_2 =:= 'v-movi0'; AlCase_2 =:= 'fmov-di'; AlCase_2 =:= 'v-rev32'; AlCase_2 =:= 'v-sha1c'; AlCase_2 =:= 'v-sha1p'; AlCase_2 =:= 'v-sha1m'; AlCase_2 =:= 'v-sha1su0'; AlCase_2 =:= 'v-sha1h'; AlCase_2 =:= 'v-sha1su1'; AlCase_2 =:= 'v-sha256h'; AlCase_2 =:= 'v-sha256h2'; AlCase_2 =:= 'v-sha256su0'; AlCase_2 =:= 'v-sha256su1'; AlCase_2 =:= 'v-smull-h8'; AlCase_2 =:= 'v-smull2-h8'; AlCase_2 =:= 'v-smull-s4'; AlCase_2 =:= 'v-smull2-s4'; AlCase_2 =:= 'v-addp-s4'; AlCase_2 =:= 'v-saddlp-s4' -> Qsm1 = case (QslotM =:= nil orelse QslotM =:= []) of
            true -> nil;
            false -> xa_be_a64_peep_al_del_slot_reg(al_nth(1, Ins), QslotM, nil)
        end,
        xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            CopyM,
            AndM,
            SlotM,
            Qsm1,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            al_cons(Ins, Acc)
        );
        AlCase_3 when AlCase_3 =:= 'v-add'; AlCase_3 =:= 'v-sub'; AlCase_3 =:= 'v-mul'; AlCase_3 =:= 'v-mla'; AlCase_3 =:= 'v-smin'; AlCase_3 =:= 'v-smax'; AlCase_3 =:= 'v-cmeq'; AlCase_3 =:= 'v-cmgt'; AlCase_3 =:= 'v-fadd'; AlCase_3 =:= 'v-fsub'; AlCase_3 =:= 'v-fmul'; AlCase_3 =:= 'v-fdiv'; AlCase_3 =:= 'v-fsqrt'; AlCase_3 =:= 'v-fmla'; AlCase_3 =:= 'v-fmls'; AlCase_3 =:= 'v-fcmeq'; AlCase_3 =:= 'v-fcmgt'; AlCase_3 =:= 'v-orr'; AlCase_3 =:= 'v-and'; AlCase_3 =:= 'v-eor'; AlCase_3 =:= 'v-bsl'; AlCase_3 =:= 'v-ushr'; AlCase_3 =:= 'v-usra'; AlCase_3 =:= 'v-addv'; AlCase_3 =:= 'v-sminv'; AlCase_3 =:= 'v-smaxv'; AlCase_3 =:= 'v-dup-gpr'; AlCase_3 =:= 'v-dup-elt' -> Qsm1_1 = case (QslotM =:= nil orelse QslotM =:= []) of
            true -> nil;
            false -> xa_be_a64_peep_al_del_slot_reg(al_nth(2, Ins), QslotM, nil)
        end,
        xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            CopyM,
            AndM,
            SlotM,
            Qsm1_1,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            al_cons(Ins, Acc)
        );
        AlCase_4 when AlCase_4 =:= 'ldp-d-off'; AlCase_4 =:= 'ldp-q-off' -> Qsm0 = case (QslotM =:= nil orelse QslotM =:= []) of
            true -> nil;
            false -> xa_be_a64_peep_al_del_slot_reg(al_nth(1, Ins), QslotM, nil)
        end,
        Qsm1_2 = case (Qsm0 =:= nil orelse Qsm0 =:= []) of
            true -> nil;
            false -> xa_be_a64_peep_al_del_slot_reg(al_nth(2, Ins), Qsm0, nil)
        end,
        xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            CopyM,
            AndM,
            SlotM,
            Qsm1_2,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            al_cons(Ins, Acc)
        );
        'ldp-off' -> R0 = al_nth(1, Ins),
        R2 = al_nth(2, Ins),
        Cm0 = case ((R0 < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
            true -> xa_be_a64_peep_al_del_copy(R0, CopyM, nil);
            false -> CopyM
        end,
        Cm1 = case ((R2 < 31) andalso (not (Cm0 =:= nil orelse Cm0 =:= []))) of
            true -> xa_be_a64_peep_al_del_copy(R2, Cm0, nil);
            false -> Cm0
        end,
        Am0 = case ((R0 < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
            true -> xa_be_a64_peep_al_del_and(R0, AndM, nil);
            false -> AndM
        end,
        Am1 = case ((R2 < 31) andalso (not (Am0 =:= nil orelse Am0 =:= []))) of
            true -> xa_be_a64_peep_al_del_and(R2, Am0, nil);
            false -> Am0
        end,
        Sm0 = case ((R0 < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
            true -> xa_be_a64_peep_al_del_slot_reg(R0, SlotM, nil);
            false -> SlotM
        end,
        Sm1 = case ((R2 < 31) andalso (not (Sm0 =:= nil orelse Sm0 =:= []))) of
            true -> xa_be_a64_peep_al_del_slot_reg(R2, Sm0, nil);
            false -> Sm0
        end,
        Em0 = case ((R0 < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
            true -> xa_be_a64_peep_al_del_ext(R0, ExtM, nil);
            false -> ExtM
        end,
        Em1 = case ((R2 < 31) andalso (not (Em0 =:= nil orelse Em0 =:= []))) of
            true -> xa_be_a64_peep_al_del_ext(R2, Em0, nil);
            false -> Em0
        end,
        Kt1 = xa_be_a64_peep_kt_kill(R2, xa_be_a64_peep_kt_kill(R0, Kt)),
        Cs1 = xa_be_a64_peep_csig_kill(R2, xa_be_a64_peep_csig_kill(R0, CmpSig)),
        xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            Cm1,
            Am1,
            Sm1,
            QslotM,
            Em1,
            Kt1,
            Cs1,
            MvclrP,
            EdgeM,
            al_cons(Ins, Acc)
        );
        'adr-str-x' -> D = al_nth(2, Ins),
        Cm1_1 = case ((D < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
            true -> xa_be_a64_peep_al_del_copy(D, CopyM, nil);
            false -> CopyM
        end,
        Am1_1 = case ((D < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
            true -> xa_be_a64_peep_al_del_and(D, AndM, nil);
            false -> AndM
        end,
        Sm1_1 = case ((D < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
            true -> xa_be_a64_peep_al_del_slot_reg(D, SlotM, nil);
            false -> SlotM
        end,
        Em1_1 = case ((D < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
            true -> xa_be_a64_peep_al_del_ext(D, ExtM, nil);
            false -> ExtM
        end,
        Kt1_1 = xa_be_a64_peep_kt_kill(D, Kt),
        Cs1_1 = xa_be_a64_peep_csig_kill(D, CmpSig),
        xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            Cm1_1,
            Am1_1,
            Sm1_1,
            QslotM,
            Em1_1,
            Kt1_1,
            Cs1_1,
            nil,
            EdgeM,
            al_cons(Ins, Acc)
        );
        'str-x' -> Rt = al_nth(1, Ins),
        Rn = al_nth(2, Ins),
        Off = al_nth(3, Ins),
        case ((Rt =:= 31) andalso (Rn =:= 28) andalso (Off =:= 224)) of
            true -> case al_truthy(MvclrP) of
                true ->
                    xa_be_a64_peep_run_r6(
                        R1,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        true,
                        EdgeM,
                        Acc
                    );
                false ->
                    xa_be_a64_peep_run_r6(
                        R1,
                        Cfg,
                        SafeSlotMin,
                        FpdEnv,
                        Fpd1,
                        CopyM,
                        AndM,
                        SlotM,
                        QslotM,
                        ExtM,
                        Kt,
                        CmpSig,
                        true,
                        EdgeM,
                        al_cons(Ins, Acc)
                    )
            end;
            false -> case (Rn =:= 29) of
                true -> xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    nil,
                    nil,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                );
                false -> xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    nil,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
            end
        end;
        AlCase_5 when AlCase_5 =:= 'str-w'; AlCase_5 =:= 'stur-w'; AlCase_5 =:= 'str-h'; AlCase_5 =:= 'stur-h'; AlCase_5 =:= 'str-b'; AlCase_5 =:= 'stur-b'; AlCase_5 =:= 'str-d'; AlCase_5 =:= 'stur-d'; AlCase_5 =:= 'str-s'; AlCase_5 =:= 'stur-s'; AlCase_5 =:= 'str-q' -> case (not (al_nth(2, Ins) =:= 29)) of
            true ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    nil,
                    EdgeM,
                    al_cons(Ins, Acc)
                );
            false ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    nil,
                    nil,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
        end;
        AlCase_6 when AlCase_6 =:= 'str-rx'; AlCase_6 =:= 'str-rw'; AlCase_6 =:= 'str-rh'; AlCase_6 =:= 'str-rb'; AlCase_6 =:= 'str-rd'; AlCase_6 =:= 'str-rs'; AlCase_6 =:= 'str-rq' -> case ((al_nth(2, Ins) =:= 29) orelse (al_nth(3, Ins) =:= 29)) of
            true ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    nil,
                    nil,
                    ExtM,
                    Kt,
                    CmpSig,
                    nil,
                    EdgeM,
                    al_cons(Ins, Acc)
                );
            false ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    nil,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
        end;
        AlCase_7 when AlCase_7 =:= 'stp-off'; AlCase_7 =:= 'stp-d-off'; AlCase_7 =:= 'stp-q-off' -> case (not (al_nth(3, Ins) =:= 29)) of
            true ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    nil,
                    EdgeM,
                    al_cons(Ins, Acc)
                );
            false ->
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    nil,
                    nil,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
        end;
        AlCase_8 when AlCase_8 =:= movz; AlCase_8 =:= movn -> Retgt = xa_be_a64_peep_try_retarget(Ins, R1),
        case (not (Retgt =:= nil orelse Retgt =:= [])) of
            true ->
                xa_be_a64_peep_run_r6(
                    al_cons(Retgt, al_cdr(R1)),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
            false ->
                D_1 = al_nth(1, Ins),
                Imm = al_nth(2, Ins),
                Hw = al_nth(3, Ins),
                Cval = case (Hw =:= 0) of
                    true ->
                        case (Op =:= movz) of
                            true -> Imm;
                            false -> al_wrap((-1 - Imm))
                        end;
                    false -> nil
                end,
                HasMovk = ((is_list(R1) andalso R1 =/= []) andalso
                    (al_car(al_car(R1)) =:= movk) andalso
                    (al_nth(1, al_car(R1)) =:= D_1)),
                CurC = case ((not al_truthy(HasMovk)) andalso
                    (not (Cval =:= nil orelse Cval =:= [])) andalso
                    (D_1 < 31) andalso
                    (not al_null(al_car(Kt)))) of
                    true -> xa_be_a64_peep_al_get(D_1, al_car(Kt));
                    false -> nil
                end,
                Sig = case ((D_1 < 31) andalso (not (D_1 =:= 29))) of
                    true -> [-1, Op, Imm, Hw];
                    false -> nil
                end,
                Cur = case ((Sig =:= nil orelse Sig =:= []) orelse (AndM =:= nil orelse AndM =:= [])) of
                    true -> nil;
                    false -> xa_be_a64_peep_al_get(D_1, AndM)
                end,
                case (((not (Sig =:= nil orelse Sig =:= [])) andalso (Cur =:= Sig)) orelse
                    ((not al_truthy(HasMovk)) andalso
                        (not (Cval =:= nil orelse Cval =:= [])) andalso
                        is_number(CurC) andalso
                        (CurC =:= Cval))) of
                    true ->
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                    false ->
                        Cm1_2 = case ((D_1 < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
                            true -> xa_be_a64_peep_al_del_copy(D_1, CopyM, nil);
                            false -> CopyM
                        end,
                        Am0_1 = case ((D_1 < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                            true -> xa_be_a64_peep_al_del_and(D_1, AndM, nil);
                            false -> AndM
                        end,
                        Am1_2 = case (Sig =:= nil orelse Sig =:= []) of
                            true -> Am0_1;
                            false -> al_cons(al_cons(D_1, Sig), Am0_1)
                        end,
                        Sm1_2 = case ((D_1 < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                            true -> xa_be_a64_peep_al_del_slot_reg(D_1, SlotM, nil);
                            false -> SlotM
                        end,
                        Em0_1 = case ((D_1 < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
                            true -> xa_be_a64_peep_al_del_ext(D_1, ExtM, nil);
                            false -> ExtM
                        end,
                        Mext = case (D_1 < 31) of
                            true ->
                                case (Op =:= movz) of
                                    true -> xa_be_a64_peep_movz_ext(Imm, Hw);
                                    false -> xa_be_a64_peep_movn_ext(Imm, Hw)
                                end;
                            false -> nil
                        end,
                        Em1_2 = case (Mext =:= nil orelse Mext =:= []) of
                            true -> Em0_1;
                            false -> al_cons(al_cons(D_1, Mext), Em0_1)
                        end,
                        Kt1_2 = case ((not al_truthy(HasMovk)) andalso (not (Cval =:= nil orelse Cval =:= []))) of
                            true -> xa_be_a64_peep_kt_set(D_1, Cval, (Cval band 7), Kt);
                            false -> xa_be_a64_peep_kt_kill(D_1, Kt)
                        end,
                        Cs1_2 = xa_be_a64_peep_csig_kill(D_1, CmpSig),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            Cm1_2,
                            Am1_2,
                            Sm1_2,
                            QslotM,
                            Em1_2,
                            Kt1_2,
                            Cs1_2,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        )
                end
        end;
        AlCase_9 when AlCase_9 =:= 'add-r'; AlCase_9 =:= 'add-r-lsl' -> Rx = case (is_list(R1) andalso R1 =/= []) of
            true -> xa_be_a64_peep_fold_addr_rx(Ins, al_car(R1), al_cdr(R1));
            false -> nil
        end,
        case (not (Rx =:= nil orelse Rx =:= [])) of
            true ->
                xa_be_a64_peep_run_r6(
                    al_cons(Rx, al_cdr(R1)),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
            false ->
                Retgt_1 = xa_be_a64_peep_try_retarget(Ins, R1),
                case (not (Retgt_1 =:= nil orelse Retgt_1 =:= [])) of
                    true ->
                        xa_be_a64_peep_run_r6(
                            al_cons(Retgt_1, al_cdr(R1)),
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            CopyM,
                            AndM,
                            SlotM,
                            QslotM,
                            ExtM,
                            Kt,
                            CmpSig,
                            MvclrP,
                            EdgeM,
                            Acc
                        );
                    false ->
                        D_2 = al_nth(1, Ins),
                        Cm1_3 = case ((D_2 < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
                            true -> xa_be_a64_peep_al_del_copy(D_2, CopyM, nil);
                            false -> CopyM
                        end,
                        Am1_3 = case ((D_2 < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                            true -> xa_be_a64_peep_al_del_and(D_2, AndM, nil);
                            false -> AndM
                        end,
                        FpRef = ((al_nth(2, Ins) =:= 29) orelse (al_nth(3, Ins) =:= 29)),
                        Sm1_3 = case al_truthy(FpRef) of
                            true -> nil;
                            false -> case ((D_2 < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                                true -> xa_be_a64_peep_al_del_slot_reg(D_2, SlotM, nil);
                                false -> SlotM
                            end
                        end,
                        Qsm1_3 = case al_truthy(FpRef) of
                            true -> nil;
                            false -> QslotM
                        end,
                        Em1_3 = case ((D_2 < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
                            true -> xa_be_a64_peep_al_del_ext(D_2, ExtM, nil);
                            false -> ExtM
                        end,
                        Kt1_3 = xa_be_a64_peep_kt_kill(D_2, Kt),
                        Cs1_3 = xa_be_a64_peep_csig_kill(D_2, CmpSig),
                        xa_be_a64_peep_run_r6(
                            R1,
                            Cfg,
                            SafeSlotMin,
                            FpdEnv,
                            Fpd1,
                            Cm1_3,
                            Am1_3,
                            Sm1_3,
                            Qsm1_3,
                            Em1_3,
                            Kt1_3,
                            Cs1_3,
                            MvclrP,
                            EdgeM,
                            al_cons(Ins, Acc)
                        )
                end
        end;
        _ -> xa_be_a64_peep_run_r6_g7(
            Cfg,
            SafeSlotMin,
            FpdEnv,
            CopyM,
            AndM,
            ExtM,
            Kt,
            CmpSig,
            MvclrP,
            EdgeM,
            Acc,
            Ins,
            R1,
            Op,
            SlotM,
            QslotM,
            Fpd1
        )
    end.

%% Dispatch group 7 of `xa-be-a64-peep-run-r6` covering the `movk add-i12 sub-i12 adds-i subs-i ad...` through `bl` arms, split out to
%% respect the function size cap; it also holds the original fallback.
% local
xa_be_a64_peep_run_r6_g7(Cfg, SafeSlotMin, FpdEnv, CopyM, AndM, ExtM, Kt, CmpSig, MvclrP, EdgeM, Acc, Ins, R1, Op, SlotM, QslotM, Fpd1) ->
    case Op of
        AlCase_1 when AlCase_1 =:= movk; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'adds-i'; AlCase_1 =:= 'subs-i'; AlCase_1 =:= 'adds-i12'; AlCase_1 =:= 'subs-i12'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'adds-r'; AlCase_1 =:= 'subs-r'; AlCase_1 =:= 'add-r-lsr'; AlCase_1 =:= 'add-r-asr'; AlCase_1 =:= 'sub-r-lsl'; AlCase_1 =:= 'sub-r-lsr'; AlCase_1 =:= 'sub-r-asr'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'orn-r'; AlCase_1 =:= 'and-r-lsl'; AlCase_1 =:= 'and-r-lsr'; AlCase_1 =:= 'and-r-asr'; AlCase_1 =:= 'orr-r-lsl'; AlCase_1 =:= 'orr-r-lsr'; AlCase_1 =:= 'orr-r-asr'; AlCase_1 =:= 'eor-r-lsl'; AlCase_1 =:= 'eor-r-lsr'; AlCase_1 =:= 'eor-r-asr'; AlCase_1 =:= smulh; AlCase_1 =:= umulh; AlCase_1 =:= sdiv; AlCase_1 =:= udiv; AlCase_1 =:= udiv32; AlCase_1 =:= madd; AlCase_1 =:= msub; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= lslv; AlCase_1 =:= lsrv; AlCase_1 =:= asrv; AlCase_1 =:= rorv; AlCase_1 =:= rorv32; AlCase_1 =:= 'ror-i32'; AlCase_1 =:= 'ror-i64'; AlCase_1 =:= rbit; AlCase_1 =:= clz; AlCase_1 =:= rev; AlCase_1 =:= rev32; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= cset; AlCase_1 =:= csel; AlCase_1 =:= csinc; AlCase_1 =:= csinv; AlCase_1 =:= csneg; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fmov-xs'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'v-umov-b'; AlCase_1 =:= 'v-umov-h'; AlCase_1 =:= 'v-umov-s'; AlCase_1 =:= 'v-umov-d'; AlCase_1 =:= 'v-smov-b'; AlCase_1 =:= 'v-smov-h'; AlCase_1 =:= 'v-smov-s'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx' -> Retgt = case (Op =:= movk) of
            true -> nil;
            false -> xa_be_a64_peep_try_retarget(Ins, R1)
        end,
        case (not (Retgt =:= nil orelse Retgt =:= [])) of
            true ->
                xa_be_a64_peep_run_r6(
                    al_cons(Retgt, al_cdr(R1)),
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    CopyM,
                    AndM,
                    SlotM,
                    QslotM,
                    ExtM,
                    Kt,
                    CmpSig,
                    MvclrP,
                    EdgeM,
                    Acc
                );
            false ->
                D = al_nth(1, Ins),
                Cm1 = case ((D < 31) andalso (not (CopyM =:= nil orelse CopyM =:= []))) of
                    true -> xa_be_a64_peep_al_del_copy(D, CopyM, nil);
                    false -> CopyM
                end,
                Am1 = case ((D < 31) andalso (not (AndM =:= nil orelse AndM =:= []))) of
                    true -> xa_be_a64_peep_al_del_and(D, AndM, nil);
                    false -> AndM
                end,
                FpRef = case case al_truthy(case Op of
                    AlCase_2 when AlCase_2 =:= 'add-i12'; AlCase_2 =:= 'sub-i12'; AlCase_2 =:= 'adds-i'; AlCase_2 =:= 'subs-i'; AlCase_2 =:= 'adds-i12'; AlCase_2 =:= 'subs-i12'; AlCase_2 =:= 'sub-r'; AlCase_2 =:= 'adds-r'; AlCase_2 =:= 'subs-r'; AlCase_2 =:= 'add-r-lsr'; AlCase_2 =:= 'add-r-asr'; AlCase_2 =:= 'sub-r-lsl'; AlCase_2 =:= 'sub-r-lsr'; AlCase_2 =:= 'sub-r-asr' -> true;
                    _ -> nil
                end) of
                    true ->
                        (al_nth(2, Ins) =:= 29);
                    false -> nil
                end of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case al_truthy(case Op of
                            AlCase_3 when AlCase_3 =:= 'adds-r'; AlCase_3 =:= 'subs-r'; AlCase_3 =:= 'add-r-lsr'; AlCase_3 =:= 'add-r-asr'; AlCase_3 =:= 'sub-r-lsl'; AlCase_3 =:= 'sub-r-lsr'; AlCase_3 =:= 'sub-r-asr' -> true;
                            _ -> nil
                        end) of
                            true ->
                                (al_nth(3, Ins) =:= 29);
                            false -> nil
                        end
                end,
                Sm1 = case al_truthy(FpRef) of
                    true -> nil;
                    false -> case ((D < 31) andalso (not (SlotM =:= nil orelse SlotM =:= []))) of
                        true -> xa_be_a64_peep_al_del_slot_reg(D, SlotM, nil);
                        false -> SlotM
                    end
                end,
                Qsm1 = case al_truthy(FpRef) of
                    true -> nil;
                    false -> QslotM
                end,
                Em0 = case ((D < 31) andalso (not (ExtM =:= nil orelse ExtM =:= []))) of
                    true -> xa_be_a64_peep_al_del_ext(D, ExtM, nil);
                    false -> ExtM
                end,
                Oext = case (not (D < 31)) of
                    true -> nil;
                    false -> case (Op =:= csel) of
                        true -> xa_be_a64_peep_join_ext(
                            xa_be_a64_peep_reg_ext(al_nth(2, Ins), ExtM),
                            xa_be_a64_peep_reg_ext(al_nth(3, Ins), ExtM)
                        );
                        false -> xa_be_a64_peep_op_ext(Op)
                    end
                end,
                Em1 = case (Oext =:= nil orelse Oext =:= []) of
                    true -> Em0;
                    false -> al_cons(al_cons(D, Oext), Em0)
                end,
                Kt1 = xa_be_a64_peep_kt_kill(D, Kt),
                Cs1 = case al_truthy(xa_be_a64_peep_flag_sink_p(Op)) of
                    true -> nil;
                    false -> xa_be_a64_peep_csig_kill(D, CmpSig)
                end,
                xa_be_a64_peep_run_r6(
                    R1,
                    Cfg,
                    SafeSlotMin,
                    FpdEnv,
                    Fpd1,
                    Cm1,
                    Am1,
                    Sm1,
                    Qsm1,
                    Em1,
                    Kt1,
                    Cs1,
                    MvclrP,
                    EdgeM,
                    al_cons(Ins, Acc)
                )
        end;
        bl -> Tgt = al_car(al_cdr(Ins)),
        SvM = al_at(Cfg, 4),
        Mv1 = case xa_be_a64_peep_rt_sv_p(Tgt) of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                ((not (SvM =:= nil orelse SvM =:= [])) andalso
                    (not (SvM =:= true)) andalso
                    maps:is_key(Tgt, SvM))
        end,
        xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            nil,
            nil,
            nil,
            nil,
            nil,
            xa_be_a64_peep_kt_bl(Kt),
            nil,
            Mv1,
            EdgeM,
            al_cons(Ins, Acc)
        );
        _ -> xa_be_a64_peep_run_r6(
            R1,
            Cfg,
            SafeSlotMin,
            FpdEnv,
            Fpd1,
            nil,
            nil,
            nil,
            nil,
            nil,
            [nil],
            nil,
            nil,
            EdgeM,
            al_cons(Ins, Acc)
        )
    end.

%% Single-pass O(n) local peephole optimizer core wrapper delegating to `xa-be-a64-peep-run-r6`.
xa_be_a64_peep_run_loop(Xs, RefM, FlagM, Ret1M, SafeSlotMin, HasJtblP, FpdEnv, Fpd, CopyM, AndM, SlotM0, QslotM0, ExtM, CmpSig, MvclrP, Acc) ->
    xa_be_a64_peep_run_r6(
        Xs,
        al_vec([
            RefM,
            FlagM,
            Ret1M,
            #{},
            case (HasJtblP =:= true) of
                true -> nil;
                false -> HasJtblP
            end,
            (not al_truthy(xa_be_a64_peep_x16_ue_p(Xs, nil)))
        ]),
        SafeSlotMin,
        FpdEnv,
        Fpd,
        CopyM,
        AndM,
        SlotM0,
        QslotM0,
        ExtM,
        [nil],
        CmpSig,
        MvclrP,
        #{},
        Acc
    ).

%% Single-pass O(n) local peephole optimizer over lowered AArch64 IR tracking copies, CSE, frame slots, Q-slots, extensions, and NZCV cmp-sig.
%% With slot forwarding on (`safe-slot-min < 0`) a pre-scan fixes which registers may hold x29-derived addresses at each label.
xa_be_a64_peep_run(Xs, Info, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, QslotM, ExtM, CmpSig, Acc) ->
    xa_be_a64_peep_run_r6(
        Xs,
        al_vec([
            al_nth(0, Info),
            al_nth(1, Info),
            al_nth(2, Info),
            #{},
            nil,
            (not al_truthy(xa_be_a64_peep_x16_ue_p(Xs, nil)))
        ]),
        SafeSlotMin,
        xa_be_a64_peep_fpd_env(Xs, SafeSlotMin),
        0,
        CopyM,
        AndM,
        SlotM,
        QslotM,
        ExtM,
        [nil],
        CmpSig,
        nil,
        #{},
        Acc
    ).

%% Convert GPR index `0..28` to its 29-bit fixnum liveness bitmask (returns 0 for `x29`/`x30`/`x31`).
% -spec xa_be_a64_peep_gbit(integer()) -> integer().
xa_be_a64_peep_gbit(R) ->
    case ((R >= 0) andalso (R =< 28)) of
        true -> al_wrap((1 bsl (R band 63)));
        false -> 0
    end.

%% Check whether string `s` begins with ASCII prefix `pfx` without allocating substrings.
xa_be_a64_str_pfx_loop(S, Pfx, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case (al_at(S, I) =:= al_at(Pfx, I)) of
            true -> xa_be_a64_str_pfx_loop(S, Pfx, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Fast zero-alloc string prefix check used to identify 8-byte-aligned static data symbols.
xa_be_a64_str_pfx_p(S, Pfx) ->
    Np = al_len(Pfx),
    case (al_len(S) >= Np) of true -> xa_be_a64_str_pfx_loop(S, Pfx, 0, Np); false -> nil end.

%% Identify static `.data` labels guaranteed 8-byte aligned so `adr-lbl + ldr/str/add` can fuse safely.
%% Uses exact names for `rt_*` globals (never prefix-matching code labels like `rt_gc_run` or `rt_cli_file_arg`).
xa_be_a64_peep_aligned8_lbl_p(Lbl) ->
    case (not is_list(Lbl)) of
        true -> nil;
        false ->
            N = al_len(Lbl),
            case (N < 3) of
                true -> nil;
                false ->
                    case al_at(Lbl, 0) of
                        120 -> case al_at(Lbl, 1) of
                            115 -> case xa_be_a64_str_pfx_p(Lbl, "xsym_") of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_be_a64_str_pfx_p(Lbl, "xstr_")
                            end;
                            98 -> case xa_be_a64_str_pfx_p(Lbl, "xbig_") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_be_a64_str_pfx_p(Lbl, "xba_d")
                            end;
                            113 -> xa_be_a64_str_pfx_p(Lbl, "xq_");
                            112 -> xa_be_a64_str_pfx_p(Lbl, "xpc_");
                            99 -> xa_be_a64_str_pfx_p(Lbl, "xclo_");
                            97 -> ((Lbl =:= "xa_bss_base") orelse (Lbl =:= "xa_exports_table") orelse (Lbl =:= "xa_prof_table"));
                            _ -> nil
                        end;
                        114 -> case ((N < 8) orelse (not (al_at(Lbl, 1) =:= 116)) orelse (not (al_at(Lbl, 2) =:= 95))) of
                            true -> nil;
                            false ->
                                case al_at(Lbl, 3) of
                                    97 -> case N of
                                        13 -> (Lbl =:= "rt_actor_lock");
                                        16 -> (Lbl =:= "rt_actor_buckets");
                                        18 -> (Lbl =:= "rt_arena_epoch_gen");
                                        _ -> nil
                                    end;
                                    99 -> case N of
                                        11 -> ((Lbl =:= "rt_cli_argc") orelse (Lbl =:= "rt_cli_argv") orelse (Lbl =:= "rt_cli_envp"));
                                        12 -> (Lbl =:= "rt_conn_pend");
                                        13 -> (Lbl =:= "rt_cpend_next");
                                        15 -> (Lbl =:= "rt_const_frozen");
                                        16 -> (Lbl =:= "rt_cli_call_args");
                                        _ -> nil
                                    end;
                                    100 -> ((N =:= 16) andalso ((Lbl =:= "rt_dead_thr_head") orelse (Lbl =:= "rt_dead_thr_lock")));
                                    102 -> (((N =:= 17) andalso (Lbl =:= "rt_ffi_state_root")) orelse
                                        ((N =:= 22) andalso (Lbl =:= "rt_ffi_handle_next_gen")));
                                    104 -> case N of
                                        10 -> (Lbl =:= "rt_hs_next");
                                        11 -> (Lbl =:= "rt_hs_slots");
                                        12 -> ((Lbl =:= "rt_hash_seed") orelse (Lbl =:= "rt_has_sse42"));
                                        13 -> (Lbl =:= "rt_has_sha_ni");
                                        15 -> (Lbl =:= "rt_has_avx2_fma");
                                        _ -> nil
                                    end;
                                    106 -> ((N =:= 13) andalso (Lbl =:= "rt_jit_symtab"));
                                    108 -> case N of
                                        12 -> (Lbl =:= "rt_listen_fd");
                                        14 -> (Lbl =:= "rt_listen_port");
                                        _ -> nil
                                    end;
                                    109 -> case N of
                                        11 -> (Lbl =:= "rt_mmap_tab");
                                        14 -> (Lbl =:= "rt_mon_fl_lock");
                                        15 -> ((Lbl =:= "rt_mon_freelist") orelse (Lbl =:= "rt_msg_slab_cnt"));
                                        16 -> ((Lbl =:= "rt_msg_slab_head") orelse (Lbl =:= "rt_msg_slab_lock"));
                                        17 -> (Lbl =:= "rt_main_stk_limit");
                                        19 -> (Lbl =:= "rt_multicore_active");
                                        _ -> nil
                                    end;
                                    110 -> case N of
                                        10 -> (Lbl =:= "rt_node_id");
                                        14 -> (Lbl =:= "rt_nur_rsv_end");
                                        15 -> (Lbl =:= "rt_nur_rsv_base");
                                        16 -> (Lbl =:= "rt_next_local_id");
                                        _ -> nil
                                    end;
                                    111 -> ((N =:= 15) andalso (Lbl =:= "rt_opt_sbworker"));
                                    112 -> case N of
                                        11 -> ((Lbl =:= "rt_perm_end") orelse (Lbl =:= "rt_perm_ptr") orelse (Lbl =:= "rt_proc_tab"));
                                        12 -> ((Lbl =:= "rt_peer_lock") orelse
                                            (Lbl =:= "rt_perm_lock") orelse
                                            (Lbl =:= "rt_pool_lock") orelse
                                            (Lbl =:= "rt_proc_lock"));
                                        14 -> ((Lbl =:= "rt_pool_inited") orelse
                                            (Lbl =:= "rt_pool_l0_gen") orelse
                                            (Lbl =:= "rt_pool_l0_job") orelse
                                            (Lbl =:= "rt_pool_l1_job"));
                                        15 -> ((Lbl =:= "rt_peer_buckets") orelse
                                            (Lbl =:= "rt_pool_l0_done") orelse
                                            (Lbl =:= "rt_pool_l0_lock") orelse
                                            (Lbl =:= "rt_pool_l1_done") orelse
                                            (Lbl =:= "rt_pool_l1_lock"));
                                        16 -> ((Lbl =:= "rt_pool_fut_head") orelse
                                            (Lbl =:= "rt_pool_fut_lock") orelse
                                            (Lbl =:= "rt_pool_fut_ring") orelse
                                            (Lbl =:= "rt_pool_fut_tail") orelse
                                            (Lbl =:= "rt_pool_nworkers") orelse
                                            (Lbl =:= "rt_pool_wake_seq"));
                                        18 -> ((Lbl =:= "rt_pool_l0_scratch") orelse
                                            (Lbl =:= "rt_pool_l1_helpers") orelse
                                            (Lbl =:= "rt_proc_generation"));
                                        21 -> ((Lbl =:= "rt_pool_l0_inline_job") orelse (Lbl =:= "rt_pool_l1_inline_job"));
                                        _ -> nil
                                    end;
                                    114 -> case N of
                                        14 -> (Lbl =:= "rt_remote_pend");
                                        18 -> (Lbl =:= "rt_rl_stdin_poison");
                                        _ -> nil
                                    end;
                                    115 -> case N of
                                        10 -> (Lbl =:= "rt_shm_tab");
                                        11 -> (Lbl =:= "rt_sym_lock");
                                        12 -> ((Lbl =:= "rt_semi_size") orelse (Lbl =:= "rt_str_empty"));
                                        14 -> (Lbl =:= "rt_sym_buckets");
                                        17 -> (Lbl =:= "rt_shm_generation");
                                        19 -> (Lbl =:= "rt_static_roots_end");
                                        21 -> (Lbl =:= "rt_static_roots_start");
                                        _ -> nil
                                    end;
                                    116 -> ((N =:= 15) andalso (Lbl =:= "rt_tcp_conn_cnt"));
                                    117 -> case N of
                                        12 -> (Lbl =:= "rt_uring_tab");
                                        13 -> (Lbl =:= "rt_ux_fd_lock");
                                        14 -> (Lbl =:= "rt_unix_fd_tab");
                                        16 -> (Lbl =:= "rt_user_cli_list");
                                        19 -> (Lbl =:= "rt_ux_fd_generation");
                                        _ -> nil
                                    end;
                                    118 -> case N of
                                        8 -> (Lbl =:= "rt_val_t");
                                        16 -> (Lbl =:= "rt_val_empty_str");
                                        _ -> nil
                                    end;
                                    119 -> ((N =:= 13) andalso (Lbl =:= "rt_weak_swept"));
                                    120 -> case N of
                                        13 -> (Lbl =:= "rt_xf_blk_cnt");
                                        14 -> ((Lbl =:= "rt_xf_blk_head") orelse (Lbl =:= "rt_xf_blk_lock"));
                                        _ -> nil
                                    end;
                                    _ -> nil
                                end
                        end;
                        _ -> nil
                    end
            end
    end.

%% Identify known noreturn runtime error labels (reads at most `x0`, never returns to caller).
xa_be_a64_peep_noreturn_trap_p(Lbl) ->
    (is_list(Lbl) andalso
        (al_len(Lbl) >= 9) andalso
        (al_at(Lbl, 0) =:= 114) andalso
        (al_at(Lbl, 1) =:= 116) andalso
        ((Lbl =:= "rt_sb_stack_err") orelse
            (Lbl =:= "rt_sandbox_fuel_err") orelse
            (Lbl =:= "rt_err_type") orelse
            (Lbl =:= "rt_err_pair") orelse
            (Lbl =:= "rt_err_not_num") orelse
            (Lbl =:= "rt_err_i64_val") orelse
            (Lbl =:= "rt_prim_oob") orelse
            (Lbl =:= "rt_div_zero") orelse
            (Lbl =:= "rt_err_arity") orelse
            (Lbl =:= "rt_err_i64raw_ovf") orelse
            (Lbl =:= "rt_sb_cap_err") orelse
            (Lbl =:= "rt_gc_oom") orelse
            (Lbl =:= "rt_err_catch_depth"))).

%% Compute the 29-bit GPR use mask of `(bl lbl)`, honoring noreturn traps, `rt_tail_guard_chk` (`x0, x11`), and exact
%% per-callee argument masks in `call-use-m` while always preserving GC roots `x19..x22`, `x26..x28` (`x23..x25` if `ladr-p`).
xa_be_a64_peep_bl_use(Lbl, BlUse, TrapLive, CallUseM) ->
    case al_truthy(xa_be_a64_peep_noreturn_trap_p(Lbl)) of
        true -> TrapLive;
        false -> case ((not (CallUseM =:= nil orelse CallUseM =:= [])) andalso maps:is_key(Lbl, CallUseM)) of
            true -> V = maps:get(Lbl, CallUseM, nil),
            ((BlUse band 536346624) bor case (is_list(V) andalso V =/= []) of
    true -> al_car(V);
    false -> V
end);
            false -> case (Lbl =:= "rt_tail_guard_chk") of
                true -> (TrapLive bor 2048);
                false -> BlUse
            end
        end
    end.

%% Return packed 58-bit fixnum `(use-mask | (def-mask << 29))` for one AArch64 IR instruction (zero allocation).
xa_be_a64_peep_live_ud(Ins, BlUse, TrapLive, CallUseM) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= ret; AlCase_1 =:= 'dmb-oshld'; AlCase_1 =:= 'dmb-osh'; AlCase_1 =:= 'dmb-ishld'; AlCase_1 =:= 'dmb-ish'; AlCase_1 =:= 'dsb-ish'; AlCase_1 =:= 'dsb-ishst'; AlCase_1 =:= 'dsb-sy'; AlCase_1 =:= isb; AlCase_1 =:= wfi; AlCase_1 =:= yield; AlCase_1 =:= clrex; AlCase_1 =:= nop; AlCase_1 =:= align8; AlCase_1 =:= align16; AlCase_1 =:= align32; AlCase_1 =:= brk; AlCase_1 =:= 'fadd-d'; AlCase_1 =:= 'fsub-d'; AlCase_1 =:= 'fmul-d'; AlCase_1 =:= 'fdiv-d'; AlCase_1 =:= 'fsqrt-d'; AlCase_1 =:= 'fmadd-d'; AlCase_1 =:= 'fmsub-d'; AlCase_1 =:= 'fcmp-d'; AlCase_1 =:= 'fcsel-d'; AlCase_1 =:= 'fmov-dd'; AlCase_1 =:= 'fadd-s'; AlCase_1 =:= 'fsub-s'; AlCase_1 =:= 'fmul-s'; AlCase_1 =:= 'fdiv-s'; AlCase_1 =:= 'fsqrt-s'; AlCase_1 =:= 'fmadd-s'; AlCase_1 =:= 'fmsub-s'; AlCase_1 =:= 'fcmp-s'; AlCase_1 =:= 'fmov-ss'; AlCase_1 =:= 'fcvt-ds'; AlCase_1 =:= 'fcvt-sd'; AlCase_1 =:= 'fcvt-sh'; AlCase_1 =:= 'fcvt-hs'; AlCase_1 =:= 'v-fcvtl-h'; AlCase_1 =:= 'v-fcvtl2-h'; AlCase_1 =:= 'v-fcvtn-h'; AlCase_1 =:= 'v-fcvtn2-h'; AlCase_1 =:= 'cnt-8b'; AlCase_1 =:= 'addv-8b'; AlCase_1 =:= 'v-mov'; AlCase_1 =:= 'v-fcvtl'; AlCase_1 =:= 'v-fcvtl2'; AlCase_1 =:= 'v-sxtl'; AlCase_1 =:= 'v-addp-d'; AlCase_1 =:= 'v-faddp-d'; AlCase_1 =:= 'v-dup-s'; AlCase_1 =:= 'v-dup-d'; AlCase_1 =:= 'v-movi0'; AlCase_1 =:= 'fmov-di'; AlCase_1 =:= 'v-add'; AlCase_1 =:= 'v-sub'; AlCase_1 =:= 'v-mul'; AlCase_1 =:= 'v-mla'; AlCase_1 =:= 'v-smin'; AlCase_1 =:= 'v-smax'; AlCase_1 =:= 'v-cmeq'; AlCase_1 =:= 'v-cmgt'; AlCase_1 =:= 'v-fadd'; AlCase_1 =:= 'v-fsub'; AlCase_1 =:= 'v-fmul'; AlCase_1 =:= 'v-fdiv'; AlCase_1 =:= 'v-fsqrt'; AlCase_1 =:= 'v-fmla'; AlCase_1 =:= 'v-fmls'; AlCase_1 =:= 'v-fcmeq'; AlCase_1 =:= 'v-fcmgt'; AlCase_1 =:= 'v-orr'; AlCase_1 =:= 'v-and'; AlCase_1 =:= 'v-eor'; AlCase_1 =:= 'v-bsl'; AlCase_1 =:= 'v-rev32'; AlCase_1 =:= 'v-sha1c'; AlCase_1 =:= 'v-sha1p'; AlCase_1 =:= 'v-sha1m'; AlCase_1 =:= 'v-sha1su0'; AlCase_1 =:= 'v-sha1h'; AlCase_1 =:= 'v-sha1su1'; AlCase_1 =:= 'v-sha256h'; AlCase_1 =:= 'v-sha256h2'; AlCase_1 =:= 'v-sha256su0'; AlCase_1 =:= 'v-sha256su1'; AlCase_1 =:= 'v-smull-h8'; AlCase_1 =:= 'v-smull2-h8'; AlCase_1 =:= 'v-smull-s4'; AlCase_1 =:= 'v-smull2-s4'; AlCase_1 =:= 'v-addp-s4'; AlCase_1 =:= 'v-saddlp-s4'; AlCase_1 =:= 'v-ushr'; AlCase_1 =:= 'v-usra'; AlCase_1 =:= 'v-addv'; AlCase_1 =:= 'v-sminv'; AlCase_1 =:= 'v-smaxv'; AlCase_1 =:= 'v-dup-elt' -> 0;
        AlCase_2 when AlCase_2 =:= movz; AlCase_2 =:= movn; AlCase_2 =:= 'adr-lbl'; AlCase_2 =:= 'adr-lbl-add'; AlCase_2 =:= 'adr-ldr-x'; AlCase_2 =:= cset; AlCase_2 =:= 'mrs-cntvct'; AlCase_2 =:= 'mrs-tpidr'; AlCase_2 =:= 'mrs-ctr-el0'; AlCase_2 =:= 'mrs-sysreg'; AlCase_2 =:= 'fmov-xd'; AlCase_2 =:= 'fmov-xs'; AlCase_2 =:= 'fcvtzs-xd'; AlCase_2 =:= 'v-umov-b'; AlCase_2 =:= 'v-umov-h'; AlCase_2 =:= 'v-umov-s'; AlCase_2 =:= 'v-umov-d'; AlCase_2 =:= 'v-smov-b'; AlCase_2 =:= 'v-smov-h'; AlCase_2 =:= 'v-smov-s' -> al_wrap((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bsl 29));
        movk -> xa_be_a64_peep_gbit(al_car(al_cdr(Ins)));
        AlCase_3 when AlCase_3 =:= 'mov-rr'; AlCase_3 =:= 'mvn-r'; AlCase_3 =:= 'neg-r'; AlCase_3 =:= clz; AlCase_3 =:= rbit; AlCase_3 =:= rev; AlCase_3 =:= rev32; AlCase_3 =:= 'ror-i32'; AlCase_3 =:= 'ror-i64'; AlCase_3 =:= 'add-i'; AlCase_3 =:= 'sub-i'; AlCase_3 =:= 'add-i12'; AlCase_3 =:= 'sub-i12'; AlCase_3 =:= 'adds-i'; AlCase_3 =:= 'subs-i'; AlCase_3 =:= 'adds-i12'; AlCase_3 =:= 'subs-i12'; AlCase_3 =:= 'and-bm'; AlCase_3 =:= 'and-bm0'; AlCase_3 =:= 'orr-bm'; AlCase_3 =:= 'orr-bm0'; AlCase_3 =:= 'eor-bm'; AlCase_3 =:= 'eor-bm0'; AlCase_3 =:= ubfm; AlCase_3 =:= sbfm; AlCase_3 =:= 'ldr-x'; AlCase_3 =:= 'ldur-x'; AlCase_3 =:= 'ldr-w'; AlCase_3 =:= 'ldur-w'; AlCase_3 =:= 'ldrsw-x'; AlCase_3 =:= 'ldursw-x'; AlCase_3 =:= 'ldr-h'; AlCase_3 =:= 'ldur-h'; AlCase_3 =:= 'ldrsh-x'; AlCase_3 =:= 'ldursh-x'; AlCase_3 =:= 'ldr-b'; AlCase_3 =:= 'ldur-b'; AlCase_3 =:= 'ldrsb-x'; AlCase_3 =:= 'ldursb-x'; AlCase_3 =:= 'ldar-x'; AlCase_3 =:= 'ldar-w'; AlCase_3 =:= 'ldar-h'; AlCase_3 =:= 'ldar-b'; AlCase_3 =:= 'ldaxr-x'; AlCase_3 =:= 'ldaxr-w'; AlCase_3 =:= 'ldaxr-h'; AlCase_3 =:= 'ldaxr-b' -> (xa_be_a64_peep_gbit(al_nth(2, Ins)) bor al_wrap((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bsl 29)));
        AlCase_4 when AlCase_4 =:= 'add-r'; AlCase_4 =:= 'sub-r'; AlCase_4 =:= 'adds-r'; AlCase_4 =:= 'subs-r'; AlCase_4 =:= 'add-ext'; AlCase_4 =:= 'sub-ext'; AlCase_4 =:= 'add-r-lsl'; AlCase_4 =:= 'add-r-lsr'; AlCase_4 =:= 'add-r-asr'; AlCase_4 =:= 'sub-r-lsl'; AlCase_4 =:= 'sub-r-lsr'; AlCase_4 =:= 'sub-r-asr'; AlCase_4 =:= 'and-r'; AlCase_4 =:= 'bic-r'; AlCase_4 =:= 'orr-r'; AlCase_4 =:= 'eor-r'; AlCase_4 =:= 'orn-r'; AlCase_4 =:= 'and-r-lsl'; AlCase_4 =:= 'and-r-lsr'; AlCase_4 =:= 'and-r-asr'; AlCase_4 =:= 'orr-r-lsl'; AlCase_4 =:= 'orr-r-lsr'; AlCase_4 =:= 'orr-r-asr'; AlCase_4 =:= 'eor-r-lsl'; AlCase_4 =:= 'eor-r-lsr'; AlCase_4 =:= 'eor-r-asr'; AlCase_4 =:= mul; AlCase_4 =:= smulh; AlCase_4 =:= umulh; AlCase_4 =:= sdiv; AlCase_4 =:= udiv; AlCase_4 =:= udiv32; AlCase_4 =:= lslv; AlCase_4 =:= lsrv; AlCase_4 =:= asrv; AlCase_4 =:= rorv; AlCase_4 =:= rorv32; AlCase_4 =:= csel; AlCase_4 =:= csinc; AlCase_4 =:= csinv; AlCase_4 =:= csneg; AlCase_4 =:= 'ldr-rx'; AlCase_4 =:= 'ldr-rw'; AlCase_4 =:= 'ldrsw-rx'; AlCase_4 =:= 'ldr-rh'; AlCase_4 =:= 'ldrsh-rx'; AlCase_4 =:= 'ldr-rb'; AlCase_4 =:= 'ldrsb-rx'; AlCase_4 =:= 'stlxr-x'; AlCase_4 =:= 'stlxr-w'; AlCase_4 =:= 'stlxr-h'; AlCase_4 =:= 'stlxr-b' -> ((xa_be_a64_peep_gbit(al_nth(2, Ins)) bor xa_be_a64_peep_gbit(al_nth(3, Ins))) bor al_wrap((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bsl 29)));
        AlCase_5 when AlCase_5 =:= 'casal-x'; AlCase_5 =:= 'casal-w'; AlCase_5 =:= 'casal-h'; AlCase_5 =:= 'casal-b' -> ((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor (xa_be_a64_peep_gbit(al_nth(2, Ins)) bor xa_be_a64_peep_gbit(al_nth(3, Ins)))) bor al_wrap((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bsl 29)));
        AlCase_6 when AlCase_6 =:= 'ldaddal-x'; AlCase_6 =:= 'ldaddal-w'; AlCase_6 =:= 'ldaddal-h'; AlCase_6 =:= 'ldaddal-b'; AlCase_6 =:= 'swpal-x'; AlCase_6 =:= 'swpal-w'; AlCase_6 =:= 'swpal-h'; AlCase_6 =:= 'swpal-b'; AlCase_6 =:= 'ldsetal-x'; AlCase_6 =:= 'ldsetal-w'; AlCase_6 =:= 'ldclral-x'; AlCase_6 =:= 'ldclral-w' -> ((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor xa_be_a64_peep_gbit(al_nth(3, Ins))) bor al_wrap((xa_be_a64_peep_gbit(al_nth(2, Ins)) bsl 29)));
        AlCase_7 when AlCase_7 =:= madd; AlCase_7 =:= msub -> ((xa_be_a64_peep_gbit(al_nth(2, Ins)) bor (xa_be_a64_peep_gbit(al_nth(3, Ins)) bor xa_be_a64_peep_gbit(al_nth(4, Ins)))) bor al_wrap((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bsl 29)));
        AlCase_8 when AlCase_8 =:= 'cmp-i'; AlCase_8 =:= 'cmn-i'; AlCase_8 =:= 'cmp-i12'; AlCase_8 =:= 'cmn-i12'; AlCase_8 =:= 'ccmp-i'; AlCase_8 =:= 'tst-bm'; AlCase_8 =:= 'tst-bm0'; AlCase_8 =:= cbz; AlCase_8 =:= cbnz; AlCase_8 =:= 'cbz-far'; AlCase_8 =:= 'cbnz-far'; AlCase_8 =:= tbz; AlCase_8 =:= tbnz; AlCase_8 =:= 'tbz-far'; AlCase_8 =:= 'tbnz-far'; AlCase_8 =:= 'dc-cvau'; AlCase_8 =:= 'dc-cvac'; AlCase_8 =:= 'dc-civac'; AlCase_8 =:= 'dc-ivac'; AlCase_8 =:= 'ic-ivau'; AlCase_8 =:= 'msr-tpidr'; AlCase_8 =:= 'msr-sysreg'; AlCase_8 =:= br -> xa_be_a64_peep_gbit(al_car(al_cdr(Ins)));
        AlCase_9 when AlCase_9 =:= 'cmp-r'; AlCase_9 =:= 'cmp-r-asr63'; AlCase_9 =:= 'cmp-r-lsl'; AlCase_9 =:= 'cmp-r-lsr'; AlCase_9 =:= 'cmp-r-asr'; AlCase_9 =:= 'tst-r'; AlCase_9 =:= 'tst-r-lsl'; AlCase_9 =:= 'tst-r-lsr'; AlCase_9 =:= 'tst-r-asr'; AlCase_9 =:= 'str-x'; AlCase_9 =:= 'stur-x'; AlCase_9 =:= 'str-w'; AlCase_9 =:= 'stur-w'; AlCase_9 =:= 'str-h'; AlCase_9 =:= 'stur-h'; AlCase_9 =:= 'str-b'; AlCase_9 =:= 'stur-b'; AlCase_9 =:= 'stlr-x'; AlCase_9 =:= 'stlr-w'; AlCase_9 =:= 'stlr-h'; AlCase_9 =:= 'stlr-b' -> (xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor xa_be_a64_peep_gbit(al_nth(2, Ins)));
        AlCase_10 when AlCase_10 =:= 'cmp-sp'; AlCase_10 =:= 'fmov-dx'; AlCase_10 =:= 'fmov-sx'; AlCase_10 =:= 'scvtf-dx'; AlCase_10 =:= 'ldr-d'; AlCase_10 =:= 'ldur-d'; AlCase_10 =:= 'ldr-s'; AlCase_10 =:= 'ldur-s'; AlCase_10 =:= 'ldr-q'; AlCase_10 =:= 'ldur-q'; AlCase_10 =:= 'str-d'; AlCase_10 =:= 'stur-d'; AlCase_10 =:= 'str-s'; AlCase_10 =:= 'stur-s'; AlCase_10 =:= 'str-q'; AlCase_10 =:= 'stur-q' -> xa_be_a64_peep_gbit(al_nth(2, Ins));
        AlCase_11 when AlCase_11 =:= 'ldr-rd'; AlCase_11 =:= 'ldr-rs'; AlCase_11 =:= 'ldr-rq'; AlCase_11 =:= 'str-rd'; AlCase_11 =:= 'str-rs'; AlCase_11 =:= 'str-rq' -> (xa_be_a64_peep_gbit(al_nth(2, Ins)) bor xa_be_a64_peep_gbit(al_nth(3, Ins)));
        AlCase_12 when AlCase_12 =:= 'str-rx'; AlCase_12 =:= 'str-rw'; AlCase_12 =:= 'str-rh'; AlCase_12 =:= 'str-rb' -> (xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor (xa_be_a64_peep_gbit(al_nth(2, Ins)) bor xa_be_a64_peep_gbit(al_nth(3, Ins))));
        'adr-str-x' -> (xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor al_wrap((xa_be_a64_peep_gbit(al_nth(2, Ins)) bsl 29)));
        'ldp-off' -> (xa_be_a64_peep_gbit(al_nth(3, Ins)) bor al_wrap(((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor xa_be_a64_peep_gbit(al_nth(2, Ins))) bsl 29)));
        'ldp-post' -> (xa_be_a64_peep_gbit(al_nth(3, Ins)) bor al_wrap(((xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor (xa_be_a64_peep_gbit(al_nth(2, Ins)) bor xa_be_a64_peep_gbit(al_nth(3, Ins)))) bsl 29)));
        AlCase_13 when AlCase_13 =:= 'stp-off'; AlCase_13 =:= 'stp-pre' -> (xa_be_a64_peep_gbit(al_car(al_cdr(Ins))) bor (xa_be_a64_peep_gbit(al_nth(2, Ins)) bor xa_be_a64_peep_gbit(al_nth(3, Ins))));
        AlCase_14 when AlCase_14 =:= 'stp-d-off'; AlCase_14 =:= 'ldp-d-off'; AlCase_14 =:= 'stp-q-off'; AlCase_14 =:= 'ldp-q-off'; AlCase_14 =:= 'v-dup-gpr' -> xa_be_a64_peep_gbit(al_nth(3, Ins));
        bl -> Lbl = al_car(al_cdr(Ins)),
        V = case ((not (CallUseM =:= nil orelse CallUseM =:= [])) andalso maps:is_key(Lbl, CallUseM)) of
            true -> maps:get(Lbl, CallUseM, nil);
            false -> nil
        end,
        Dmask = case (is_list(V) andalso V =/= []) of
            true -> al_wrap((al_cdr(V) bsl 29));
            false -> 140736951484416
        end,
        (xa_be_a64_peep_bl_use(Lbl, BlUse, TrapLive, CallUseM) bor Dmask);
        blr -> ((BlUse bor xa_be_a64_peep_gbit(al_car(al_cdr(Ins)))) bor 140736951484416);
        svc -> 536871231;
        _ -> 536870911
    end.

%% Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination `0..25` is dead.
xa_be_a64_peep_pure_dce_p(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 'mov-rr'; AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= movk; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'add-r-lsl'; AlCase_1 =:= 'add-r-lsr'; AlCase_1 =:= 'add-r-asr'; AlCase_1 =:= 'sub-r-lsl'; AlCase_1 =:= 'sub-r-lsr'; AlCase_1 =:= 'sub-r-asr'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'orn-r'; AlCase_1 =:= 'and-r-lsl'; AlCase_1 =:= 'and-r-lsr'; AlCase_1 =:= 'and-r-asr'; AlCase_1 =:= 'orr-r-lsl'; AlCase_1 =:= 'orr-r-lsr'; AlCase_1 =:= 'orr-r-asr'; AlCase_1 =:= 'eor-r-lsl'; AlCase_1 =:= 'eor-r-lsr'; AlCase_1 =:= 'eor-r-asr'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= mul; AlCase_1 =:= smulh; AlCase_1 =:= umulh; AlCase_1 =:= madd; AlCase_1 =:= msub; AlCase_1 =:= lslv; AlCase_1 =:= lsrv; AlCase_1 =:= asrv; AlCase_1 =:= rorv; AlCase_1 =:= rorv32; AlCase_1 =:= 'ror-i32'; AlCase_1 =:= 'ror-i64'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= rbit; AlCase_1 =:= clz; AlCase_1 =:= rev; AlCase_1 =:= rev32; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= cset; AlCase_1 =:= csel; AlCase_1 =:= csinc; AlCase_1 =:= csinv; AlCase_1 =:= csneg; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fmov-xs'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'v-umov-b'; AlCase_1 =:= 'v-umov-h'; AlCase_1 =:= 'v-umov-s'; AlCase_1 =:= 'v-umov-d'; AlCase_1 =:= 'v-smov-b'; AlCase_1 =:= 'v-smov-h'; AlCase_1 =:= 'v-smov-s' -> D = al_nth(1, Ins),
        ((D >= 0) andalso (D =< 25));
        _ -> nil
    end.

%% Check whether `ins` can be retargeted to a new destination GPR `0..25` by replacing `(nth 1 ins)` (never `x26..x28`).
xa_be_a64_peep_retargetable_p(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 'mov-rr'; AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'adds-i'; AlCase_1 =:= 'subs-i'; AlCase_1 =:= 'adds-i12'; AlCase_1 =:= 'subs-i12'; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'adds-r'; AlCase_1 =:= 'subs-r'; AlCase_1 =:= 'add-r-lsl'; AlCase_1 =:= 'add-r-lsr'; AlCase_1 =:= 'add-r-asr'; AlCase_1 =:= 'sub-r-lsl'; AlCase_1 =:= 'sub-r-lsr'; AlCase_1 =:= 'sub-r-asr'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'orn-r'; AlCase_1 =:= 'and-r-lsl'; AlCase_1 =:= 'and-r-lsr'; AlCase_1 =:= 'and-r-asr'; AlCase_1 =:= 'orr-r-lsl'; AlCase_1 =:= 'orr-r-lsr'; AlCase_1 =:= 'orr-r-asr'; AlCase_1 =:= 'eor-r-lsl'; AlCase_1 =:= 'eor-r-lsr'; AlCase_1 =:= 'eor-r-asr'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= mul; AlCase_1 =:= smulh; AlCase_1 =:= umulh; AlCase_1 =:= sdiv; AlCase_1 =:= udiv; AlCase_1 =:= udiv32; AlCase_1 =:= madd; AlCase_1 =:= msub; AlCase_1 =:= lslv; AlCase_1 =:= lsrv; AlCase_1 =:= asrv; AlCase_1 =:= rorv; AlCase_1 =:= rorv32; AlCase_1 =:= 'ror-i32'; AlCase_1 =:= 'ror-i64'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= rbit; AlCase_1 =:= clz; AlCase_1 =:= rev; AlCase_1 =:= rev32; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= cset; AlCase_1 =:= csel; AlCase_1 =:= csinc; AlCase_1 =:= csinv; AlCase_1 =:= csneg; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fmov-xs'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'v-umov-b'; AlCase_1 =:= 'v-umov-h'; AlCase_1 =:= 'v-umov-s'; AlCase_1 =:= 'v-umov-d'; AlCase_1 =:= 'v-smov-b'; AlCase_1 =:= 'v-smov-h'; AlCase_1 =:= 'v-smov-s'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx' -> D = al_nth(1, Ins),
        ((D >= 0) andalso (D =< 25));
        _ -> nil
    end.

%% Partition `ir` into basic blocks `(bid rev-insns buse bdef succ-lbls exit-live fallthrough-p)`,
%% computing `buse`/`bdef` incrementally in one pass and tracking local `adr-lbl` (catch handlers) without a pre-scan.
%% When `raw-mv-p` is true, `(ret)` always preserves `x0..x7` (`536346879`) even if `(str-x 31 28 224)` ran earlier.
xa_be_a64_peep_split_blks_ex(Xs, Bid, CurRev, CurNonlbl, SeenClr, Buse, Bdef, BlUse, TrapLive, CallUseM, RawMvP, HasLadr, LblM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            Acc1 = case (CurRev =:= nil orelse CurRev =:= []) of
                true -> Acc;
                false -> al_cons([Bid, CurRev, Buse, Bdef, nil, 536870911, nil], Acc)
            end,
            [Acc1, LblM, HasLadr];
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                lbl -> L = al_nth(1, Ins),
                case al_truthy(CurNonlbl) of
                    true ->
                        Nbid = al_wrap((Bid + 1)),
                        xa_be_a64_peep_split_blks_ex(
                            R1,
                            Nbid,
                            [Ins],
                            nil,
                            nil,
                            0,
                            0,
                            BlUse,
                            TrapLive,
                            CallUseM,
                            RawMvP,
                            HasLadr,
                            al_put(LblM, L, Nbid),
                            al_cons([Bid, CurRev, Buse, Bdef, nil, 0, true], Acc)
                        );
                    false ->
                        xa_be_a64_peep_split_blks_ex(
                            R1,
                            Bid,
                            al_cons(Ins, CurRev),
                            nil,
                            SeenClr,
                            Buse,
                            Bdef,
                            BlUse,
                            TrapLive,
                            CallUseM,
                            RawMvP,
                            HasLadr,
                            al_put(LblM, L, Bid),
                            Acc
                        )
                end;
                AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far' -> xa_be_a64_peep_split_blks_ex(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    nil,
                    0,
                    0,
                    BlUse,
                    TrapLive,
                    CallUseM,
                    RawMvP,
                    HasLadr,
                    LblM,
                    al_cons([Bid, al_cons(Ins, CurRev), Buse, Bdef, [al_nth(1, Ins)], 0, nil], Acc)
                );
                AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= cbz; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= cbnz; AlCase_2 =:= 'cbnz-far'; AlCase_2 =:= tbz; AlCase_2 =:= 'tbz-far'; AlCase_2 =:= tbnz; AlCase_2 =:= 'tbnz-far' -> Ud = xa_be_a64_peep_live_ud(Ins, BlUse, TrapLive, CallUseM),
                Buse1 = (Buse bor ((Ud band 536870911) band (536870911 bxor Bdef))),
                Tgt = case ((Op =:= tbz) orelse (Op =:= 'tbz-far') orelse (Op =:= tbnz) orelse (Op =:= 'tbnz-far')) of
                    true -> al_nth(3, Ins);
                    false -> al_nth(2, Ins)
                end,
                xa_be_a64_peep_split_blks_ex(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    nil,
                    0,
                    0,
                    BlUse,
                    TrapLive,
                    CallUseM,
                    RawMvP,
                    HasLadr,
                    LblM,
                    al_cons([Bid, al_cons(Ins, CurRev), Buse1, Bdef, [Tgt], 0, true], Acc)
                );
                ret -> Ex = case (al_truthy(SeenClr) andalso (not al_truthy(RawMvP))) of
                    true -> 536346625;
                    false -> 536346879
                end,
                xa_be_a64_peep_split_blks_ex(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    nil,
                    0,
                    0,
                    BlUse,
                    TrapLive,
                    CallUseM,
                    RawMvP,
                    HasLadr,
                    LblM,
                    al_cons([Bid, al_cons(Ins, CurRev), Buse, Bdef, nil, Ex, nil], Acc)
                );
                brk -> xa_be_a64_peep_split_blks_ex(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    nil,
                    0,
                    0,
                    BlUse,
                    TrapLive,
                    CallUseM,
                    RawMvP,
                    HasLadr,
                    LblM,
                    al_cons([Bid, al_cons(Ins, CurRev), Buse, Bdef, nil, 0, nil], Acc)
                );
                br -> U = xa_be_a64_peep_gbit(al_nth(1, Ins)),
                Buse1_1 = (Buse bor (U band (536870911 bxor Bdef))),
                xa_be_a64_peep_split_blks_ex(
                    R1,
                    al_wrap((Bid + 1)),
                    nil,
                    nil,
                    nil,
                    0,
                    0,
                    BlUse,
                    TrapLive,
                    CallUseM,
                    RawMvP,
                    HasLadr,
                    LblM,
                    al_cons([Bid, al_cons(Ins, CurRev), Buse1_1, Bdef, nil, 536870911, nil], Acc)
                );
                _ -> Ud_1 = xa_be_a64_peep_live_ud(Ins, BlUse, TrapLive, CallUseM),
                U_1 = (Ud_1 band 536870911),
                D = (Ud_1 bsr 29),
                Buse1_2 = (Buse bor (U_1 band (536870911 bxor Bdef))),
                Bdef1 = (Bdef bor D),
                Ladr1 = case HasLadr of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case case (Op =:= 'adr-lbl') of true -> xa_be_a64_peep_local_lbl_p(al_nth(2, Ins)); false -> nil end of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                case ((Op =:= bl) orelse (Op =:= 'u64-lbl') orelse (Op =:= addr)) of
                                    true ->
                                        xa_be_a64_peep_local_lbl_p(al_car(al_cdr(Ins)));
                                    false -> nil
                                end
                        end
                end,
                Sc1 = case ((Op =:= 'str-x') andalso (al_nth(2, Ins) =:= 28) andalso (al_nth(3, Ins) =:= 224)) of
                    true -> (al_nth(1, Ins) =:= 31);
                    false -> case ((Op =:= bl) orelse (Op =:= blr)) of
                        true -> nil;
                        false -> SeenClr
                    end
                end,
                xa_be_a64_peep_split_blks_ex(
                    R1,
                    Bid,
                    al_cons(Ins, CurRev),
                    true,
                    Sc1,
                    Buse1_2,
                    Bdef1,
                    BlUse,
                    TrapLive,
                    CallUseM,
                    RawMvP,
                    Ladr1,
                    LblM,
                    Acc
                )
            end
    end.

%% Legacy single-ABI wrapper for `xa-be-a64-peep-split-blks-ex` (`raw-mv-p = nil`).
xa_be_a64_peep_split_blks(Xs, Bid, CurRev, CurNonlbl, SeenClr, Buse, Bdef, BlUse, TrapLive, CallUseM, HasLadr, LblM, Acc) ->
    xa_be_a64_peep_split_blks_ex(
        Xs,
        Bid,
        CurRev,
        CurNonlbl,
        SeenClr,
        Buse,
        Bdef,
        BlUse,
        TrapLive,
        CallUseM,
        nil,
        HasLadr,
        LblM,
        Acc
    ).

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

