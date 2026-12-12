% [Alien pure view (erlang) | 161 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_std_lparen/0, xa_std_rparen/0, xa_std_join_pass/2, xa_std_join_chunks/1, xa_std_join_rev/1, xa_std_spaces_loop/2, xa_std_spaces/1, xa_std_list_len_loop/2, xa_std_proper_list_p/1, xa_std_esc_char/2, xa_std_esc_run/3, xa_std_esc_loop/4, xa_std_escape_str/1, xa_std_is_quote_form/1, xa_std_collect_list/2, xa_std_push_rev_elems/2, xa_std_fmt_pair/5, xa_std_fmt_pair_tail/2, xa_std_fmt_loop/4, xa_std_format_sexp/1, xa_std_push_pretty_rev/4, xa_std_fmt_defun_flat/2, xa_std_pr_defun/6, xa_std_pr_params/3, xa_std_pr_let/6, xa_std_pr_if/6, xa_std_pr_if_alt/4, xa_std_pr_block/7, xa_std_pr_while/6, xa_std_pr_dispatch/6, xa_std_pr_loop/4, xa_std_format_prog_loop/4, xa_std_format_program/1, xa_std_is_ws/1, xa_std_skip_ws/3, xa_std_is_delim/1, xa_std_skip_comment/3, xa_std_scan_atom/3, xa_std_unesc/1, xa_std_scan_run/4, xa_std_scan_str/5, xa_std_scan_str_esc/5, xa_std_read_delimited/4, xa_std_tok_str/3, xa_std_tok_bar/3, xa_std_tok_comment/3, xa_std_unclosed_token/1, xa_std_tok_loop/4, xa_std_all_digits/3, xa_std_is_int_str/1, xa_std_fl_exp_end/3, xa_std_fl_lit_p/1, xa_std_parse_fixnum/4, xa_std_parse_atom/4, xa_std_wrap_quotes/2, xa_std_dot_marker/0, xa_std_dot_p/1, xa_std_undot/1, xa_std_fix_dots/2, xa_std_build_list_rev/2, xa_std_dot_penult_p/1, xa_std_close_list/1, xa_std_close_vec/1, xa_std_close_frame/2, xa_std_parse_end/3, xa_std_attach/8, xa_std_parse_rparen/7, xa_std_parse_delimited/8, xa_std_parse_loop/7, xa_std_parse_lisp_try/1, xa_std_parse_lisp/1, xa_std_sym_bad_char/1, xa_std_sym_scan/3, xa_std_sym_needs_bar/1, xa_std_sym_bar_run/3, xa_std_sym_bar_esc/4, xa_std_sym_repr/1, xa_std_pow/3, xa_std_f_two64/0, xa_std_bitlen_lo/2, xa_std_bitlen/3, xa_std_nd_scaled/3, xa_std_f64_ldexp/2, xa_std_f64_build/3, xa_std_f64_round/4, xa_std_f64_from_ratio/3, xa_std_f64_conv/4, xa_std_f64_skipws/3, xa_std_f64_scan_digits/3, xa_std_f64_exp_val/4, xa_std_f64_exp/3, xa_std_f64_lead0/3, xa_std_f64_any_nz/3, xa_std_f64_from_digits/4, xa_std_f64_parse/1, xa_std_jx_hex/1, xa_std_jx_u00/1, xa_std_jx_cont/3, xa_std_jx_in/5, xa_std_jx_seq4/4, xa_std_jx_seq3/4, xa_std_jx_seq/4, xa_std_jx_ascii/3, xa_json_ascii_end/3, xa_std_jx_loop/4, xa_std_json_str/1, xa_std_f64v_name_p/1, xa_std_kr_tail/1, xa_std_kr/1, xa_std_cmp_num/2, xa_std_cmp_f64/2, xa_std_cmp_str_loop/4, xa_std_cmp_str_u32/4, xa_std_cmp_str/2, xa_std_pk_loop/5, xa_std_pk_cmp/3, xa_std_atom_cmp/3, xa_std_push_elems/4, xa_std_map_vals/3, xa_std_kcmp_vec/5, xa_std_kcmp_map/3, xa_std_fv_loop/5, xa_std_fv_cmp/3, xa_std_kcmp_raw/4, xa_std_kcmp_step/4, xa_std_kcmp_loop/1, xa_std_deco/1, xa_std_dcmp_aux/3, xa_std_dcmp/2, xa_std_ms_rev_onto/2, xa_std_ms_merge/4, xa_std_ms_pass/3, xa_std_undeco_rev/2, xa_std_ms_loop/2, xa_std_ms_singles/2, xa_std_ms_pairs/2, xa_std_sort_decorated/1, xa_std_all_str_p/1, xa_std_sort2/3, xa_std_sort3_str/4, xa_std_sort3_str_desc/3, xa_std_sort4_str/4, xa_std_sort4_str_desc/4, xa_std_sms_merge_asc/3, xa_std_sms_merge_desc/3, xa_std_sms_pass_asc/2, xa_std_sms_pass_desc/2, xa_std_sms_loop/2, xa_std_sms_runs4/2, xa_std_sort_str_keys/5, xa_std_cmp_pair/2, xa_std_cmp_vec_at/4, xa_std_cmp_vec/2, xa_std_rms_merge/5, xa_std_rms_pass/4, xa_std_rms_loop/3, xa_std_rms_pairs/3, xa_std_sort_rank/2, xa_std_cat_bucket/2, xa_std_bucket_loop/9, xa_std_sort_keys/1]).

%% Derives a literal "(" without embedding raw unbalanced parens in Stage-0 source strings.
xa_std_lparen() ->
    string_ref("()", 0).

%% Derives a literal ")" without embedding raw unbalanced parens in Stage-0 source strings.
xa_std_rparen() ->
    string_ref("()", 1).

%% Merges adjacent string pairs in one pass for O(N log N) balanced-tree string concatenation.
xa_std_join_pass(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Xs)) of
            true -> lists:reverse(al_cons(al_car(Xs), Acc));
            false -> M = (al_car(Xs) ++ al_nth(1, Xs)),
            xa_std_join_pass(al_cdr(al_cdr(Xs)), al_cons(M, Acc))
        end
    end.

%% Joins a list of string chunks in one linear O(N) pass via native string-join.
xa_std_join_chunks(Xs) ->
    string_join(Xs, "").

%% Reverses an accumulated chunk list and joins it in one linear O(N) pass via native string-join.
xa_std_join_rev(Rxs) ->
    string_join(lists:reverse(Rxs), "").

%% Builds an indentation string in 8-space chunks then single spaces to minimize conses.
xa_std_spaces_loop(N, Acc) ->
    case (N =< 0) of
        true -> xa_std_join_rev(Acc);
        false -> case (N >= 8) of
            true -> xa_std_spaces_loop((N - 8), al_cons("        ", Acc));
            false -> xa_std_spaces_loop((N - 1), al_cons(" ", Acc))
        end
    end.

%% Returns a string of n ASCII spaces for pretty-printer indentation.
xa_std_spaces(N) ->
    xa_std_spaces_loop(N, nil).

%% Tail-recursively counts list elements for pretty-printer arity dispatch.
xa_std_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_std_list_len_loop(al_cdr(Xs), (Acc + 1))
    end.

%% Checks whether a value is nil-terminated so dotted pairs are formatted flat instead of as special forms.
xa_std_proper_list_p(V) ->
    case (V =:= nil orelse V =:= []) of
        true -> true;
        false -> case (is_list(V) andalso V =/= []) of
            true -> xa_std_proper_list_p(al_cdr(V));
            false -> nil
        end
    end.

%% Maps backslash, quote, newline, tab, and CR byte codes to Lisp string escapes; passes others through.
xa_std_esc_char(Cc, Ch) ->
    case (Cc =:= 92) of
        true -> "\\\\";
        false -> case (Cc =:= 34) of
            true -> "\\\"";
            false -> case (Cc =:= 10) of
                true -> "\\n";
                false -> case (Cc =:= 9) of
                    true -> "\\t";
                    false -> case (Cc =:= 13) of
                        true -> "\\r";
                        false -> Ch
                    end
                end
            end
        end
    end.

%% Scans ahead to the next byte needing string escaping so plain runs can be sliced verbatim.
xa_std_esc_run(S, Idx, Lim) ->
    case (Idx >= Lim) of
        true -> Idx;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc =:= 92) orelse (Cc =:= 34) orelse (Cc =:= 10) orelse (Cc =:= 9) orelse (Cc =:= 13)) of
                true -> Idx;
                false -> xa_std_esc_run(S, al_wrap((Idx + 1)), Lim)
            end
    end.

%% Alternates raw string slices with escaped characters and appends the closing quote at lim.
xa_std_esc_loop(S, Idx, Lim, Acc) ->
    E = xa_std_esc_run(S, Idx, Lim),
    Acc2 = case (E > Idx) of
        true -> al_cons(al_sub(S, Idx, E), Acc);
        false -> Acc
    end,
    case (E >= Lim) of
        true -> xa_std_join_rev(al_cons("\"", Acc2));
        false -> xa_std_esc_loop(S, al_wrap((E + 1)), Lim, al_cons(xa_std_esc_char(al_at(S, E), nil), Acc2))
    end.

%% Formats a string as a double-quoted, backslash-escaped Lisp literal.
xa_std_escape_str(S) ->
    xa_std_esc_loop(S, 0, al_len(S), ["\""]).

%% Recognizes 2-element (quote x) lists so the formatter prints them concisely as 'x.
xa_std_is_quote_form(V) ->
    case al_null((is_list(V) andalso V =/= [])) of
        true -> nil;
        false ->
            Hd = al_car(V),
            case (not (Hd =:= quote)) of
                true -> nil;
                false ->
                    Tl = al_cdr(V),
                    case al_null((is_list(Tl) andalso Tl =/= [])) of
                        true -> nil;
                        false -> al_null(al_cdr(Tl))
                    end
            end
    end.

%% Splits a proper or improper list into (values reversed-elements final-tail) iteratively.
% -spec xa_std_collect_list(any(), list()) -> {list(), any()}.
xa_std_collect_list(Cur, Acc) ->
    case (is_list(Cur) andalso Cur =/= []) of
        true -> xa_std_collect_list(al_cdr(Cur), al_cons(al_car(Cur), Acc));
        false -> {values, Acc, Cur}
    end.

%% Pushes formatter jobs in print order; tag 2 emits a leading space before its datum.
xa_std_push_rev_elems(Relems, Stk) ->
    case (Relems =:= nil orelse Relems =:= []) of
        true -> Stk;
        false ->
            Itm = al_car(Relems),
            Nxt = al_cdr(Relems),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> al_cons(al_cons(1, Itm), Stk);
                false -> xa_std_push_rev_elems(Nxt, al_cons(al_cons(2, Itm), Stk))
            end
    end.

%% Formats a cons cell as 'x for quote forms or schedules its parenthesized/dotted elements on the worklist.
xa_std_fmt_pair(Item, Stk, Out, Lp, Rp) ->
    case al_truthy(xa_std_is_quote_form(Item)) of
        true -> xa_std_fmt_loop(al_cons(al_cons(1, al_nth(1, Item)), Stk), al_cons("'", Out), Lp, Rp);
        false ->
            {values, Relems, Tail} = xa_std_collect_list(Item, nil),
            S1 = al_cons(al_cons(0, Rp), Stk),
            S2 = xa_std_fmt_pair_tail(Tail, S1),
            S3 = xa_std_push_rev_elems(Relems, S2),
            xa_std_fmt_loop(S3, al_cons(Lp, Out), Lp, Rp)
    end.

%% Pushes " . " and a non-nil dotted tail onto the formatter worklist before the closing paren.
xa_std_fmt_pair_tail(Tail, Stk) ->
    case (Tail =:= nil orelse Tail =:= []) of
        true -> Stk;
        false ->
            S1 = al_cons(al_cons(1, Tail), Stk),
            al_cons(al_cons(0, " . "), S1)
    end.

%% Iterative formatter worklist: raw text (0), datum (1), or space then datum (2).
%% Unknown runtime handles use builtin format-sexp.
xa_std_fmt_loop(Stk, Out, Lp, Rp) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> xa_std_join_rev(Out);
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Top),
            Item = al_cdr(Top),
            Out1 = case (Tag =:= 2) of
                true -> al_cons(" ", Out);
                false -> Out
            end,
            case (Tag =:= 0) of
                true -> xa_std_fmt_loop(Rem, al_cons(Item, Out1), Lp, Rp);
                false -> case (Item =:= nil orelse Item =:= []) of
                    true -> xa_std_fmt_loop(Rem, al_cons("nil", Out1), Lp, Rp);
                    false -> case is_atom(Item) of
                        true -> xa_std_fmt_loop(Rem, al_cons(xa_std_sym_repr(al_str(Item)), Out1), Lp, Rp);
                        false -> case is_number(Item) of
                            true -> xa_std_fmt_loop(Rem, al_cons(al_str(Item), Out1), Lp, Rp);
                            false -> case is_list(Item) of
                                true -> xa_std_fmt_loop(Rem, al_cons(xa_std_escape_str(Item), Out1), Lp, Rp);
                                false -> case (is_list(Item) andalso Item =/= []) of
                                    true -> xa_std_fmt_pair(Item, Rem, Out1, Lp, Rp);
                                    false -> xa_std_fmt_loop(Rem, al_cons(format_sexp(Item), Out1), Lp, Rp)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Tail-recursive single-line S-expression serializer safe on arbitrarily deep structures.
xa_std_format_sexp(Val) ->
    Lp = xa_std_lparen(),
    Rp = xa_std_rparen(),
    Job = al_cons(1, Val),
    xa_std_fmt_loop([Job], nil, Lp, Rp).

%% Pushes reversed subforms onto the pretty-printer stack with a shared column indent and separator.
xa_std_push_pretty_rev(Ritems, Ind, Sep, Stk) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> Stk;
        false ->
            Itm = al_car(Ritems),
            _Th1 = Stk,
            _Th2 = al_cons([1, Itm, Ind], _Th1),
            _Th3 = al_cons([0, Sep, 0], _Th2),
            xa_std_push_pretty_rev(al_cdr(Ritems), Ind, Sep, _Th3)
    end.

%% Joins single-line representations of a defun body with spaces to test whether it fits in 88 columns.
xa_std_fmt_defun_flat(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_std_join_rev(Acc);
        false ->
            S = xa_std_format_sexp(al_car(Xs)),
            Nxt = al_cdr(Xs),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> xa_std_join_rev(al_cons(S, Acc));
                false -> xa_std_fmt_defun_flat(Nxt, [" " | al_cons(S, Acc)])
            end
    end.

%% Formats (defun ...) flat when within 88 columns, otherwise breaks body forms at ind + 2.
xa_std_pr_defun(Val, Ind, Stk, Out, Lp, Rp) ->
    Nm = xa_std_format_sexp(al_nth(1, Val)),
    Ps = al_nth(2, Val),
    Body = al_cdr(al_cdr(al_cdr(Val))),
    Pstr = xa_std_pr_params(Ps, Lp, Rp),
    Hdr = (Lp ++ ("defun " ++ (Nm ++ (" " ++ Pstr)))),
    Bflat = xa_std_fmt_defun_flat(Body, nil),
    Flat = (Hdr ++ (" " ++ (Bflat ++ Rp))),
    Totlen = (al_len(Flat) + Ind),
    case (Totlen =< 88) of
        true -> xa_std_pr_loop(Stk, al_cons(Flat, Out), Lp, Rp);
        false ->
            Nind = (Ind + 2),
            Pad = ("\n" ++ xa_std_spaces(Nind)),
            S1 = al_cons([0, Rp, 0], Stk),
            S2 = xa_std_push_pretty_rev(lists:reverse(Body), Nind, Pad, S1),
            xa_std_pr_loop(S2, al_cons(Hdr, Out), Lp, Rp)
    end.

%% Formats a defun parameter list as () when empty instead of nil.
xa_std_pr_params(Ps, Lp, Rp) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> (Lp ++ Rp);
        false -> xa_std_format_sexp(Ps)
    end.

%% Multi-line layout for let aligning bindings at ind + 6 and body forms at ind + 2.
xa_std_pr_let(Val, Ind, Stk, Out, Lp, Rp) ->
    Bnds = al_nth(1, Val),
    Body = al_cdr(al_cdr(Val)),
    Bindind = (Ind + 6),
    Bodyind = (Ind + 2),
    Bpad = ("\n" ++ xa_std_spaces(Bindind)),
    Pad = ("\n" ++ xa_std_spaces(Bodyind)),
    S1 = al_cons([0, Rp, 0], Stk),
    S2 = xa_std_push_pretty_rev(lists:reverse(Body), Bodyind, Pad, S1),
    S3 = al_cons([0, Rp, 0], S2),
    S4 = xa_std_push_pretty_rev(lists:reverse(al_cdr(Bnds)), Bindind, Bpad, S3),
    S5 = al_cons([1, al_car(Bnds), Bindind], S4),
    Open = (Lp ++ ("let " ++ Lp)),
    xa_std_pr_loop(S5, al_cons(Open, Out), Lp, Rp).

%% Multi-line layout for if placing the test at ind + 4 and then/else branches at ind + 2.
xa_std_pr_if(Val, Ind, Stk, Out, Lp, Rp) ->
    Tst = al_nth(1, Val),
    Thn = al_nth(2, Val),
    R3 = al_cdr(al_cdr(al_cdr(Val))),
    Pad = ("\n" ++ xa_std_spaces((Ind + 2))),
    S1 = al_cons([0, Rp, 0], Stk),
    S2 = xa_std_pr_if_alt(R3, (Ind + 2), Pad, S1),
    S3 = al_cons([1, Thn, (Ind + 2)], S2),
    S4 = al_cons([0, Pad, 0], S3),
    S5 = al_cons([1, Tst, (Ind + 4)], S4),
    Open = (Lp ++ "if "),
    xa_std_pr_loop(S5, al_cons(Open, Out), Lp, Rp).

%% Pushes the optional else branch of an if form onto the pretty-printer worklist when present.
xa_std_pr_if_alt(R3, Ind, Pad, Stk) ->
    case (R3 =:= nil orelse R3 =:= []) of
        true -> Stk;
        false ->
            S1 = al_cons([1, al_car(R3), Ind], Stk),
            al_cons([0, Pad, 0], S1)
    end.

%% Generic multi-line layout placing each argument of a head form (progn/list/and/or/catch-return) at ind + 2.
xa_std_pr_block(Name, Items, Ind, Stk, Out, Lp, Rp) ->
    Nind = (Ind + 2),
    Pad = ("\n" ++ xa_std_spaces(Nind)),
    S1 = al_cons([0, Rp, 0], Stk),
    S2 = xa_std_push_pretty_rev(lists:reverse(Items), Nind, Pad, S1),
    Open = (Lp ++ Name),
    xa_std_pr_loop(S2, al_cons(Open, Out), Lp, Rp).

%% Multi-line layout for while keeping the condition inline at ind + 7 and indenting body forms at ind + 2.
xa_std_pr_while(Val, Ind, Stk, Out, Lp, Rp) ->
    Cond = al_nth(1, Val),
    Body = al_cdr(al_cdr(Val)),
    Nind = (Ind + 2),
    Pad = ("\n" ++ xa_std_spaces(Nind)),
    S1 = al_cons([0, Rp, 0], Stk),
    S2 = xa_std_push_pretty_rev(lists:reverse(Body), Nind, Pad, S1),
    S3 = al_cons([1, Cond, (Ind + 7)], S2),
    Open = (Lp ++ "while "),
    xa_std_pr_loop(S3, al_cons(Open, Out), Lp, Rp).

%% Chooses between 88-column single-line output and form-specific multi-line layouts.
xa_std_pr_dispatch(Val, Ind, Stk, Out, Lp, Rp) ->
    Hd = al_car(Val),
    N = xa_std_list_len_loop(Val, 0),
    case ((Hd =:= defun) andalso (N >= 4)) of
        true -> xa_std_pr_defun(Val, Ind, Stk, Out, Lp, Rp);
        false ->
            Flat = xa_std_format_sexp(Val),
            Totlen = (al_len(Flat) + Ind),
            case (Totlen =< 88) of
                true -> xa_std_pr_loop(Stk, al_cons(Flat, Out), Lp, Rp);
                false -> case ((Hd =:= 'let') andalso (N >= 3) andalso al_pairp(al_nth(1, Val))) of
                    true -> xa_std_pr_let(Val, Ind, Stk, Out, Lp, Rp);
                    false -> case ((Hd =:= 'if') andalso (N =:= 3)) of
                        true -> xa_std_pr_if(Val, Ind, Stk, Out, Lp, Rp);
                        false -> case ((Hd =:= 'if') andalso (N =:= 4)) of
                            true -> xa_std_pr_if(Val, Ind, Stk, Out, Lp, Rp);
                            false -> case ((Hd =:= list) andalso (N >= 4)) of
                                true -> xa_std_pr_block("list", al_cdr(Val), Ind, Stk, Out, Lp, Rp);
                                false -> case ((Hd =:= 'catch-return') andalso (N >= 2)) of
                                    true -> xa_std_pr_block("catch-return", al_cdr(Val), Ind, Stk, Out, Lp, Rp);
                                    false -> case ((Hd =:= while) andalso (N >= 3)) of
                                        true -> xa_std_pr_while(Val, Ind, Stk, Out, Lp, Rp);
                                        false -> case ((Hd =:= progn) andalso (N >= 2)) of
                                            true -> xa_std_pr_block("progn", al_cdr(Val), Ind, Stk, Out, Lp, Rp);
                                            false -> case ((Hd =:= 'and') andalso (N >= 3)) of
                                                true -> xa_std_pr_block("and", al_cdr(Val), Ind, Stk, Out, Lp, Rp);
                                                false -> case ((Hd =:= 'or') andalso (N >= 3)) of
                                                    true -> xa_std_pr_block("or", al_cdr(Val), Ind, Stk, Out, Lp, Rp);
                                                    false -> xa_std_pr_loop(Stk, al_cons(Flat, Out), Lp, Rp)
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

%% Iterative worklist driver (tag 0 = raw text, tag 1 = form + indent) for 88-column pretty-printing.
xa_std_pr_loop(Stk, Out, Lp, Rp) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> xa_std_join_rev(Out);
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Top),
            Val = al_nth(1, Top),
            Ind = al_nth(2, Top),
            case (Tag =:= 0) of
                true -> xa_std_pr_loop(Rem, al_cons(Val, Out), Lp, Rp);
                false -> case al_null((is_list(Val) andalso Val =/= [])) of
                    true -> xa_std_pr_loop(Rem, al_cons(xa_std_format_sexp(Val), Out), Lp, Rp);
                    false -> case al_null(xa_std_proper_list_p(Val)) of
                        true -> xa_std_pr_loop(Rem, al_cons(xa_std_format_sexp(Val), Out), Lp, Rp);
                        false -> xa_std_pr_dispatch(Val, Ind, Rem, Out, Lp, Rp)
                    end
                end
            end
    end.

%% Pretty-prints top-level forms separated by blank lines with a single trailing newline.
xa_std_format_prog_loop(Forms, Acc, Lp, Rp) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> xa_std_join_rev(al_cons("\n", Acc));
        false ->
            Job = [1, al_car(Forms), 0],
            Fstr = xa_std_pr_loop([Job], nil, Lp, Rp),
            Nxt = al_cdr(Forms),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> xa_std_format_prog_loop(Nxt, al_cons(Fstr, Acc), Lp, Rp);
                false -> xa_std_format_prog_loop(Nxt, ["\n\n" | al_cons(Fstr, Acc)], Lp, Rp)
            end
    end.

%% Formats a list of top-level forms into an 88-column program string, or "" when empty.
xa_std_format_program(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> "";
        false ->
            Lp = xa_std_lparen(),
            Rp = xa_std_rparen(),
            xa_std_format_prog_loop(Forms, nil, Lp, Rp)
    end.

%% Recognizes ASCII whitespace bytes (space, LF, tab, CR) for the Lisp tokenizer.
xa_std_is_ws(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 10) orelse (Cc =:= 9) orelse (Cc =:= 13)).

%% Advances past contiguous ASCII whitespace in a tight 3-argument loop (Stage-0 compliant).
% -spec xa_std_skip_ws(string(), integer(), integer()) -> integer().
xa_std_skip_ws(S, Idx, N) ->
    case (Idx >= N) of
        true -> Idx;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc =:= 32) orelse (Cc =:= 10) orelse (Cc =:= 9) orelse (Cc =:= 13)) of
                true -> xa_std_skip_ws(S, al_wrap((Idx + 1)), N);
                false -> Idx
            end
    end.

%% Recognizes whitespace and punctuation that terminate a bare atom. The mask marks bytes
%% 9, 10, 13, 32, 34, 39, 40, 41, 44, 59; backtick (96) is outside fixnum-mask range.
xa_std_is_delim(Cc) ->
    (((Cc < 60) andalso (not (((576482214255011328 bsr (Cc band 63)) band 1) =:= 0))) orelse
        (Cc =:= 96)).

%% Advances past a ';' line comment up to (without consuming) the terminating LF or EOF.
xa_std_skip_comment(S, Idx, N) ->
    End = string_find(S, "\n", Idx),
    case (End < 0) of
        true -> N;
        false -> End
    end.

%% Scans from after a bare atom's first byte to its delimiter or EOF, with inlined delimiter test.
% -spec xa_std_scan_atom(string(), integer(), integer()) -> integer().
xa_std_scan_atom(S, Idx, N) ->
    case (Idx >= N) of
        true -> Idx;
        false ->
            Cc = al_at(S, Idx),
            case (Cc > 96) of
                true -> xa_std_scan_atom(S, al_wrap((Idx + 1)), N);
                false -> case (Cc >= 60) of
                    true -> case (Cc =:= 96) of
                        true -> Idx;
                        false -> xa_std_scan_atom(S, al_wrap((Idx + 1)), N)
                    end;
                    false -> case (((576482214255011328 bsr (Cc band 63)) band 1) =:= 0) of
                        true -> xa_std_scan_atom(S, al_wrap((Idx + 1)), N);
                        false -> Idx
                    end
                end
            end
    end.

%% Decodes single-character escape codes (n, t, r, ", \), passing unrecognized escaped chars literally.
xa_std_unesc(Ch) ->
    case (Ch =:= "n") of
        true -> "\n";
        false -> case (Ch =:= "t") of
            true -> "\t";
            false -> case (Ch =:= "r") of
                true -> "\r";
                false -> case (Ch =:= "\"") of
                    true -> "\"";
                    false -> case (Ch =:= "\\") of
                        true -> "\\";
                        false -> Ch
                    end
                end
            end
        end
    end.

%% Scans a string or |symbol| body up to its closing delimiter or backslash without allocating slices.
xa_std_scan_run(S, Idx, N, Term) ->
    case (Idx >= N) of
        true -> Idx;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc =:= Term) orelse (Cc =:= 92)) of
                true -> Idx;
                false -> xa_std_scan_run(S, al_wrap((Idx + 1)), N, Term)
            end
    end.

%% Scans a delimited string (34) or |symbol| (124) into (values next-idx text), or (values nil msg) if unterminated.
% -spec xa_std_scan_str(string(), integer(), integer(), list(), integer()) -> {integer() | nil, string()}.
xa_std_scan_str(S, Idx, N, Acc, Term) ->
    E = xa_std_scan_run(S, Idx, N, Term),
    Acc2 = case (E > Idx) of
        true -> al_cons(al_sub(S, Idx, E), Acc);
        false -> Acc
    end,
    case (al_wrap((E + 1)) >= N) of
        true -> case ((E < N) andalso (al_at(S, E) =:= Term)) of
            true -> {values, al_wrap((E + 1)), xa_std_join_rev(Acc2)};
            false -> xa_std_unclosed_token(Term)
        end;
        false -> case (al_at(S, E) =:= Term) of
            true -> {values, al_wrap((E + 1)), xa_std_join_rev(Acc2)};
            false -> xa_std_scan_str(
                S,
                al_wrap((E + 2)),
                N,
                al_cons(xa_std_unesc(string_ref(S, al_wrap((E + 1)))), Acc2),
                Term
            )
        end
    end.

%% Consumes one backslash-escaped character; kept for bootstrap stdlib parity (xa-std-scan-str is self-tail-recursive).
% -spec xa_std_scan_str_esc(string(), integer(), integer(), list(), integer()) -> {integer() | nil, string()}.
xa_std_scan_str_esc(S, Idx, N, Acc, Term) ->
    xa_std_scan_str(
        S,
        al_wrap((Idx + 2)),
        N,
        al_cons(xa_std_unesc(string_ref(S, al_wrap((Idx + 1)))), Acc),
        Term
    ).

%% Slices one delimited token with no temporary chunk list on the common unescaped path.
% -spec xa_std_read_delimited(string(), integer(), integer(), integer()) -> {integer() | nil, string()}.
xa_std_read_delimited(S, Idx, N, Term) ->
    End = xa_std_scan_run(S, Idx, N, Term),
    case (End >= N) of
        true -> xa_std_unclosed_token(Term);
        false -> case (al_at(S, End) =:= Term) of
            true -> {values, al_wrap((End + 1)), al_sub(S, Idx, End)};
            false -> case (al_wrap((End + 1)) >= N) of
                true -> xa_std_unclosed_token(Term);
                false -> xa_std_scan_str(
                    S,
                    al_wrap((End + 2)),
                    N,
                    al_cons(xa_std_unesc(string_ref(S, al_wrap((End + 1)))), case (End > Idx) of
                        true -> [al_sub(S, Idx, End)];
                        false -> nil
                    end),
                    Term
                )
            end
        end
    end.

%% Reads one string token, preserving its case and bytes.
% -spec xa_std_tok_str(string(), integer(), integer()) -> {integer() | nil, string()}.
xa_std_tok_str(S, Idx, N) ->
    xa_std_read_delimited(S, Idx, N, 34).

%% Reads one bar symbol token; the caller interns the text after a successful read.
% -spec xa_std_tok_bar(string(), integer(), integer()) -> {integer() | nil, string()}.
xa_std_tok_bar(S, Idx, N) ->
    xa_std_read_delimited(S, Idx, N, 124).

%% Advances from the start of a comment's body to EOF or the next line.
% -spec xa_std_tok_comment(string(), integer(), integer()) -> integer().
xa_std_tok_comment(S, Idx, N) ->
    End = xa_std_skip_comment(S, Idx, N),
    case (End < N) of
        true -> al_wrap((End + 1));
        false -> N
    end.

%% Selects the same diagnostic at EOF whether or not the token contained escapes.
% -spec xa_std_unclosed_token(integer()) -> {integer() | nil, string()}.
xa_std_unclosed_token(Term) ->
    {values, nil, case (Term =:= 34) of
    true -> "Unterminated string literal";
    false -> "Unterminated |symbol|"
end}.

%% Checks the suffix for lexical errors, which take precedence over an earlier structural error.
%% Kept under the tokenizer's name so an older compiler can bootstrap this stdlib.
% -spec xa_std_tok_loop(string(), integer(), integer(), string()) -> {atom(), any()}.
xa_std_tok_loop(S, Idx, N, Msg) ->
    case (Idx >= N) of
        true -> al_vec([err, Msg]);
        false ->
            Cc = al_at(S, Idx),
            Next = al_wrap((Idx + 1)),
            case (Cc =:= 59) of
                true -> xa_std_tok_loop(S, xa_std_skip_comment(S, Next, N), N, Msg);
                false -> case ((Cc =:= 34) orelse (Cc =:= 124)) of
                    true -> {values, Nidx, Sv} = xa_std_read_delimited(S, Next, N, Cc),
                    case (Nidx =:= nil orelse Nidx =:= []) of
                        true -> al_vec([err, Sv]);
                        false -> xa_std_tok_loop(S, Nidx, N, Msg)
                    end;
                    false -> case ((Cc =:= 44) andalso (Next < N) andalso (al_at(S, Next) =:= 64)) of
                        true -> xa_std_tok_loop(S, al_wrap((Next + 1)), N, Msg);
                        false -> case al_truthy(xa_std_is_delim(Cc)) of
                            true -> xa_std_tok_loop(S, Next, N, Msg);
                            false -> xa_std_tok_loop(S, xa_std_scan_atom(S, Next, N), N, Msg)
                        end
                    end
                end
            end
    end.

%% Checks that every byte in [idx, n) is an ASCII decimal digit '0'..'9'.
% -spec xa_std_all_digits(string(), integer(), integer()) -> boolean().
xa_std_all_digits(S, Idx, N) ->
    case (Idx >= N) of
        true -> true;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc < 48) orelse (Cc > 57)) of
                true -> nil;
                false -> xa_std_all_digits(S, al_wrap((Idx + 1)), N)
            end
    end.

%% Recognizes base-10 integer literals (optional leading '-' followed by one or more digits).
% -spec xa_std_is_int_str(string()) -> boolean().
xa_std_is_int_str(S) ->
    N = al_len(S),
    case (N > 0) of
        true ->
            xa_std_all_digits(
                S,
                case ((N > 1) andalso (al_at(S, 0) =:= 45)) of
                    true -> 1;
                    false -> 0
                end,
                N
            );
        false -> nil
    end.

%% ---- f64 literal syntax ----
%% An atom token is an f64 literal iff it is  [+-]? DIGITS ( "." DIGITS )? ( [eE] [+-]? DIGITS )?  with at least one of
%% the fraction / the exponent present and nothing left over (1.5  -0.5  1e5  1.0e+22  2E-3).  "1." ".5" "1e" "e5"
%% "1.2.3" "0x1f" "a.b" "1/2" stay symbols; inf / nan have no literal.  Value: xa-std-f64-parse (correctly rounded).
%% Validates an optional [eE][+-]?DIGITS exponent suffix, returning -1 if malformed or i unchanged if absent.
xa_std_fl_exp_end(S, I, N) ->
    case ((I < N) andalso ((al_at(S, I) =:= 101) orelse (al_at(S, I) =:= 69))) of
        true ->
            J = case (((I + 1) < N) andalso ((al_at(S, (I + 1)) =:= 45) orelse (al_at(S, (I + 1)) =:= 43))) of
                true -> (I + 2);
                false -> (I + 1)
            end,
            K = xa_std_f64_scan_digits(S, J, N),
            case (K =:= J) of
                true -> -1;
                false -> K
            end;
        false -> I
    end.

%% Tests whether an atom matches the exact f64 literal grammar (digits with fraction and/or exponent).
xa_std_fl_lit_p(S) ->
    N = al_len(S),
    C0 = case (N > 0) of
        true -> al_at(S, 0);
        false -> 0
    end,
    I1 = case ((C0 =:= 45) orelse (C0 =:= 43)) of
        true -> 1;
        false -> 0
    end,
    E1 = xa_std_f64_scan_digits(S, I1, N),
    case (E1 =:= I1) of
        true -> nil;
        false ->
            Dot = ((E1 < N) andalso (al_at(S, E1) =:= 46)),
            E2 = case al_truthy(Dot) of
                true -> xa_std_f64_scan_digits(S, (E1 + 1), N);
                false -> E1
            end,
            case (al_truthy(Dot) andalso (E2 =:= (E1 + 1))) of
                true -> nil;
                false ->
                    E3 = xa_std_fl_exp_end(S, E2, N),
                    case (E3 =:= N) of
                        true ->
                            case Dot of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (E3 > E2) end;
                        false -> nil
                    end
            end
    end.

%% Folds up to 18 ASCII decimal digits directly from s[idx..end) without slicing; returns -1 on any non-digit.
% -spec xa_std_parse_fixnum(string(), integer(), integer(), integer()) -> integer().
xa_std_parse_fixnum(S, Idx, End, Acc) ->
    case (Idx >= End) of
        true -> Acc;
        false ->
            D = al_wrap((al_at(S, Idx) - 48)),
            case ((D >= 0) andalso (D =< 9)) of
                true -> xa_std_parse_fixnum(S, al_wrap((Idx + 1)), End, al_wrap((al_wrap((Acc * 10)) + D)));
                false -> -1
            end
    end.

%% Converts an atom span with zero heap allocation for t, nil, +, -, and <=18-digit fixnums.
xa_std_parse_atom(S, Idx, End, Cc) ->
    N = al_wrap((End - Idx)),
    case ((Cc >= 48) andalso (Cc =< 57)) of
        true -> case (N =:= 1) of
            true -> al_wrap((Cc - 48));
            false -> case (N =< 18) of
                true -> V = xa_std_parse_fixnum(S, al_wrap((Idx + 1)), End, al_wrap((Cc - 48))),
                case (V >= 0) of
                    true -> V;
                    false ->
                        Text = al_sub(S, Idx, End),
                        case al_truthy(xa_std_fl_lit_p(Text)) of
                            true -> xa_std_f64_parse(Text);
                            false -> al_sym(Text)
                        end
                end;
                false -> Text_1 = al_sub(S, Idx, End),
                case al_truthy(xa_std_is_int_str(Text_1)) of
                    true -> al_int(Text_1);
                    false -> case al_truthy(xa_std_fl_lit_p(Text_1)) of
                        true -> xa_std_f64_parse(Text_1);
                        false -> al_sym(Text_1)
                    end
                end
            end
        end;
        false -> case (Cc =:= 45) of
            true -> case (N =:= 1) of
                true -> '-';
                false -> case (N =< 19) of
                    true -> V_1 = xa_std_parse_fixnum(S, al_wrap((Idx + 1)), End, 0),
                    case (V_1 >= 0) of
                        true -> al_wrap((0 - V_1));
                        false ->
                            Text_2 = al_sub(S, Idx, End),
                            case al_truthy(xa_std_fl_lit_p(Text_2)) of
                                true -> xa_std_f64_parse(Text_2);
                                false -> al_sym(Text_2)
                            end
                    end;
                    false -> Text_3 = al_sub(S, Idx, End),
                    case al_truthy(xa_std_is_int_str(Text_3)) of
                        true -> al_int(Text_3);
                        false -> case al_truthy(xa_std_fl_lit_p(Text_3)) of
                            true -> xa_std_f64_parse(Text_3);
                            false -> al_sym(Text_3)
                        end
                    end
                end
            end;
            false -> case ((N =:= 1) andalso ((Cc =:= 116) orelse (Cc =:= 84))) of
                true -> true;
                false -> case ((N =:= 3) andalso
                    ((Cc =:= 110) orelse (Cc =:= 78)) andalso
                    al_truthy(begin
                        C1 = al_at(S, al_wrap((Idx + 1))),
                        C2 = al_at(S, al_wrap((Idx + 2))),
                        (((C1 =:= 105) orelse (C1 =:= 73)) andalso ((C2 =:= 108) orelse (C2 =:= 76)))
                    end)) of
                    true -> nil;
                    false -> case (Cc =:= 43) of
                        true -> case (N =:= 1) of
                            true -> '+';
                            false ->
                                Text_4 = al_sub(S, Idx, End),
                                case al_truthy(xa_std_fl_lit_p(Text_4)) of
                                    true -> xa_std_f64_parse(Text_4);
                                    false -> al_sym(Text_4)
                                end
                        end;
                        false -> case ((N =:= 1) andalso (Cc =:= 46)) of
                            true -> xa_std_dot_marker();
                            false -> al_sym(al_sub(S, Idx, End))
                        end
                    end
                end
            end
        end
    end.

%% Wraps a datum in accumulated reader-prefix symbols (quote/quasiquote/unquote*) from innermost out.
xa_std_wrap_quotes(Val, Pfxs) ->
    case (Pfxs =:= nil orelse Pfxs =:= []) of
        true -> Val;
        false -> xa_std_wrap_quotes([al_car(Pfxs), Val], al_cdr(Pfxs))
    end.

%% A bare unescaped "." token is read as the dotted-pair marker: an f64 NaN, a value no other token can produce (there is
%% no NaN literal). Where it is not the penultimate item of a list it turns back into the symbol '.; the quoted token
%% |.| and (quote .) are ordinary symbols and never mark a dot.
xa_std_dot_marker() ->
    (0.0 / 0.0).

%% Identifies the NaN dotted-pair sentinel via x != x (unique because NaN has no reader literal).
xa_std_dot_p(X) ->
    case is_float(X) of
        true -> (not (X == X));
        false -> nil
    end.

%% Restores a dotted-pair sentinel to the ordinary symbol '. when not acting as a cons separator.
xa_std_undot(X) ->
    case al_truthy(xa_std_dot_p(X)) of
        true -> '.';
        false -> X
    end.

%% Reverses accumulated frame elements into forward order while turning any stray dot sentinels into '.
xa_std_fix_dots(Ritems, Acc) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> Acc;
        false -> xa_std_fix_dots(al_cdr(Ritems), al_cons(xa_std_undot(al_car(Ritems)), Acc))
    end.

%% Folds reversed head items onto an explicit dotted tail while normalizing any stray dot sentinels.
xa_std_build_list_rev(Ritems, Acc) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> Acc;
        false -> xa_std_build_list_rev(al_cdr(Ritems), al_cons(xa_std_undot(al_car(Ritems)), Acc))
    end.

%% Checks whether a reversed frame has >= 3 items with a bare dot sentinel in penultimate position.
xa_std_dot_penult_p(Ritems) ->
    case (is_list(Ritems) andalso Ritems =/= []) of
        true ->
            case al_pairp(al_cdr(Ritems)) of
                true ->
                    case al_pairp(al_cdr(al_cdr(Ritems))) of
                        true ->
                            xa_std_dot_p(al_nth(1, Ritems));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Closes a (...) frame into a dotted pair list when penultimate is a bare dot, else a proper list.
xa_std_close_list(Ritems) ->
    case al_truthy(xa_std_dot_penult_p(Ritems)) of
        true -> xa_std_build_list_rev(al_cdr(al_cdr(Ritems)), xa_std_undot(al_car(Ritems)));
        false -> xa_std_fix_dots(Ritems, nil)
    end.

%% Closes a vector after the caller has rejected dotted-pair syntax.
% -spec xa_std_close_vec(list()) -> any().
xa_std_close_vec(Items) ->
    al_apply(vec, xa_std_fix_dots(Items, nil)).

%% Constructs the active frame's value: dot-free frames use native reverse directly without scanning for sentinels.
% -spec xa_std_close_frame(integer(), list()) -> any().
xa_std_close_frame(Kind, Items) ->
    case (Kind =:= 1) of
        true -> lists:reverse(Items);
        false -> case (Kind =:= 2) of
            true -> al_apply(vec, lists:reverse(Items));
            false -> case (Kind =:= 5) of
                true -> xa_std_close_list(Items);
                false -> xa_std_close_vec(Items)
            end
        end
    end.

%% Finalizes the top-level frame or reports an unmatched opening delimiter or prefix.
% -spec xa_std_parse_end(any(), any(), any()) -> {atom(), any()}.
xa_std_parse_end(Items, Pfx, Parents) ->
    case ((not (Parents =:= nil orelse Parents =:= [])) orelse (not (Pfx =:= nil orelse Pfx =:= []))) of
        true -> al_vec([err, "Unclosed '(' or '#(' or dangling quote"]);
        false -> al_vec([ok, xa_std_fix_dots(Items, nil)])
    end.

%% Wraps pending prefixes and adds a non-dot value to the current frame (kept for bootstrap stdlib parity).
% -spec xa_std_attach(any(), string(), integer(), integer(), any(), any(), integer(), any()) -> {atom(), any()}.
xa_std_attach(Val, S, Idx, N, Items, Pfx, Kind, Parents) ->
    V = case (Pfx =:= nil orelse Pfx =:= []) of
        true -> Val;
        false -> xa_std_wrap_quotes(Val, Pfx)
    end,
    xa_std_parse_loop(S, Idx, N, al_cons(V, Items), nil, Kind, Parents).

%% Closes the active frame (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
% -spec xa_std_parse_rparen(string(), integer(), integer(), any(), any(), integer(), any()) -> {atom(), any()}.
xa_std_parse_rparen(S, Idx, N, Items, Pfx, Kind, Parents) ->
    case (Parents =:= nil orelse Parents =:= []) of
        true -> xa_std_tok_loop(S, Idx, N, "Unexpected ')'");
        false -> case (not (Pfx =:= nil orelse Pfx =:= [])) of
            true -> xa_std_tok_loop(S, Idx, N, "Dangling quote before ')'");
            false -> case ((Kind =:= 6) andalso al_truthy(xa_std_dot_penult_p(Items))) of
                true -> xa_std_tok_loop(S, Idx, N, "Dotted pair syntax not allowed inside vector literal");
                false -> Val = xa_std_close_frame(Kind, Items),
                Parent = al_car(Parents),
                Head = al_car(Parent),
                Ppfx = al_cdr(Parent),
                V = case (Ppfx =:= nil orelse Ppfx =:= []) of
                    true -> Val;
                    false -> xa_std_wrap_quotes(Val, Ppfx)
                end,
                xa_std_parse_loop(S, Idx, N, al_cons(V, al_cdr(Head)), nil, al_car(Head), al_cdr(Parents))
            end
        end
    end.

%% Reads an escaped string or symbol (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
% -spec xa_std_parse_delimited(string(), integer(), integer(), any(), any(), integer(), any(), integer()) -> {atom(), any()}.
xa_std_parse_delimited(S, Idx, N, Items, Pfx, Kind, Parents, Cc) ->
    {values, Nidx, Sv} = xa_std_read_delimited(S, Idx, N, Cc),
    case (Nidx =:= nil orelse Nidx =:= []) of
        true -> al_vec([err, Sv]);
        false ->
            Val = case (Cc =:= 124) of
                true -> al_sym(Sv);
                false -> Sv
            end,
            V = case (Pfx =:= nil orelse Pfx =:= []) of
                true -> Val;
                false -> xa_std_wrap_quotes(Val, Pfx)
            end,
            xa_std_parse_loop(S, Nidx, N, al_cons(V, Items), nil, Kind, Parents)
    end.

%% Reads directly into reversed frame elements; bit 2 of kind marks frames containing a bare '.' sentinel.
%% Strictly self-tail-recursive so Wasm32 `--wasm-no-tail-call` parses arbitrarily large inputs in O(1) stack.
% -spec xa_std_parse_loop(string(), integer(), integer(), any(), any(), integer(), any()) -> {atom(), any()}.
xa_std_parse_loop(S, Idx, N, Items, Pfx, Kind, Parents) ->
    Idx_1 = xa_std_skip_ws(S, Idx, N),
    case (Idx_1 >= N) of
        true ->
            case ((Parents =:= nil orelse Parents =:= []) andalso
                (Pfx =:= nil orelse Pfx =:= []) andalso
                (Kind =:= 0)) of
                true -> al_vec([ok, lists:reverse(Items)]);
                false -> xa_std_parse_end(Items, Pfx, Parents)
            end;
        false ->
            Cc = al_at(S, Idx_1),
            Next = al_wrap((Idx_1 + 1)),
            case (Cc =:= 40) of
                true -> xa_std_parse_loop(S, Next, N, nil, nil, 1, al_cons(al_cons(al_cons(Kind, Items), Pfx), Parents));
                false -> case (Cc =:= 41) of
                    true -> case (Parents =:= nil orelse Parents =:= []) of
                        true -> xa_std_tok_loop(S, Next, N, "Unexpected ')'");
                        false -> case (not (Pfx =:= nil orelse Pfx =:= [])) of
                            true -> xa_std_tok_loop(S, Next, N, "Dangling quote before ')'");
                            false -> case ((Kind =:= 6) andalso al_truthy(xa_std_dot_penult_p(Items))) of
                                true -> xa_std_tok_loop(S, Next, N, "Dotted pair syntax not allowed inside vector literal");
                                false -> Val = xa_std_close_frame(Kind, Items),
                                Parent = al_car(Parents),
                                Head = al_car(Parent),
                                Ppfx = al_cdr(Parent),
                                V = case (Ppfx =:= nil orelse Ppfx =:= []) of
                                    true -> Val;
                                    false -> xa_std_wrap_quotes(Val, Ppfx)
                                end,
                                xa_std_parse_loop(S, Next, N, al_cons(V, al_cdr(Head)), nil, al_car(Head), al_cdr(Parents))
                            end
                        end
                    end;
                    false -> case (Cc =:= 59) of
                        true -> xa_std_parse_loop(S, xa_std_skip_comment(S, Next, N), N, Items, Pfx, Kind, Parents);
                        false -> case ((Cc =:= 35) andalso (Next < N) andalso (al_at(S, Next) =:= 40)) of
                            true -> xa_std_parse_loop(
                                S,
                                al_wrap((Next + 1)),
                                N,
                                nil,
                                nil,
                                2,
                                al_cons(al_cons(al_cons(Kind, Items), Pfx), Parents)
                            );
                            false -> case (Cc =:= 39) of
                                true -> xa_std_parse_loop(S, Next, N, Items, al_cons(quote, Pfx), Kind, Parents);
                                false -> case (Cc =:= 96) of
                                    true -> xa_std_parse_loop(S, Next, N, Items, al_cons(quasiquote, Pfx), Kind, Parents);
                                    false -> case (Cc =:= 44) of
                                        true -> case ((Next < N) andalso (al_at(S, Next) =:= 64)) of
                                            true -> xa_std_parse_loop(S, al_wrap((Next + 1)), N, Items, al_cons('unquote-splicing', Pfx), Kind, Parents);
                                            false -> xa_std_parse_loop(S, Next, N, Items, al_cons(unquote, Pfx), Kind, Parents)
                                        end;
                                        false -> case ((Cc =:= 34) orelse (Cc =:= 124)) of
                                            true -> {values, Nidx, Sv} = xa_std_read_delimited(S, Next, N, Cc),
                                            case (Nidx =:= nil orelse Nidx =:= []) of
                                                true -> al_vec([err, Sv]);
                                                false ->
                                                    Val_1 = case (Cc =:= 124) of
                                                        true -> al_sym(Sv);
                                                        false -> Sv
                                                    end,
                                                    V_1 = case (Pfx =:= nil orelse Pfx =:= []) of
                                                        true -> Val_1;
                                                        false -> xa_std_wrap_quotes(Val_1, Pfx)
                                                    end,
                                                    xa_std_parse_loop(S, Nidx, N, al_cons(V_1, Items), nil, Kind, Parents)
                                            end;
                                            false -> End = xa_std_scan_atom(S, Next, N),
                                            case ((End =:= Next) andalso (Cc =:= 46)) of
                                                true ->
                                                    case (Pfx =:= nil orelse Pfx =:= []) of
                                                        true -> xa_std_parse_loop(S, End, N, al_cons(xa_std_dot_marker(), Items), nil, (Kind bor 4), Parents);
                                                        false -> xa_std_parse_loop(S, End, N, al_cons(xa_std_wrap_quotes('.', Pfx), Items), nil, Kind, Parents)
                                                    end;
                                                false ->
                                                    Val_2 = xa_std_parse_atom(S, Idx_1, End, Cc),
                                                    V_2 = case (Pfx =:= nil orelse Pfx =:= []) of
                                                        true -> Val_2;
                                                        false -> xa_std_wrap_quotes(Val_2, Pfx)
                                                    end,
                                                    xa_std_parse_loop(S, End, N, al_cons(V_2, Items), nil, Kind, Parents)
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

%% Pure shared reader core, skipping a line-0 shebang and returning #(ok forms) or #(err msg).
% -spec xa_std_parse_lisp_try(any()) -> {atom(), any()}.
xa_std_parse_lisp_try(Src) ->
    N = al_len(Src),
    Start = case ((N >= 2) andalso al_truthy(string_eq_at(Src, 0, "#!"))) of
        true -> xa_std_tok_comment(Src, 2, N);
        false -> 0
    end,
    xa_std_parse_loop(Src, Start, N, nil, nil, 0, nil).

%% Tail-recursive Lisp reader that raises the shared reader's syntax diagnostic.
% -spec xa_std_parse_lisp(any()) -> list().
xa_std_parse_lisp(Src) ->
    R = xa_std_parse_lisp_try(Src),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> error(al_at(R, 1))
    end.

%% ---- Symbol printing: |bars| only when the plain name would not read back as the same symbol ----
%% A plain symbol prints as its name. A name that is empty, "nil", integer-like (xa-std-is-int-str), float-like (xa-std-fl-lit-p), ".",
%% starts with "#", or contains whitespace / ( ) ; ' " ` , | \ prints as |name| with "|" and "\" escaped
%% as \| and \\ (every other byte raw). Both readers read |...| (at the start of a token) as that symbol.
%% Tests whether a byte requires bar quoting, using the same delimiter set as the reader.
xa_std_sym_bad_char(Cc) ->
    case xa_std_is_delim(Cc) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Cc =:= 124) orelse (Cc =:= 92))
    end.

%% Scans a symbol's bytes to detect any character that forces |...| bar-quoting.
xa_std_sym_scan(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_std_sym_bad_char(al_at(S, I))) of
            true -> true;
            false -> xa_std_sym_scan(S, (I + 1), N)
        end
    end.

%% Decides whether a symbol must print with bars to round-trip as a symbol.
xa_std_sym_needs_bar(S) ->
    N = al_len(S),
    Cc = case (N =:= 0) of
        true -> 0;
        false -> al_at(S, 0)
    end,
    case (N =:= 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Cc =:= 35) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case ((Cc =:= 46) andalso (N =:= 1)) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (S =:= "nil") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case case ((Cc =:= 45) orelse (Cc =:= 43) orelse ((Cc >= 48) andalso (Cc =< 57))) of
                                        true ->
                                            case xa_std_is_int_str(S) of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    xa_std_fl_lit_p(S)
                                            end;
                                        false -> nil
                                    end of
                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                        _ ->
                                            xa_std_sym_scan(S, 0, N)
                                    end
                            end
                    end
            end
    end.

%% Scans ahead inside a bar-quoted symbol name to the next '|' or '\' requiring a backslash escape.
xa_std_sym_bar_run(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 124) orelse (Cc =:= 92)) of
                true -> I;
                false -> xa_std_sym_bar_run(S, (I + 1), N)
            end
    end.

%% Wraps a symbol name in |...| while escaping only '|' and '\' and slicing plain spans verbatim.
xa_std_sym_bar_esc(S, I, N, Acc) ->
    E = xa_std_sym_bar_run(S, I, N),
    Acc2 = case (E > I) of
        true -> al_cons(al_sub(S, I, E), Acc);
        false -> Acc
    end,
    case (E >= N) of
        true -> xa_std_join_rev(al_cons("|", Acc2));
        false ->
            xa_std_sym_bar_esc(
                S,
                (E + 1),
                N,
                al_cons(case (al_at(S, E) =:= 124) of
                    true -> "\\|";
                    false -> "\\\\"
                end, Acc2)
            )
    end.

%% Returns a symbol's round-trip-safe printed form, bar-quoting only when plain syntax would misparse.
xa_std_sym_repr(S) ->
    case al_truthy(xa_std_sym_needs_bar(S)) of
        true -> xa_std_sym_bar_esc(S, 0, al_len(S), ["|"]);
        false -> S
    end.

%% ---- exact big-integer helper for the f64 parser fallback (f64 -> text is native: Ryu in the runtime, rt_ryu) ----
%% Tail-recursive exponentiation by squaring for exact BigInt powers of 2 and 10.
xa_std_pow(B, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> case (al_mod(N, 2) =:= 1) of
            true -> xa_std_pow((B * B), al_div(N, 2), (Acc * B));
            false -> xa_std_pow((B * B), al_div(N, 2), Acc)
        end
    end.

%% Returns exact 2^64 as an f64 for 64-bit exponent steps in xa-std-f64-ldexp.
xa_std_f_two64() ->
    (4294967296.0 * 4294967296.0).

%% ---- string -> f64, correctly rounded (nearest, ties to even): the exact fallback of the f64 parser. The runtime's fast
%% path handles <= 15 digits with |exponent| <= 22; everything else goes to the native Eisel-Lemire (rt_el_scan), which
%% hands the rare undecided cases (subnormals, values within rounding distance of a halfway point) here through the
%% hook xfn___xa_f64_parse ----
%% Computes the bit-length of a positive integer one bit at a time once below 2^64.
xa_std_bitlen_lo(N, Acc) ->
    case (N < 1) of
        true -> Acc;
        false -> xa_std_bitlen_lo(al_div(N, 2), (Acc + 1))
    end.

%% Computes exact BigInt bit-length in 64-bit chunks before falling through to xa-std-bitlen-lo.
xa_std_bitlen(N, Acc, P64) ->
    case (N >= P64) of
        true -> xa_std_bitlen(al_div(N, P64), (Acc + 64), P64);
        false -> xa_std_bitlen_lo(N, Acc)
    end.

%% Scales an exact ratio (num/den) by 2^k, shifting numerator for k >= 0 or denominator for k < 0.
% -spec xa_std_nd_scaled(any(), any(), integer()) -> {any(), any()}.
xa_std_nd_scaled(Num, Den, K) ->
    case (K >= 0) of
        true -> {values, (Num * xa_std_pow(2, K, 1)), Den};
        false -> {values, Num, (Den * xa_std_pow(2, (0 - K), 1))}
    end.

%% Multiplies an f64 by 2^(-k) using exact power-of-two steps (2^64 and 2) without introducing rounding error.
xa_std_f64_ldexp(X, K) ->
    case (K >= 64) of
        true -> xa_std_f64_ldexp((X / xa_std_f_two64()), (K - 64));
        false -> case (K >= 1) of
            true -> xa_std_f64_ldexp((X / 2.0), (K - 1));
            false -> case (K =< -64) of
                true -> xa_std_f64_ldexp((X * xa_std_f_two64()), (K + 64));
                false -> case (K =< -1) of
                    true -> xa_std_f64_ldexp((X * 2.0), (K + 1));
                    false -> X
                end
            end
        end
    end.

%% Scales the rounded 53-bit significand q by 2^(-k) and applies sign, overflowing to +-inf past 2^1024.
xa_std_f64_build(Q, K, Neg) ->
    X = case ((xa_std_bitlen_lo(Q, 0) - K) > 1024) of
        true -> al_f64("inf");
        false -> xa_std_f64_ldexp(al_f64(Q), K)
    end,
    case al_truthy(Neg) of
        true -> (X * -1.0);
        false -> X
    end.

%% Rounds exact scaled ratio (num/den)*2^k via IEEE-754 nearest-even before assembling the f64.
% -spec xa_std_f64_round(any(), any(), integer(), any()) -> any().
xa_std_f64_round(Num, Den, K, Neg) ->
    {values, Nn, Dd} = xa_std_nd_scaled(Num, Den, K),
    Q = al_div(Nn, Dd),
    R2 = (al_mod(Nn, Dd) * 2),
    xa_std_f64_build(
        case (R2 > Dd) of
            true -> (Q + 1);
            false -> case (R2 < Dd) of
                true -> Q;
                false -> case (al_mod(Q, 2) =:= 1) of
                    true -> (Q + 1);
                    false -> Q
                end
            end
        end,
        K,
        Neg
    ).

%% Picks the binary shift placing num/den into the 53-bit normal significand band (clamping at subnormal 1074).
xa_std_f64_from_ratio(Num, Den, Neg) ->
    P64 = xa_std_pow(2, 64, 1),
    K0 = (52 - (xa_std_bitlen(Num, 0, P64) - xa_std_bitlen(Den, 0, P64))),
    {values, Nn, Dd} = xa_std_nd_scaled(Num, Den, K0),
    K1 = case (al_div(Nn, Dd) < 4503599627370496) of
        true -> (K0 + 1);
        false -> K0
    end,
    xa_std_f64_round(
        Num,
        Den,
        case (K1 > 1074) of
            true -> 1074;
            false -> K1
        end,
        Neg
    ).

%% Converts decimal d * 10^e to f64, short-circuiting guaranteed overflow/underflow before exact BigInt scaling.
xa_std_f64_conv(D, E, L, Neg) ->
    case (((L - 1) + E) >= 309) of
        true -> case al_truthy(Neg) of
            true -> al_f64("-inf");
            false -> al_f64("inf")
        end;
        false -> case ((L + E) =< -326) of
            true -> case al_truthy(Neg) of
                true -> (0.0 * -1.0);
                false -> 0.0
            end;
            false -> case (E >= 0) of
                true -> xa_std_f64_from_ratio((D * xa_std_pow(10, E, 1)), 1, Neg);
                false -> xa_std_f64_from_ratio(D, xa_std_pow(10, (0 - E), 1), Neg)
            end
        end
    end.

%% Advances past leading ASCII whitespace before parsing an f64 string.
xa_std_f64_skipws(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 9) orelse (C =:= 10) orelse (C =:= 13)) of
                true -> xa_std_f64_skipws(S, (I + 1), N);
                false -> I
            end
    end.

%% Scans a maximal contiguous run of ASCII decimal digits and returns the stopping index.
xa_std_f64_scan_digits(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xa_std_f64_scan_digits(S, (I + 1), N);
                false -> I
            end
    end.

%% Parses an unsigned exponent, saturating past 10^14 to avoid huge BigInt exponents while preserving overflow/underflow.
xa_std_f64_exp_val(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true ->
                    xa_std_f64_exp_val(
                        S,
                        (I + 1),
                        N,
                        case (Acc > 100000000000000) of
                            true -> Acc;
                            false -> ((Acc * 10) + (C - 48))
                        end
                    );
                false -> Acc
            end
    end.

%% Parses an optional signed [eE][+-]?DIGITS exponent suffix, returning 0 if absent.
xa_std_f64_exp(S, I, N) ->
    case ((I < N) andalso ((al_at(S, I) =:= 101) orelse (al_at(S, I) =:= 69))) of
        true ->
            C = case ((I + 1) < N) of
                true -> al_at(S, (I + 1));
                false -> 0
            end,
            case (C =:= 45) of
                true -> (0 - xa_std_f64_exp_val(S, (I + 2), N, 0));
                false -> case (C =:= 43) of
                    true -> xa_std_f64_exp_val(S, (I + 2), N, 0);
                    false -> xa_std_f64_exp_val(S, (I + 1), N, 0)
                end
            end;
        false -> 0
    end.

%% Advances past leading '0' characters in the concatenated decimal significand.
xa_std_f64_lead0(S, I, N) ->
    case ((I < N) andalso (al_at(S, I) =:= 48)) of
        true -> xa_std_f64_lead0(S, (I + 1), N);
        false -> I
    end.

%% Checks whether any truncated trailing digit is nonzero to compute the sticky rounding digit.
xa_std_f64_any_nz(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_at(S, I) =:= 48) of
            true -> xa_std_f64_any_nz(S, (I + 1), N);
            false -> true
        end
    end.

%% Normalizes decimal significand digits (preserving -0.0) and truncates past 800 digits with a sticky digit.
xa_std_f64_from_digits(All, F, Ex, Neg) ->
    Nl = al_len(All),
    Z = xa_std_f64_lead0(All, 0, Nl),
    case (Z >= Nl) of
        true ->
            case al_truthy(Neg) of
                true -> (0.0 * -1.0);
                false -> 0.0
            end;
        false ->
            Sig = (Nl - Z),
            case (Sig > 800) of
                true ->
                    D = al_int((al_sub(All, Z, (Z + 800)) ++ case al_truthy(xa_std_f64_any_nz(All, (Z + 800), Nl)) of
    true -> "1";
    false -> "0"
end)),
                    xa_std_f64_conv(D, ((Ex - F) + (Sig - 801)), 801, Neg);
                false -> xa_std_f64_conv(al_int(al_sub(All, Z, Nl)), (Ex - F), Sig, Neg)
            end
    end.

%% Exact round-to-nearest-even decimal string to f64 parser backing parse-lisp and runtime hook xfn___xa_f64_parse.
xa_std_f64_parse(S) ->
    N = al_len(S),
    I0 = xa_std_f64_skipws(S, 0, N),
    C0 = case (I0 < N) of
        true -> al_at(S, I0);
        false -> 0
    end,
    I1 = case ((C0 =:= 45) orelse (C0 =:= 43)) of
        true -> (I0 + 1);
        false -> I0
    end,
    E1 = xa_std_f64_scan_digits(S, I1, N),
    Dot = ((E1 < N) andalso (al_at(S, E1) =:= 46)),
    E2 = case al_truthy(Dot) of
        true -> xa_std_f64_scan_digits(S, (E1 + 1), N);
        false -> E1
    end,
    Fs = case al_truthy(Dot) of
        true -> al_sub(S, (E1 + 1), E2);
        false -> ""
    end,
    xa_std_f64_from_digits(
        (al_sub(S, I1, E1) ++ Fs),
        al_len(Fs),
        xa_std_f64_exp(S, E2, N),
        ((C0 =:= 45) andalso ((E1 > I1) orelse (E2 > (E1 + 1))))
    ).

%% Maps a 4-bit nibble (0..15) to its lowercase hex digit for JSON \u00xx escapes.
xa_std_jx_hex(D) ->
    al_sub("0123456789abcdef", D, al_wrap((D + 1))).

%% Encodes a single byte as a JSON \u00xx escape sequence.
xa_std_jx_u00(C) ->
    ("\\u00" ++ (xa_std_jx_hex((C bsr 4)) ++ xa_std_jx_hex((C band 15)))).

%% Tests whether byte i is a valid UTF-8 continuation byte (0x80..0xBF).
xa_std_jx_cont(S, I, N) ->
    case (I < N) of
        true ->
            B = al_at(S, I),
            ((B >= 128) andalso (B < 192));
        false -> nil
    end.

%% Checks that byte i is in bounds and within [lo, hi] for UTF-8 boundary validation.
xa_std_jx_in(S, I, N, Lo, Hi) ->
    case (I < N) of
        true ->
            B = al_at(S, I),
            ((B >= Lo) andalso (B =< Hi));
        false -> nil
    end.

%% Validates a 4-byte UTF-8 sequence (0xF0..0xF4), rejecting overlong encodings and > U+10FFFF.
xa_std_jx_seq4(S, I, N, C) ->
    case al_truthy(case (C =:= 240) of
        true -> xa_std_jx_in(S, al_wrap((I + 1)), N, 144, 191);
        false -> case (C =:= 244) of
            true -> xa_std_jx_in(S, al_wrap((I + 1)), N, 128, 143);
            false -> xa_std_jx_cont(S, al_wrap((I + 1)), N)
        end
    end) of
        true ->
            case al_truthy(xa_std_jx_cont(S, al_wrap((I + 2)), N)) of
                true ->
                    xa_std_jx_cont(S, al_wrap((I + 3)), N);
                false -> nil
            end;
        false -> nil
    end.

%% Validates a 3-byte UTF-8 sequence (0xE0..0xEF), rejecting overlong encodings and UTF-16 surrogates.
xa_std_jx_seq3(S, I, N, C) ->
    case (C =:= 224) of
        true -> case al_truthy(xa_std_jx_in(S, al_wrap((I + 1)), N, 160, 191)) of
            true ->
                xa_std_jx_cont(S, al_wrap((I + 2)), N);
            false -> nil
        end;
        false -> case (C =:= 237) of
            true -> case al_truthy(xa_std_jx_in(S, al_wrap((I + 1)), N, 128, 159)) of
                true ->
                    xa_std_jx_cont(S, al_wrap((I + 2)), N);
                false -> nil
            end;
            false -> case al_truthy(xa_std_jx_cont(S, al_wrap((I + 1)), N)) of
                true ->
                    xa_std_jx_cont(S, al_wrap((I + 2)), N);
                false -> nil
            end
        end
    end.

%% Returns the byte width (2, 3, or 4) of a valid multi-byte UTF-8 sequence at i, or 0 if invalid.
xa_std_jx_seq(S, I, N, C) ->
    case ((C >= 194) andalso (C =< 223)) of
        true -> case al_truthy(xa_std_jx_cont(S, al_wrap((I + 1)), N)) of
            true -> 2;
            false -> 0
        end;
        false -> case ((C >= 224) andalso (C =< 239)) of
            true -> case al_truthy(xa_std_jx_seq3(S, I, N, C)) of
                true -> 3;
                false -> 0
            end;
            false -> case ((C >= 240) andalso (C =< 244) andalso al_truthy(xa_std_jx_seq4(S, I, N, C))) of
                true -> 4;
                false -> 0
            end
        end
    end.

%% Escapes JSON-special ASCII bytes and control characters (< 0x20) while passing printable ASCII raw.
xa_std_jx_ascii(S, I, C) ->
    case (C =:= 34) of
        true -> "\\\"";
        false -> case (C =:= 92) of
            true -> "\\\\";
            false -> case (C =:= 10) of
                true -> "\\n";
                false -> case (C =:= 13) of
                    true -> "\\r";
                    false -> case (C =:= 9) of
                        true -> "\\t";
                        false -> case (C < 32) of
                            true -> xa_std_jx_u00(C);
                            false -> al_sub(S, I, al_wrap((I + 1)))
                        end
                    end
                end
            end
        end
    end.

%% Scans a run of ordinary ASCII for the compiler's JSON writer, outside the embedded stdlib interface.
% -spec xa_json_ascii_end(string(), integer(), integer()) -> integer().
xa_json_ascii_end(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            C = al_at(S, I),
            case ((C < 32) orelse (C >= 128) orelse (C =:= 34) orelse (C =:= 92)) of
                true -> I;
                false -> xa_json_ascii_end(S, al_wrap((I + 1)), N)
            end
    end.

%% Walks string bytes, preserving valid multi-byte UTF-8 and escaping control or invalid bytes as \u00xx.
xa_std_jx_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> xa_std_join_rev(Acc);
        false ->
            C = al_at(S, I),
            case ((C >= 32) andalso (C < 128) andalso (not (C =:= 34)) andalso (not (C =:= 92))) of
                true -> End = xa_json_ascii_end(S, al_wrap((I + 1)), N),
                xa_std_jx_loop(S, End, N, al_cons(al_sub(S, I, End), Acc));
                false -> case (C < 128) of
                    true -> xa_std_jx_loop(S, al_wrap((I + 1)), N, al_cons(xa_std_jx_ascii(S, I, C), Acc));
                    false -> K = xa_std_jx_seq(S, I, N, C),
                    case (K > 0) of
                        true -> xa_std_jx_loop(S, al_wrap((I + K)), N, al_cons(al_sub(S, I, al_wrap((I + K))), Acc));
                        false -> xa_std_jx_loop(S, al_wrap((I + 1)), N, al_cons(xa_std_jx_u00(C), Acc))
                    end
                end
            end
    end.

%% Serializes an Alien string as a double-quoted, UTF-8-safe JSON string literal.
xa_std_json_str(S) ->
    ("\"" ++ (xa_std_jx_loop(S, 0, al_len(S), nil) ++ "\"")).

%% --- map-keys canonical order -------------------------------------------------------------------------------------
%% (map-keys m) hands the raw HAMT key list (whose order depends on the per-process hash seed) to xa-std-sort-keys
%% through the runtime hook xfn___xa_sort_keys. Canonical order: integers (fixnum/BigInt, numeric), f64 (numeric,
%% -0.0 before +0.0, NaN last), strings (bytewise), symbols (by name, bytewise), nil, pairs (car then cdr), vectors
%% (length, then elements), maps (size, then sorted key list, then values in that key order), slices (bytes), i64-vecs
%% (length, then elements), f64-vecs (11), f32-vecs (12), i32-vecs (13), u8-vecs (14) by kind rank, length, then
%% elements, and every other handle (pids, futures, closures) at rank 10 by printed form. Note: pure Lisp here has no
%% f64->bits builtin, so distinct NaN payloads and closures with identical printed forms tie; Stage-0 VM orders f64/NaN
%% ties by raw IEEE bits and handle ties by stable per-object ID.
%% Identifies an f64-vec by its "#<f64-vec:" printed prefix where no dedicated Lisp predicate exists.
xa_std_f64v_name_p(S) ->
    case (al_len(S) >= 10) of
        true -> (al_sub(S, 0, 10) =:= "#<f64-vec:");
        false -> nil
    end.

%% Classifies remaining types without fast predicates (slices, packed typed vectors, handles, f64) via format-sexp.
xa_std_kr_tail(V) ->
    S = format_sexp(V),
    C = al_at(S, 0),
    N = al_len(S),
    case (C =:= 34) of
        true -> 8;
        false -> case (C =:= 35) of
            true -> case al_truthy(xa_std_f64v_name_p(S)) of
                true -> 11;
                false -> case ((N >= 10) andalso (al_sub(S, 0, 10) =:= "#<f32-vec:")) of
                    true -> 12;
                    false -> case ((N >= 10) andalso (al_sub(S, 0, 10) =:= "#<i32-vec:")) of
                        true -> 13;
                        false -> case ((N >= 9) andalso (al_sub(S, 0, 9) =:= "#<u8-vec:")) of
                            true -> 14;
                            false -> 10
                        end
                    end
                end
            end;
            false -> 1
        end
    end.

%% Assigns each Alien value its canonical type rank (0..14) for deterministic map-keys ordering.
xa_std_kr(V) ->
    case is_list(V) of
        true -> 2;
        false -> case is_number(V) of
            true -> 0;
            false -> case is_atom(V) of
                true -> 3;
                false -> case (V =:= nil orelse V =:= []) of
                    true -> 4;
                    false -> case (is_list(V) andalso V =/= []) of
                        true -> 5;
                        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                            true -> 6;
                            false -> case is_map(V) of
                                true -> 7;
                                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                    true -> 9;
                                    false -> xa_std_kr_tail(V)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Three-way numeric comparator (-1, 0, 1) for exact integers (fixnums and BigInts).
xa_std_cmp_num(A, B) ->
    case (A < B) of
        true -> -1;
        false -> case (A > B) of
            true -> 1;
            false -> 0
        end
    end.

%% Total three-way f64 order placing -0.0 before +0.0 (via reciprocal sign) and NaN last.
xa_std_cmp_f64(A, B) ->
    case (A < B) of
        true -> -1;
        false -> case (A > B) of
            true -> 1;
            false -> case (A == B) of
                true -> case (A == 0.0) of
                    true ->
                        Ra = (1.0 / A),
                        Rb = (1.0 / B),
                        case (Ra < Rb) of
                            true -> -1;
                            false -> case (Ra > Rb) of
                                true -> 1;
                                false -> 0
                            end
                        end;
                    false -> 0
                end;
                false -> case (A == A) of
                    true -> -1;
                    false -> case (B == B) of
                        true -> 1;
                        false -> 0
                    end
                end
            end
        end
    end.

%% Tail-recursive unsigned bytewise comparison over [i, lim), returning -1, 1, or 0 on tie.
xa_std_cmp_str_loop(A, B, I, Lim) ->
    case (I >= Lim) of
        true -> 0;
        false ->
            D = al_wrap((al_at(A, I) - al_at(B, I))),
            case (D =:= 0) of
                true -> xa_std_cmp_str_loop(A, B, al_wrap((I + 1)), Lim);
                false -> case (D < 0) of
                    true -> -1;
                    false -> 1
                end
            end
    end.

%% Stage-0 prefix comparator stub delegating to bytewise xa-std-cmp-str-loop (embedded stdlib uses bytes-u32-at).
xa_std_cmp_str_u32(A, B, I, Lim) ->
    xa_std_cmp_str_loop(A, B, I, Lim).

%% Unsigned bytewise three-way string comparator with eq and byte-0 fast paths.
xa_std_cmp_str(A, B) ->
    case (A =:= B) of
        true -> 0;
        false ->
            Na = al_len(A),
            Nb = al_len(B),
            case (Na > 0) of
                true -> case (Nb > 0) of
                    true ->
                        D0 = al_wrap((al_at(A, 0) - al_at(B, 0))),
                        case (D0 =:= 0) of
                            true -> Lim = case (Na < Nb) of
                                true -> Na;
                                false -> Nb
                            end,
                            C = case (Lim >= 5) of
                                true -> xa_std_cmp_str_u32(A, B, 1, Lim);
                                false -> xa_std_cmp_str_loop(A, B, 1, Lim)
                            end,
                            case (C =:= 0) of
                                true ->
                                    case (Na < Nb) of
                                        true -> -1;
                                        false -> case (Na > Nb) of
                                            true -> 1;
                                            false -> 0
                                        end
                                    end;
                                false -> C
                            end;
                            false -> case (D0 < 0) of
                                true -> -1;
                                false -> 1
                            end
                        end;
                    false -> 1
                end;
                false -> case (Nb =:= 0) of
                    true -> 0;
                    false -> -1
                end
            end
    end.

%% Element-wise integer comparator for equal-length packed integer vectors (i64/i32/u8-vec).
xa_std_pk_loop(R, A, B, I, N) ->
    case (I >= N) of
        true -> 0;
        false ->
            Va = case (R =:= 9) of
                true -> al_at(A, I);
                false -> al_at(A, I)
            end,
            Vb = case (R =:= 9) of
                true -> al_at(B, I);
                false -> al_at(B, I)
            end,
            C = xa_std_cmp_num(Va, Vb),
            case (C =:= 0) of
                true -> xa_std_pk_loop(R, A, B, al_wrap((I + 1)), N);
                false -> C
            end
    end.

%% Compares packed integer vectors by length first, then element-wise.
xa_std_pk_cmp(R, A, B) ->
    La = case (R =:= 9) of
        true -> al_len(A);
        false -> al_len(A)
    end,
    Lb = case (R =:= 9) of
        true -> al_len(B);
        false -> al_len(B)
    end,
    case (La < Lb) of
        true -> -1;
        false -> case (La > Lb) of
            true -> 1;
            false -> xa_std_pk_loop(R, A, B, 0, La)
        end
    end.

%% Dispatches same-rank comparisons for atomic ranks (int, f64, str, symbol name, nil).
xa_std_atom_cmp(R, A, B) ->
    case (R =:= 2) of
        true -> xa_std_cmp_str(A, B);
        false -> case (R =:= 0) of
            true -> xa_std_cmp_num(A, B);
            false -> case (R =:= 3) of
                true -> xa_std_cmp_str(al_str(A), al_str(B));
                false -> case (R =:= 1) of
                    true -> xa_std_cmp_f64(A, B);
                    false -> 0
                end
            end
        end
    end.

%% Pushes paired vector elements in reverse index order onto the worklist so index 0 compares first.
xa_std_push_elems(A, B, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xa_std_push_elems(A, B, al_wrap((I - 1)), al_cons(al_cons(al_at(A, I), al_at(B, I)), Acc))
    end.

%% Collects map values aligned with its sorted key list for canonical map-to-map comparison.
xa_std_map_vals(M, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_std_map_vals(M, al_cdr(Ks), al_cons(maps:get(al_car(Ks), M, nil), Acc))
    end.

%% Compares two vectors by length first, then schedules element pairs on the comparison stack.
xa_std_kcmp_vec(A, B, La, Lb, Rest) ->
    case (La < Lb) of
        true -> -1;
        false -> case (La > Lb) of
            true -> 1;
            false -> xa_std_kcmp_loop(xa_std_push_elems(A, B, al_wrap((La - 1)), Rest))
        end
    end.

%% Compares two maps by size, then by sorted key lists, then by values in that canonical key order.
xa_std_kcmp_map(A, B, Rest) ->
    La = al_len(A),
    Lb = al_len(B),
    case (La < Lb) of
        true -> -1;
        false -> case (La > Lb) of
            true -> 1;
            false -> Ka = maps:keys(A),
            Kb = maps:keys(B),
            xa_std_kcmp_loop([al_cons(Ka, Kb) | al_cons(al_cons(xa_std_map_vals(A, Ka, nil), xa_std_map_vals(B, Kb, nil)), Rest)])
        end
    end.

%% Element-wise total f64 comparator for equal-length packed float vectors (f64/f32-vec).
xa_std_fv_loop(R, A, B, I, N) ->
    case (I >= N) of
        true -> 0;
        false ->
            Va = case (R =:= 11) of
                true -> al_at(A, I);
                false -> al_at(A, I)
            end,
            Vb = case (R =:= 11) of
                true -> al_at(B, I);
                false -> al_at(B, I)
            end,
            C = xa_std_cmp_f64(Va, Vb),
            case (C =:= 0) of
                true -> xa_std_fv_loop(R, A, B, al_wrap((I + 1)), N);
                false -> C
            end
    end.

%% Compares packed float vectors by length first, then element-wise via xa-std-cmp-f64.
xa_std_fv_cmp(R, A, B) ->
    La = case (R =:= 11) of
        true -> al_len(A);
        false -> al_len(A)
    end,
    Lb = case (R =:= 11) of
        true -> al_len(B);
        false -> al_len(B)
    end,
    case (La < Lb) of
        true -> -1;
        false -> case (La > Lb) of
            true -> 1;
            false -> xa_std_fv_loop(R, A, B, 0, La)
        end
    end.

%% Compares packed numeric vectors, slices, and opaque handles, continuing the stack on ties.
xa_std_kcmp_raw(R, A, B, Rest) ->
    C = case ((R =:= 9) orelse (R =:= 13) orelse (R =:= 14)) of
        true -> xa_std_pk_cmp(R, A, B);
        false -> case ((R =:= 11) orelse (R =:= 12)) of
            true -> xa_std_fv_cmp(R, A, B);
            false -> xa_std_cmp_str(al_str(A), al_str(B))
        end
    end,
    case (C =:= 0) of
        true -> xa_std_kcmp_loop(Rest);
        false -> C
    end.

%% Expands same-rank compound keys (pair, vec, map) onto the worklist or delegates to xa-std-kcmp-raw.
xa_std_kcmp_step(R, A, B, Rest) ->
    case (R =:= 5) of
        true -> xa_std_kcmp_loop([al_cons(al_car(A), al_car(B)) | al_cons(al_cons(al_cdr(A), al_cdr(B)), Rest)]);
        false -> case (R =:= 6) of
            true -> xa_std_kcmp_vec(A, B, al_len(A), al_len(B), Rest);
            false -> case (R =:= 7) of
                true -> xa_std_kcmp_map(A, B, Rest);
                false -> xa_std_kcmp_raw(R, A, B, Rest)
            end
        end
    end.

%% Iterative worklist comparator over (a . b) pairs preventing stack overflow on deeply nested keys.
xa_std_kcmp_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> 0;
        false ->
            Pr = al_car(Stk),
            A = al_car(Pr),
            B = al_cdr(Pr),
            case (is_list(A) andalso is_list(B)) of
                true ->
                    C = xa_std_cmp_str(A, B),
                    case (C =:= 0) of
                        true -> xa_std_kcmp_loop(al_cdr(Stk));
                        false -> C
                    end;
                false ->
                    Ra = xa_std_kr(A),
                    Rb = xa_std_kr(B),
                    case (Ra < Rb) of
                        true -> -1;
                        false -> case (Ra > Rb) of
                            true -> 1;
                            false -> case (Ra < 5) of
                                true -> C_1 = xa_std_atom_cmp(Ra, A, B),
                                case (C_1 =:= 0) of
                                    true -> xa_std_kcmp_loop(al_cdr(Stk));
                                    false -> C_1
                                end;
                                false -> xa_std_kcmp_step(Ra, A, B, al_cdr(Stk))
                            end
                        end
                    end
            end
    end.

%% Each key is classified once (decorated as (rank aux . key), aux = the printed/raw bytes or the number to compare) so the
%% merge sort never re-classifies or re-prints a key; only nested elements of compound keys go through xa-std-kr.
xa_std_deco(K) ->
    R = xa_std_kr(K),
    [R | al_cons(case (R =:= 3) of
    true -> al_str(K);
    false -> case (R =:= 8) of
        true -> al_str(K);
        false -> case (R =:= 10) of
            true -> al_str(K);
            false -> K
        end
    end
end, K)].

%% Dispatches using the ranks already computed when decorating the keys.
% -spec xa_std_dcmp_aux(integer(), any(), any()) -> integer().
xa_std_dcmp_aux(R, X, Y) ->
    A = al_car(al_cdr(X)),
    B = al_car(al_cdr(Y)),
    case ((R =:= 2) orelse (R =:= 3) orelse (R =:= 8) orelse (R =:= 10)) of
        true -> xa_std_cmp_str(A, B);
        false -> case (R =:= 0) of
            true -> xa_std_cmp_num(A, B);
            false -> case (R =:= 1) of
                true -> xa_std_cmp_f64(A, B);
                false -> case (R =:= 4) of
                    true -> 0;
                    false -> xa_std_kcmp_step(R, A, B, nil)
                end
            end
        end
    end.

%% Three-way comparator on (rank aux . key) tuples comparing rank before delegating to xa-std-dcmp-aux.
xa_std_dcmp(X, Y) ->
    Rx = al_car(X),
    Ry = al_car(Y),
    case (Rx < Ry) of
        true -> -1;
        false -> case (Rx > Ry) of
            true -> 1;
            false -> xa_std_dcmp_aux(Rx, X, Y)
        end
    end.

%% Bottom-up merge sort over runs. Runs alternate direction every pass: merging ascending runs while consing yields
%% descending runs and vice versa, so no per-pass reverse is needed (dir is 1 for ascending runs, -1 for descending).
%% Tail-recursively reverses the remaining elements of a merge run onto the accumulator.
xa_std_ms_rev_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_std_ms_rev_onto(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Merges two sorted runs of direction dir (1 asc / -1 desc) into one reversed-direction run without extra reversing.
xa_std_ms_merge(A, B, Acc, Dir) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_std_ms_rev_onto(B, Acc);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_std_ms_rev_onto(A, Acc);
            false -> case al_truthy(begin
                C = xa_std_dcmp(al_car(A), al_car(B)),
                case (Dir =:= 1) of
                    true -> (C =< 0);
                    false -> (C >= 0)
                end
            end) of
                true -> xa_std_ms_merge(al_cdr(A), B, al_cons(al_car(A), Acc), Dir);
                false -> xa_std_ms_merge(A, al_cdr(B), al_cons(al_car(B), Acc), Dir)
            end
        end
    end.

%% Merges adjacent pairs of runs in one bottom-up pass, reversing any odd trailing run to match the flipped direction.
xa_std_ms_pass(Runs, Dir, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> Acc;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_cons(lists:reverse(al_car(Runs)), Acc);
            false -> xa_std_ms_pass(
                al_cdr(al_cdr(Runs)),
                Dir,
                al_cons(xa_std_ms_merge(al_car(Runs), al_car(al_cdr(Runs)), nil, Dir), Acc)
            )
        end
    end.

%% Strips (rank aux . key) decoration while reversing a descending run into final ascending order.
xa_std_undeco_rev(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_std_undeco_rev(al_cdr(Xs), al_cons(al_cdr(al_cdr(al_car(Xs))), Acc))
    end.

%% Iterates alternating-direction bottom-up merge passes until one run remains, then undecorates to ascending order.
xa_std_ms_loop(Runs, Dir) ->
    case al_null(al_cdr(Runs)) of
        true ->
            xa_std_undeco_rev(
                case (Dir =:= 1) of
                    true -> lists:reverse(al_car(Runs));
                    false -> al_car(Runs)
                end,
                nil
            );
        false -> xa_std_ms_loop(xa_std_ms_pass(Runs, Dir, nil), al_wrap((0 - Dir)))
    end.

%% Initializes tiny decorated sorts with singleton runs in the original reversed order.
xa_std_ms_singles(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xa_std_ms_singles(al_cdr(Ks), al_cons([xa_std_deco(al_car(Ks))], Acc))
    end.

%% Seeds the decorated sort after its first merge pass, preserving that pass's tie order.
xa_std_ms_pairs(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Tail = al_cdr(Ks),
            A = xa_std_deco(al_car(Ks)),
            B = xa_std_deco(al_car(Tail)),
            Run = case (xa_std_dcmp(B, A) =< 0) of
                true -> [A, B];
                false -> [B, A]
            end,
            xa_std_ms_pairs(al_cdr(Tail), al_cons(Run, Acc))
    end.

%% With an odd count, the first merge pass would leave the original first key as a singleton.
xa_std_sort_decorated(Ks) ->
    Runs = case ((al_len(Ks) band 1) =:= 0) of
        true -> xa_std_ms_pairs(Ks, nil);
        false -> xa_std_ms_pairs(al_cdr(Ks), [[xa_std_deco(al_car(Ks))]])
    end,
    xa_std_ms_loop(Runs, -1).

%% Tests whether every key in ks is a string so map-keys can use the undecorated string fast path.
xa_std_all_str_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case is_list(al_car(Xs)) of
            true -> xa_std_all_str_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Sorts a 2-key list directly with zero allocations when already ordered and no decoration overhead.
xa_std_sort2(A, B, Ks) ->
    case (is_list(A) andalso is_list(B)) of
        true -> case (xa_std_cmp_str(A, B) =< 0) of
            true -> Ks;
            false -> [B | [A]]
        end;
        false -> case (is_number(A) andalso is_number(B)) of
            true -> case (A =< B) of
                true -> Ks;
                false -> [B | [A]]
            end;
            false -> case (xa_std_kcmp_loop([al_cons(A, B)]) =< 0) of
                true -> Ks;
                false -> [B | [A]]
            end
        end
    end.

%% Sorts 3 string keys ascending with 2-3 comparisons; returns ks unallocated when already sorted.
xa_std_sort3_str(A, B, C, Ks) ->
    case (xa_std_cmp_str(A, B) =< 0) of
        true -> case (xa_std_cmp_str(B, C) =< 0) of
            true -> Ks;
            false -> case (xa_std_cmp_str(A, C) =< 0) of
                true -> [A | [C | [B]]];
                false -> [C | [A | [B]]]
            end
        end;
        false -> case (xa_std_cmp_str(A, C) =< 0) of
            true -> [B | [A | [C]]];
            false -> case (xa_std_cmp_str(B, C) =< 0) of
                true -> [B | [C | [A]]];
                false -> [C | [B | [A]]]
            end
        end
    end.

%% Sorts 3 string keys descending into 3 cons cells for zero-reverse merge in the 7-key fast path.
xa_std_sort3_str_desc(A, B, C) ->
    case (xa_std_cmp_str(A, B) =< 0) of
        true -> case (xa_std_cmp_str(B, C) =< 0) of
            true -> [C | [B | [A]]];
            false -> case (xa_std_cmp_str(A, C) =< 0) of
                true -> [B | [C | [A]]];
                false -> [B | [A | [C]]]
            end
        end;
        false -> case (xa_std_cmp_str(A, C) =< 0) of
            true -> [C | [A | [B]]];
            false -> case (xa_std_cmp_str(B, C) =< 0) of
                true -> [A | [C | [B]]];
                false -> [A | [B | [C]]]
            end
        end
    end.

%% Sorts 4 string keys ascending with 4-5 comparisons and exactly 4 cons cells.
xa_std_sort4_str(A, B, C, D) ->
    Ab = (xa_std_cmp_str(A, B) =< 0),
    Lo1 = case al_truthy(Ab) of
        true -> A;
        false -> B
    end,
    Hi1 = case al_truthy(Ab) of
        true -> B;
        false -> A
    end,
    Cd = (xa_std_cmp_str(C, D) =< 0),
    Lo2 = case al_truthy(Cd) of
        true -> C;
        false -> D
    end,
    Hi2 = case al_truthy(Cd) of
        true -> D;
        false -> C
    end,
    case (xa_std_cmp_str(Lo1, Lo2) =< 0) of
        true -> case (xa_std_cmp_str(Hi1, Lo2) =< 0) of
            true -> [Lo1 | [Hi1 | [Lo2 | [Hi2]]]];
            false -> case (xa_std_cmp_str(Hi1, Hi2) =< 0) of
                true -> [Lo1 | [Lo2 | [Hi1 | [Hi2]]]];
                false -> [Lo1 | [Lo2 | [Hi2 | [Hi1]]]]
            end
        end;
        false -> case (xa_std_cmp_str(Hi2, Lo1) =< 0) of
            true -> [Lo2 | [Hi2 | [Lo1 | [Hi1]]]];
            false -> case (xa_std_cmp_str(Hi2, Hi1) =< 0) of
                true -> [Lo2 | [Lo1 | [Hi2 | [Hi1]]]];
                false -> [Lo2 | [Lo1 | [Hi1 | [Hi2]]]]
            end
        end
    end.

%% Sorts 4 string keys descending so merging two descending runs yields ascending order with zero reverse.
xa_std_sort4_str_desc(A, B, C, D) ->
    Ab = (xa_std_cmp_str(A, B) =< 0),
    Lo1 = case al_truthy(Ab) of
        true -> A;
        false -> B
    end,
    Hi1 = case al_truthy(Ab) of
        true -> B;
        false -> A
    end,
    Cd = (xa_std_cmp_str(C, D) =< 0),
    Lo2 = case al_truthy(Cd) of
        true -> C;
        false -> D
    end,
    Hi2 = case al_truthy(Cd) of
        true -> D;
        false -> C
    end,
    case (xa_std_cmp_str(Lo1, Lo2) =< 0) of
        true -> case (xa_std_cmp_str(Hi1, Lo2) =< 0) of
            true -> [Hi2 | [Lo2 | [Hi1 | [Lo1]]]];
            false -> case (xa_std_cmp_str(Hi1, Hi2) =< 0) of
                true -> [Hi2 | [Hi1 | [Lo2 | [Lo1]]]];
                false -> [Hi1 | [Hi2 | [Lo2 | [Lo1]]]]
            end
        end;
        false -> case (xa_std_cmp_str(Hi2, Lo1) =< 0) of
            true -> [Hi1 | [Lo1 | [Hi2 | [Lo2]]]];
            false -> case (xa_std_cmp_str(Hi2, Hi1) =< 0) of
                true -> [Hi1 | [Hi2 | [Lo1 | [Lo2]]]];
                false -> [Hi2 | [Hi1 | [Lo1 | [Lo2]]]]
            end
        end
    end.

%% Merges two ascending string runs into one descending run onto acc without decoration.
xa_std_sms_merge_asc(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_std_ms_rev_onto(B, Acc);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_std_ms_rev_onto(A, Acc);
            false -> case (xa_std_cmp_str(al_car(A), al_car(B)) =< 0) of
                true -> xa_std_sms_merge_asc(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> xa_std_sms_merge_asc(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% Merges two descending string runs into one ascending run onto acc without decoration or final reverse.
xa_std_sms_merge_desc(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_std_ms_rev_onto(B, Acc);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_std_ms_rev_onto(A, Acc);
            false -> case (xa_std_cmp_str(al_car(A), al_car(B)) >= 0) of
                true -> xa_std_sms_merge_desc(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> xa_std_sms_merge_desc(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% Merges adjacent pairs of ascending string runs into descending runs in one bottom-up pass.
xa_std_sms_pass_asc(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> Acc;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_cons(lists:reverse(al_car(Runs)), Acc);
            false -> xa_std_sms_pass_asc(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_std_sms_merge_asc(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Merges adjacent pairs of descending string runs into ascending runs in one bottom-up pass.
xa_std_sms_pass_desc(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> Acc;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_cons(lists:reverse(al_car(Runs)), Acc);
            false -> xa_std_sms_pass_desc(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_std_sms_merge_desc(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Alternates ascending and descending undecorated string merge passes until one ascending run remains.
xa_std_sms_loop(Runs, Asc) ->
    case al_null(al_cdr(Runs)) of
        true -> case al_truthy(Asc) of
            true -> al_car(Runs);
            false -> lists:reverse(al_car(Runs))
        end;
        false -> case al_truthy(Asc) of
            true -> xa_std_sms_loop(xa_std_sms_pass_asc(Runs, nil), nil);
            false -> xa_std_sms_loop(xa_std_sms_pass_desc(Runs, nil), true)
        end
    end.

%% Chunks a string key list into pre-sorted ascending 4-element runs to skip the first two merge passes.
xa_std_sms_runs4(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            A = al_car(Ks),
            T1 = al_cdr(Ks),
            case (T1 =:= nil orelse T1 =:= []) of
                true -> al_cons(Ks, Acc);
                false ->
                    B = al_car(T1),
                    T2 = al_cdr(T1),
                    case (T2 =:= nil orelse T2 =:= []) of
                        true ->
                            al_cons(case (xa_std_cmp_str(A, B) =< 0) of
    true -> Ks;
    false -> [B | [A]]
end, Acc);
                        false ->
                            C = al_car(T2),
                            T3 = al_cdr(T2),
                            case (T3 =:= nil orelse T3 =:= []) of
                                true -> al_cons(xa_std_sort3_str(A, B, C, Ks), Acc);
                                false -> xa_std_sms_runs4(al_cdr(T3), al_cons(xa_std_sort4_str(A, B, C, al_car(T3)), Acc))
                            end
                    end
            end
    end.

%% Sorts an all-string key list of length >= 5 using zero-reverse 2-run merge for 5..8 keys and 4-run merge sort above.
xa_std_sort_str_keys(A, B, C, D, R4) ->
    E = al_car(R4),
    T5 = al_cdr(R4),
    case (T5 =:= nil orelse T5 =:= []) of
        true -> xa_std_sms_merge_desc(xa_std_sort4_str_desc(A, B, C, D), R4, nil);
        false ->
            F = al_car(T5),
            T6 = al_cdr(T5),
            case (T6 =:= nil orelse T6 =:= []) of
                true ->
                    xa_std_sms_merge_desc(
                        xa_std_sort4_str_desc(A, B, C, D),
                        case (xa_std_cmp_str(E, F) >= 0) of
                            true -> R4;
                            false -> [F | [E]]
                        end,
                        nil
                    );
                false ->
                    G = al_car(T6),
                    T7 = al_cdr(T6),
                    case (T7 =:= nil orelse T7 =:= []) of
                        true -> xa_std_sms_merge_desc(xa_std_sort4_str_desc(A, B, C, D), xa_std_sort3_str_desc(E, F, G), nil);
                        false -> case al_null(al_cdr(T7)) of
                            true -> xa_std_sms_merge_desc(
                                xa_std_sort4_str_desc(A, B, C, D),
                                xa_std_sort4_str_desc(E, F, G, al_car(T7)),
                                nil
                            );
                            false -> xa_std_sms_loop(xa_std_sms_runs4(R4, [xa_std_sort4_str(A, B, C, D)]), true)
                        end
                    end
            end
    end.

%% Compares two pairs directly with eq and string fast paths before falling back to the iterative worklist.
xa_std_cmp_pair(A, B) ->
    case (A =:= B) of
        true -> 0;
        false ->
            Ah = al_car(A),
            Bh = al_car(B),
            case (Ah =:= Bh) of
                true -> At = al_cdr(A),
                Bt = al_cdr(B),
                case (At =:= Bt) of
                    true -> 0;
                    false -> case (is_list(At) andalso is_list(Bt)) of
                        true -> xa_std_cmp_str(At, Bt);
                        false -> xa_std_kcmp_loop([al_cons(At, Bt)])
                    end
                end;
                false -> case (is_list(Ah) andalso is_list(Bh)) of
                    true -> C = xa_std_cmp_str(Ah, Bh),
                    case (C =:= 0) of
                        true -> xa_std_kcmp_loop([al_cons(al_cdr(A), al_cdr(B))]);
                        false -> C
                    end;
                    false -> xa_std_kcmp_loop([al_cons(Ah, Bh) | [al_cons(al_cdr(A), al_cdr(B))]])
                end
            end
    end.

%% Compares equal-length vectors from index i with eq and string fast paths, falling back to the iterative worklist.
xa_std_cmp_vec_at(A, B, I, N) ->
    case (I >= N) of
        true -> 0;
        false ->
            Av = al_at(A, I),
            Bv = al_at(B, I),
            Next = al_wrap((I + 1)),
            case (Av =:= Bv) of
                true -> xa_std_cmp_vec_at(A, B, Next, N);
                false -> case (is_list(Av) andalso is_list(Bv)) of
                    true -> C = xa_std_cmp_str(Av, Bv),
                    case (C =:= 0) of
                        true -> xa_std_cmp_vec_at(A, B, Next, N);
                        false -> C
                    end;
                    false -> xa_std_kcmp_loop(xa_std_push_elems(A, B, al_wrap((N - 1)), nil))
                end
            end
    end.

%% Compares two vectors directly by length then elements without rank decoration overhead.
xa_std_cmp_vec(A, B) ->
    case (A =:= B) of
        true -> 0;
        false ->
            La = al_len(A),
            Lb = al_len(B),
            case (La < Lb) of
                true -> -1;
                false -> case (La > Lb) of
                    true -> 1;
                    false -> xa_std_cmp_vec_at(A, B, 0, La)
                end
            end
    end.

%% Merges two same-rank undecorated runs of direction dir (1 asc / -1 desc) into a reversed-direction run.
xa_std_rms_merge(R, A, B, Acc, Dir) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_std_ms_rev_onto(B, Acc);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_std_ms_rev_onto(A, Acc);
            false -> case al_truthy(begin
                C = case (R =:= 5) of
                    true -> xa_std_cmp_pair(al_car(A), al_car(B));
                    false -> case (R =:= 6) of
                        true -> xa_std_cmp_vec(al_car(A), al_car(B));
                        false -> case (R =:= 0) of
                            true -> xa_std_cmp_num(al_car(A), al_car(B));
                            false -> xa_std_cmp_f64(al_car(A), al_car(B))
                        end
                    end
                end,
                case (Dir =:= 1) of
                    true -> (C =< 0);
                    false -> (C >= 0)
                end
            end) of
                true -> xa_std_rms_merge(R, al_cdr(A), B, al_cons(al_car(A), Acc), Dir);
                false -> xa_std_rms_merge(R, A, al_cdr(B), al_cons(al_car(B), Acc), Dir)
            end
        end
    end.

%% Merges adjacent pairs of undecorated same-rank runs in one bottom-up pass.
xa_std_rms_pass(R, Runs, Dir, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> Acc;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_cons(lists:reverse(al_car(Runs)), Acc);
            false -> xa_std_rms_pass(
                R,
                al_cdr(al_cdr(Runs)),
                Dir,
                al_cons(xa_std_rms_merge(R, al_car(Runs), al_car(al_cdr(Runs)), nil, Dir), Acc)
            )
        end
    end.

%% Alternates bottom-up merge passes over same-rank runs until one ascending list remains.
xa_std_rms_loop(R, Runs, Dir) ->
    case al_null(al_cdr(Runs)) of
        true ->
            case (Dir =:= 1) of
                true -> al_car(Runs);
                false -> lists:reverse(al_car(Runs))
            end;
        false -> xa_std_rms_loop(R, xa_std_rms_pass(R, Runs, Dir, nil), al_wrap((0 - Dir)))
    end.

%% Pairs raw keys into descending 2-element runs to skip pass 1 of undecorated same-rank merge sort.
xa_std_rms_pairs(R, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            A = al_car(Ks),
            T1 = al_cdr(Ks),
            case (T1 =:= nil orelse T1 =:= []) of
                true -> al_cons(Ks, Acc);
                false ->
                    B = al_car(T1),
                    C = case (R =:= 5) of
                        true -> xa_std_cmp_pair(A, B);
                        false -> case (R =:= 6) of
                            true -> xa_std_cmp_vec(A, B);
                            false -> case (R =:= 0) of
                                true -> xa_std_cmp_num(A, B);
                                false -> xa_std_cmp_f64(A, B)
                            end
                        end
                    end,
                    xa_std_rms_pairs(
                        R,
                        al_cdr(T1),
                        al_cons(case (C =< 0) of
                            true -> [B, A];
                            false -> [A, B]
                        end, Acc)
                    )
            end
    end.

%% Sorts a homogeneous same-rank bucket without allocating decoration tuples.
xa_std_sort_rank(R, Ks) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse al_null(al_cdr(Ks))) of
        true -> Ks;
        false -> xa_std_rms_loop(R, xa_std_rms_pairs(R, Ks, nil), -1)
    end.

%% Concatenates two sorted rank buckets without copying when either side is empty.
xa_std_cat_bucket(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> B;
        false -> case (B =:= nil orelse B =:= []) of
            true -> A;
            false -> (A ++ B)
        end
    end.

%% Partitions mixed keys by canonical type rank in one pass, sorts each non-empty bucket undecorated, and joins them.
xa_std_bucket_loop(Ks, B0, B1, B2, B3, B4, B5, B6, B7) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true ->
            _Th1 = case ((B7 =:= nil orelse B7 =:= []) orelse al_null(al_cdr(B7))) of
                true -> B7;
                false -> xa_std_sort_decorated(B7)
            end,
            _Th2 = xa_std_cat_bucket(xa_std_sort_rank(6, B6), _Th1),
            _Th3 = xa_std_cat_bucket(xa_std_sort_rank(5, B5), _Th2),
            _Th4 = xa_std_cat_bucket(B4, _Th3),
            _Th5 = xa_std_cat_bucket(
                case ((B3 =:= nil orelse B3 =:= []) orelse al_null(al_cdr(B3))) of
                    true -> B3;
                    false -> xa_std_sort_decorated(B3)
                end,
                _Th4
            ),
            _Th6 = xa_std_cat_bucket(xa_std_sort_keys(B2), _Th5),
            _Th7 = xa_std_cat_bucket(xa_std_sort_rank(1, B1), _Th6),
            xa_std_cat_bucket(xa_std_sort_rank(0, B0), _Th7);
        false ->
            K = al_car(Ks),
            Rest = al_cdr(Ks),
            case is_list(K) of
                true -> xa_std_bucket_loop(Rest, B0, B1, al_cons(K, B2), B3, B4, B5, B6, B7);
                false -> case is_number(K) of
                    true -> xa_std_bucket_loop(Rest, al_cons(K, B0), B1, B2, B3, B4, B5, B6, B7);
                    false -> case is_atom(K) of
                        true -> xa_std_bucket_loop(Rest, B0, B1, B2, al_cons(K, B3), B4, B5, B6, B7);
                        false -> case (is_list(K) andalso K =/= []) of
                            true -> xa_std_bucket_loop(Rest, B0, B1, B2, B3, B4, al_cons(K, B5), B6, B7);
                            false -> case (is_tuple(K) andalso element(1, K) =:= al_vec) of
                                true -> xa_std_bucket_loop(Rest, B0, B1, B2, B3, B4, B5, al_cons(K, B6), B7);
                                false -> case (K =:= nil orelse K =:= []) of
                                    true -> xa_std_bucket_loop(Rest, B0, B1, B2, B3, al_cons(K, B4), B5, B6, B7);
                                    false -> case is_float(K) of
                                        true -> xa_std_bucket_loop(Rest, B0, al_cons(K, B1), B2, B3, B4, B5, B6, B7);
                                        false -> xa_std_bucket_loop(Rest, B0, B1, B2, B3, B4, B5, B6, al_cons(K, B7))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Runtime hook (xfn___xa_sort_keys) sorting raw HAMT map-keys into deterministic canonical order.
xa_std_sort_keys(Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            T1 = al_cdr(Ks),
            case (T1 =:= nil orelse T1 =:= []) of
                true -> Ks;
                false ->
                    A = al_car(Ks),
                    B = al_car(T1),
                    T2 = al_cdr(T1),
                    case (T2 =:= nil orelse T2 =:= []) of
                        true -> xa_std_sort2(A, B, Ks);
                        false ->
                            C = al_car(T2),
                            T3 = al_cdr(T2),
                            case (T3 =:= nil orelse T3 =:= []) of
                                true ->
                                    case (is_list(A) andalso is_list(B) andalso is_list(C)) of
                                        true -> xa_std_sort3_str(A, B, C, Ks);
                                        false -> xa_std_bucket_loop(Ks, nil, nil, nil, nil, nil, nil, nil, nil)
                                    end;
                                false ->
                                    D = al_car(T3),
                                    T4 = al_cdr(T3),
                                    case (T4 =:= nil orelse T4 =:= []) of
                                        true -> case (is_list(A) andalso is_list(B) andalso is_list(C) andalso is_list(D)) of
                                            true -> xa_std_sort4_str(A, B, C, D);
                                            false -> xa_std_bucket_loop(Ks, nil, nil, nil, nil, nil, nil, nil, nil)
                                        end;
                                        false -> case (is_list(A) andalso
                                            is_list(B) andalso
                                            is_list(C) andalso
                                            is_list(D) andalso
                                            al_truthy(xa_std_all_str_p(T4))) of
                                            true -> xa_std_sort_str_keys(A, B, C, D, T4);
                                            false -> xa_std_bucket_loop(Ks, nil, nil, nil, nil, nil, nil, nil, nil)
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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

