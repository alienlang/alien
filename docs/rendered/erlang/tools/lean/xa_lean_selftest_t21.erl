% [Alien pure view (erlang) | 26 fns, 0 structs | 6 effectful]
-module(alien_mod).
-export([xal_st_prep_t21/3, xal_st_finish_t21/5]).

%% alien-lean only: a measured cycle through a dispatcher becomes a fuel-indexed `mutual` block, from which no
%% contract theorem is extracted (fail closed), so the cycle never yields an unproved claim.
% local
xal_st_t21_extra_bad() ->
    [
        al_vec([
            "t21_dyn_rec_measured",
            ("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))" ++ " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))" ++ " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))" ++ " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
            "cannot extract contract for walk"
        ]),
        al_vec([
            "t21_rf_bad_cond_capture",
            "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ]),
        al_vec([
            "t21_rf_bad_cond_let_capture",
            "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ]),
        al_vec([
            "t21_rf_bad_alias_cond_capture",
            "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ]),
        al_vec([
            "t21_rf_bad_callhead_not",
            "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
            "purity violation in defun f: disallowed or unmodeled op (x ...)"
        ]),
        al_vec([
            "t21_rf_bad_callhead_fn",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
            "purity violation in defun h: disallowed or unmodeled op (x ...)"
        ]),
        al_vec([
            "t21_rf_bad_rp_callhead",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
            "purity violation in defun h: disallowed or unmodeled op (__xa_rf0 ...)"
        ])
    ].

%% Extract one corpus program (sliced to `roots` when non-nil): `(vec ok lean-text-or-error)`.
% local
% -spec xal_st_t21_extract(string(), string(), any(), any()) -> any().
xal_st_t21_extract(Src, Mod, UsePre, Roots) ->
    P = xal_parse_lisp(Src),
    case al_null(al_car(P)) of
        true -> al_vec([nil, al_cdr(P)]);
        false ->
            {values, Ok, C, _Dc, _Lc} = xal_translate_program_roots(al_cdr(P), Mod, UsePre, Roots),
            al_vec([Ok, C])
    end.

%% alien-lean only: a pack site inside a parameter refinement of a function outside `--roots` still joins the
%% closed set (the walk covers parameter predicates), so the sliced extraction keeps the variant and refutes the claim.
% local
xal_st_t21_extra_refuted() ->
    [
        al_vec([
            "t21_neg_dyn_param_pred_pack_roots",
            ("(trait (Get a) (get-val ((x a)) -> i64)) (struct One (v i64)) (struct Two (v i64))" ++ " (impl (Get One) (def get-val ((x One)) -> i64 1)) (impl (Get Two) (def get-val ((x Two)) -> i64 2))" ++ " (def run ((d (dyn Get))) -> (i64 (= result 1)) (get-val d))" ++ " (def sneaky ((x i64 (> (run (pack-dyn Get (make-Two 0))) 0))) -> i64 x)"),
            "run_spec",
            "¬ (run_typed (XaDynGet.__xa_dync_get__two (Two.mk 0)) = 1)",
            ["run"]
        ])
    ].

%% Every fail-closed case is rejected at extraction with its diagnostic: `(cons ok count-or-detail)`.
% local
% -spec xal_st_t21_chk_bad(any(), integer()) -> any().
xal_st_t21_chk_bad(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            C = al_car(Cases),
            R = xal_st_t21_extract(al_at(C, 1), "T21Bad", nil, nil),
            case al_truthy(al_at(R, 0)) of
                true -> al_cons(nil, ("accepted fail-closed case " ++ al_at(C, 0)));
                false -> case (not al_truthy(xal_str_contains_p(al_at(R, 1), al_at(C, 2)))) of
                    true -> al_cons(nil, (al_at(C, 0) ++ ": wrong diagnostic (" ++ al_at(R, 1) ++ ") expected (" ++ al_at(C, 2) ++ ")"));
                    false -> xal_st_t21_chk_bad(al_cdr(Cases), al_wrap((N + 1)))
                end
            end
    end.

%% 1-based line number of a byte offset.
% local
% -spec xal_st_t21_line_of(string(), integer(), integer(), integer()) -> integer().
xal_st_t21_line_of(S, Off, I, N) ->
    case (I >= Off) of
        true -> N;
        false -> case (al_at(S, I) =:= 10) of
            true -> xal_st_t21_line_of(S, Off, al_wrap((I + 1)), al_wrap((N + 1)));
            false -> xal_st_t21_line_of(S, Off, al_wrap((I + 1)), N)
        end
    end.

%% Byte span `(cons start end)` of a contract theorem block: from its `set_option ... in` prefix (when present) to
%% the end of its `#print axioms` line; nil when absent.
% local
% -spec xal_st_t21_block(string(), string()) -> any().
xal_st_t21_block(S, Spec) ->
    I = string_find(S, ("theorem " ++ Spec ++ " "), 0),
    Pfx = "set_option linter.unusedSimpArgs false in\n",
    J = case (I < 0) of
        true -> -1;
        false -> string_find(S, ("#print axioms " ++ Spec ++ "\n"), I)
    end,
    case ((I < 0) orelse (J < 0)) of
        true -> nil;
        false -> case ((I >= al_len(Pfx)) andalso (al_sub(S, al_wrap((I - al_len(Pfx))), I) =:= Pfx)) of
            true -> al_cons(al_wrap((I - al_len(Pfx))), al_wrap((J + al_len(("#print axioms " ++ Spec ++ "\n")))));
            false -> al_cons(I, al_wrap((J + al_len(("#print axioms " ++ Spec ++ "\n")))))
        end
    end.

%% Offset of the last `\nend ` (the namespace close), or -1.
% local
% -spec xal_st_t21_last_end(string(), integer(), integer()) -> integer().
xal_st_t21_last_end(S, From, Last) ->
    K = string_find(S, "\nend ", From),
    case (K < 0) of
        true -> Last;
        false -> xal_st_t21_last_end(S, al_wrap((K + 1)), K)
    end.

%% Companion witness file: the negative's own extraction with its failing theorem removed and the claim's negation
%% on a concrete packed value proved by `decide`, with its axiom audit.
% local
% -spec xal_st_t21_witness(string(), string(), string(), string()) -> any().
xal_st_t21_witness(S, Spec, Wname, Prop) ->
    B = xal_st_t21_block(S, Spec),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false ->
            S2 = (al_sub(S, 0, al_car(B)) ++ al_sub(S, al_cdr(B), al_len(S))),
            K = xal_st_t21_last_end(S2, 0, -1),
            case (K < 0) of
                true -> nil;
                false -> (al_sub(S2, 0, al_wrap((K + 1))) ++ "theorem " ++ Wname ++ " : " ++ Prop ++ " := by decide\n#print axioms " ++ Wname ++ "\n\n" ++ al_sub(S2, al_wrap((K + 1)), al_len(S2)))
            end
    end.

%% Lean error line numbers `<file>:<L>:<C>: error` in a combined output.
% local
% -spec xal_st_t21_err_lines(string(), integer(), any()) -> any().
xal_st_t21_err_lines(Out, From, Acc) ->
    K = string_find(Out, ": error", From),
    case (K < 0) of
        true -> Acc;
        false -> xal_st_t21_err_lines(Out, al_wrap((K + 7)), al_cons(xal_st_t21_err_line(Out, K), Acc))
    end.

%% Parse the `<L>` of the `:<L>:<C>: error` ending at `k` (or -1).
% local
% -spec xal_st_t21_err_line(string(), integer()) -> integer().
xal_st_t21_err_line(Out, K) ->
    C1 = xal_st_t21_back_colon(Out, al_wrap((K - 1))),
    C0 = case (C1 < 0) of
        true -> -1;
        false -> xal_st_t21_back_colon(Out, al_wrap((C1 - 1)))
    end,
    case (C0 < 0) of
        true -> -1;
        false -> xal_st_t21_uint(Out, al_wrap((C0 + 1)), C1, 0)
    end.

%% Nearest `:` at or before `i` (stopping at a newline), or -1.
% local
% -spec xal_st_t21_back_colon(string(), integer()) -> integer().
xal_st_t21_back_colon(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 58) of
            true -> I;
            false -> case (al_at(S, I) =:= 10) of
                true -> -1;
                false -> xal_st_t21_back_colon(S, al_wrap((I - 1)))
            end
        end
    end.

%% Decimal value of `s[i..j)`, or -1 when it is not all digits.
% local
% -spec xal_st_t21_uint(string(), integer(), integer(), integer()) -> integer().
xal_st_t21_uint(S, I, J, Acc) ->
    case (I >= J) of
        true -> case (J > 0) of
            true -> Acc;
            false -> -1
        end;
        false -> case ((al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
            true -> xal_st_t21_uint(
                S,
                al_wrap((I + 1)),
                J,
                al_wrap((al_wrap((Acc * 10)) + al_wrap((al_at(S, I) - 48))))
            );
            false -> -1
        end
    end.

%% True when a refuted run failed, every error lies inside the named theorem block, and at least one error exists.
% local
% -spec xal_st_t21_named_fail_p(string(), string(), integer(), string()) -> boolean().
xal_st_t21_named_fail_p(Text, Spec, Rc, Out) ->
    B = xal_st_t21_block(Text, Spec),
    Ls = xal_st_t21_err_lines(Out, 0, nil),
    case (not (Rc =:= 0)) of
        true ->
            case (not (B =:= nil orelse B =:= [])) of
                true ->
                    case (not (Ls =:= nil orelse Ls =:= [])) of
                        true ->
                            xal_st_t21_all_in_p(
                                Ls,
                                xal_st_t21_line_of(Text, al_car(B), 0, 1),
                                xal_st_t21_line_of(Text, al_cdr(B), 0, 1)
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Every line number lies in `[lo, hi]`.
% local
% -spec xal_st_t21_all_in_p(any(), integer(), integer()) -> boolean().
xal_st_t21_all_in_p(Ls, Lo, Hi) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> true;
        false -> case ((al_car(Ls) >= Lo) andalso (al_car(Ls) =< Hi)) of
            true -> xal_st_t21_all_in_p(al_cdr(Ls), Lo, Hi);
            false -> nil
        end
    end.

%% Only the standard axioms (`propext`, `Classical.choice`, `Quot.sound`) appear in `#print axioms` reports.
% local
% -spec xal_st_t21_std_axioms_p(string(), integer()) -> boolean().
xal_st_t21_std_axioms_p(Out, From) ->
    K = string_find(Out, "depends on axioms: [", From),
    case (K < 0) of
        true -> true;
        false ->
            E = string_find(Out, "]", K),
            case (E > K) of
                true ->
                    case al_truthy(xal_st_t21_ax_list_ok_p(al_sub(Out, al_wrap((K + 20)), E), 0)) of
                        true ->
                            xal_st_t21_std_axioms_p(Out, E);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Each comma-separated axiom (whitespace ignored) is standard.
% local
% -spec xal_st_t21_ax_list_ok_p(string(), integer()) -> boolean().
xal_st_t21_ax_list_ok_p(S, I) ->
    C = string_find(S, ",", I),
    E = case (C < 0) of
        true -> al_len(S);
        false -> C
    end,
    Nm = xal_st_t21_trim(al_sub(S, I, E)),
    case ((Nm =:= "propext") orelse (Nm =:= "Classical.choice") orelse (Nm =:= "Quot.sound")) of
        true ->
            case (C < 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xal_st_t21_ax_list_ok_p(S, al_wrap((C + 1)))
            end;
        false -> nil
    end.

%% Strip spaces, tabs, CR and LF from both ends.
% local
% -spec xal_st_t21_trim(string()) -> string().
xal_st_t21_trim(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> S;
        false -> case al_truthy(xal_st_t21_ws_p(al_at(S, 0))) of
            true -> xal_st_t21_trim(al_sub(S, 1, N));
            false -> case al_truthy(xal_st_t21_ws_p(al_at(S, al_wrap((N - 1))))) of
                true -> xal_st_t21_trim(al_sub(S, 0, al_wrap((N - 1))));
                false -> S
            end
        end
    end.

%% Whitespace byte.
% local
% -spec xal_st_t21_ws_p(integer()) -> boolean().
xal_st_t21_ws_p(C) ->
    ((C =:= 32) orelse (C =:= 9) orelse (C =:= 10) orelse (C =:= 13)).

%% Write extracted positives: `(cons ok (list (vec key path)...))` or `(cons nil detail)`.
% local
% !caps: !fs
% -spec xal_st_t21_prep_pos(any(), any(), any(), integer(), any()) -> any().
xal_st_t21_prep_pos(Cases, TmpDir, UsePre, K, Acc) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            C = al_car(Cases),
            R = xal_st_t21_extract(al_at(C, 1), ("T21Pos" ++ al_str(K)), UsePre, nil),
            case (not al_truthy(al_at(R, 0))) of
                true -> al_cons(nil, (al_at(C, 0) ++ " failed to extract: " ++ al_at(R, 1)));
                false ->
                    F = (TmpDir ++ "/t21_pos_" ++ al_str(K) ++ ".lean"),
                    write_file(F, al_at(R, 1)),
                    xal_st_t21_prep_pos(
                        al_cdr(Cases),
                        TmpDir,
                        UsePre,
                        al_wrap((K + 1)),
                        al_cons(al_vec([("t21_pos_" ++ al_str(K)), F]), Acc)
                    )
            end
    end.

%% Write extracted negatives and their witnesses: entries `(vec key path text spec wkey wpath name)`.
% local
% !caps: !fs
% -spec xal_st_t21_prep_neg(any(), any(), any(), integer(), any()) -> any().
xal_st_t21_prep_neg(Cases, TmpDir, UsePre, K, Acc) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            C = al_car(Cases),
            R = xal_st_t21_extract(
                al_at(C, 1),
                ("T21Neg" ++ al_str(K)),
                UsePre,
                case (al_len(C) > 4) of
                    true -> al_at(C, 4);
                    false -> nil
                end
            ),
            case (not al_truthy(al_at(R, 0))) of
                true -> al_cons(nil, (al_at(C, 0) ++ " failed to extract: " ++ al_at(R, 1)));
                false ->
                    Key = ("t21_neg_" ++ al_str(K)),
                    F = (TmpDir ++ "/" ++ Key ++ ".lean"),
                    Wtext = case al_null(al_at(C, 3)) of
                        true -> nil;
                        false -> xal_st_t21_witness(al_at(R, 1), al_at(C, 2), (al_at(C, 0) ++ "_witness"), al_at(C, 3))
                    end,
                    Wf = (TmpDir ++ "/" ++ Key ++ "_wit.lean"),
                    case ((not al_null(al_at(C, 3))) andalso (Wtext =:= nil orelse Wtext =:= [])) of
                        true -> al_cons(nil, (al_at(C, 0) ++ ": theorem " ++ al_at(C, 2) ++ " not found in the extraction"));
                        false ->
                            write_file(F, al_at(R, 1)),
                            case (Wtext =:= nil orelse Wtext =:= []) of
                                true -> nil;
                                false -> write_file(Wf, Wtext)
                            end,
                            xal_st_t21_prep_neg(
                                al_cdr(Cases),
                                TmpDir,
                                UsePre,
                                al_wrap((K + 1)),
                                al_cons(al_vec([
                                    Key,
                                    F,
                                    al_at(R, 1),
                                    al_at(C, 2),
                                    case (Wtext =:= nil orelse Wtext =:= []) of
                                        true -> nil;
                                        false -> (Key ++ "_wit")
                                    end,
                                    Wf,
                                    al_at(C, 0)
                                ]), Acc)
                            )
                    end
            end
    end.

%% Lean jobs `(list key path)` of positives, negatives and witnesses.
% local
xal_st_t21_jobs(Pos, Neg, Acc) ->
    case (not (Pos =:= nil orelse Pos =:= [])) of
        true -> xal_st_t21_jobs(al_cdr(Pos), Neg, al_cons([al_at(al_car(Pos), 0), al_at(al_car(Pos), 1)], Acc));
        false -> case (not (Neg =:= nil orelse Neg =:= [])) of
            true -> N = al_car(Neg),
            xal_st_t21_jobs(
                nil,
                al_cdr(Neg),
                begin
                    A1 = al_cons([al_at(N, 0), al_at(N, 1)], Acc),
                    case al_null(al_at(N, 4)) of
                        true -> A1;
                        false -> al_cons([al_at(N, 4), al_at(N, 5)], A1)
                    end
                end
            );
            false -> lists:reverse(Acc)
        end
    end.

%% Prepare the Wave-T21 suite: fail-closed extraction checks, then the live Lean jobs.
% !caps: !fs
xal_st_prep_t21(LeanBin, TmpDir, UsePre) ->
    Br = xal_st_t21_chk_bad(xat21_app(xat21_st_bad(), xal_st_t21_extra_bad()), 0),
    case al_null(al_car(Br)) of
        true -> al_vec([done, nil, ("T21 fail-closed extraction failed: " ++ al_cdr(Br))]);
        false -> case (LeanBin =:= nil orelse LeanBin =:= []) of
            true -> al_vec([skip]);
            false -> Pr = xal_st_t21_prep_pos(xat21_st_good(), TmpDir, UsePre, 0, nil),
            Nr = xal_st_t21_prep_neg(
                xat21_app(xat21_st_refuted(), xal_st_t21_extra_refuted()),
                TmpDir,
                UsePre,
                0,
                nil
            ),
            case al_null(al_car(Pr)) of
                true -> al_vec([done, nil, ("T21 positive: " ++ al_cdr(Pr))]);
                false -> case al_null(al_car(Nr)) of
                    true -> al_vec([done, nil, ("T21 negative: " ++ al_cdr(Nr))]);
                    false -> al_vec([
                        run,
                        xal_st_t21_jobs(al_cdr(Pr), al_cdr(Nr), nil),
                        al_vec([al_cdr(Pr), al_cdr(Nr), al_cdr(Br)])
                    ])
                end
            end
        end
    end.

%% A clean run: exit 0, no sorry / sorryAx, no warnings, standard axioms only.
% local
% -spec xal_st_t21_clean_p(any()) -> boolean().
xal_st_t21_clean_p(E) ->
    case (al_nth(0, E) =:= 0) of
        true ->
            case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, E), al_nth(2, E))) of
                true ->
                    case al_truthy(xal_st_no_warn_p(al_nth(1, E), al_nth(2, E))) of
                        true ->
                            xal_st_t21_std_axioms_p((al_nth(1, E) ++ "\n" ++ al_nth(2, E)), 0);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check positives: the first failing key, or nil.
% local
% !caps: !exec
xal_st_t21_fin_pos(Pos, LeanBin, TmpDir, ResMap, UsePre) ->
    case (Pos =:= nil orelse Pos =:= []) of
        true -> nil;
        false -> case al_truthy(xal_st_t21_clean_p(xal_st_get_lean_res(LeanBin, TmpDir, ResMap, al_at(al_car(Pos), 0), al_at(al_car(Pos), 1), UsePre))) of
            true -> xal_st_t21_fin_pos(al_cdr(Pos), LeanBin, TmpDir, ResMap, UsePre);
            false -> al_at(al_car(Pos), 0)
        end
    end.

%% Check negatives and witnesses: `(vec first-failure refuted witnesses)`.
% local
% !caps: !exec
% -spec xal_st_t21_fin_neg(any(), any(), any(), any(), any(), integer(), integer()) -> any().
xal_st_t21_fin_neg(Neg, LeanBin, TmpDir, ResMap, UsePre, Nr, Nw) ->
    case (Neg =:= nil orelse Neg =:= []) of
        true -> al_vec([nil, Nr, Nw]);
        false ->
            N = al_car(Neg),
            E = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, al_at(N, 0), al_at(N, 1), UsePre),
            Ok = xal_st_t21_named_fail_p(
                al_at(N, 2),
                al_at(N, 3),
                al_nth(0, E),
                (al_nth(1, E) ++ "\n" ++ al_nth(2, E))
            ),
            W = case al_null(al_at(N, 4)) of
                true -> nil;
                false -> xal_st_get_lean_res(LeanBin, TmpDir, ResMap, al_at(N, 4), al_at(N, 5), UsePre)
            end,
            Wok = case (W =:= nil orelse W =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xal_st_t21_clean_p(W)
            end,
            case (not al_truthy(Ok)) of
                true -> al_vec([
                    (al_at(N, 6) ++ " was not refuted at " ++ al_at(N, 3) ++ " (rc " ++ al_str(al_nth(0, E)) ++ ")"),
                    Nr,
                    Nw
                ]);
                false -> case (not al_truthy(Wok)) of
                    true -> al_vec([(al_at(N, 6) ++ " witness failed: " ++ al_nth(2, W) ++ al_nth(1, W)), Nr, Nw]);
                    false -> xal_st_t21_fin_neg(
                        al_cdr(Neg),
                        LeanBin,
                        TmpDir,
                        ResMap,
                        UsePre,
                        al_wrap((Nr + 1)),
                        case (W =:= nil orelse W =:= []) of
                            true -> Nw;
                            false -> al_wrap((Nw + 1))
                        end
                    )
                end
            end
    end.

%% Report the Wave-T21 live Lean 4 suite.
% !caps: (!io !exec)
xal_st_finish_t21(LeanBin, TmpDir, Prep, ResMap, UsePre) ->
    Tag = al_at(Prep, 0),
    case (Tag =:= skip) of
        true -> xal_st_skip("t21d-dyn-refines-lean4");
        false -> case (Tag =:= done) of
            true -> xal_st_report("t21d-dyn-refines-lean4", al_at(Prep, 1), al_at(Prep, 2));
            false -> St = al_at(Prep, 2),
            Pf = xal_st_t21_fin_pos(al_at(St, 0), LeanBin, TmpDir, ResMap, UsePre),
            Nf = xal_st_t21_fin_neg(al_at(St, 1), LeanBin, TmpDir, ResMap, UsePre, 0, 0),
            Pass = ((Pf =:= nil orelse Pf =:= []) andalso al_null(al_at(Nf, 0))),
            xal_st_report(
                "t21d-dyn-refines-lean4",
                Pass,
                case al_truthy(Pass) of
                    true -> ("exit=0 sorry=0 sorryAx=0 warnings=0 std_axioms=t positive_files=" ++ al_str(xal_proper_list_len(al_at(St, 0))) ++ " kernel_refuted=" ++ al_str(al_at(Nf, 1)) ++ "/" ++ al_str(xal_proper_list_len(al_at(St, 1))) ++ " decide_witnesses=" ++ al_str(al_at(Nf, 2)) ++ " extract_rejected=" ++ al_str(al_at(St, 2)));
                    false -> case (Pf =:= nil orelse Pf =:= []) of
                        true -> al_at(Nf, 0);
                        false -> ("positive failed: " ++ Pf)
                    end
                end
            )
        end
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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

