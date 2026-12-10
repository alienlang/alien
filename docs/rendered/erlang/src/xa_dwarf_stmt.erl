% [Alien pure view (erlang) | 57 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xa_dws_src/2, xa_dws_src_file/1, xa_dws_src_line/1, xa_dws_plen/2, xa_dws_key/1, xa_dws_sig/3, xa_dws_same_p/2, xa_dws_same_loop/2, xa_dws_same_level/4, xa_dws_line_at/4, xa_dws_sym_name/1, xa_dws_def_name/1, xa_dws_child_ctx/2, xa_dws_quote_p/2, xa_dws_visit/10, xa_dws_step/8, xa_dws_bare_dot_p/3, xa_dws_walk_top/8, xa_dws_source_recs/2, xa_dws_add_recs/2, xa_dws_tables/3, xa_dws_ctx/1, xa_dws_def_info/2, xa_dws_def_with_info/3, xa_dws_def_keep/2, xa_dws_pad13/4, xa_dws_pick/5, xa_dws_l_src/2, xa_dws_l_eval_call/6, xa_dws_l_eval_cond/8, xa_dws_l_restore/2, xa_dws_l_stamp/2, xa_dws_l_stamp_term/2, xa_dws_x64_reset/1, xa_dws_x64_ckpt_at/3, xa_dws_x64_ckpt_end/3, xa_dws_x64_assign/4, xa_dws_x64_bucket/2, xa_dws_x64_map/1, xa_dws_take_eq/3, xa_dws_x64_label/3, xa_dws_x64_label_loop/6, xa_dws_dbg_label_p/1, xa_dws_ir_marked_p/1, xa_dws_split/4, xa_dws_merge/3, xa_dws_peep/2, xa_dws_a64_ckpt_end/4, xa_dws_a64_save_map/2, xa_dws_a64_non_ins_p/1, xa_dws_a64_label/3, xa_dws_a64_label_loop/6, xa_dws_parse_label/1, xa_dws_last_us/2, xa_dws_label_map/5, xa_dws_label_rows/3, xa_dws_rows_of/3]).

%% Pack a file index and a 1-based line into a source position.
xa_dws_src(File, Line) ->
    al_wrap((al_wrap((File * 16777216)) + Line)).

%% File index of a source position.
xa_dws_src_file(Src) ->
    (Src bsr 24).

%% Line of a source position.
xa_dws_src_line(Src) ->
    (Src band 16777215).

%% Number of elements of the proper part of a list.
xa_dws_plen(Xs, N) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xa_dws_plen(al_cdr(Xs), al_wrap((N + 1)));
        false -> N
    end.

%% Bucket key of a list form: `(head-name length signature)`, head-name "" for a non-symbol head, the signature
%% summarizing its first four arguments (symbols by name, numbers, a marker for anything else), so the structurally
%% equal forms the lookup needs share a key while unrelated forms of one shape (a deep `(fx+ (fx+ ...) v)` chain)
%% mostly do not.
xa_dws_key(Form) ->
    [
        case is_atom(al_car(Form)) of
            true -> al_str(al_car(Form));
            false -> ""
        end,
        xa_dws_plen(Form, 0),
        xa_dws_sig(al_cdr(Form), 4, nil)
    ].

%% Signature string of up to `k` elements of `xs`.
xa_dws_sig(Xs, K, Acc) ->
    case ((K =< 0) orelse (not (is_list(Xs) andalso Xs =/= []))) of
        true -> xa_dw_join(lists:reverse(Acc));
        false ->
            X = al_car(Xs),
            xa_dws_sig(
                al_cdr(Xs),
                al_wrap((K - 1)),
                al_cons(case is_atom(X) of
                    true -> (al_str(X) ++ " ");
                    false -> case is_number(X) of
                        true -> (al_str(X) ++ " ");
                        false -> case (is_list(X) andalso X =/= []) of
                            true -> "( ";
                            false -> case (X =:= nil orelse X =:= []) of
                                true -> "n ";
                                false -> "? "
                            end
                        end
                    end
                end, Acc)
            )
    end.

%% True when forms `a` and `b` are structurally equal, compared level by level (the atoms of a list before its
%% sublists, so unrelated deep chains differ at once) with an explicit worklist and at most 4096 compared nodes
%% (nil beyond that: such a form keeps the enclosing position). Never recurses on the depth of the forms.
xa_dws_same_p(A, B) ->
    xa_dws_same_loop([al_cons(A, B)], 4096).

%% Compare the pairs of the worklist `wl` within `budget` nodes.
xa_dws_same_loop(Wl, Budget) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case (Budget =< 0) of
            true -> nil;
            false -> X = al_car(al_car(Wl)),
            Y = al_cdr(al_car(Wl)),
            case (X =:= Y) of
                true -> xa_dws_same_loop(al_cdr(Wl), al_wrap((Budget - 1)));
                false -> case ((is_list(X) andalso X =/= []) andalso (is_list(Y) andalso Y =/= [])) of
                    true -> R = xa_dws_same_level(X, Y, al_cdr(Wl), al_wrap((Budget - 1))),
                    case (R =:= nil orelse R =:= []) of
                        true -> nil;
                        false -> xa_dws_same_loop(al_car(R), al_cdr(R))
                    end;
                    false -> case ((is_list(X) andalso X =/= []) orelse
                        (is_list(Y) andalso Y =/= []) orelse
                        (is_tuple(X) andalso element(1, X) =:= al_vec) orelse
                        (is_tuple(Y) andalso element(1, Y) =:= al_vec)) of
                        true -> nil;
                        false -> case (X =:= Y) of
                            true -> xa_dws_same_loop(al_cdr(Wl), al_wrap((Budget - 1)));
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Match the elements of lists `x` and `y` one level deep: atoms now, sublist pairs queued onto `wl`. Returns
%% `(worklist . budget)`, or nil on a mismatch (different lengths, an atom against a list, unequal atoms).
xa_dws_same_level(X, Y, Wl, Budget) ->
    case (Budget < 0) of
        true -> nil;
        false -> case ((is_list(X) andalso X =/= []) andalso (is_list(Y) andalso Y =/= [])) of
            true -> A = al_car(X),
            B = al_car(Y),
            case ((is_list(A) andalso A =/= []) andalso (is_list(B) andalso B =/= [])) of
                true -> xa_dws_same_level(al_cdr(X), al_cdr(Y), al_cons(al_cons(A, B), Wl), al_wrap((Budget - 1)));
                false -> case ((is_list(A) andalso A =/= []) orelse
                    (is_list(B) andalso B =/= []) orelse
                    (is_tuple(A) andalso element(1, A) =:= al_vec) orelse
                    (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                    true -> case ((is_tuple(A) andalso element(1, A) =:= al_vec) andalso
                        (is_tuple(B) andalso element(1, B) =:= al_vec) andalso
                        (A =:= B)) of
                        true -> xa_dws_same_level(al_cdr(X), al_cdr(Y), Wl, al_wrap((Budget - 1)));
                        false -> nil
                    end;
                    false -> case ((A =:= B) orelse (A =:= B)) of
                        true -> xa_dws_same_level(al_cdr(X), al_cdr(Y), Wl, al_wrap((Budget - 1)));
                        false -> nil
                    end
                end
            end;
            false -> case ((is_list(X) andalso X =/= []) orelse (is_list(Y) andalso Y =/= [])) of
                true -> nil;
                false -> case ((X =:= Y) orelse (X =:= Y)) of
                    true -> al_cons(Wl, Budget);
                    false -> nil
                end
            end
        end
    end.

%% Line of offset `to` given that offset `from` is on line `line` (counts the newlines in between).
xa_dws_line_at(S, From, To, Line) ->
    Nl = string_find(S, "\n", From),
    case ((Nl < 0) orelse (Nl >= To)) of
        true -> Line;
        false -> xa_dws_line_at(S, al_wrap((Nl + 1)), To, al_wrap((Line + 1)))
    end.

%% Lowercased name of a symbol, or nil.
xa_dws_sym_name(X) ->
    case is_atom(X) of
        true -> string:lowercase(al_str(X));
        false -> nil
    end.

%% The defined name of a `def`-like form: its plain symbol, or the first symbol of a generic header list.
xa_dws_def_name(Form) ->
    H = case al_pairp(al_cdr(Form)) of
        true -> al_car(al_cdr(Form));
        false -> nil
    end,
    case is_atom(H) of
        true -> xa_dws_sym_name(H);
        false -> case (is_list(H) andalso H =/= []) of
            true -> xa_dws_sym_name(al_car(H));
            false -> nil
        end
    end.

%% Context for the elements of list form `form` met in context `ctx`: inside a function (a name string) everything
%% stays in it; at top level, or in a module or impl body (`#(mod pfx)` / `#(impl tr ty)`), a definition opens its
%% function, `module` and `impl` forms open their bodies, and anything else records nothing.
xa_dws_child_ctx(Form, Ctx) ->
    Hd = xa_dws_sym_name(al_car(Form)),
    case is_list(Ctx) of
        true -> Ctx;
        false -> case (Hd =:= nil orelse Hd =:= []) of
            true -> nil;
            false -> case al_truthy(xa_dw_def_head_p(Hd)) of
                true -> Nm = xa_dws_def_name(Form),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> nil;
                    false -> case (Ctx =:= nil orelse Ctx =:= []) of
                        true -> Nm;
                        false -> case (al_at(Ctx, 0) =:= mod) of
                            true -> (al_at(Ctx, 1) ++ Nm);
                            false -> xa_tr_impl_name(al_at(Ctx, 1), al_at(Ctx, 2), Nm)
                        end
                    end
                end;
                false -> case ((Hd =:= "module") andalso (Ctx =:= nil orelse Ctx =:= [])) of
                    true -> M = xa_dws_def_name(Form),
                    case (M =:= nil orelse M =:= []) of
                        true -> nil;
                        false -> al_vec([mod, (M ++ "/")])
                    end;
                    false -> case ((Hd =:= "impl") andalso
                        al_pairp(al_cdr(Form)) andalso
                        al_pairp(al_car(al_cdr(Form))) andalso
                        al_pairp(al_cdr(al_car(al_cdr(Form))))) of
                        true -> Tr = xa_dws_sym_name(al_car(al_car(al_cdr(Form)))),
                        Ty = xa_dws_sym_name(al_car(al_cdr(al_car(al_cdr(Form))))),
                        case (al_truthy(Tr) andalso al_truthy(Ty)) of
                            true -> al_vec([impl, Tr, Ty]);
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% True when `form` is the reader's expansion of the quote prefix at `q` (`'x`, backquote, `,x`, `,@x`).
xa_dws_quote_p(Form, C) ->
    Hd = xa_dws_sym_name(al_car(Form)),
    (al_pairp(al_cdr(Form)) andalso
        al_null(al_cdr(al_cdr(Form))) andalso
        (((C =:= 39) andalso (Hd =:= "quote")) orelse
            ((C =:= 96) andalso (Hd =:= "quasiquote")) orelse
            ((C =:= 44) andalso ((Hd =:= "unquote") orelse (Hd =:= "unquote-splicing"))))).

%% Visit datum `form` of context `ctx` whose text starts at or after `p` (`stk` the open frames, `lp`/`ln` the last
%% offset whose line is known, `acc` the reversed records `(owner form src)`, a def's own record having form nil).
%% Returns `#(end lp ln acc)` once the frames close, or nil when the text and the forms disagree.
xa_dws_visit(Form, Ctx, S, N, Fi, P, Stk, Lp, Ln, Acc) ->
    Q = xa_dw_skip_ws(S, P, N),
    case (Q >= N) of
        true -> nil;
        false ->
            C = al_at(S, Q),
            case (not (is_list(Form) andalso Form =/= [])) of
                true -> xa_dws_step(S, N, Fi, xa_dw_skip_datum(S, Q, N, 0), Stk, Lp, Ln, Acc);
                false -> case (C =:= 40) of
                    true -> Ln2 = xa_dws_line_at(S, Lp, Q, Ln),
                    Src = xa_dws_src(Fi, Ln2),
                    Cctx = xa_dws_child_ctx(Form, Ctx),
                    Acc1 = case is_list(Ctx) of
                        true -> al_cons([Ctx, Form, Src], Acc);
                        false -> Acc
                    end,
                    Acc2 = case (is_list(Cctx) andalso (not is_list(Ctx))) of
                        true -> al_cons([Cctx, nil, Src], Acc1);
                        false -> Acc1
                    end,
                    xa_dws_step(S, N, Fi, al_wrap((Q + 1)), al_cons(al_vec([0, Form, Cctx]), Stk), Q, Ln2, Acc2);
                    false -> case al_truthy(xa_dws_quote_p(Form, C)) of
                        true -> Ln2_1 = xa_dws_line_at(S, Lp, Q, Ln),
                        Acc1_1 = case is_list(Ctx) of
                            true -> al_cons([Ctx, Form, xa_dws_src(Fi, Ln2_1)], Acc);
                            false -> Acc
                        end,
                        W = case ((C =:= 44) andalso (al_wrap((Q + 1)) < N) andalso (al_at(S, al_wrap((Q + 1))) =:= 64)) of
                            true -> 2;
                            false -> 1
                        end,
                        xa_dws_visit(
                            al_car(al_cdr(Form)),
                            Ctx,
                            S,
                            N,
                            Fi,
                            al_wrap((Q + W)),
                            al_cons(al_vec([1, nil, Ctx]), Stk),
                            Q,
                            Ln2_1,
                            Acc1_1
                        );
                        false -> nil
                    end
                end
            end
    end.

%% Continue the walk after a datum ends at `p`: the next element of the innermost open list, its closing
%% parenthesis, the dotted tail before it, or the end of a quote wrapper. A bare `.` is checked first: the reader
%% folds `(a . nil)` into `(a)`, `(a . (b c))` into `(a b c)` and `(a . ,x)` into `(a unquote x)`, so the datum after
%% the dot is the whole remaining list (or atom), whatever shape it now has.
xa_dws_step(S, N, Fi, P, Stk, Lp, Ln, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_vec([P, Lp, Ln, Acc]);
        false ->
            Fr = al_car(Stk),
            case (al_at(Fr, 0) =:= 1) of
                true -> xa_dws_step(S, N, Fi, P, al_cdr(Stk), Lp, Ln, Acc);
                false ->
                    Rest = al_at(Fr, 1),
                    Q = xa_dw_skip_ws(S, P, N),
                    case (Q >= N) of
                        true -> nil;
                        false -> case al_truthy(xa_dws_bare_dot_p(S, Q, N)) of
                            true -> xa_dws_visit(
                                Rest,
                                al_at(Fr, 2),
                                S,
                                N,
                                Fi,
                                al_wrap((Q + 1)),
                                al_cons(al_vec([0, nil, al_at(Fr, 2)]), al_cdr(Stk)),
                                Lp,
                                Ln,
                                Acc
                            );
                            false -> case (is_list(Rest) andalso Rest =/= []) of
                                true -> xa_dws_visit(
                                    al_car(Rest),
                                    al_at(Fr, 2),
                                    S,
                                    N,
                                    Fi,
                                    P,
                                    al_cons(al_vec([0, al_cdr(Rest), al_at(Fr, 2)]), al_cdr(Stk)),
                                    Lp,
                                    Ln,
                                    Acc
                                );
                                false -> case (Rest =:= nil orelse Rest =:= []) of
                                    true -> case (al_at(S, Q) =:= 41) of
                                        true -> xa_dws_step(S, N, Fi, al_wrap((Q + 1)), al_cdr(Stk), Lp, Ln, Acc);
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end
                        end
                    end
            end
    end.

%% True when the token at `q` is a bare `.` (the dotted-pair marker): a dot followed by a delimiter or the end.
xa_dws_bare_dot_p(S, Q, N) ->
    case (al_at(S, Q) =:= 46) of
        true ->
            case (al_wrap((Q + 1)) >= N) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    begin
                        C = al_at(S, al_wrap((Q + 1))),
                        ((C =< 32) orelse
                            (C =:= 40) orelse
                            (C =:= 41) orelse
                            (C =:= 34) orelse
                            (C =:= 59) orelse
                            (C =:= 39) orelse
                            (C =:= 96) orelse
                            (C =:= 44))
                    end
            end;
        false -> nil
    end.

%% Walk the top-level forms of one source text from offset `p`; the reversed records. A top-level form the walk
%% cannot follow keeps no records of its own and the text is skipped one datum ahead, so the other forms keep theirs.
xa_dws_walk_top(Forms, S, N, Fi, P, Lp, Ln, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            R = xa_dws_visit(al_car(Forms), nil, S, N, Fi, P, nil, Lp, Ln, Acc),
            case (R =:= nil orelse R =:= []) of
                true ->
                    Q = xa_dw_skip_ws(S, P, N),
                    case (Q >= N) of
                        true -> Acc;
                        false -> xa_dws_walk_top(al_cdr(Forms), S, N, Fi, xa_dw_skip_datum(S, Q, N, 0), Lp, Ln, Acc)
                    end;
                false -> xa_dws_walk_top(al_cdr(Forms), S, N, Fi, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3))
            end
    end.

%% Position records of source text `s` (file index `fi`): reversed `(owner form src)`, nil when unreadable.
xa_dws_source_recs(S, Fi) ->
    N = al_len(S),
    Start = case ((N >= 2) andalso al_truthy(string_eq_at(S, 0, "#!"))) of
        true -> xa_std_tok_comment(S, 2, N);
        false -> 0
    end,
    Pr = xa_std_parse_lisp_try(S),
    case (not (al_at(Pr, 0) =:= ok)) of
        true -> nil;
        false -> xa_dws_walk_top(al_at(Pr, 1), S, N, Fi, Start, 0, 1, nil)
    end.

%% Add the records `recs` (latest first) to the tables `tb`: a def record sets the function's def position (the
%% earliest record wins, i.e. the later definition, as the compiler keeps it), a form record joins its bucket.
xa_dws_add_recs(Recs, Tb) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> Tb;
        false ->
            R = al_car(Recs),
            Owner = al_car(R),
            Form = al_car(al_cdr(R)),
            Src = al_nth(2, R),
            Cur = maps:get(Owner, Tb, nil),
            Dsrc = case (Cur =:= nil orelse Cur =:= []) of
                true -> nil;
                false -> al_at(Cur, 0)
            end,
            Km = case (Cur =:= nil orelse Cur =:= []) of
                true -> #{};
                false -> al_at(Cur, 1)
            end,
            xa_dws_add_recs(
                al_cdr(Recs),
                al_put(Tb, Owner, case (Form =:= nil orelse Form =:= []) of
                    true ->
                        al_vec([
                            case (Dsrc =:= nil orelse Dsrc =:= []) of
                                true -> Src;
                                false -> Dsrc
                            end,
                            Km
                        ]);
                    false ->
                        K = xa_dws_key(Form),
                        al_vec([Dsrc, al_put(Km, K, al_cons(al_cons(Form, Src), maps:get(K, Km, nil)))])
                end)
            )
    end.

%% Read every program source of `paths` (file indices from 1) into the function -> `#(def-src keymap)` tables.
% !caps: (!fs-ro !try)
xa_dws_tables(Paths, Fi, Tb) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> Tb;
        false ->
            R = al_try(fun() -> read_file(al_car(Paths)) end),
            Txt = case ((al_at(R, 0) =:= ok) andalso is_list(al_at(R, 1))) of
                true -> al_at(R, 1);
                false -> nil
            end,
            xa_dws_tables(
                al_cdr(Paths),
                al_wrap((Fi + 1)),
                case (Txt =:= nil orelse Txt =:= []) of
                    true -> Tb;
                    false -> xa_dws_add_recs(xa_dws_source_recs(Txt, Fi), Tb)
                end
            )
    end.

%% The `-g` debug context stored on the compiler module: `#(xa-dwarf tables checkpoints)` for program sources `paths`.
% !caps: (!fs-ro !try)
xa_dws_ctx(Paths) ->
    al_vec(['xa-dwarf', xa_dws_tables(Paths, 1, #{}), nil]).

%% Debug info of definition `fname` under `-g`: its own table, else that of its source owner (lambda owner or generic
%% function of a trait specialization); nil without `-g` or when the function has no table.
xa_dws_def_info(Fname, Cmod) ->
    D = xa_cmod_xcmdbg(Cmod),
    case (not (is_tuple(D) andalso element(1, D) =:= al_vec)) of
        true -> nil;
        false ->
            Hit = maps:get(Fname, al_at(D, 1), nil),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> maps:get(xa_dw_line_key(Fname), al_at(D, 1), nil);
                false -> Hit
            end
    end.

%% Definition record `def` with field 13 set to the `-g` debug info of `fname` (unchanged when there is none).
xa_dws_def_with_info(Def, Fname, Cmod) ->
    Info = xa_dws_def_info(Fname, Cmod),
    case ((Info =:= nil orelse Info =:= []) orelse al_null(al_at(Info, 0))) of
        true -> Def;
        false -> (Def ++ [Info])
    end.

%% Rebuilt definition record `nd` with the debug field 13 of the original record `d` carried over (fields up to 12
%% padded with nil), for the passes that keep only the first fields.
xa_dws_def_keep(D, Nd) ->
    case (xa_list_len(D) > 13) of
        true -> xa_dws_pad13(Nd, 0, al_nth(13, D), nil);
        false -> Nd
    end.

%% The first 13 fields of `xs` (nil-padded) followed by `info`.
xa_dws_pad13(Xs, I, Info, Acc) ->
    case (I >= 13) of
        true -> lists:reverse(al_cons(Info, Acc));
        false ->
            xa_dws_pad13(
                case (is_list(Xs) andalso Xs =/= []) of
                    true -> al_cdr(Xs);
                    false -> nil
                end,
                al_wrap((I + 1)),
                Info,
                al_cons(case (is_list(Xs) andalso Xs =/= []) of
                    true -> al_car(Xs);
                    false -> nil
                end, Acc)
            )
    end.

%% Best candidate position of `form` among `cs`: the nearest at or after the current position `cur`, else the
%% nearest before it; nil when no candidate is structurally equal.
xa_dws_pick(Cs, Form, Cur, After, Before) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true ->
            case (After =:= nil orelse After =:= []) of
                true -> Before;
                false -> After
            end;
        false ->
            C = al_car(Cs),
            case (not al_truthy(xa_dws_same_p(al_car(C), Form))) of
                true -> xa_dws_pick(al_cdr(Cs), Form, Cur, After, Before);
                false ->
                    S = al_cdr(C),
                    case (S >= Cur) of
                        true ->
                            xa_dws_pick(
                                al_cdr(Cs),
                                Form,
                                Cur,
                                case ((After =:= nil orelse After =:= []) orelse (S < After)) of
                                    true -> S;
                                    false -> After
                                end,
                                Before
                            );
                        false ->
                            xa_dws_pick(
                                al_cdr(Cs),
                                Form,
                                Cur,
                                After,
                                case ((Before =:= nil orelse Before =:= []) orelse (S > Before)) of
                                    true -> S;
                                    false -> Before
                                end
                            )
                    end
            end
    end.

%% Source position of list form `form` for the debug slot `d`, or nil when it has no different known line.
xa_dws_l_src(Form, D) ->
    Cs = maps:get(xa_dws_key(Form), al_at(D, 1), nil),
    S = case (Cs =:= nil orelse Cs =:= []) of
        true -> nil;
        false -> xa_dws_pick(Cs, Form, al_at(D, 0), nil, nil)
    end,
    case ((S =:= nil orelse S =:= []) orelse (S =:= al_at(D, 0))) of
        true -> nil;
        false -> S
    end.

%% `-g` twin of the list arm of `xa-air-l-eval`: lower `expr` at its own line when it has one.
xa_dws_l_eval_call(Expr, Env, InTail, WantMv, Kstk, St) ->
    D = xa_air_l_st_dbg(St),
    S = xa_dws_l_src(Expr, D),
    case (S =:= nil orelse S =:= []) of
        true -> xa_air_l_eval_call(Expr, Env, InTail, WantMv, Kstk, St);
        false ->
            xa_air_l_eval_call(
                Expr,
                Env,
                InTail,
                WantMv,
                al_cons(['dbg-src', al_at(D, 0)], Kstk),
                xa_air_l_st_set_dbg(St, al_vec([S, al_at(D, 1)]))
            )
    end.

%% `-g` twin of `xa-air-l-eval-cond`: lower a branch condition at its own line when it has one.
xa_dws_l_eval_cond(Test, Env, TrueBlk, FalseBlk, AllowT, AllowF, Kstk, St) ->
    D = xa_air_l_st_dbg(St),
    S = case (is_list(Test) andalso Test =/= []) of
        true -> xa_dws_l_src(Test, D);
        false -> nil
    end,
    case (S =:= nil orelse S =:= []) of
        true -> xa_air_l_eval_cond_at(Test, Env, TrueBlk, FalseBlk, AllowT, AllowF, Kstk, St);
        false ->
            xa_air_l_eval_cond_at(
                Test,
                Env,
                TrueBlk,
                FalseBlk,
                AllowT,
                AllowF,
                al_cons(['dbg-src', al_at(D, 0)], Kstk),
                xa_air_l_st_set_dbg(St, al_vec([S, al_at(D, 1)]))
            )
    end.

%% Restore the current source position `src` saved by a `dbg-src` frame.
xa_dws_l_restore(St, Src) ->
    D = xa_air_l_st_dbg(St),
    case (D =:= nil orelse D =:= []) of
        true -> St;
        false -> xa_air_l_st_set_dbg(St, al_vec([Src, al_at(D, 1)]))
    end.

%% Instruction `ins` stamped with the current position of debug slot `d` when it has no `src` yet.
xa_dws_l_stamp(Ins, D) ->
    IsInst = case (is_tuple(Ins) andalso element(1, Ins) =:= al_vec) of
        true -> (al_at(Ins, 0) =:= 'air-inst');
        false -> ((is_list(Ins) andalso Ins =/= []) andalso (al_car(Ins) =:= 'air-inst'))
    end,
    case ((not al_truthy(IsInst)) orelse al_null(al_at(D, 0)) orelse (not al_null(xa_air_inst_src(Ins)))) of
        true -> Ins;
        false ->
            xa_air_mk_inst(
                xa_air_inst_dsts(Ins),
                xa_air_inst_op(Ins),
                xa_air_inst_args(Ins),
                xa_air_inst_facts(Ins),
                al_at(D, 0),
                xa_air_inst_attrs(Ins)
            )
    end.

%% Terminator `term` stamped with the current position of debug slot `d` when it has no `src` yet.
xa_dws_l_stamp_term(Term, D) ->
    IsTerm = case (is_tuple(Term) andalso element(1, Term) =:= al_vec) of
        true -> (al_at(Term, 0) =:= 'air-term');
        false -> ((is_list(Term) andalso Term =/= []) andalso (al_car(Term) =:= 'air-term'))
    end,
    case ((not al_truthy(IsTerm)) orelse
        al_null(al_at(D, 0)) orelse
        (not al_null(xa_air_term_src(Term)))) of
        true -> Term;
        false -> xa_air_mk_term(xa_air_term_op(Term), xa_air_term_args(Term), al_at(D, 0), xa_air_term_attrs(Term))
    end.

%% Compiler module `cmod` with an empty checkpoint list (unchanged when `-g` is off or the list is empty).
xa_dws_x64_reset(Cmod) ->
    D = xa_cmod_xcmdbg(Cmod),
    case ((not (is_tuple(D) andalso element(1, D) =:= al_vec)) orelse al_null(al_at(D, 2))) of
        true -> Cmod;
        false -> xa_cmod_upd(Cmod, ':dbg', al_vec([al_at(D, 0), al_at(D, 1), nil]))
    end.

%% Codegen state `st` with a checkpoint for AIR-L instruction `i` of `insts` (unchanged without `-g` or position).
xa_dws_x64_ckpt_at(Insts, I, St) ->
    D = xa_cmod_xcmdbg(al_nth(2, St)),
    case (not (is_tuple(D) andalso element(1, D) =:= al_vec)) of
        true -> St;
        false ->
            Src = xa_air_inst_src(xa_air_v_inst_at(Insts, I)),
            case (Src =:= nil orelse Src =:= []) of
                true -> St;
                false ->
                    [
                        al_nth(0, St),
                        al_nth(1, St),
                        xa_cmod_upd(
                            al_nth(2, St),
                            ':dbg',
                            al_vec([al_at(D, 0), al_at(D, 1), al_cons([al_nth(0, St), al_nth(1, St), Src], al_at(D, 2))])
                        )
                    ]
            end
    end.

%% Checkpoint at the end of a block's separately lowered instructions: the first instruction fused into the
%% terminator, when there is one.
xa_dws_x64_ckpt_end(Insts, N, St) ->
    case ((not al_vecp(xa_cmod_xcmdbg(al_nth(2, St)))) orelse (N >= xa_air_v_ninsts(Insts))) of
        true -> St;
        false -> xa_dws_x64_ckpt_at(Insts, N, St)
    end.

%% `(instruction . src)` pairs of the reversed IR list `pos`, split by the checkpoints `ks` (latest first) whose
%% list `w` (0 hot, 1 cold) marks where each one began; prepended to `acc` in program order.
xa_dws_x64_assign(Pos, Ks, W, Acc) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse (not (is_list(Pos) andalso Pos =/= []))) of
        true -> Acc;
        false -> case (Pos =:= al_nth(W, al_car(Ks))) of
            true -> xa_dws_x64_assign(Pos, al_cdr(Ks), W, Acc);
            false -> xa_dws_x64_assign(al_cdr(Pos), Ks, W, al_cons(al_cons(al_car(Pos), al_nth(2, al_car(Ks))), Acc))
        end
    end.

%% Bucket the `(instruction . src)` pairs `rev` (reverse program order) by instruction content.
xa_dws_x64_bucket(Rev, M) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> M;
        false ->
            Ins = al_car(al_car(Rev)),
            xa_dws_x64_bucket(al_cdr(Rev), al_put(M, Ins, al_cons(al_car(Rev), maps:get(Ins, M, nil))))
    end.

%% The content -> `(object . src)` map of one function's freshly lowered IR `st3`, or nil without `-g`.
xa_dws_x64_map(St3) ->
    D = xa_cmod_xcmdbg(al_nth(2, St3)),
    case ((not (is_tuple(D) andalso element(1, D) =:= al_vec)) orelse al_null(al_at(D, 2))) of
        true -> nil;
        false ->
            Hot = xa_dws_x64_assign(al_nth(0, St3), al_at(D, 2), 0, nil),
            Cold = xa_dws_x64_assign(al_nth(1, St3), al_at(D, 2), 1, nil),
            xa_dws_x64_bucket(lists:reverse((Hot ++ Cold)), #{})
    end.

%% Remove the entry for object `ins` from bucket `es`: `(src . remaining)`, or nil when absent.
xa_dws_take_eq(Es, Ins, Pre) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Es)) =:= Ins) of
            true -> al_cons(al_cdr(al_car(Es)), xa_rev_prepend(Pre, al_cdr(Es)));
            false -> xa_dws_take_eq(al_cdr(Es), Ins, al_cons(al_car(Es), Pre))
        end
    end.

%% Final IR `ir` of function `fn-lbl` with its `xdbg_*` labels and, right after the entry label, the marker label
%% `xdbg_<fn>_m` that tells the production peephole to look past them (`ir` unchanged when `dm` is nil).
xa_dws_x64_label(Ir, Dm, FnLbl) ->
    case ((Dm =:= nil orelse Dm =:= []) orelse (not (is_list(Ir) andalso Ir =/= []))) of
        true -> Ir;
        false ->
            Fl = case is_list(FnLbl) of
                true -> FnLbl;
                false -> format_sexp(FnLbl)
            end,
            Out = xa_dws_x64_label_loop(al_cdr(Ir), Dm, Fl, nil, 0, nil),
            [al_car(Ir) | al_cons([0, xa_dw_join(["xdbg_", Fl, "_m"])], Out)]
    end.

%% Walk the final IR, inserting a label wherever the instruction's position differs from `cur`. Never before a
%% tail-call store (op 150): the encoder fuses it with the instruction before it unless a label intervenes.
xa_dws_x64_label_loop(Xs, Dm, Fl, Cur, K, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case ((not (is_list(Ins) andalso Ins =/= [])) orelse
                (al_car(Ins) =:= 0) orelse
                (al_car(Ins) =:= 150)) of
                true -> xa_dws_x64_label_loop(al_cdr(Xs), Dm, Fl, Cur, K, al_cons(Ins, Acc));
                false ->
                    Hit = xa_dws_take_eq(maps:get(Ins, Dm, nil), Ins, nil),
                    Src = case (Hit =:= nil orelse Hit =:= []) of
                        true -> nil;
                        false -> al_car(Hit)
                    end,
                    Dm1 = case (Hit =:= nil orelse Hit =:= []) of
                        true -> Dm;
                        false -> al_put(Dm, Ins, al_cdr(Hit))
                    end,
                    case ((Src =:= nil orelse Src =:= []) orelse (Src =:= Cur)) of
                        true -> xa_dws_x64_label_loop(al_cdr(Xs), Dm1, Fl, Cur, K, al_cons(Ins, Acc));
                        false ->
                            xa_dws_x64_label_loop(
                                al_cdr(Xs),
                                Dm1,
                                Fl,
                                Src,
                                al_wrap((K + 1)),
                                [Ins | al_cons([0, xa_dw_join(["xdbg_", Fl, "_", al_str(K), "_", al_str(Src)])], Acc)]
                            )
                    end
            end
    end.

%% True for a `-g` statement or marker label instruction.
xa_dws_dbg_label_p(Ins) ->
    case (is_list(Ins) andalso Ins =/= []) of
        true ->
            case (al_car(Ins) =:= 0) of
                true ->
                    case al_pairp(al_cdr(Ins)) of
                        true ->
                            case is_list(al_car(al_cdr(Ins))) of
                                true ->
                                    xa_dw_prefix_p(al_car(al_cdr(Ins)), "xdbg_");
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when function IR `insts` carries `-g` statement labels (the marker label right after its entry label, which
%% may follow an entry align16/align32).
xa_dws_ir_marked_p(Insts) ->
    case ((is_list(Insts) andalso Insts =/= []) andalso
        al_pairp(al_car(Insts)) andalso
        ((al_car(Insts) =:= [51]) orelse (al_car(Insts) =:= [191]))) of
        true -> xa_dws_ir_marked_p(al_cdr(Insts));
        false ->
            case (is_list(Insts) andalso Insts =/= []) of
                true ->
                    case al_pairp(al_cdr(Insts)) of
                        true ->
                            xa_dws_dbg_label_p(al_car(al_cdr(Insts)));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Remove the statement labels of `xs`: `(stripped . anchors)`, anchors mapping instruction content to the
%% `(object . labels)` entries (program order) of the instructions they preceded.
xa_dws_split(Xs, Pend, Acc, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(lists:reverse(Acc), M);
        false -> case al_truthy(xa_dws_dbg_label_p(al_car(Xs))) of
            true -> xa_dws_split(al_cdr(Xs), al_cons(al_car(Xs), Pend), Acc, M);
            false -> case ((Pend =:= nil orelse Pend =:= []) orelse
                (not al_pairp(al_car(Xs))) orelse
                (al_car(al_car(Xs)) =:= 0)) of
                true -> xa_dws_split(al_cdr(Xs), Pend, al_cons(al_car(Xs), Acc), M);
                false -> Ins = al_car(Xs),
                xa_dws_split(
                    al_cdr(Xs),
                    nil,
                    al_cons(Ins, Acc),
                    al_put(M, Ins, (maps:get(Ins, M, nil) ++ [al_cons(Ins, lists:reverse(Pend))]))
                )
            end
        end
    end.

%% Put the anchored labels of `m` back before their instruction objects in the peephole output `xs`.
xa_dws_merge(Xs, M, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case ((not (is_list(Ins) andalso Ins =/= [])) orelse (al_car(Ins) =:= 0)) of
                true -> xa_dws_merge(al_cdr(Xs), M, al_cons(Ins, Acc));
                false ->
                    Hit = xa_dws_take_eq(maps:get(Ins, M, nil), Ins, nil),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xa_dws_merge(al_cdr(Xs), M, al_cons(Ins, Acc));
                        false ->
                            xa_dws_merge(
                                al_cdr(Xs),
                                al_put(M, Ins, al_cdr(Hit)),
                                al_cons(Ins, xa_rev_prepend(al_car(Hit), Acc))
                            )
                    end
            end
    end.

%% The `-O2` (`o2` true) or `-O1` production peephole of marked IR `insts`, statement labels kept in place.
xa_dws_peep(Insts, O2) ->
    Sp = xa_dws_split(al_cdr(al_cdr(Insts)), nil, nil, #{}),
    Plain = al_cons(al_car(Insts), al_car(Sp)),
    Res = case al_truthy(O2) of
        true -> xa_peephole_o2(Plain);
        false -> xa_peephole(Plain)
    end,
    case (is_list(Res) andalso Res =/= []) of
        true -> [al_car(Res) | al_cons(al_car(al_cdr(Insts)), xa_dws_merge(al_cdr(Res), al_cdr(Sp), nil))];
        false -> Res
    end.

%% Checkpoint at the end of an AArch64 block's separately lowered instructions: the first instruction fused into the
%% terminator when present, else the terminator's own position.
xa_dws_a64_ckpt_end(Insts, N, Term, St) ->
    D = xa_cmod_xcmdbg(al_nth(2, St)),
    case (not (is_tuple(D) andalso element(1, D) =:= al_vec)) of
        true -> St;
        false ->
            Src = case ((N < xa_air_v_ninsts(Insts)) andalso
                (not al_null(xa_air_inst_src(xa_air_v_inst_at(Insts, N))))) of
                true -> xa_air_inst_src(xa_air_v_inst_at(Insts, N));
                false -> case ((not (Term =:= nil orelse Term =:= [])) andalso (not al_null(xa_air_term_src(Term)))) of
                    true -> xa_air_term_src(Term);
                    false -> nil
                end
            end,
            case (Src =:= nil orelse Src =:= []) of
                true -> St;
                false ->
                    [
                        al_nth(0, St),
                        al_nth(1, St),
                        xa_cmod_upd(
                            al_nth(2, St),
                            ':dbg',
                            al_vec([al_at(D, 0), al_at(D, 1), al_cons([al_nth(0, St), al_nth(1, St), Src], al_at(D, 2))])
                        )
                    ]
            end
    end.

%% Store the freshly lowered AArch64 instruction -> position map `dm` in slot 2 of `cmod`'s `:dbg` vector so the
%% post-peephole pass can attach `xdbg_*` labels without changing `xa-be-a64-emit-fn-body-ex`'s return shape.
xa_dws_a64_save_map(Cmod, Dm) ->
    D = xa_cmod_xcmdbg(Cmod),
    case (not (is_tuple(D) andalso element(1, D) =:= al_vec)) of
        true -> Cmod;
        false -> xa_cmod_upd(Cmod, ':dbg', al_vec([al_at(D, 0), al_at(D, 1), Dm]))
    end.

%% True for an AArch64 IR entry that is a label, alignment directive or inline data word rather than an instruction.
xa_dws_a64_non_ins_p(Ins) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Op = al_car(Ins),
                ((Op =:= lbl) orelse
                    (Op =:= align8) orelse
                    (Op =:= align16) orelse
                    (Op =:= align32) orelse
                    (Op =:= zeros) orelse
                    (Op =:= u64) orelse
                    (Op =:= 'u64-lbl') orelse
                    (Op =:= bytes) orelse
                    (Op =:= 'air-mark'))
            end
    end.

%% Final AArch64 IR `ir` of function `fn-lbl` with its zero-size `(lbl "xdbg_<fn>_<k>_<src>")` statement labels
%% (`ir` unchanged when `-g` is off or `cmod` holds no instruction position map).
xa_dws_a64_label(Ir, Cmod, FnLbl) ->
    D = xa_cmod_xcmdbg(Cmod),
    case ((not (is_tuple(D) andalso element(1, D) =:= al_vec)) orelse
        (not is_map(al_at(D, 2))) orelse
        (not (is_list(Ir) andalso Ir =/= []))) of
        true -> Ir;
        false ->
            Fl = case is_list(FnLbl) of
                true -> FnLbl;
                false -> format_sexp(FnLbl)
            end,
            al_cons(al_car(Ir), xa_dws_a64_label_loop(al_cdr(Ir), al_at(D, 2), Fl, nil, 0, nil))
    end.

%% Walk final AArch64 IR, inserting `(lbl "xdbg_<fn>_<k>_<src>")` wherever the instruction's position changes.
xa_dws_a64_label_loop(Xs, Dm, Fl, Cur, K, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case al_truthy(xa_dws_a64_non_ins_p(Ins)) of
                true -> xa_dws_a64_label_loop(al_cdr(Xs), Dm, Fl, Cur, K, al_cons(Ins, Acc));
                false ->
                    Hit = xa_dws_take_eq(maps:get(Ins, Dm, nil), Ins, nil),
                    Src = case (Hit =:= nil orelse Hit =:= []) of
                        true -> nil;
                        false -> al_car(Hit)
                    end,
                    Dm1 = case (Hit =:= nil orelse Hit =:= []) of
                        true -> Dm;
                        false -> al_put(Dm, Ins, al_cdr(Hit))
                    end,
                    case ((Src =:= nil orelse Src =:= []) orelse (Src =:= Cur)) of
                        true -> xa_dws_a64_label_loop(al_cdr(Xs), Dm1, Fl, Cur, K, al_cons(Ins, Acc));
                        false ->
                            xa_dws_a64_label_loop(
                                al_cdr(Xs),
                                Dm1,
                                Fl,
                                Src,
                                al_wrap((K + 1)),
                                [Ins | al_cons([lbl, xa_dw_join(["xdbg_", Fl, "_", al_str(K), "_", al_str(Src)])], Acc)]
                            )
                    end
            end
    end.

%% Parse `xdbg_<fn>_<k>_<src>`: `(k . src)`, or nil for any other label.
xa_dws_parse_label(L) ->
    case (not (is_list(L) andalso al_truthy(xa_dw_prefix_p(L, "xdbg_")))) of
        true -> nil;
        false ->
            U2 = xa_dws_last_us(L, al_wrap((al_len(L) - 1))),
            U1 = case (U2 > 0) of
                true -> xa_dws_last_us(L, al_wrap((U2 - 1)));
                false -> -1
            end,
            case (U1 < 5) of
                true -> nil;
                false ->
                    K = xa_dw_digits(al_sub(L, al_wrap((U1 + 1)), U2), 0),
                    Src = xa_dw_digits(L, al_wrap((U2 + 1))),
                    case ((K =:= nil orelse K =:= []) orelse (Src =:= nil orelse Src =:= [])) of
                        true -> nil;
                        false -> al_cons(K, Src)
                    end
            end
    end.

%% Index of the last `_` at or before `i`, or -1.
xa_dws_last_us(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 95) of
            true -> I;
            false -> xa_dws_last_us(S, al_wrap((I - 1)))
        end
    end.

%% Address -> `(k . src)` map of the `xdbg_*` labels of `lbls` in `[lo, hi)`; at one address the label with the
%% larger k (the later one, which the following bytes belong to) wins.
xa_dws_label_map(Lbls, Tbl, Lo, Hi, M) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> M;
        false ->
            L = al_car(Lbls),
            Ks = xa_dws_parse_label(L),
            A = case (Ks =:= nil orelse Ks =:= []) of
                true -> nil;
                false -> xa_dw_lbl_addr(maps:get(L, Tbl, nil))
            end,
            Old = case is_number(A) of
                true -> maps:get(A, M, nil);
                false -> nil
            end,
            xa_dws_label_map(
                al_cdr(Lbls),
                Tbl,
                Lo,
                Hi,
                case (is_number(A) andalso
                    (A >= Lo) andalso
                    (A < Hi) andalso
                    ((Old =:= nil orelse Old =:= []) orelse (al_car(Ks) > al_car(Old)))) of
                    true -> al_put(M, A, Ks);
                    false -> M
                end
            )
    end.

%% Ascending `(addr . src)` statement rows from the final label table `tbl`, code range `[lo, hi)`.
xa_dws_label_rows(Tbl, Lo, Hi) ->
    M = xa_dws_label_map(maps:keys(Tbl), Tbl, Lo, Hi, #{}),
    xa_dws_rows_of(xa_dwc_isort(maps:keys(M)), M, nil).

%% `(addr . src)` of the ascending addresses `as` from the address -> `(k . src)` map `m`.
xa_dws_rows_of(As, M, Acc) ->
    case (As =:= nil orelse As =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_dws_rows_of(
                al_cdr(As),
                M,
                al_cons(al_cons(al_car(As), al_cdr(maps:get(al_car(As), M, nil))), Acc)
            )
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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

