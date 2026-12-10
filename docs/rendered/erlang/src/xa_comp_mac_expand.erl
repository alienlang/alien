% [Alien pure view (erlang) | 180 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_qq_const_p/1, xa_qq_const_val/1, xa_qq_mk_cons/2, xa_qq_one_arg_p/1, xa_qq_vec_to_list/3, xa_qq_vec_eval/3, xa_qq_eval/3, xa_qq_cont/2, xa_qq_splice_chk/1, xa_qq_expand_args/1, xa_mac_rw_qq/4, xa_mac_rw_eval/4, xa_mac_rw_cont/4, xa_mac_rw_param_preds/4, xa_mac_rw_gen_preds/5, xa_mac_rw_gen_defun/3, xa_mac_rw_ret_pred/4, xa_mac_param_names_avl/2, xa_mac_bnd_names_avl/2, xa_mac_pat_syms_avl/2, xa_mac_cls_pat_syms_avl/2, xa_mac_body_binders/2, xa_mac_typed_params/3, xa_mac_def_scope_stbl/3, xa_mac_top_count_new/4, xa_mac_mod_top_stbl/2, xa_mac_top_next/7, xa_mac_expand_top_counted/6, xa_mac_expand_top_loop/4, xa_internal_op_name_p/1, xa_chk_licm_pfx_p/1, xa_chk_bad_bind_p/2, xa_chk_bad_val_sym_p/1, xa_mtp_shielded_bi_p/1, xa_chk_bad_op_head_opts/2, xa_chk_push_list/2, xa_chk_push_exprs/3, xa_chk_push_proper_list/2, xa_chk_push_proper_exprs/3, xa_chk_decl_loop/1, xa_chk_let_bnds/2, xa_chk_cond_cls/2, xa_chk_case_cls/2, xa_chk_pat_loop/1, xa_chk_match_cls/2, xa_chk_recv_cls/2, xa_chk_syms_or_exprs/3, xa_chk_param_list_p/1, xa_rest_marker_p/1, xa_rest_marker_idx/2, xa_rest_list_type_p/1, xa_chk_rest_type/1, xa_chk_rest_tail_type/1, xa_chk_rest_tail/1, xa_chk_typed_params/1, xa_chk_binder_name/1, xa_chk_dup_binders/4, xa_chk_dup_let_bnds/3, xa_chk_case_key_tag/1, xa_chk_case_keys/2, xa_chk_case_dups/2, xa_chk_dup_form/2, xa_chk_plen/2, xa_chk_shape_special_p/1, xa_chk_shape_let_bnds/2, xa_chk_shape_params/1, xa_chk_shape_lam_bind_params/1, xa_chk_shape_case_cls/2, xa_chk_shape_cond_cls/1, xa_chk_shape_match_cls/1, xa_chk_shape_form_b/3, xa_lam_ret_has_uniq_list_p/1, xa_lam_ret_has_uniq_p/1, xa_chk_shape_form_a/3, xa_chk_shape_form/2, xa_chk_internal_form/6, xa_chk_push_qq_list/3, xa_chk_push_qq_unq/2, xa_chk_push_qq_unq_raw/2, xa_chk_defmacro_params_bad/1, xa_chk_internal_form_b/6, xa_check_internal_loop/2, xa_check_no_internal_ops_opts/2, xa_check_no_internal_ops/1, xa_chk_int_syms_loop/2, xa_check_no_internal_syms_only_opts/2, xa_check_no_internal_syms_only/1, xa_sb_std_or_int_name_p/1, xa_sb_check_no_std_redef/1, xa_sb_check_proper_list/2, xa_sb_check_quoted_loop/2, xa_sb_check_quoted/3, xa_sb_check_qq_vec/7, xa_sb_check_qq_loop/4, xa_sb_push_list_checked/4, xa_sb_check_decl_loop/2, xa_sb_check_let_bnds/4, xa_sb_check_cond_cls/4, xa_sb_check_case_cls/4, xa_sb_push_pat_args/6, xa_sb_check_pat_loop/3, xa_sb_check_match_cls/5, xa_sb_check_recv_cls/5, xa_sb_check_lam_params/3, xa_sb_check_typed_params/3, xa_sb_check_data_vars/1, xa_sb_ast_form/7, xa_sb_ast_loop/3, xa_sb_validate_ast/1, xa_pure_push_items/4, xa_pure_param_names/2, xa_pure_push_param_preds/3, xa_pure_push_let/5, xa_pure_push_letstar/4, xa_pure_push_cond/3, xa_pure_push_case/3, xa_pure_push_match/4, xa_pure_top_skip_p/1, xa_pure_syntax_loop/1, xa_pure_typed_binder_p/1, xa_pure_id_chk_loop/1, xa_pure_id_chk/1, xa_chk_binder_uniq_loop/1, xa_chk_binder_not_values_loop/1, xa_chk_lam_hdr_types/1, xa_check_pure_syntax/1, xa_fev_build_env/3, xa_fev_call_macro/6]).

%% Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding.
xa_qq_const_p(E) ->
    ((E =:= nil orelse E =:= []) orelse
        (E =:= true) orelse
        is_number(E) orelse
        is_list(E) orelse
        ((is_list(E) andalso E =/= []) andalso
            (al_car(E) =:= quote) andalso
            al_pairp(al_cdr(E)) andalso
            al_null(al_cdr(al_cdr(E))))).

%% Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding.
xa_qq_const_val(E) ->
    case ((is_list(E) andalso E =/= []) andalso (al_car(E) =:= quote)) of
        true -> al_nth(1, E);
        false -> E
    end.

%% Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
%% args) or `append`.
xa_qq_mk_cons(A, B) ->
    case (al_truthy(xa_qq_const_p(A)) andalso al_truthy(xa_qq_const_p(B))) of
        true -> [quote, al_cons(xa_qq_const_val(A), xa_qq_const_val(B))];
        false -> case (B =:= nil orelse B =:= []) of
            true -> [list, A];
            false -> case ((is_list(B) andalso B =/= []) andalso
                (al_car(B) =:= list) andalso
                (xa_list_len(al_cdr(B)) < 64)) of
                true -> [list | al_cons(A, al_cdr(B))];
                false -> case ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= list)) of
                    true -> [append, [list, A], B];
                    false -> case ((is_list(B) andalso B =/= []) andalso
                        (al_car(B) =:= append) andalso
                        al_pairp(al_cdr(B)) andalso
                        al_pairp(al_cdr(al_cdr(B))) andalso
                        al_null(al_cdr(al_cdr(al_cdr(B)))) andalso
                        al_pairp(al_nth(1, B)) andalso
                        (al_car(al_nth(1, B)) =:= list)) of
                        true -> case (xa_list_len(al_cdr(al_nth(1, B))) < 64) of
                            true -> [append, [list | al_cons(A, al_cdr(al_nth(1, B)))], al_nth(2, B)];
                            false -> [append, [list, A], B]
                        end;
                        false -> case ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= append)) of
                            true -> [append, [list, A], B];
                            false -> case ((is_list(B) andalso B =/= []) andalso
                                (al_car(B) =:= quote) andalso
                                al_pairp(al_cdr(B)) andalso
                                al_null(al_cdr(al_cdr(B))) andalso
                                al_truthy(xa_proper_list_p(al_nth(1, B)))) of
                                true -> [append, [list, A], B];
                                false -> [cons, A, B]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand.
xa_qq_one_arg_p(Tl) ->
    ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))).

%% Converts a raw vector into a list of its elements for quasiquote lowering.
xa_qq_vec_to_list(V, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xa_qq_vec_to_list(V, (I - 1), al_cons(al_at(V, I), Acc))
    end.

%% Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
%% element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
xa_qq_vec_eval(Elems, Depth, Kstk) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> xa_qq_cont(nil, Kstk);
        false ->
            El = al_car(Elems),
            Rest = al_cdr(Elems),
            case ((Depth =:= 0) andalso
                (is_list(El) andalso El =/= []) andalso
                is_atom(al_car(El)) andalso
                (string:lowercase(al_str(al_car(El))) =:= "unquote-splicing")) of
                true ->
                    case al_null(xa_qq_one_arg_p(al_cdr(El))) of
                        true -> error("Malformed unquote-splicing: expects 1 argument");
                        false -> xa_qq_vec_eval(Rest, 0, al_cons([2, al_nth(1, El)], Kstk))
                    end;
                false -> xa_qq_eval(El, Depth, al_cons([5, Rest, Depth], Kstk))
            end
    end.

%% Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates.
xa_qq_eval(Form, Depth, Kstk) ->
    case (is_tuple(Form) andalso element(1, Form) =:= al_vec) of
        true -> xa_qq_vec_eval(xa_qq_vec_to_list(Form, (al_len(Form) - 1), nil), Depth, al_cons([4, nil], Kstk));
        false -> case al_null((is_list(Form) andalso Form =/= [])) of
            true -> Lit = case ((Form =:= nil orelse Form =:= []) orelse
                (Form =:= true) orelse
                is_number(Form) orelse
                is_list(Form)) of
                true -> Form;
                false -> [quote, Form]
            end,
            xa_qq_cont(Lit, Kstk);
            false -> Hd = al_car(Form),
            Tl = al_cdr(Form),
            case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit")) of
                true -> case al_null(xa_proper_list_p(Tl)) of
                    true -> error("Malformed vector literal");
                    false -> xa_qq_vec_eval(Tl, Depth, al_cons([4, nil], Kstk))
                end;
                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "unquote")) of
                    true -> case al_null(xa_qq_one_arg_p(Tl)) of
                        true -> error("Malformed unquote: expects 1 argument");
                        false -> case (Depth =:= 0) of
                            true -> xa_qq_cont(al_car(Tl), Kstk);
                            false -> xa_qq_eval(al_car(Tl), (Depth - 1), al_cons([3, unquote], Kstk))
                        end
                    end;
                    false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) of
                        true -> case al_null(xa_qq_one_arg_p(Tl)) of
                            true -> error("Malformed unquote-splicing: expects 1 argument");
                            false -> case (Depth =:= 0) of
                                true -> error("unquote-splicing (,@) only valid inside list quasiquote");
                                false -> xa_qq_eval(al_car(Tl), (Depth - 1), al_cons([3, 'unquote-splicing'], Kstk))
                            end
                        end;
                        false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote")) of
                            true -> case al_null(xa_qq_one_arg_p(Tl)) of
                                true -> error("Malformed quasiquote: expects 1 argument");
                                false -> xa_qq_eval(al_car(Tl), (Depth + 1), al_cons([3, quasiquote], Kstk))
                            end;
                            false -> case ((Depth =:= 0) andalso
                                (is_list(Hd) andalso Hd =/= []) andalso
                                is_atom(al_car(Hd)) andalso
                                (string:lowercase(al_str(al_car(Hd))) =:= "unquote-splicing")) of
                                true -> case al_null(xa_qq_one_arg_p(al_cdr(Hd))) of
                                    true -> error("Malformed unquote-splicing: expects 1 argument");
                                    false -> xa_qq_eval(Tl, 0, al_cons([2, al_nth(1, Hd)], Kstk))
                                end;
                                false -> xa_qq_eval(Hd, Depth, al_cons([0, Tl, Depth], Kstk))
                            end
                        end
                    end
                end
            end
        end
    end.

%% Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds.
xa_qq_cont(Val, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> xa_qq_eval(al_nth(1, Fr), al_nth(2, Fr), al_cons([1, Val], Rem));
                false -> case (Kind =:= 1) of
                    true -> xa_qq_cont(xa_qq_mk_cons(al_nth(1, Fr), Val), Rem);
                    false -> case (Kind =:= 2) of
                        true -> Spl = xa_qq_splice_chk(al_nth(1, Fr)),
                        xa_qq_cont(
                            case (Val =:= nil orelse Val =:= []) of
                                true -> Spl;
                                false -> [append, Spl, Val]
                            end,
                            Rem
                        );
                        false -> case (Kind =:= 4) of
                            true -> Vres = case al_truthy(xa_qq_const_p(Val)) of
                                true -> al_cons('__xa_vec_lit', xa_qq_const_val(Val));
                                false -> [apply, vec, Val]
                            end,
                            xa_qq_cont(Vres, Rem);
                            false -> case (Kind =:= 5) of
                                true -> xa_qq_vec_eval(al_nth(1, Fr), al_nth(2, Fr), al_cons([1, Val], Rem));
                                false -> xa_qq_cont(xa_qq_mk_cons([quote, al_nth(1, Fr)], xa_qq_mk_cons(Val, nil)), Rem)
                            end
                        end
                    end
                end
            end
    end.

%% run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval
xa_qq_splice_chk(X) ->
    [
        'let',
        [['__xa_qs', X]],
        [
            'if',
            ['xa-std-proper-list-p', '__xa_qs'],
            '__xa_qs',
            [error, [cat, "unquote-splicing: expected proper list, got ", ['format-sexp', '__xa_qs']]]
        ]
    ].

%% Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`.
xa_qq_expand_args(Args) ->
    case al_null(xa_qq_one_arg_p(Args)) of
        true -> error("Malformed quasiquote: expects 1 argument");
        false -> xa_qq_eval(al_car(Args), 0, nil)
    end.

%% Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST.
xa_mac_rw_qq(Args, Kstk, Stbl, Gid) ->
    Form = xa_qq_expand_args(Args),
    _Sbx = xa_mac_sbx_chk(Form, Stbl),
    xa_mac_rw_eval(Form, Kstk, Stbl, Gid).

%% Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
%% `par-let`, `->>`, and `map`.
xa_mac_rw_eval(Expr, Kstk, Stbl, Gid) ->
    case al_null((is_list(Expr) andalso Expr =/= [])) of
        true -> xa_mac_rw_cont(Expr, Kstk, Stbl, Gid);
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_mac_rw_list(Expr, Kstk, Stbl, Gid);
                false ->
                    Hn = string:lowercase(al_str(Hd)),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_mac_rw_cont(Expr, Kstk, Stbl, Gid);
                        false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                            true -> xa_mac_rw_let(Hd, Args, Kstk, Stbl, Gid);
                            false -> case (Hn =:= "par-let") of
                                true -> xa_mac_rw_par_let(Args, Kstk, Stbl, Gid);
                                false -> case (Hn =:= "future") of
                                    true -> xa_mac_rw_future(Args, Kstk, Stbl, Gid);
                                    false -> case (Hn =:= "->>") of
                                        true -> xa_mac_rw_thread(Args, Kstk, Stbl, Gid);
                                        false -> case (Hn =:= "quasiquote") of
                                            true -> xa_mac_rw_qq(Args, Kstk, Stbl, Gid);
                                            false -> case (Hn =:= "unquote") of
                                                true -> error("Syntax error: unquote outside quasiquote");
                                                false -> case (Hn =:= "unquote-splicing") of
                                                    true -> error("Syntax error: unquote-splicing outside quasiquote");
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_mac_rw_cond(Hd, Args, Kstk, Stbl, Gid);
                                                        false -> case (Hn =:= "lambda") of
                                                            true -> Lh = xa_parse_lambda_hdr(Args),
                                                            Pfx = case al_truthy(al_nth(2, Lh)) of
                                                                true -> [Hd, al_nth(0, Lh), '->', al_nth(3, Lh)];
                                                                false -> [Hd, al_nth(0, Lh)]
                                                            end,
                                                            xa_mac_rw_list(al_nth(4, Lh), al_cons([1, Pfx], Kstk), Stbl, Gid);
                                                            false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                                true -> Nhd = case (Hn =:= "bind") of
                                                                    true -> 'mv-let';
                                                                    false -> Hd
                                                                end,
                                                                xa_mac_rw_list(al_cdr(Args), al_cons([1, [Nhd, al_car(Args)]], Kstk), Stbl, Gid);
                                                                false -> case (Hn =:= "__xa_setq") of
                                                                    true -> xa_mac_rw_list(al_cdr(Args), al_cons([1, [Hd, al_car(Args)]], Kstk), Stbl, Gid);
                                                                    false -> case (Hn =:= "case") of
                                                                        true -> xa_mac_rw_eval(al_car(Args), al_cons([5, Hd, al_cdr(Args)], Kstk), Stbl, Gid);
                                                                        false -> case (Hn =:= "match") of
                                                                            true -> xa_mac_rw_eval(al_car(Args), al_cons([6, al_cdr(Args)], Kstk), Stbl, Gid);
                                                                            false -> case al_truthy(xa_str_in(Hn, "if-some", "when-some", "if-match", "when-match")) of
                                                                                true -> Bf = xa_mpat_binding_form(Hn, Args, Gid),
                                                                                xa_mac_rw_eval(al_car(Bf), Kstk, Stbl, al_cdr(Bf));
                                                                                false -> case (Hn =:= "recv-match") of
                                                                                    true -> Parsed = xa_mac_parse_recv_raw(Args, nil, nil, nil),
                                                                                    xa_mac_rw_clauses(xa_mac_recv_to_clauses(Parsed), al_cons([9], Kstk), Stbl, Gid);
                                                                                    false -> case ((Hn =:= "map") andalso al_truthy(xa_mac_even_len_p(Args))) of
                                                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                                                            true -> xa_mac_rw_cont(['make-map'], Kstk, Stbl, Gid);
                                                                                            false -> xa_mac_rw_list(Args, al_cons([8], Kstk), Stbl, Gid)
                                                                                        end;
                                                                                        false -> xa_mac_rw_list(Args, al_cons([1, [Hd]], Kstk), Stbl, Gid)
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

%% Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
%% parallel thunks.
xa_mac_rw_cont(Val, Kstk, Stbl, Gid) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> al_cons(Val, Gid);
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> Ndone = al_cons(Val, al_nth(1, Fr)),
                Todo = al_nth(2, Fr),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_mac_rw_cont(lists:reverse(Ndone), Rem, Stbl, Gid);
                    false -> xa_mac_rw_eval(al_car(Todo), al_cons([0, Ndone, al_cdr(Todo)], Rem), Stbl, Gid)
                end;
                false -> case (Kind =:= 1) of
                    true -> xa_mac_rw_cont(xa_append_fast(al_nth(1, Fr), Val), Rem, Stbl, Gid);
                    false -> case (Kind =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Tinfo = al_nth(6, Fr),
                        Bval = case (Tinfo =:= nil orelse Tinfo =:= []) of
                            true -> Val;
                            false -> ['__xa_uniq', al_car(Tinfo), Val, [quote, al_cdr(Tinfo)]]
                        end,
                        Ndone_1 = al_cons([al_nth(5, Fr), Bval], al_nth(2, Fr)),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true -> xa_mac_rw_list(Body, al_cons([1, [Hd, lists:reverse(Ndone_1)]], Rem), Stbl, Gid);
                            false ->
                                Bn = al_car(Btodo),
                                xa_mac_rw_eval(
                                    al_nth(1, Bn),
                                    al_cons([2, Hd, Ndone_1, al_cdr(Btodo), Body, xa_mac_bnd_var(Bn), xa_mac_rw_bnd_type_in(Bn, Stbl)], Rem),
                                    Stbl,
                                    Gid
                                )
                        end;
                        false -> case (Kind =:= 3) of
                            true -> Ndone_2 = al_cons(Val, al_nth(1, Fr)),
                            Todo_1 = al_nth(2, Fr),
                            case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                true -> xa_mac_rw_cont(lists:reverse(Ndone_2), Rem, Stbl, Gid);
                                false -> xa_mac_rw_list(al_car(Todo_1), al_cons([3, Ndone_2, al_cdr(Todo_1)], Rem), Stbl, Gid)
                            end;
                            false -> case (Kind =:= 4) of
                                true -> Ncl = al_cons(al_nth(3, Fr), Val),
                                Ndone_3 = al_cons(Ncl, al_nth(1, Fr)),
                                Todo_2 = al_nth(2, Fr),
                                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                    true -> xa_mac_rw_cont(lists:reverse(Ndone_3), Rem, Stbl, Gid);
                                    false ->
                                        Nxt = al_car(Todo_2),
                                        xa_mac_rw_list(al_cdr(Nxt), al_cons([4, Ndone_3, al_cdr(Todo_2), al_car(Nxt)], Rem), Stbl, Gid)
                                end;
                                false -> case (Kind =:= 5) of
                                    true -> xa_mac_rw_clauses(al_nth(2, Fr), al_cons([1, [al_nth(1, Fr), Val]], Rem), Stbl, Gid);
                                    false -> case (Kind =:= 6) of
                                        true -> xa_mac_rw_clauses(al_nth(1, Fr), al_cons([7, Val], Rem), Stbl, Gid);
                                        false -> case (Kind =:= 7) of
                                            true -> Mr = xa_mac_expand_match(al_nth(1, Fr), Val, Stbl, Gid),
                                            xa_mac_rw_cont(al_car(Mr), Rem, Stbl, al_cdr(Mr));
                                            false -> case (Kind =:= 8) of
                                                true -> xa_mac_rw_cont(xa_mac_build_map_put(Val, ['make-map']), Rem, Stbl, Gid);
                                                false -> case (Kind =:= 9) of
                                                    true -> Mr_1 = xa_mac_expand_recv_match(Val, Stbl, Gid),
                                                    xa_mac_rw_cont(al_car(Mr_1), Rem, Stbl, al_cdr(Mr_1));
                                                    false -> case (Kind =:= 10) of
                                                        true -> Form = ['__xa_future', [lambda, nil, Val]],
                                                        _Chk = xa_mac_sbx_chk(Form, Stbl),
                                                        xa_mac_rw_cont(Form, Rem, Stbl, Gid);
                                                        false -> case (Kind =:= 11) of
                                                            true -> Ndone_4 = al_cons(Val, al_nth(1, Fr)),
                                                            Btodo_1 = al_nth(2, Fr),
                                                            Lhss = al_nth(3, Fr),
                                                            Body_1 = al_nth(4, Fr),
                                                            case (Btodo_1 =:= nil orelse Btodo_1 =:= []) of
                                                                true -> xa_mac_rw_list(Body_1, al_cons([12, lists:reverse(Lhss), lists:reverse(Ndone_4)], Rem), Stbl, Gid);
                                                                false ->
                                                                    Bn_1 = al_car(Btodo_1),
                                                                    xa_mac_rw_eval(
                                                                        al_nth(1, Bn_1),
                                                                        al_cons([11, Ndone_4, al_cdr(Btodo_1), al_cons(al_car(Bn_1), Lhss), Body_1], Rem),
                                                                        Stbl,
                                                                        Gid
                                                                    )
                                                            end;
                                                            false -> Lhss_1 = al_nth(1, Fr),
                                                            Vals = al_nth(2, Fr),
                                                            case (Lhss_1 =:= nil orelse Lhss_1 =:= []) of
                                                                true ->
                                                                    Form_1 = ['let' | al_cons(nil, Val)],
                                                                    _Chk_1 = xa_mac_sbx_chk(Form_1, Stbl),
                                                                    xa_mac_rw_cont(Form_1, Rem, Stbl, Gid);
                                                                false ->
                                                                    Gs = xa_mac_gensym_pfx("__pl_", Gid),
                                                                    Gsym = al_car(Gs),
                                                                    Gid1 = al_cdr(Gs),
                                                                    Thunks = xa_mac_par_build_thunks(Lhss_1, Vals, Stbl, nil),
                                                                    Extbnds = xa_mac_par_build_extracts(Lhss_1, Gsym, 0, Stbl, nil),
                                                                    Inner = ['let' | al_cons(Extbnds, Val)],
                                                                    Form_2 = ['let', [[Gsym, ['__xa_par_run', al_cons('__xa_par_vec', Thunks)]]], Inner],
                                                                    _Chk_2 = xa_mac_sbx_chk(Form_2, Stbl),
                                                                    xa_mac_rw_cont(Form_2, Rem, Stbl, Gid1)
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

%% Macro-expands any refinement predicate expressions attached to typed `defun` parameters.
xa_mac_rw_param_preds(Ps, Stbl, Gid, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(lists:reverse(Acc), Gid);
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                true ->
                    Pred = al_nth(2, P),
                    case al_truthy(xa_mac_has_match_loop([Pred])) of
                        true ->
                            Rw = xa_mac_rw_eval(Pred, nil, Stbl, Gid),
                            xa_mac_rw_param_preds(
                                al_cdr(Ps),
                                Stbl,
                                al_cdr(Rw),
                                al_cons([al_nth(0, P), al_nth(1, P), al_car(Rw)], Acc)
                            );
                        false -> xa_mac_rw_param_preds(al_cdr(Ps), Stbl, Gid, al_cons(P, Acc))
                    end;
                false -> xa_mac_rw_param_preds(al_cdr(Ps), Stbl, Gid, al_cons(P, Acc))
            end
    end.

%% Macro-expands the parameter and return refinement predicates of the helpers a `struct` / `data` expansion just
%% emitted, the forms of `nacc` ahead of `prev`, as the definition arm does for a written `def`. A field invariant
%% holding a typed `let`, `bind`, `match` or other sugar reached the generated constructor, accessor and updater
%% contracts raw, and `-O2` rejected them ("Malformed let form"). Returns `(forms . gid)`.
xa_mac_rw_gen_preds(Nacc, Prev, Stbl, Gid, Racc) ->
    case ((Nacc =:= Prev) orelse al_null((is_list(Nacc) andalso Nacc =/= []))) of
        true -> al_cons(xa_rev_prepend(Racc, Nacc), Gid);
        false ->
            R = xa_mac_rw_gen_defun(al_car(Nacc), Stbl, Gid),
            xa_mac_rw_gen_preds(al_cdr(Nacc), Prev, Stbl, al_cdr(R), al_cons(al_car(R), Racc))
    end.

%% One generated helper `(defun hdr params -> ret body)` with its parameter and return predicates macro-expanded under
%% the helper's own type parameters, or the form itself when none needs it. Returns `(form . gid)`.
xa_mac_rw_gen_defun(F, Stbl, Gid) ->
    case al_null(((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        (al_str(al_car(F)) =:= "defun") andalso
        al_pairp(al_cdr(F)) andalso
        al_pairp(al_cdr(al_cdr(F))))) of
        true -> al_cons(F, Gid);
        false ->
            Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
            Hasret = al_nth(0, Sig),
            case (al_null(xa_mac_params_need_p(al_nth(2, F))) andalso
                al_null(xa_mac_ret_needs_p(Hasret, al_nth(1, Sig)))) of
                true -> al_cons(F, Gid);
                false ->
                    Hdr = al_nth(1, F),
                    Tps = case (is_list(Hdr) andalso Hdr =/= []) of
                        true -> al_nth(2, xa_parse_fn_hdr(Hdr, "Function error"));
                        false -> nil
                    end,
                    Fnstbl = case (is_list(Hdr) andalso Hdr =/= []) of
                        true -> xa_avl_put("__fn_tparams", xa_str_list_to_avl(Tps, nil), Stbl);
                        false -> Stbl
                    end,
                    Rwp = xa_mac_rw_param_preds(al_nth(2, F), Fnstbl, Gid, nil),
                    Rwr = xa_mac_rw_ret_pred(Hasret, al_nth(1, Sig), Fnstbl, al_cdr(Rwp)),
                    Withcap = case al_truthy(al_nth(2, Sig)) of
                        true -> al_cons(al_nth(3, Sig), al_nth(4, Sig));
                        false -> al_nth(4, Sig)
                    end,
                    Nrest = case al_truthy(Hasret) of
                        true -> ['->' | al_cons(al_car(Rwr), Withcap)];
                        false -> Withcap
                    end,
                    al_cons([al_car(F) | [Hdr | al_cons(al_car(Rwp), Nrest)]], al_cdr(Rwr))
            end
    end.

%% Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched.
xa_mac_rw_ret_pred(Hasret, Rawret, Stbl, Gid) ->
    case (Hasret =:= nil orelse Hasret =:= []) of
        true -> al_cons(Rawret, Gid);
        false ->
            Fntp = case (Stbl =:= nil orelse Stbl =:= []) of
                true -> nil;
                false ->
                    H = xa_avl_get("__fn_tparams", Stbl),
                    case (H =:= nil orelse H =:= []) of
                        true -> nil;
                        false -> al_cdr(H)
                    end
            end,
            Sp = xa_split_ret_refinement_tp(Rawret, Stbl, nil, Fntp),
            case al_null(al_cdr(Sp)) of
                true -> al_cons(Rawret, Gid);
                false -> case al_truthy(xa_mac_has_match_loop([al_cdr(Sp)])) of
                    true -> Rw = xa_mac_rw_eval(al_cdr(Sp), nil, Stbl, Gid),
                    al_cons([al_car(Sp), al_car(Rw)], al_cdr(Rw));
                    false -> al_cons(Rawret, Gid)
                end
            end
    end.

%% Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set.
xa_mac_param_names_avl(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true ->
            case (is_atom(Ps) andalso (not (Ps =:= nil orelse Ps =:= []))) of
                true -> xa_avl_put(string:lowercase(al_str(Ps)), true, Acc);
                false -> Acc
            end;
        false ->
            P = al_car(Ps),
            xa_mac_param_names_avl(
                al_cdr(Ps),
                case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
                    true -> xa_avl_put(string:lowercase(al_str(P)), true, Acc);
                    false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso (not al_null(al_car(P)))) of
                        true -> xa_avl_put(string:lowercase(al_str(al_car(P))), true, Acc);
                        false -> Acc
                    end
                end
            )
    end.

%% Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set.
xa_mac_bnd_names_avl(Bnds, Acc) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> Acc;
        false ->
            B = al_car(Bnds),
            V = case is_atom(B) of
                true -> B;
                false -> case (is_list(B) andalso B =/= []) of
                    true -> xa_mac_bnd_var(B);
                    false -> nil
                end
            end,
            xa_mac_bnd_names_avl(
                al_cdr(Bnds),
                case (is_atom(V) andalso (not (V =:= nil orelse V =:= []))) of
                    true -> xa_avl_put(string:lowercase(al_str(V)), true, Acc);
                    false -> Acc
                end
            )
    end.

%% Adds every symbol of a pattern (any of them may be a pattern variable, including `:kw` puns) to an AVL set.
xa_mac_pat_syms_avl(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            P = al_car(Stk),
            case (is_list(P) andalso P =/= []) of
                true -> xa_mac_pat_syms_avl([al_car(P) | al_cons(al_cdr(P), al_cdr(Stk))], Acc);
                false -> case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
                    true -> S = string:lowercase(al_str(P)),
                    Acc1 = xa_avl_put(S, true, Acc),
                    Acc2 = case ((al_len(S) >= 2) andalso (al_at(S, 0) =:= 58)) of
                        true -> xa_avl_put(al_sub(S, 1, al_len(S)), true, Acc1);
                        false -> Acc1
                    end,
                    xa_mac_pat_syms_avl(al_cdr(Stk), Acc2);
                    false -> xa_mac_pat_syms_avl(al_cdr(Stk), Acc)
                end
            end
    end.

%% Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set.
xa_mac_cls_pat_syms_avl(Cls, Acc) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false -> case al_pairp(al_car(Cls)) of
            true -> xa_mac_cls_pat_syms_avl(al_cdr(Cls), xa_mac_pat_syms_avl([al_car(al_car(Cls))], Acc));
            false -> xa_mac_cls_pat_syms_avl(al_cdr(Cls), Acc)
        end
    end.

%% Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
%% nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
xa_mac_body_binders(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_mac_body_binders(Rem, Acc);
                false ->
                    Hd = al_car(E),
                    Args = al_cdr(E),
                    Hn = case (is_atom(Hd) andalso (not (Hd =:= nil orelse Hd =:= []))) of
                        true -> string:lowercase(al_str(Hd));
                        false -> ""
                    end,
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_mac_body_binders(Rem, Acc);
                        false ->
                            Nacc = case al_null((is_list(Args) andalso Args =/= [])) of
                                true -> Acc;
                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                                    true -> xa_mac_bnd_names_avl(al_car(Args), Acc);
                                    false -> case ((Hn =:= "lambda") orelse (Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                        true -> xa_mac_param_names_avl(al_car(Args), Acc);
                                        false -> case ((Hn =:= "def") orelse
                                            (Hn =:= "defun") orelse
                                            (Hn =:= "def-") orelse
                                            (Hn =:= "defun-local") orelse
                                            (Hn =:= "defmacro")) of
                                            true -> xa_mac_param_names_avl(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_nth(1, Args);
                                                    false -> nil
                                                end,
                                                xa_mac_param_names_avl([al_car(Args)], Acc)
                                            );
                                            false -> case ((Hn =:= "setq") orelse (Hn =:= "__xa_setq") orelse (Hn =:= "defvar")) of
                                                true -> xa_mac_param_names_avl([al_car(Args)], Acc);
                                                false -> case ((Hn =:= "if-some") orelse
                                                    (Hn =:= "when-some") orelse
                                                    (Hn =:= "if-match") orelse
                                                    (Hn =:= "when-match") orelse
                                                    (Hn =:= "for") orelse
                                                    (Hn =:= "dotimes") orelse
                                                    (Hn =:= "dolist")) of
                                                    true -> xa_mac_pat_syms_avl([al_car(Args)], Acc);
                                                    false -> case (Hn =:= "match") of
                                                        true -> xa_mac_cls_pat_syms_avl(al_cdr(Args), Acc);
                                                        false -> case (Hn =:= "recv-match") of
                                                            true -> xa_mac_cls_pat_syms_avl(Args, Acc);
                                                            false -> Acc
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end,
                            xa_mac_body_binders(xa_mod_push_any(E, Rem), Nacc)
                    end
            end
    end.

%% Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds.
xa_mac_typed_params(Params, Rebound, Acc) ->
    case al_null((is_list(Params) andalso Params =/= [])) of
        true -> Acc;
        false ->
            P = al_car(Params),
            Nacc = case ((is_list(P) andalso P =/= []) andalso
                is_atom(al_car(P)) andalso
                (not al_null(al_car(P))) andalso
                al_pairp(al_cdr(P)) andalso
                al_null(xa_sb_has_p(string:lowercase(al_str(al_car(P))), Rebound))) of
                true -> xa_avl_put(string:lowercase(al_str(al_car(P))), al_nth(1, P), Acc);
                false -> Acc
            end,
            xa_mac_typed_params(al_cdr(Params), Rebound, Nacc)
    end.

%% Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
%% cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
xa_mac_def_scope_stbl(Params, Body, Stbl) ->
    Typed = xa_mac_typed_params(Params, nil, nil),
    Scoped = case (Typed =:= nil orelse Typed =:= []) of
        true -> nil;
        false ->
            Rebound = xa_mac_body_binders(Body, nil),
            case (Rebound =:= nil orelse Rebound =:= []) of
                true -> Typed;
                false -> xa_mac_typed_params(Params, Rebound, nil)
            end
    end,
    xa_avl_put(" ?mtparams", Scoped, Stbl).

%% Count only the new output spine cells and their forms. Its unchanged suffix is already counted.
xa_mac_top_count_new(Acc, Prev, Cnt, Lim) ->
    case (Cnt > Lim) of
        true -> error("Sandbox error: expanded expression too large");
        false -> case (Acc =:= Prev) of
            true -> Cnt;
            false -> xa_mac_top_count_new(
                al_cdr(Acc),
                Prev,
                xa_mac_count_nodes_spine(al_car(Acc), nil, (Cnt + 1), Lim),
                Lim
            )
        end
    end.

%% Scopes `stbl` with `__fn_tparams` when a `__xa_mod_top` form wraps a generic `def`/`defun`, so `let` binder
%% validation inside module-scoped generics sees the function's type parameters.
xa_mac_mod_top_stbl(Inner, Stbl) ->
    case ((is_list(Inner) andalso Inner =/= []) andalso
        is_atom(al_car(Inner)) andalso
        al_pairp(al_cdr(Inner)) andalso
        al_pairp(al_nth(1, Inner)) andalso
        al_truthy(xa_str_in(string:lowercase(al_str(al_car(Inner))), "def", "def-", "defun", "defun-local"))) of
        true ->
            Hi = xa_parse_fn_hdr(al_nth(1, Inner), "Function error"),
            xa_avl_put("__fn_tparams", xa_str_list_to_avl(al_nth(2, Hi), nil), Stbl);
        false -> Stbl
    end.

%% Check the size of newly emitted forms before expanding the next top-level form.
xa_mac_top_next(Forms, Stbl, Gid, Acc, Prev, Lim, Cnt) ->
    N = case (Lim =:= nil orelse Lim =:= []) of
        true -> Cnt;
        false -> xa_mac_top_count_new(Acc, Prev, Cnt, Lim)
    end,
    xa_mac_expand_top_counted(Forms, Stbl, Gid, Acc, Lim, N).

%% Iterate the top-level expansion, retaining the sandbox node count across steps.
xa_mac_expand_top_counted(Forms, Stbl, Gid, Acc, Lim, Cnt) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true -> Hn = al_str(al_car(F)),
                case al_truthy(xa_nt_carrier_p(F)) of
                    true -> R = xa_mac_rw_gen_preds(xa_nt_expand_decl(F, Stbl, Acc), Acc, Stbl, Gid, nil),
                    xa_mac_top_next(Rem, Stbl, al_cdr(R), al_car(R), Acc, Lim, Cnt);
                    false -> case ((Hn =:= "defstruct") orelse (Hn =:= "struct")) of
                        true -> R_1 = xa_mac_rw_gen_preds(xa_mac_expand_defstruct(F, Stbl, Acc), Acc, Stbl, Gid, nil),
                        xa_mac_top_next(Rem, Stbl, al_cdr(R_1), al_car(R_1), Acc, Lim, Cnt);
                        false -> case (Hn =:= "data") of
                            true -> R_2 = xa_mac_rw_gen_preds(xa_mac_expand_data(F, Stbl, Acc), Acc, Stbl, Gid, nil),
                            xa_mac_top_next(Rem, Stbl, al_cdr(R_2), al_car(R_2), Acc, Lim, Cnt);
                            false -> case ((Hn =:= "export") orelse
                                (Hn =:= "extern-c") orelse
                                (Hn =:= "export-c") orelse
                                (Hn =:= "__xa_mod_priv_meta") orelse
                                (Hn =:= "__xa_struct_meta") orelse
                                (Hn =:= "__xa_data_meta") orelse
                                (Hn =:= "__xa_type_meta") orelse
                                (Hn =:= "__xa_newtype_meta")) of
                                true -> xa_mac_top_next(Rem, Stbl, Gid, al_cons(F, Acc), Acc, Lim, Cnt);
                                false -> case (Hn =:= "__xa_mod_top") of
                                    true -> Inner = al_nth(2, F),
                                    case al_null(xa_mac_has_match_loop([Inner])) of
                                        true -> xa_mac_top_next(Rem, Stbl, Gid, al_cons(F, Acc), Acc, Lim, Cnt);
                                        false ->
                                            Rw = xa_mac_rw_eval(Inner, nil, xa_mac_mod_top_stbl(Inner, Stbl), Gid),
                                            xa_mac_top_next(
                                                Rem,
                                                Stbl,
                                                al_cdr(Rw),
                                                al_cons(['__xa_mod_top', al_nth(1, F), al_car(Rw)], Acc),
                                                Acc,
                                                Lim,
                                                Cnt
                                            )
                                    end;
                                    false -> case ((Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "def") orelse (Hn =:= "def-")) of
                                        true -> Normhd = case ((Hn =:= "def") orelse (Hn =:= "defun")) of
                                            true -> defun;
                                            false -> 'defun-local'
                                        end,
                                        Hdr = al_nth(1, F),
                                        Fnstbl = case (is_list(Hdr) andalso Hdr =/= []) of
                                            true ->
                                                Hi = xa_parse_fn_hdr(Hdr, "Function error"),
                                                xa_avl_put("__fn_tparams", xa_str_list_to_avl(al_nth(2, Hi), nil), Stbl);
                                            false -> Stbl
                                        end,
                                        Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
                                        Hasret = al_nth(0, Sig),
                                        Rawret = al_nth(1, Sig),
                                        Hascap = al_nth(2, Sig),
                                        Rawcap = al_nth(3, Sig),
                                        Body = al_nth(4, Sig),
                                        BodyNeeds = xa_mac_has_match_loop(Body),
                                        case ((BodyNeeds =:= nil orelse BodyNeeds =:= []) andalso
                                            al_null(xa_mac_params_need_p(al_nth(2, F))) andalso
                                            al_null(xa_mac_ret_needs_p(Hasret, Rawret))) of
                                            true ->
                                                Nf = case ((Hn =:= "def") orelse (Hn =:= "def-")) of
                                                    true -> al_cons(Normhd, al_cdr(F));
                                                    false -> F
                                                end,
                                                xa_mac_top_next(Rem, Stbl, Gid, al_cons(Nf, Acc), Acc, Lim, Cnt);
                                            false ->
                                                Rwp = xa_mac_rw_param_preds(al_nth(2, F), Fnstbl, Gid, nil),
                                                Rwr = xa_mac_rw_ret_pred(Hasret, Rawret, Fnstbl, al_cdr(Rwp)),
                                                Rw_1 = case al_truthy(BodyNeeds) of
                                                    true -> xa_mac_rw_list(Body, nil, xa_mac_def_scope_stbl(al_nth(2, F), Body, Fnstbl), al_cdr(Rwr));
                                                    false -> al_cons(Body, al_cdr(Rwr))
                                                end,
                                                Withcap = case al_truthy(Hascap) of
                                                    true -> al_cons(Rawcap, al_car(Rw_1));
                                                    false -> al_car(Rw_1)
                                                end,
                                                Nrest = case al_truthy(Hasret) of
                                                    true -> ['->' | al_cons(al_car(Rwr), Withcap)];
                                                    false -> Withcap
                                                end,
                                                Nf_1 = [Normhd | [Hdr | al_cons(al_car(Rwp), Nrest)]],
                                                xa_mac_top_next(Rem, Stbl, al_cdr(Rw_1), al_cons(Nf_1, Acc), Acc, Lim, Cnt)
                                        end;
                                        false -> case al_null(xa_mac_has_match_loop([F])) of
                                            true -> xa_mac_top_next(Rem, Stbl, Gid, al_cons(F, Acc), Acc, Lim, Cnt);
                                            false -> Rw_2 = xa_mac_rw_eval(F, nil, Stbl, Gid),
                                            xa_mac_top_next(Rem, Stbl, al_cdr(Rw_2), al_cons(al_car(Rw_2), Acc), Acc, Lim, Cnt)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> case al_null(xa_mac_has_match_loop([F])) of
                    true -> xa_mac_top_next(Rem, Stbl, Gid, al_cons(F, Acc), Acc, Lim, Cnt);
                    false -> Rw_3 = xa_mac_rw_eval(F, nil, Stbl, Gid),
                    xa_mac_top_next(Rem, Stbl, al_cdr(Rw_3), al_cons(al_car(Rw_3), Acc), Acc, Lim, Cnt)
                end
            end
    end.

%% Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output.
xa_mac_expand_top_loop(Forms, Stbl, Gid, Acc) ->
    Hit = xa_avl_get("__sbx_nodelim", Stbl),
    Lim = al_cdr(Hit),
    Cnt = case (Hit =:= nil orelse Hit =:= []) of
        true -> 0;
        false -> xa_mac_count_nodes_spine(Acc, nil, 0, Lim)
    end,
    case (al_truthy(Hit) andalso (Cnt > Lim)) of
        true -> error("Sandbox error: expanded expression too large");
        false -> xa_mac_expand_top_counted(Forms, Stbl, Gid, Acc, Lim, Cnt)
    end.

%% Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code.
xa_internal_op_name_p(Hn) ->
    xa_str_in(
        Hn,
        "__xa_raw_f64_struct",
        "__xa_raw_f64_ref",
        "__xa_raw_i64_struct",
        "__xa_raw_i64_ref",
        "__xa_raw_f64_struct_p",
        "__xa_raw_i64_struct_p",
        "__xa_plain_vec_p",
        "__xa_lam_ret",
        "__xa_recv_stash_take",
        "__xa_recv_stash_put",
        "__xa_recv_deadline",
        "__xa_recv_mbox_raw",
        "__xa_uniq",
        "__xa_while",
        "__xa_setq",
        "__xa_str_range_to_sym",
        "__xa_map_get_str_range",
        "__xa_mod_priv_meta",
        "__xa_mod_meta",
        "__xa_mod_top",
        "__xa_contract_fail",
        "__xa_contract_nonnegative",
        "__xa_contract_assert",
        "__xa_contract_check",
        "__xa_str_range_eq",
        "__xa_str_range_to_str",
        "__xa_slice_chk",
        "__xa_struct_meta",
        "__xa_data_meta",
        "__xa_type_meta",
        "__xa_par_run",
        "__xa_future",
        "__xa_par_vec",
        "__xa_par_ref",
        "__xa_ffi_cb",
        "__xa_ntbase",
        "__xa_ntu",
        "__xa_ntb",
        "__xa_ntwrap",
        "__xa_ntunwrap",
        "__xa_newtype_meta"
    ).

%% Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings.
xa_chk_licm_pfx_p(S) ->
    ((al_len(S) >= 10) andalso
        (al_at(S, 0) =:= 95) andalso
        (al_at(S, 1) =:= 95) andalso
        (al_sub(string:lowercase(S), 0, 10) =:= "__xa_licm_")).

%% Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
%% allowing `__xa_licm_`).
xa_chk_bad_bind_p(S, AllowLicm) ->
    N = al_len(S),
    case (N < 5) of
        true -> nil;
        false ->
            C0 = al_at(S, 0),
            case (C0 =:= 95) of
                true -> case (al_at(S, 1) =:= 95) of
                    true ->
                        Low = string:lowercase(S),
                        case (Low =:= "__xa_vec_lit") of
                            true -> true;
                            false -> case al_truthy(xa_internal_op_name_p(Low)) of
                                true -> true;
                                false -> case (al_sub(Low, 0, 5) =:= "__xa_") of
                                    true -> case al_truthy(AllowLicm) of
                                        true -> al_null(xa_chk_licm_pfx_p(Low));
                                        false -> true
                                    end;
                                    false -> nil
                                end
                            end
                        end;
                    false -> nil
                end;
                false -> case ((N =:= 5) andalso ((C0 =:= 113) orelse (C0 =:= 81))) of
                    true -> (string:lowercase(S) =:= "quote");
                    false -> nil
                end
            end
    end.

%% Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps.
xa_chk_bad_val_sym_p(S) ->
    case ((al_len(S) >= 5) andalso (al_at(S, 0) =:= 95) andalso (al_at(S, 1) =:= 95)) of
        true ->
            Low = string:lowercase(S),
            case ((Low =:= "__xa_vec_lit") orelse al_truthy(xa_internal_op_name_p(Low))) of
                true -> true;
                false -> ((al_sub(Low, 0, 5) =:= "__xa_") andalso al_null(xa_chk_licm_pfx_p(Low)))
            end;
        false -> nil
    end.

%% Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
%% aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
xa_mtp_shielded_bi_p(Nm) ->
    ((Nm =:= "error") orelse
        ((not ((al_len(Nm) >= 5) andalso (al_sub(Nm, 0, 5) =:= "__xa_"))) andalso
            (not al_null(xa_op_required_cap(Nm))))).

%% Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
%% `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
xa_chk_bad_op_head_opts(S, AllowStash) ->
    case ((al_len(S) >= 5) andalso (al_at(S, 0) =:= 95) andalso (al_at(S, 1) =:= 95)) of
        true ->
            Low = string:lowercase(S),
            case (al_truthy(AllowStash) andalso
                ((Low =:= "__xa_recv_stash_take") orelse (Low =:= "__xa_recv_stash_put"))) of
                true -> nil;
                false -> case al_truthy(xa_internal_op_name_p(Low)) of
                    true -> true;
                    false -> case (Low =:= "__xa_vec_lit") of
                        true -> nil;
                        false -> case ((al_len(Low) > 7) andalso
                            (al_sub(Low, 0, 7) =:= "__xa_b_") andalso
                            al_truthy(xa_mtp_shielded_bi_p(al_sub(Low, 7, al_len(Low))))) of
                            true -> nil;
                            false -> (al_sub(Low, 0, 5) =:= "__xa_")
                        end
                    end
                end
            end;
        false -> nil
    end.

%% Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist.
xa_chk_push_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_chk_push_list(al_cdr(Xs), al_cons(al_car(Xs), Acc));
            false -> al_cons(Xs, Acc)
        end
    end.

%% Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack.
xa_chk_push_exprs(Xs, Istop, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_chk_push_exprs(al_cdr(Xs), Istop, al_cons(al_cons(al_car(Xs), Istop), Acc));
            false -> al_cons(al_cons(Xs, Istop), Acc)
        end
    end.

%% Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails.
xa_chk_push_proper_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_chk_push_proper_list(al_cdr(Xs), al_cons(al_car(Xs), Acc));
            false -> error("Malformed expression: improper argument list")
        end
    end.

%% Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails.
xa_chk_push_proper_exprs(Xs, Istop, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_chk_push_proper_exprs(al_cdr(Xs), Istop, al_cons(al_cons(al_car(Xs), Istop), Acc));
            false -> error("Malformed expression: improper argument list")
        end
    end.

%% Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols. A
%% `#(...)` vector literal in a refinement predicate (the `__xa_vec_lit` form, or a vector object from the daemon's
%% reader) has only its elements checked: data, and the holes of a quasiquoted template.
xa_chk_decl_loop(Dstk) ->
    case (Dstk =:= nil orelse Dstk =:= []) of
        true -> true;
        false ->
            D = al_car(Dstk),
            Rem = al_cdr(Dstk),
            case is_atom(D) of
                true -> Dn = al_str(D),
                case al_truthy(xa_chk_bad_bind_p(Dn, nil)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ Dn));
                    false -> xa_chk_decl_loop(Rem)
                end;
                false -> case al_truthy(xa_sym_type_quote_p(D)) of
                    true -> xa_chk_decl_loop(Rem);
                    false -> case ((is_list(D) andalso D =/= []) andalso
                        is_atom(al_car(D)) andalso
                        (al_str(al_car(D)) =:= "__xa_vec_lit")) of
                        true -> xa_chk_decl_loop(xa_chk_push_list(al_cdr(D), Rem));
                        false -> case (is_tuple(D) andalso element(1, D) =:= al_vec) of
                            true -> xa_chk_decl_loop(xa_append_fast(xa_qq_vec_to_list(D, (al_len(D) - 1), nil), Rem));
                            false -> case (is_list(D) andalso D =/= []) of
                                true -> xa_chk_decl_loop(xa_chk_push_list(D, Rem));
                                false -> xa_chk_decl_loop(Rem)
                            end
                        end
                    end
                end
            end
    end.

%% Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
%% queueing RHS expressions.
xa_chk_let_bnds(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> al_cons([Bnds], Acc);
            false -> B = al_car(Bnds),
            case (is_list(B) andalso B =/= []) of
                true ->
                    V = al_car(B),
                    _Ok = case is_atom(V) of
                        true -> case al_truthy(xa_chk_bad_bind_p(al_str(V), true)) of
                            true -> error(("Forbidden internal compiler op in user code: " ++ al_str(V)));
                            false -> true
                        end;
                        false -> case (is_list(V) andalso V =/= []) of
                            true -> Vn = al_car(V),
                            case is_atom(Vn) of
                                true ->
                                    _Vok = case al_truthy(xa_chk_bad_bind_p(al_str(Vn), true)) of
                                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Vn)));
                                        false -> true
                                    end,
                                    xa_chk_decl_loop(xa_chk_push_list(al_cdr(V), nil));
                                false -> xa_chk_decl_loop([V])
                            end;
                            false -> true
                        end
                    end,
                    xa_chk_let_bnds(al_cdr(Bnds), xa_chk_push_exprs(al_cdr(B), nil, Acc));
                false ->
                    _Ok_1 = case (is_atom(B) andalso al_truthy(xa_chk_bad_bind_p(al_str(B), true))) of
                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(B)));
                        false -> true
                    end,
                    xa_chk_let_bnds(al_cdr(Bnds), Acc)
            end
        end
    end.

%% Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation.
xa_chk_cond_cls(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> al_cons([Cls], Acc);
            false -> Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_chk_cond_cls(al_cdr(Cls), xa_chk_push_exprs(Cl, nil, Acc));
                false -> xa_chk_cond_cls(al_cdr(Cls), al_cons([Cl], Acc))
            end
        end
    end.

%% Queues `case` clause bodies for validation while skipping literal datum key lists.
xa_chk_case_cls(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> al_cons([Cls], Acc);
            false -> Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_chk_case_cls(al_cdr(Cls), xa_chk_push_exprs(al_cdr(Cl), nil, Acc));
                false -> xa_chk_case_cls(al_cdr(Cls), al_cons([Cl], Acc))
            end
        end
    end.

%% Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns.
xa_chk_pat_loop(Pstk) ->
    case (Pstk =:= nil orelse Pstk =:= []) of
        true -> true;
        false ->
            P = al_car(Pstk),
            Rem = al_cdr(Pstk),
            case is_atom(P) of
                true -> Pn = al_str(P),
                case al_truthy(xa_chk_bad_bind_p(Pn, nil)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ Pn));
                    false -> xa_chk_pat_loop(Rem)
                end;
                false -> case al_null((is_list(P) andalso P =/= [])) of
                    true -> xa_chk_pat_loop(Rem);
                    false -> Hd = al_car(P),
                    case is_atom(Hd) of
                        true ->
                            Hn = string:lowercase(al_str(Hd)),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_chk_pat_loop(Rem);
                                false -> case al_truthy(xa_chk_bad_bind_p(Hn, nil)) of
                                    true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Hd)));
                                    false -> xa_chk_pat_loop(xa_chk_push_list(al_cdr(P), Rem))
                                end
                            end;
                        false -> xa_chk_pat_loop(xa_chk_push_list(P, Rem))
                    end
                end
            end
    end.

%% Validates patterns and queues guard/body expressions for every clause of a `match` form.
xa_chk_match_cls(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> al_cons([Cls], Acc);
            false -> Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    _Pok = xa_chk_pat_loop([al_car(Cl)]),
                    xa_chk_match_cls(al_cdr(Cls), xa_chk_push_exprs(al_cdr(Cl), nil, Acc));
                false -> xa_chk_match_cls(al_cdr(Cls), al_cons([Cl], Acc))
            end
        end
    end.

%% Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops.
xa_chk_recv_cls(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> al_cons([Cls], Acc);
            false -> Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xa_chk_recv_cls(al_cdr(Cls), al_cons([Cl], Acc));
                false ->
                    Pat = al_car(Cl),
                    case ((is_list(Pat) andalso Pat =/= []) andalso
                        is_atom(al_car(Pat)) andalso
                        (string:lowercase(al_str(al_car(Pat))) =:= ":after")) of
                        true ->
                            xa_chk_recv_cls(
                                al_cdr(Cls),
                                xa_chk_push_exprs(al_cdr(Cl), nil, xa_chk_push_exprs(al_cdr(Pat), nil, Acc))
                            );
                        false ->
                            _Pok = xa_chk_pat_loop([Pat]),
                            Rest = al_cdr(Cl),
                            Exprs = case ((is_list(Rest) andalso Rest =/= []) andalso
                                is_atom(al_car(Rest)) andalso
                                (string:lowercase(al_str(al_car(Rest))) =:= ":when")) of
                                true -> al_cdr(Rest);
                                false -> Rest
                            end,
                            xa_chk_recv_cls(al_cdr(Cls), xa_chk_push_exprs(Exprs, nil, Acc))
                    end
            end
        end
    end.

%% Validates symbol elements as non-internal binders and queues any compound elements for expression checking.
xa_chk_syms_or_exprs(Xs, AllowLicm, Rem) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Rem;
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> case is_atom(Xs) of
                true ->
                    case al_truthy(xa_chk_bad_bind_p(al_str(Xs), AllowLicm)) of
                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Xs)));
                        false -> Rem
                    end;
                false -> al_cons([Xs], Rem)
            end;
            false -> X = al_car(Xs),
            case is_atom(X) of
                true ->
                    case al_truthy(xa_chk_bad_bind_p(al_str(X), AllowLicm)) of
                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(X)));
                        false -> xa_chk_syms_or_exprs(al_cdr(Xs), AllowLicm, Rem)
                    end;
                false -> xa_chk_syms_or_exprs(al_cdr(Xs), AllowLicm, al_cons([X], Rem))
            end
        end
    end.

%% Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
%% (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
%% on a signature whose earlier parameters carry refinements.
xa_chk_param_list_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> P = al_car(Ps),
            case is_atom(P) of
                true -> xa_chk_param_list_p(al_cdr(Ps));
                false -> case ((is_list(P) andalso P =/= []) andalso
                    is_atom(al_car(P)) andalso
                    al_truthy(xa_proper_list_p(P)) andalso
                    al_pairp(al_cdr(P))) of
                    true -> xa_chk_param_list_p(al_cdr(Ps));
                    false -> nil
                end
            end
        end
    end.

%% Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
%% `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
%% identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
xa_rest_marker_p(P) ->
    (P =:= '&rest').

%% Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`.
xa_rest_marker_idx(Ps, I) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> -1;
        false -> case al_truthy(xa_rest_marker_p(al_car(Ps))) of
            true -> I;
            false -> xa_rest_marker_idx(al_cdr(Ps), (I + 1))
        end
    end.

%% Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
%% stays gradual and is accepted.
xa_rest_list_type_p(Rawt) ->
    case (Rawt =:= nil orelse Rawt =:= []) of
        true -> true;
        false -> case is_atom(Rawt) of
            true -> (string:lowercase(al_str(Rawt)) =:= "list");
            false -> case ((is_list(Rawt) andalso Rawt =/= []) andalso is_atom(al_car(Rawt))) of
                true -> (string:lowercase(al_str(al_car(Rawt))) =:= "list");
                false -> nil
            end
        end
    end.

%% Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
%% required and `!unique` is rejected.
xa_chk_rest_type(Rawt) ->
    case al_truthy(xa_type_is_unique_p(Rawt)) of
        true -> error("Type error: &rest parameter cannot be unique");
        false -> case al_truthy(xa_bor_type_p(Rawt)) of
            true -> error(xa_bor_pos_msg());
            false -> case al_truthy(xa_rest_list_type_p(Rawt)) of
                true -> true;
                false -> error("Type error: &rest parameter annotation must be a list type")
            end
        end
    end.

%% Validates the raw annotation of the rest parameter following a `&rest` marker, if any.
xa_chk_rest_tail_type(Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso
        al_pairp(al_car(Rest)) andalso
        al_pairp(al_cdr(al_car(Rest)))) of
        true -> xa_chk_rest_type(al_nth(1, al_car(Rest)));
        false -> true
    end.

%% Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
%% and never `!unique` (the list-type requirement is enforced after type-alias expansion).
xa_chk_rest_tail(Rest) ->
    case al_null((is_list(Rest) andalso Rest =/= [])) of
        true -> error("Type error: &rest must be followed by a rest parameter");
        false -> case (not al_null(al_cdr(Rest))) of
            true -> error("Type error: no parameters may follow &rest");
            false -> case is_atom(al_car(Rest)) of
                true -> case al_truthy(xa_chk_bad_bind_p(al_str(al_car(Rest)), nil)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ al_str(al_car(Rest))));
                    false -> true
                end;
                false -> case (al_pairp(al_car(Rest)) andalso
                    al_truthy(xa_proper_list_p(al_car(Rest))) andalso
                    is_atom(al_car(al_car(Rest))) andalso
                    al_pairp(al_cdr(al_car(Rest))) andalso
                    al_null(al_cdr(al_cdr(al_car(Rest))))) of
                    true -> case al_truthy(xa_chk_bad_bind_p(al_str(al_car(al_car(Rest))), nil)) of
                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(al_car(al_car(Rest)))));
                        false -> case al_truthy(xa_type_is_unique_p(al_nth(1, al_car(Rest)))) of
                            true -> error("Type error: &rest parameter cannot be unique");
                            false -> xa_chk_decl_loop([al_car(Rest)])
                        end
                    end;
                    false -> error("Type error: invalid &rest parameter specification")
                end
            end
        end
    end.

%% Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails.
xa_chk_typed_params(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> case (is_atom(Ps) andalso al_truthy(xa_chk_bad_bind_p(al_str(Ps), nil))) of
                true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Ps)));
                false -> true
            end;
            false -> P = al_car(Ps),
            case al_truthy(xa_rest_marker_p(P)) of
                true -> xa_chk_rest_tail(al_cdr(Ps));
                false -> case is_atom(P) of
                    true -> case al_truthy(xa_chk_bad_bind_p(al_str(P), nil)) of
                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(P)));
                        false -> xa_chk_typed_params(al_cdr(Ps))
                    end;
                    false -> case (is_list(P) andalso P =/= []) of
                        true -> _Ok = xa_chk_decl_loop([P]),
                        xa_chk_typed_params(al_cdr(Ps));
                        false -> xa_chk_typed_params(al_cdr(Ps))
                    end
                end
            end
        end
    end.

%% Duplicate binder / case-key checks (run on the raw user forms before expansion).
%% Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
xa_chk_binder_name(B) ->
    case is_atom(B) of
        true -> B;
        false -> case ((is_list(B) andalso B =/= []) andalso is_atom(al_car(B))) of
            true -> al_car(B);
            false -> nil
        end
    end.

%% Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`.
xa_chk_dup_binders(Xs, Seen, What, Ctx) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> true;
        false ->
            Nm = xa_chk_binder_name(al_car(Xs)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_chk_dup_binders(al_cdr(Xs), Seen, What, Ctx);
                false ->
                    Key = string:lowercase(al_str(Nm)),
                    case al_null(al_null(xa_sb_has_p(Key, Seen))) of
                        true -> error(("Duplicate " ++ (What ++ (" " ++ (al_str(Nm) ++ (" in " ++ Ctx))))));
                        false -> xa_chk_dup_binders(al_cdr(Xs), xa_avl_put(Key, true, Seen), What, Ctx)
                    end
            end
    end.

%% Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists.
xa_chk_dup_let_bnds(Bnds, Seen, Hn) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> true;
        false ->
            B = al_car(Bnds),
            Nm = case (is_list(B) andalso B =/= []) of
                true -> xa_chk_binder_name(al_car(B));
                false -> xa_chk_binder_name(B)
            end,
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_chk_dup_let_bnds(al_cdr(Bnds), Seen, Hn);
                false ->
                    Key = string:lowercase(al_str(Nm)),
                    case al_null(al_null(xa_sb_has_p(Key, Seen))) of
                        true -> error(("Duplicate binding " ++ (al_str(Nm) ++ (" in " ++ Hn))));
                        false -> xa_chk_dup_let_bnds(al_cdr(Bnds), xa_avl_put(Key, true, Seen), Hn)
                    end
            end
    end.

%% Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide.
xa_chk_case_key_tag(K) ->
    case (K =:= nil orelse K =:= []) of
        true -> "o:nil";
        false -> case is_atom(K) of
            true -> ("y:" ++ string:lowercase(al_str(K)));
            false -> case is_number(K) of
                true -> ("n:" ++ al_str(K));
                false -> case is_list(K) of
                    true -> ("s:" ++ K);
                    false -> ("o:" ++ al_str(K))
                end
            end
        end
    end.

%% Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms.
xa_chk_case_keys(Ks, Seen) ->
    case al_null((is_list(Ks) andalso Ks =/= [])) of
        true -> Seen;
        false ->
            Tag = xa_chk_case_key_tag(al_car(Ks)),
            case al_null(al_null(xa_sb_has_p(Tag, Seen))) of
                true ->
                    error(("Duplicate case key " ++ case al_null(al_car(Ks)) of
    true -> "nil";
    false -> al_str(al_car(Ks))
end));
                false -> xa_chk_case_keys(al_cdr(Ks), xa_avl_put(Tag, true, Seen))
            end
    end.

%% Walks all non-default `case` arms to enforce uniqueness of every match key before lowering.
xa_chk_case_dups(Cls, Seen) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_null(xa_case_is_def_head_p(al_car(Cl)))) of
                true ->
                    Hd = al_car(Cl),
                    xa_chk_case_dups(
                        al_cdr(Cls),
                        xa_chk_case_keys(
                            case (is_list(Hd) andalso Hd =/= []) of
                                true -> Hd;
                                false -> case (Hd =:= nil orelse Hd =:= []) of
                                    true -> nil;
                                    false -> [Hd]
                                end
                            end,
                            Seen
                        )
                    );
                false -> xa_chk_case_dups(al_cdr(Cls), Seen)
            end
    end.

%% Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head.
xa_chk_dup_form(Hn, Args) ->
    case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
        true -> Fn0 = case (is_list(Args) andalso Args =/= []) of
            true -> xa_def_hdr_name(al_car(Args));
            false -> nil
        end,
        case ((not (Fn0 =:= nil orelse Fn0 =:= [])) andalso al_pairp(al_cdr(Args))) of
            true -> xa_chk_dup_binders(al_nth(1, Args), nil, "parameter", al_str(Fn0));
            false -> true
        end;
        false -> case (Hn =:= "lambda") of
            true -> case (is_list(Args) andalso Args =/= []) of
                true -> xa_chk_dup_binders(al_car(Args), nil, "parameter", "lambda");
                false -> true
            end;
            false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true -> xa_chk_dup_binders(al_car(Args), nil, "variable", Hn);
                    false -> true
                end;
                false -> case ((Hn =:= "let") orelse (Hn =:= "par-let")) of
                    true -> case (is_list(Args) andalso Args =/= []) of
                        true -> xa_chk_dup_let_bnds(al_car(Args), nil, Hn);
                        false -> true
                    end;
                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                        true -> xa_chk_case_dups(al_cdr(Args), nil);
                        false -> true
                    end
                end
            end
        end
    end.

%% Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
%% malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
%% The messages mirror the reference evaluator's.
%% Computes the length of a proper list or returns `-1` if the list is improper (dotted).
xa_chk_plen(Xs, N) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xa_chk_plen(al_cdr(Xs), (N + 1));
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> N;
            false -> -1
        end
    end.

%% Identifies special forms whose argument list shape and arity are strictly checked before expansion.
xa_chk_shape_special_p(Hn) ->
    xa_str_in(
        Hn,
        "if",
        "let",
        "par-let",
        "let*",
        "quote",
        "setq",
        "while",
        "lambda",
        "bind",
        "mv-let",
        "case",
        "cond",
        "defvar",
        "match",
        "recv-match",
        "def",
        "defun",
        "def-",
        "defun-local",
        "return-val",
        "progn",
        "and",
        "or",
        "with-arena",
        "catch-return",
        "values",
        "future",
        "->>",
        "quasiquote",
        "unquote",
        "unquote-splicing"
    ).

%% Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs.
xa_chk_shape_let_bnds(Bnds, Hn) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> error(("Malformed " ++ (Hn ++ " bindings list")));
            false -> B = al_car(Bnds),
            N = case (is_list(B) andalso B =/= []) of
                true -> xa_chk_plen(B, 0);
                false -> -1
            end,
            case ((N =:= 2) andalso
                al_null(al_null(al_car(B))) andalso
                (is_atom(al_car(B)) orelse (al_pairp(al_car(B)) andalso is_atom(al_car(al_car(B)))))) of
                true -> xa_chk_shape_let_bnds(al_cdr(Bnds), Hn);
                false -> error(("Invalid " ++ (Hn ++ (" binding: " ++ format_sexp(B)))))
            end
        end
    end.

%% Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs.
xa_chk_shape_params(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> error("Malformed argument list");
            false -> P = al_car(Ps),
            case ((is_atom(P) andalso al_null((P =:= nil orelse P =:= []))) orelse
                ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)))) of
                true -> xa_chk_shape_params(al_cdr(Ps));
                false -> error("Malformed argument list")
            end
        end
    end.

%% Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types.
xa_chk_shape_lam_bind_params(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> error("Malformed argument list");
            false -> P = al_car(Ps),
            case (is_atom(P) andalso al_null((P =:= nil orelse P =:= []))) of
                true -> xa_chk_shape_lam_bind_params(al_cdr(Ps));
                false -> case ((is_list(P) andalso P =/= []) andalso
                    (xa_chk_plen(P, 0) =:= 2) andalso
                    is_atom(al_car(P)) andalso
                    al_null(al_null(al_car(P)))) of
                    true -> case al_truthy(xa_type_is_unique_p(al_nth(1, P))) of
                        true -> error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
                        false ->
                            _B = xa_bor_chk_lambda_param(al_nth(1, P)),
                            xa_chk_shape_lam_bind_params(al_cdr(Ps))
                    end;
                    false -> error("Malformed argument list")
                end
            end
        end
    end.

%% Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms.
xa_chk_shape_case_cls(Cls, Seen) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> error("Malformed case clauses");
                false -> case (xa_chk_plen(Cl, 0) < 1) of
                    true -> error("Malformed case clauses");
                    false -> case (al_pairp(al_car(Cl)) andalso (xa_chk_plen(al_car(Cl), 0) < 0)) of
                        true -> error("Malformed case datum list");
                        false -> case al_truthy(xa_case_is_def_head_p(al_car(Cl))) of
                            true -> case al_truthy(Seen) of
                                true -> error("Duplicate else clause in case");
                                false -> xa_chk_shape_case_cls(al_cdr(Cls), true)
                            end;
                            false -> xa_chk_shape_case_cls(al_cdr(Cls), Seen)
                        end
                    end
                end
            end
    end.

%% Validates that every `cond` clause is a non-empty proper list.
xa_chk_shape_cond_cls(Cls) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (Cl =:= nil orelse Cl =:= []) of
                true -> error("Empty cond clause");
                false -> case (xa_chk_plen(Cl, 0) < 1) of
                    true -> error("Malformed cond clauses");
                    false -> xa_chk_shape_cond_cls(al_cdr(Cls))
                end
            end
    end.

%% Validates that every `match` clause is a non-empty proper list.
xa_chk_shape_match_cls(Cls) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (xa_chk_plen(Cl, 0) < 1) of
                true -> error("Malformed match clauses");
                false -> xa_chk_shape_match_cls(al_cdr(Cls))
            end
    end.

%% Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
%% `return-val`, `future`, and `->>`.
xa_chk_shape_form_b(Hn, Args, N) ->
    case (Hn =:= "case") of
        true -> case (N < 1) of
            true -> error("case requires a key expression");
            false -> xa_chk_shape_case_cls(al_cdr(Args), nil)
        end;
        false -> case (Hn =:= "cond") of
            true -> xa_chk_shape_cond_cls(Args);
            false -> case (Hn =:= "defvar") of
                true -> case ((N =:= 2) andalso is_atom(al_car(Args)) andalso al_null(al_null(al_car(Args)))) of
                    true -> true;
                    false -> error("defvar requires name and value")
                end;
                false -> case (Hn =:= "match") of
                    true -> case (N < 1) of
                        true -> error("match requires a scrutinee expression");
                        false -> xa_chk_shape_match_cls(al_cdr(Args))
                    end;
                    false -> case (Hn =:= "recv-match") of
                        true -> case (N < 1) of
                            true -> error("recv-match: expected at least one clause");
                            false -> xa_chk_shape_match_cls(Args)
                        end;
                        false -> case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                            true -> case ((N >= 3) andalso is_atom(al_car(Args)) andalso al_null(al_null(al_car(Args)))) of
                                true -> xa_chk_shape_params(al_nth(1, Args));
                                false -> case ((N >= 3) andalso
                                    al_pairp(al_car(Args)) andalso
                                    al_truthy(xa_proper_list_p(al_car(Args))) andalso
                                    is_atom(al_car(al_car(Args))) andalso
                                    al_null(al_null(al_car(al_car(Args))))) of
                                    true -> Hi = xa_parse_fn_hdr(al_car(Args), "Function error"),
                                    _Rl = xa_vecn_chk_sig_roles(Hi, Args),
                                    xa_chk_shape_params(al_nth(1, Args));
                                    false -> error("defun requires name, params, and body")
                                end
                            end;
                            false -> case (Hn =:= "return-val") of
                                true -> case (N > 1) of
                                    true -> error("return-val expects at most 1 arg");
                                    false -> true
                                end;
                                false -> case (Hn =:= "future") of
                                    true -> case (N =:= 1) of
                                        true -> true;
                                        false -> error("future expects 1 arg")
                                    end;
                                    false -> case (Hn =:= "->>") of
                                        true -> case (N < 1) of
                                            true -> error("Syntax error: ->> requires at least 1 argument");
                                            false -> xa_chk_shape_thread_steps(al_cdr(Args))
                                        end;
                                        false -> true
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
%% a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
xa_lam_ret_has_uniq_list_p(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_type_is_unique_p(al_car(Xs))) of
            true -> true;
            false -> xa_lam_ret_has_uniq_list_p(al_cdr(Xs))
        end
    end.

%% Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`).
xa_lam_ret_has_uniq_p(Rt) ->
    case al_truthy(xa_type_is_unique_p(Rt)) of
        true -> true;
        false -> case ((is_list(Rt) andalso Rt =/= []) andalso
            is_atom(al_car(Rt)) andalso
            (string:lowercase(al_str(al_car(Rt))) =:= "values") andalso
            al_pairp(al_cdr(Rt))) of
            true -> xa_lam_ret_has_uniq_list_p(al_cdr(Rt));
            false -> nil
        end
    end.

%% First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
%% `while`, `lambda`, and `mv-let`.
xa_chk_shape_form_a(Hn, Args, N) ->
    case (Hn =:= "if") of
        true -> case ((N < 2) orelse (N > 3)) of
            true -> error("Malformed if");
            false -> true
        end;
        false -> case ((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) of
            true -> case (N < 2) of
                true -> error(("Malformed " ++ Hn));
                false -> xa_chk_shape_let_bnds(al_car(Args), Hn)
            end;
            false -> case (Hn =:= "quote") of
                true -> case (N =:= 1) of
                    true -> true;
                    false -> error("quote expects 1 arg")
                end;
                false -> case (Hn =:= "quasiquote") of
                    true -> case (N =:= 1) of
                        true -> true;
                        false -> error("quasiquote expects 1 arg")
                    end;
                    false -> case (Hn =:= "unquote") of
                        true -> case (N =:= 1) of
                            true -> true;
                            false -> error("unquote expects 1 arg")
                        end;
                        false -> case (Hn =:= "unquote-splicing") of
                            true -> case (N =:= 1) of
                                true -> true;
                                false -> error("unquote-splicing expects 1 arg")
                            end;
                            false -> case (Hn =:= "setq") of
                                true -> case al_null((N =:= 2)) of
                                    true -> error("Malformed setq");
                                    false -> case (is_atom(al_car(Args)) andalso al_null(al_null(al_car(Args)))) of
                                        true -> true;
                                        false -> error(("setq target must be symbol: " ++ format_sexp(al_car(Args))))
                                    end
                                end;
                                false -> case (Hn =:= "while") of
                                    true -> case (N < 1) of
                                        true -> error("Malformed while");
                                        false -> true
                                    end;
                                    false -> case (Hn =:= "lambda") of
                                        true -> case (N < 2) of
                                            true -> error("lambda requires params and body");
                                            false -> case (al_pairp(al_cdr(Args)) andalso
                                                is_atom(al_nth(1, Args)) andalso
                                                (al_str(al_nth(1, Args)) =:= "->") andalso
                                                (N < 4)) of
                                                true -> error("Malformed lambda: -> return type requires a body");
                                                false -> case (al_pairp(al_cdr(Args)) andalso
                                                    is_atom(al_nth(1, Args)) andalso
                                                    (al_str(al_nth(1, Args)) =:= "->") andalso
                                                    al_truthy(xa_lam_ret_has_uniq_p(al_nth(2, Args)))) of
                                                    true -> error("Type error: uniqueness annotation ! is not supported in lambda return type");
                                                    false -> xa_chk_shape_lam_bind_params(xa_ref_lam_strip_preds(al_car(Args)))
                                                end
                                            end
                                        end;
                                        false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                                            true -> case (N < 3) of
                                                true -> error("mv-let requires vars, producer, and body");
                                                false -> xa_chk_shape_lam_bind_params(al_car(Args))
                                            end;
                                            false -> xa_chk_shape_form_b(Hn, Args, N)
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

%% Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion.
xa_chk_shape_form(Hn, Args) ->
    case al_truthy(xa_chk_shape_special_p(Hn)) of
        true ->
            N = xa_chk_plen(Args, 0),
            case (N < 0) of
                true -> error(("Malformed " ++ (Hn ++ ": improper argument list")));
                false -> xa_chk_shape_form_a(Hn, Args, N)
            end;
        false -> true
    end.

%% Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion.
xa_chk_internal_form(Hd, Hn, Args, Istop, Rem, AllowStash) ->
    _Shape = xa_chk_shape_form(Hn, Args),
    case (Hn =:= "quote") of
        true -> xa_check_internal_loop(Rem, AllowStash);
        false -> case (Hn =:= "__xa_vec_lit") of
            true -> case (xa_chk_plen(Args, 0) < 0) of
                true -> error("Malformed vector literal: improper argument list");
                false -> xa_check_internal_loop(Rem, AllowStash)
            end;
            false -> _Dup = xa_chk_dup_form(Hn, Args),
            xa_chk_internal_form_b(Hd, Hn, Args, Istop, Rem, AllowStash)
        end
    end.

%% Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist.
xa_chk_push_qq_list(Xs, D, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_chk_push_qq_list(al_cdr(Xs), D, al_cons(al_cons(al_car(Xs), D), Stk));
            false -> al_cons(al_cons(Xs, D), Stk)
        end
    end.

%% Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
%% check stack.
xa_chk_push_qq_unq(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            D = al_cdr(It),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_chk_push_qq_unq(Rem, Out);
                false ->
                    Hd = al_car(E),
                    Tl = al_cdr(E),
                    case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit")) of
                        true -> xa_chk_push_qq_unq(xa_chk_push_qq_list(Tl, D, Rem), Out);
                        false -> case (is_atom(Hd) andalso
                            ((string:lowercase(al_str(Hd)) =:= "unquote") orelse
                                (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso
                            (is_list(Tl) andalso Tl =/= []) andalso
                            al_null(al_cdr(Tl))) of
                            true -> case (D =:= 0) of
                                true -> xa_chk_push_qq_unq(Rem, al_cons([al_car(Tl)], Out));
                                false -> xa_chk_push_qq_unq(al_cons(al_cons(al_car(Tl), (D - 1)), Rem), Out)
                            end;
                            false -> case (is_atom(Hd) andalso
                                (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso
                                (is_list(Tl) andalso Tl =/= []) andalso
                                al_null(al_cdr(Tl))) of
                                true -> xa_chk_push_qq_unq(al_cons(al_cons(al_car(Tl), (D + 1)), Rem), Out);
                                false -> xa_chk_push_qq_unq([al_cons(Hd, D) | al_cons(al_cons(Tl, D), Rem)], Out)
                            end
                        end
                    end
            end
    end.

%% Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack.
xa_chk_push_qq_unq_raw(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            D = al_cdr(It),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_chk_push_qq_unq_raw(Rem, Out);
                false ->
                    Hd = al_car(E),
                    Tl = al_cdr(E),
                    case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit")) of
                        true -> xa_chk_push_qq_unq_raw(xa_chk_push_qq_list(Tl, D, Rem), Out);
                        false -> case (is_atom(Hd) andalso
                            ((string:lowercase(al_str(Hd)) =:= "unquote") orelse
                                (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso
                            (is_list(Tl) andalso Tl =/= []) andalso
                            al_null(al_cdr(Tl))) of
                            true -> case (D =:= 0) of
                                true -> xa_chk_push_qq_unq_raw(Rem, al_cons(al_car(Tl), Out));
                                false -> xa_chk_push_qq_unq_raw(al_cons(al_cons(al_car(Tl), (D - 1)), Rem), Out)
                            end;
                            false -> case (is_atom(Hd) andalso
                                (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso
                                (is_list(Tl) andalso Tl =/= []) andalso
                                al_null(al_cdr(Tl))) of
                                true -> xa_chk_push_qq_unq_raw(al_cons(al_cons(al_car(Tl), (D + 1)), Rem), Out);
                                false -> xa_chk_push_qq_unq_raw([al_cons(Hd, D) | al_cons(al_cons(Tl, D), Rem)], Out)
                            end
                        end
                    end
            end
    end.

%% Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names.
xa_chk_defmacro_params_bad(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case is_atom(Ps) of
            true -> case al_truthy(xa_chk_bad_bind_p(al_str(Ps), nil)) of
                true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Ps)));
                false -> true
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> P = al_car(Ps),
                _Ok = case (is_atom(P) andalso al_truthy(xa_chk_bad_bind_p(al_str(P), nil))) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ al_str(P)));
                    false -> true
                end,
                xa_chk_defmacro_params_bad(al_cdr(Ps));
                false -> true
            end
        end
    end.

%% Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
%% `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
xa_chk_internal_form_b(Hd, Hn, Args, Istop, Rem, AllowStash) ->
    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
        true -> xa_check_internal_loop(Rem, AllowStash);
        false -> case (Hn =:= "quasiquote") of
            true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                true -> xa_check_internal_loop(xa_chk_push_qq_unq([al_cons(al_car(Args), 0)], Rem), AllowStash);
                false -> xa_check_internal_loop(Rem, AllowStash)
            end;
            false -> case (al_truthy(Istop) andalso (Hn =:= "defmacro")) of
                true -> case ((is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args)) andalso
                    al_pairp(al_cdr(al_cdr(Args)))) of
                    true ->
                        _Mok = case (is_atom(al_car(Args)) andalso al_truthy(xa_chk_bad_bind_p(al_str(al_car(Args)), nil))) of
                            true -> error(("Forbidden internal compiler op in user code: " ++ al_str(al_car(Args))));
                            false -> true
                        end,
                        _Pok = xa_chk_defmacro_params_bad(al_nth(1, Args)),
                        xa_check_internal_loop(xa_chk_push_exprs(al_cdr(al_cdr(Args)), nil, Rem), AllowStash);
                    false -> xa_check_internal_loop(Rem, AllowStash)
                end;
                false -> case al_truthy(xa_chk_bad_op_head_opts(Hn, AllowStash)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Hd)));
                    false -> case (al_truthy(Istop) andalso (Hn =:= "trait")) of
                        true -> xa_check_internal_loop(xa_chk_trait_args(Args, Rem), AllowStash);
                        false -> case (al_truthy(Istop) andalso (Hn =:= "impl")) of
                            true -> case (is_list(Args) andalso Args =/= []) of
                                true ->
                                    _Dok = xa_chk_decl_loop([al_car(Args)]),
                                    xa_check_internal_loop(xa_chk_push_exprs(al_cdr(Args), true, Rem), AllowStash);
                                false -> xa_check_internal_loop(Rem, AllowStash)
                            end;
                            false -> case ((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) of
                                true -> case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        xa_check_internal_loop(
                                            xa_chk_push_exprs(al_cdr(Args), nil, xa_chk_let_bnds(al_car(Args), Rem)),
                                            AllowStash
                                        );
                                    false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                end;
                                false -> case (Hn =:= "cond") of
                                    true -> xa_check_internal_loop(xa_chk_cond_cls(Args, Rem), AllowStash);
                                    false -> case (Hn =:= "case") of
                                        true -> case (is_list(Args) andalso Args =/= []) of
                                            true -> xa_check_internal_loop(al_cons([al_car(Args)], xa_chk_case_cls(al_cdr(Args), Rem)), AllowStash);
                                            false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                        end;
                                        false -> case (Hn =:= "match") of
                                            true -> case (is_list(Args) andalso Args =/= []) of
                                                true -> xa_check_internal_loop(al_cons([al_car(Args)], xa_chk_match_cls(al_cdr(Args), Rem)), AllowStash);
                                                false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                            end;
                                            false -> case (Hn =:= "recv-match") of
                                                true -> xa_check_internal_loop(xa_chk_recv_cls(Args, Rem), AllowStash);
                                                false -> case (Hn =:= "lambda") of
                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                        true ->
                                                            _Pok_1 = xa_chk_typed_params(al_car(Args)),
                                                            Lh = xa_parse_lambda_hdr(Args),
                                                            _Rok = case al_truthy(al_nth(2, Lh)) of
                                                                true -> xa_chk_decl_loop([al_nth(3, Lh)]);
                                                                false -> true
                                                            end,
                                                            xa_check_internal_loop(xa_chk_push_exprs(al_nth(4, Lh), nil, Rem), AllowStash);
                                                        false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                                    end;
                                                    false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                        true -> case (is_list(Args) andalso Args =/= []) of
                                                            true ->
                                                                _Pok_2 = xa_chk_typed_params(al_car(Args)),
                                                                xa_check_internal_loop(xa_chk_push_exprs(al_cdr(Args), nil, Rem), AllowStash);
                                                            false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                                        end;
                                                        false -> case ((Hn =:= "setq") orelse (Hn =:= "defvar")) of
                                                            true -> case (is_list(Args) andalso Args =/= []) of
                                                                true ->
                                                                    Vn = al_car(Args),
                                                                    case is_atom(Vn) of
                                                                        true ->
                                                                            case al_truthy(xa_chk_bad_bind_p(al_str(Vn), (Hn =:= "setq"))) of
                                                                                true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Vn)));
                                                                                false -> xa_check_internal_loop(xa_chk_push_exprs(al_cdr(Args), nil, Rem), AllowStash)
                                                                            end;
                                                                        false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                                                    end;
                                                                false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                                            end;
                                                            false -> case (al_truthy(Istop) andalso
                                                                ((Hn =:= "defun") orelse (Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local"))) of
                                                                true -> Fn = case (is_list(Args) andalso Args =/= []) of
                                                                    true -> xa_def_hdr_name(al_car(Args));
                                                                    false -> nil
                                                                end,
                                                                case ((not (Fn =:= nil orelse Fn =:= [])) andalso
                                                                    al_pairp(al_cdr(Args)) andalso
                                                                    al_truthy(xa_chk_param_list_p(al_nth(1, Args)))) of
                                                                    true ->
                                                                        _Fnok = case al_truthy(xa_chk_bad_bind_p(al_str(Fn), nil)) of
                                                                            true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Fn)));
                                                                            false -> true
                                                                        end,
                                                                        _Hdok = case al_pairp(al_car(Args)) of
                                                                            true -> xa_chk_decl_loop([al_car(Args)]);
                                                                            false -> true
                                                                        end,
                                                                        _Pok_3 = xa_chk_typed_params(al_nth(1, Args)),
                                                                        Rest = al_cdr(al_cdr(Args)),
                                                                        case al_truthy(xa_defun_has_ret_p(Rest)) of
                                                                            true ->
                                                                                _Rok_1 = xa_chk_decl_loop([al_nth(1, Rest)]),
                                                                                xa_check_internal_loop(xa_chk_push_exprs(al_cdr(al_cdr(Rest)), nil, Rem), AllowStash);
                                                                            false -> xa_check_internal_loop(xa_chk_push_exprs(Rest, nil, Rem), AllowStash)
                                                                        end;
                                                                    false -> xa_check_internal_loop(xa_chk_push_exprs(Args, nil, Rem), AllowStash)
                                                                end;
                                                                false -> case (al_truthy(Istop) andalso
                                                                    ((Hn =:= "defstruct") orelse (Hn =:= "struct") orelse (Hn =:= "data") orelse (Hn =:= "type"))) of
                                                                    true -> _Dok_1 = xa_chk_decl_loop(xa_chk_push_list(xa_nt_decl_args(Hn, Args), nil)),
                                                                    xa_check_internal_loop(Rem, AllowStash);
                                                                    false -> case (al_truthy(Istop) andalso (Hn =:= "export")) of
                                                                        true -> xa_check_internal_loop(xa_chk_syms_or_exprs(Args, nil, Rem), AllowStash);
                                                                        false -> case (al_truthy(Istop) andalso ((Hn =:= "extern-c") orelse (Hn =:= "export-c"))) of
                                                                            true -> _Dok_2 = xa_chk_decl_loop(xa_chk_push_list(Args, nil)),
                                                                            xa_check_internal_loop(Rem, AllowStash);
                                                                            false -> case (al_truthy(Istop) andalso
                                                                                (Hn =:= "module") andalso
                                                                                (is_list(Args) andalso Args =/= []) andalso
                                                                                al_truthy(xa_proper_list_p(Args))) of
                                                                                true -> xa_check_internal_loop(
                                                                                    al_cons([al_car(Args)], xa_chk_push_exprs(al_cdr(Args), true, Rem)),
                                                                                    AllowStash
                                                                                );
                                                                                false -> xa_check_internal_loop(xa_chk_push_proper_exprs(Args, nil, Rem), AllowStash)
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

%% Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
%% forbidden `__xa_*` ops.
xa_check_internal_loop(Stk, AllowStash) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Istop = al_cdr(Top),
            case is_atom(Expr) of
                true -> Sn = al_str(Expr),
                case al_truthy(xa_chk_bad_val_sym_p(Sn)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ Sn));
                    false -> xa_check_internal_loop(Rem, AllowStash)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_check_internal_loop(Rem, AllowStash);
                    false -> Hd = al_car(Expr),
                    case is_atom(Hd) of
                        true -> xa_chk_internal_form(Hd, string:lowercase(al_str(Hd)), al_cdr(Expr), Istop, Rem, AllowStash);
                        false -> xa_check_internal_loop(xa_chk_push_proper_exprs(Expr, nil, Rem), AllowStash)
                    end
                end
            end
    end.

%% Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
%% (optionally allowing host stash ops in trusted evaluator builds).
xa_check_no_internal_ops_opts(Forms, AllowStash) ->
    xa_check_internal_loop(xa_chk_push_exprs(Forms, true, nil), AllowStash).

%% Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
%% `__xa_*` ops.
xa_check_no_internal_ops(Forms) ->
    xa_check_no_internal_ops_opts(Forms, nil).

%% Zero-alloc spine walker for `xa-chk-int-syms-loop`, walking list tails in place and filtering heads by identity
%% and first byte before calling `string-downcase`.
% local
xa_chk_int_syms_spine(Xs, Rem, AllowStash) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> E = al_car(Xs),
        Tl = al_cdr(Xs),
        case (is_list(E) andalso E =/= []) of
            true -> xa_chk_int_syms_loop(
                al_cons(E, case (Tl =:= nil orelse Tl =:= []) of
                    true -> Rem;
                    false -> al_cons(al_cons(0, Tl), Rem)
                end),
                AllowStash
            );
            false -> case is_atom(E) of
                true -> Sn = al_str(E),
                case al_truthy(xa_chk_bad_val_sym_p(Sn)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ Sn));
                    false -> xa_chk_int_syms_spine(Tl, Rem, AllowStash)
                end;
                false -> xa_chk_int_syms_spine(Tl, Rem, AllowStash)
            end
        end;
        false -> case is_atom(Xs) of
            true -> Sn_1 = al_str(Xs),
            case al_truthy(xa_chk_bad_val_sym_p(Sn_1)) of
                true -> error(("Forbidden internal compiler op in user code: " ++ Sn_1));
                false -> xa_chk_int_syms_loop(Rem, AllowStash)
            end;
            false -> xa_chk_int_syms_loop(Rem, AllowStash)
        end
    end.

%% Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
%% shape checks.
xa_chk_int_syms_loop(Stk, AllowStash) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> Sn = al_str(E),
                case al_truthy(xa_chk_bad_val_sym_p(Sn)) of
                    true -> error(("Forbidden internal compiler op in user code: " ++ Sn));
                    false -> xa_chk_int_syms_loop(Rem, AllowStash)
                end;
                false -> case al_null((is_list(E) andalso E =/= [])) of
                    true -> xa_chk_int_syms_loop(Rem, AllowStash);
                    false -> case (al_car(E) =:= 0) of
                        true -> xa_chk_int_syms_spine(al_cdr(E), Rem, AllowStash);
                        false -> Hd = al_car(E),
                        Tl = al_cdr(E),
                        case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit')) of
                            true -> xa_chk_int_syms_loop(Rem, AllowStash);
                            false -> case (Hd =:= quasiquote) of
                                true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                                    true -> xa_chk_int_syms_loop(xa_chk_push_qq_unq_raw([al_cons(al_car(Tl), 0)], Rem), AllowStash);
                                    false -> xa_chk_int_syms_loop(Rem, AllowStash)
                                end;
                                false -> case is_atom(Hd) of
                                    true -> Raw = al_str(Hd),
                                    N = al_len(Raw),
                                    C0 = case (N > 0) of
                                        true -> al_at(Raw, 0);
                                        false -> 0
                                    end,
                                    case (((N >= 5) andalso (C0 =:= 95) andalso (al_at(Raw, 1) =:= 95)) orelse
                                        (((N =:= 5) orelse (N =:= 10)) andalso ((C0 =:= 113) orelse (C0 =:= 81))) orelse
                                        ((N =:= 6) andalso ((C0 =:= 115) orelse (C0 =:= 83))) orelse
                                        ((N =:= 9) andalso ((C0 =:= 100) orelse (C0 =:= 68)))) of
                                        true ->
                                            Hn = string:lowercase(Raw),
                                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                                true -> xa_chk_int_syms_loop(Rem, AllowStash);
                                                false -> case (Hn =:= "quasiquote") of
                                                    true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                                                        true -> xa_chk_int_syms_loop(xa_chk_push_qq_unq_raw([al_cons(al_car(Tl), 0)], Rem), AllowStash);
                                                        false -> xa_chk_int_syms_loop(Rem, AllowStash)
                                                    end;
                                                    false -> case al_truthy(xa_chk_bad_op_head_opts(Hn, AllowStash)) of
                                                        true -> error(("Forbidden internal compiler op in user code: " ++ al_str(Hd)));
                                                        false -> xa_chk_int_syms_spine(xa_nt_decl_args(Hn, Tl), Rem, AllowStash)
                                                    end
                                                end
                                            end;
                                        false -> xa_chk_int_syms_spine(Tl, Rem, AllowStash)
                                    end;
                                    false -> xa_chk_int_syms_spine(E, Rem, AllowStash)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
%% (optionally allowing host stash ops in trusted evaluator builds).
xa_check_no_internal_syms_only_opts(Forms, AllowStash) ->
    xa_chk_int_syms_loop(xa_chk_push_list(Forms, nil), AllowStash).

%% Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references.
xa_check_no_internal_syms_only(Forms) ->
    xa_check_no_internal_syms_only_opts(Forms, nil).

%% Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine.
xa_sb_std_or_int_name_p(S) ->
    Low = string:lowercase(S),
    (((al_len(Low) >= 7) andalso (al_sub(Low, 0, 7) =:= "xa-std-")) orelse
        ((al_len(Low) >= 8) andalso (al_sub(Low, 0, 8) =:= "xa-pvec-")) orelse
        ((al_len(Low) >= 5) andalso (al_sub(Low, 0, 5) =:= "__xa_"))).

%% Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names.
xa_sb_check_no_std_redef(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> true;
        false ->
            F0 = al_car(Forms),
            F = case ((is_list(F0) andalso F0 =/= []) andalso
                (al_car(F0) =:= '__xa_mod_top') andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "defun") orelse
                        (Hn =:= "defun-local") orelse
                        (Hn =:= "def") orelse
                        (Hn =:= "def-") orelse
                        (Hn =:= "defvar")) of
                        true ->
                            Nm = case al_pairp(al_cdr(F)) of
                                true -> xa_def_hdr_name(al_nth(1, F));
                                false -> nil
                            end,
                            case ((not (Nm =:= nil orelse Nm =:= [])) andalso al_truthy(xa_sb_std_or_int_name_p(al_str(Nm)))) of
                                true -> error("Sandbox forbids redefining stdlib/internal functions");
                                false -> xa_sb_check_no_std_redef(al_cdr(Forms))
                            end;
                        false -> xa_sb_check_no_std_redef(al_cdr(Forms))
                    end;
                false -> xa_sb_check_no_std_redef(al_cdr(Forms))
            end
    end.

%% Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits.
xa_sb_check_proper_list(Xs, Lim) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (Lim =< 0) of
            true -> error("Sandbox quoted literal too large");
            false -> case (is_list(Xs) andalso Xs =/= []) of
                true -> xa_sb_check_proper_list(al_cdr(Xs), (Lim - 1));
                false -> error("Sandbox improper list in code position")
            end
        end
    end.

%% Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode.
xa_sb_check_quoted_loop(Qstk, Qcnt) ->
    case (Qcnt > 4096) of
        true -> error("Sandbox quoted literal too large");
        false -> case (Qstk =:= nil orelse Qstk =:= []) of
            true -> Qcnt;
            false -> Top = al_car(Qstk),
            Rem = al_cdr(Qstk),
            Val = al_car(Top),
            D = al_cdr(Top),
            case (D > 128) of
                true -> error("Sandbox AST depth limit exceeded");
                false -> case (is_list(Val) andalso Val =/= []) of
                    true -> S1 = al_cons(al_cons(al_cdr(Val), D), Rem),
                    xa_sb_check_quoted_loop(al_cons(al_cons(al_car(Val), (D + 1)), S1), (Qcnt + 1));
                    false -> xa_sb_check_quoted_loop(Rem, Qcnt)
                end
            end
        end
    end.

%% Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget.
xa_sb_check_quoted(Datum, Depth, Nodes) ->
    Qcnt = xa_sb_check_quoted_loop([al_cons(Datum, Depth)], 0),
    Nn = (Nodes + (Qcnt + 1)),
    case (Nn > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> Nn
    end.

%% Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
%% and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
xa_sb_check_qq_vec(Xs, D, Qqd, Qstk, Astk, Nodes, Qcnt) ->
    case (Qcnt > 4096) of
        true -> error("Sandbox quoted literal too large");
        false -> case (Nodes > 32768) of
            true -> error("Sandbox AST node limit exceeded");
            false -> case (Xs =:= nil orelse Xs =:= []) of
                true -> xa_sb_check_qq_loop(Qstk, Astk, Nodes, Qcnt);
                false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
                    true -> error("Malformed vector literal");
                    false -> El = al_car(Xs),
                    Rest = al_cdr(Xs),
                    case ((Qqd =:= 0) andalso
                        (is_list(El) andalso El =/= []) andalso
                        is_atom(al_car(El)) andalso
                        (string:lowercase(al_str(al_car(El))) =:= "unquote-splicing")) of
                        true ->
                            case al_null(xa_qq_one_arg_p(al_cdr(El))) of
                                true -> error("Sandbox improper list in code position");
                                false ->
                                    xa_sb_check_qq_vec(
                                        Rest,
                                        D,
                                        Qqd,
                                        Qstk,
                                        al_cons(al_cons(al_nth(1, El), (D + 1)), Astk),
                                        (Nodes + 2),
                                        (Qcnt + 1)
                                    )
                            end;
                        false -> xa_sb_check_qq_vec(Rest, D, Qqd, al_cons([El, (D + 1), Qqd], Qstk), Astk, (Nodes + 1), (Qcnt + 1))
                    end
                end
            end
        end
    end.

%% Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes.
xa_sb_check_qq_loop(Qstk, Astk, Nodes, Qcnt) ->
    case (Qcnt > 4096) of
        true -> error("Sandbox quoted literal too large");
        false -> case (Nodes > 32768) of
            true -> error("Sandbox AST node limit exceeded");
            false -> case (Qstk =:= nil orelse Qstk =:= []) of
                true -> al_cons(Astk, Nodes);
                false -> Top = al_car(Qstk),
                Rem = al_cdr(Qstk),
                Val = al_nth(0, Top),
                D = al_nth(1, Top),
                Qqd = al_nth(2, Top),
                case (D > 128) of
                    true -> error("Sandbox AST depth limit exceeded");
                    false -> case al_null((is_list(Val) andalso Val =/= [])) of
                        true -> xa_sb_check_qq_loop(Rem, Astk, (Nodes + 1), Qcnt);
                        false -> Hd = al_car(Val),
                        Tl = al_cdr(Val),
                        case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit")) of
                            true -> xa_sb_check_qq_vec(Tl, D, Qqd, Rem, Astk, (Nodes + 1), (Qcnt + 1));
                            false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "unquote")) of
                                true -> case al_null(xa_qq_one_arg_p(Tl)) of
                                    true -> error("Sandbox improper list in code position");
                                    false -> case (Qqd =:= 0) of
                                        true -> xa_sb_check_qq_loop(Rem, al_cons(al_cons(al_car(Tl), (D + 1)), Astk), (Nodes + 2), Qcnt);
                                        false -> xa_sb_check_qq_loop(al_cons([al_car(Tl), (D + 1), (Qqd - 1)], Rem), Astk, (Nodes + 1), (Qcnt + 1))
                                    end
                                end;
                                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) of
                                    true -> case al_null(xa_qq_one_arg_p(Tl)) of
                                        true -> error("Sandbox improper list in code position");
                                        false -> case (Qqd =:= 0) of
                                            true -> error("unquote-splicing (,@) only valid inside list quasiquote");
                                            false -> xa_sb_check_qq_loop(al_cons([al_car(Tl), (D + 1), (Qqd - 1)], Rem), Astk, (Nodes + 1), (Qcnt + 1))
                                        end
                                    end;
                                    false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote")) of
                                        true -> case al_null(xa_qq_one_arg_p(Tl)) of
                                            true -> error("Sandbox improper list in code position");
                                            false -> xa_sb_check_qq_loop(al_cons([al_car(Tl), (D + 1), (Qqd + 1)], Rem), Astk, (Nodes + 1), (Qcnt + 1))
                                        end;
                                        false -> case ((Qqd =:= 0) andalso
                                            (is_list(Hd) andalso Hd =/= []) andalso
                                            is_atom(al_car(Hd)) andalso
                                            (string:lowercase(al_str(al_car(Hd))) =:= "unquote-splicing")) of
                                            true -> case al_null(xa_qq_one_arg_p(al_cdr(Hd))) of
                                                true -> error("Sandbox improper list in code position");
                                                false ->
                                                    xa_sb_check_qq_loop(
                                                        al_cons([Tl, D, 0], Rem),
                                                        al_cons(al_cons(al_nth(1, Hd), (D + 1)), Astk),
                                                        (Nodes + 2),
                                                        (Qcnt + 1)
                                                    )
                                            end;
                                            false -> S1 = al_cons([Tl, D, Qqd], Rem),
                                            xa_sb_check_qq_loop(al_cons([Hd, (D + 1), Qqd], S1), Astk, (Nodes + 1), (Qcnt + 1))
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

%% Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget.
xa_sb_push_list_checked(Xs, Depth, Stk, Nodes) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> al_cons(Stk, Nodes);
            false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> xa_sb_push_list_checked(al_cdr(Xs), Depth, al_cons(al_cons(al_car(Xs), Depth), Stk), (Nodes + 1))
            end
        end
    end.

%% Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits.
xa_sb_check_decl_loop(Dstk, Nodes) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Dstk =:= nil orelse Dstk =:= []) of
            true -> Nodes;
            false -> Top = al_car(Dstk),
            Rem = al_cdr(Dstk),
            Node = al_car(Top),
            D = al_cdr(Top),
            case (D > 128) of
                true -> error("Sandbox AST depth limit exceeded");
                false -> case al_null((is_list(Node) andalso Node =/= [])) of
                    true -> xa_sb_check_decl_loop(Rem, (Nodes + 1));
                    false -> Pr = xa_sb_push_list_checked(Node, (D + 1), Rem, (Nodes + 1)),
                    xa_sb_check_decl_loop(al_car(Pr), al_cdr(Pr))
                end
            end
        end
    end.

%% Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps.
xa_sb_check_let_bnds(Bnds, Depth, Stk, Nodes) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Bnds =:= nil orelse Bnds =:= []) of
            true -> al_cons(Stk, Nodes);
            false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> B = al_car(Bnds),
                case (al_null((is_list(B) andalso B =/= [])) orelse
                    al_null(al_pairp(al_cdr(B))) orelse
                    (not al_null(al_cdr(al_cdr(B))))) of
                    true -> error("Sandbox improper list in code position");
                    false ->
                        Lhs = al_car(B),
                        Rhs = al_nth(1, B),
                        case is_atom(Lhs) of
                            true -> xa_sb_check_let_bnds(al_cdr(Bnds), Depth, al_cons(al_cons(Rhs, (Depth + 2)), Stk), (Nodes + 2));
                            false -> case ((is_list(Lhs) andalso Lhs =/= []) andalso
                                is_atom(al_car(Lhs)) andalso
                                al_pairp(al_cdr(Lhs)) andalso
                                al_null(al_cdr(al_cdr(Lhs)))) of
                                true -> Nn = xa_sb_check_decl_loop([al_cons(al_nth(1, Lhs), (Depth + 2))], (Nodes + 2)),
                                xa_sb_check_let_bnds(al_cdr(Bnds), Depth, al_cons(al_cons(Rhs, (Depth + 2)), Stk), Nn);
                                false -> error("Sandbox improper list in code position")
                            end
                        end
                end
            end
        end
    end.

%% Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget.
xa_sb_check_cond_cls(Cls, Depth, Stk, Nodes) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> al_cons(Stk, Nodes);
            false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> Cl = al_car(Cls),
                case al_null((is_list(Cl) andalso Cl =/= [])) of
                    true -> error("Sandbox improper list in code position");
                    false ->
                        Pr = xa_sb_push_list_checked(Cl, (Depth + 2), Stk, (Nodes + 1)),
                        xa_sb_check_cond_cls(al_cdr(Cls), Depth, al_car(Pr), al_cdr(Pr))
                end
            end
        end
    end.

%% Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps.
xa_sb_check_case_cls(Cls, Depth, Stk, Nodes) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> al_cons(Stk, Nodes);
            false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> Cl = al_car(Cls),
                case al_null((is_list(Cl) andalso Cl =/= [])) of
                    true -> error("Sandbox improper list in code position");
                    false ->
                        Nn = xa_sb_check_quoted(al_car(Cl), (Depth + 2), (Nodes + 1)),
                        Pr = xa_sb_push_list_checked(al_cdr(Cl), (Depth + 2), Stk, Nn),
                        xa_sb_check_case_cls(al_cdr(Cls), Depth, al_car(Pr), al_cdr(Pr))
                end
            end
        end
    end.

%% Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity.
xa_sb_push_pat_args(Xs, Depth, Ordepth, Pstk, Nodes, Arms) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> [Pstk, Nodes, Arms];
            false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> xa_sb_push_pat_args(
                    al_cdr(Xs),
                    Depth,
                    Ordepth,
                    al_cons([al_car(Xs), Depth, Ordepth], Pstk),
                    (Nodes + 1),
                    (Arms + 1)
                )
            end
        end
    end.

%% Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
%% product <=64.
xa_sb_check_pat_loop(Pstk, Nodes, Orprod) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Pstk =:= nil orelse Pstk =:= []) of
            true -> al_cons(Nodes, Orprod);
            false -> Top = al_car(Pstk),
            Rem = al_cdr(Pstk),
            Pat = al_nth(0, Top),
            D = al_nth(1, Top),
            Od = al_nth(2, Top),
            case (D > 128) of
                true -> error("Sandbox AST depth limit exceeded");
                false -> case al_null((is_list(Pat) andalso Pat =/= [])) of
                    true -> xa_sb_check_pat_loop(Rem, (Nodes + 1), Orprod);
                    false -> Hd = al_car(Pat),
                    case is_atom(Hd) of
                        true ->
                            Hn = string:lowercase(al_str(Hd)),
                            case (Hn =:= "quote") of
                                true -> case (al_null(al_pairp(al_cdr(Pat))) orelse (not al_null(al_cdr(al_cdr(Pat))))) of
                                    true -> error("Sandbox improper list in code position");
                                    false ->
                                        Nn = xa_sb_check_quoted(al_nth(1, Pat), (D + 1), (Nodes + 1)),
                                        xa_sb_check_pat_loop(Rem, Nn, Orprod)
                                end;
                                false -> case (Hn =:= "__xa_vec_lit") of
                                    true -> _Ok = xa_sb_check_proper_list(al_cdr(Pat), 4096),
                                    Nn_1 = xa_sb_check_quoted(al_cdr(Pat), (D + 1), (Nodes + 1)),
                                    xa_sb_check_pat_loop(Rem, Nn_1, Orprod);
                                    false -> case (Hn =:= "or") of
                                        true -> Nod = (Od + 1),
                                        Pr = xa_sb_push_pat_args(al_cdr(Pat), (D + 1), Nod, Rem, (Nodes + 1), 0),
                                        Arms = al_nth(2, Pr),
                                        Mult = case (Arms > 1) of
                                            true -> Arms;
                                            false -> 1
                                        end,
                                        Nprod = (Orprod * Mult),
                                        case ((Arms > 16) orelse (Nod > 4) orelse (Nprod > 64)) of
                                            true -> error("Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded");
                                            false -> xa_sb_check_pat_loop(al_car(Pr), al_nth(1, Pr), Nprod)
                                        end;
                                        false -> Pr_1 = xa_sb_push_pat_args(al_cdr(Pat), (D + 1), Od, Rem, (Nodes + 1), 0),
                                        xa_sb_check_pat_loop(al_car(Pr_1), al_nth(1, Pr_1), Orprod)
                                    end
                                end
                            end;
                        false ->
                            Pr_2 = xa_sb_push_pat_args(Pat, (D + 1), Od, Rem, (Nodes + 1), 0),
                            xa_sb_check_pat_loop(al_car(Pr_2), al_nth(1, Pr_2), Orprod)
                    end
                end
            end
        end
    end.

%% Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps.
xa_sb_check_match_cls(Cls, Depth, Stk, Nodes, Ormult) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> [Stk, Nodes, Ormult];
            false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> Cl = al_car(Cls),
                case al_null((is_list(Cl) andalso Cl =/= [])) of
                    true -> error("Sandbox improper list in code position");
                    false ->
                        Ppr = xa_sb_check_pat_loop([[al_car(Cl), (Depth + 2), 0]], (Nodes + 1), 1),
                        Nn = al_car(Ppr),
                        Nm = case (al_cdr(Ppr) > 1) of
                            true -> (Ormult + al_cdr(Ppr));
                            false -> Ormult
                        end,
                        case (Nm > 256) of
                            true -> error("Sandbox match complexity limit exceeded");
                            false ->
                                Pr = xa_sb_push_list_checked(al_cdr(Cl), (Depth + 2), Stk, Nn),
                                xa_sb_check_match_cls(al_cdr(Cls), Depth, al_car(Pr), al_cdr(Pr), Nm)
                        end
                end
            end
        end
    end.

%% Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits.
xa_sb_check_recv_cls(Cls, Depth, Stk, Nodes, Ormult) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> [Stk, Nodes, Ormult];
            false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> Cl = al_car(Cls),
                case al_null((is_list(Cl) andalso Cl =/= [])) of
                    true -> error("Sandbox improper list in code position");
                    false ->
                        Pat = al_car(Cl),
                        case ((is_list(Pat) andalso Pat =/= []) andalso
                            is_atom(al_car(Pat)) andalso
                            (string:lowercase(al_str(al_car(Pat))) =:= ":after")) of
                            true ->
                                Pr1 = xa_sb_push_list_checked(al_cdr(Pat), (Depth + 2), Stk, (Nodes + 1)),
                                Pr2 = xa_sb_push_list_checked(al_cdr(Cl), (Depth + 2), al_car(Pr1), al_cdr(Pr1)),
                                xa_sb_check_recv_cls(al_cdr(Cls), Depth, al_car(Pr2), al_cdr(Pr2), Ormult);
                            false ->
                                Ppr = xa_sb_check_pat_loop([[Pat, (Depth + 2), 0]], (Nodes + 1), 1),
                                Nn = al_car(Ppr),
                                Nm = case (al_cdr(Ppr) > 1) of
                                    true -> (Ormult + al_cdr(Ppr));
                                    false -> Ormult
                                end,
                                case (Nm > 256) of
                                    true -> error("Sandbox match complexity limit exceeded");
                                    false ->
                                        Rest = al_cdr(Cl),
                                        Exprs = case ((is_list(Rest) andalso Rest =/= []) andalso
                                            is_atom(al_car(Rest)) andalso
                                            (string:lowercase(al_str(al_car(Rest))) =:= ":when")) of
                                            true -> al_cdr(Rest);
                                            false -> Rest
                                        end,
                                        Pr = xa_sb_push_list_checked(Exprs, (Depth + 2), Stk, Nn),
                                        xa_sb_check_recv_cls(al_cdr(Cls), Depth, al_car(Pr), al_cdr(Pr), Nm)
                                end
                        end
                end
            end
        end
    end.

%% Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits.
xa_sb_check_lam_params(Ps, Depth, Nodes) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Ps =:= nil orelse Ps =:= []) of
            true -> Nodes;
            false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> P = al_car(Ps),
                case is_atom(P) of
                    true -> xa_sb_check_lam_params(al_cdr(Ps), Depth, (Nodes + 1));
                    false -> case ((is_list(P) andalso P =/= []) andalso
                        is_atom(al_car(P)) andalso
                        al_pairp(al_cdr(P)) andalso
                        al_null(al_cdr(al_cdr(P)))) of
                        true -> Nn = xa_sb_check_decl_loop([al_cons(al_nth(1, P), (Depth + 2))], (Nodes + 1)),
                        xa_sb_check_lam_params(al_cdr(Ps), Depth, Nn);
                        false -> error("Sandbox improper list in code position")
                    end
                end
            end
        end
    end.

%% Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
%% sandbox caps.
xa_sb_check_typed_params(Ps, Depth, Nodes) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Ps =:= nil orelse Ps =:= []) of
            true -> Nodes;
            false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
                true -> error("Sandbox improper list in code position");
                false -> P = al_car(Ps),
                case is_atom(P) of
                    true -> xa_sb_check_typed_params(al_cdr(Ps), Depth, (Nodes + 1));
                    false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P))) of
                        true -> case al_null(al_cdr(al_cdr(P))) of
                            true -> Nn = xa_sb_check_decl_loop([al_cons(al_nth(1, P), (Depth + 2))], (Nodes + 1)),
                            xa_sb_check_typed_params(al_cdr(Ps), Depth, Nn);
                            false -> case al_null(al_cdr(al_cdr(al_cdr(P)))) of
                                true -> Nn_1 = xa_sb_check_decl_loop([al_cons(al_nth(1, P), (Depth + 2))], (Nodes + 1)),
                                Nn2 = xa_sb_ast_loop([al_cons(al_nth(2, P), (Depth + 2))], Nn_1, 0),
                                xa_sb_check_typed_params(al_cdr(Ps), Depth, Nn2);
                                false -> error("Sandbox improper list in code position")
                            end
                        end;
                        false -> error("Sandbox improper list in code position")
                    end
                end
            end
        end
    end.

%% Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names.
xa_sb_check_data_vars(Vs) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> true;
        false -> case al_null((is_list(Vs) andalso Vs =/= [])) of
            true -> error("Sandbox improper list in code position");
            false -> V = al_car(Vs),
            Vn = case is_atom(V) of
                true -> al_str(V);
                false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                    true -> al_str(al_car(V));
                    false -> ""
                end
            end,
            case ((al_len(Vn) > 0) andalso al_truthy(xa_sb_std_or_int_name_p(Vn))) of
                true -> error("Sandbox forbids redefining stdlib/internal functions");
                false -> xa_sb_check_data_vars(al_cdr(Vs))
            end
        end
    end.

%% Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps.
xa_sb_ast_form(Hd, Hn, Args, Depth, Rem, Nodes, Ormult) ->
    case (Hn =:= "quote") of
        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse (not al_null(al_cdr(Args)))) of
            true -> error("Sandbox improper list in code position");
            false ->
                Nn = xa_sb_check_quoted(al_car(Args), (Depth + 1), Nodes),
                xa_sb_ast_loop(Rem, Nn, Ormult)
        end;
        false -> case (Hn =:= "quasiquote") of
            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse (not al_null(al_cdr(Args)))) of
                true -> error("Sandbox improper list in code position");
                false ->
                    Qpr = xa_sb_check_qq_loop([[al_car(Args), (Depth + 1), 0]], Rem, (Nodes + 1), 0),
                    xa_sb_ast_loop(al_car(Qpr), al_cdr(Qpr), Ormult)
            end;
            false -> case (Hn =:= "__xa_vec_lit") of
                true -> _Ok = xa_sb_check_proper_list(Args, 4096),
                Nn_1 = xa_sb_check_quoted(Args, (Depth + 1), Nodes),
                xa_sb_ast_loop(Rem, Nn_1, Ormult);
                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                    true -> case al_null((is_list(Args) andalso Args =/= [])) of
                        true -> error("Sandbox improper list in code position");
                        false ->
                            Bpr = xa_sb_check_let_bnds(al_car(Args), Depth, Rem, Nodes),
                            Pr = xa_sb_push_list_checked(al_cdr(Args), (Depth + 1), al_car(Bpr), al_cdr(Bpr)),
                            xa_sb_ast_loop(al_car(Pr), al_cdr(Pr), Ormult)
                    end;
                    false -> case (Hn =:= "cond") of
                        true -> Pr_1 = xa_sb_check_cond_cls(Args, Depth, Rem, Nodes),
                        xa_sb_ast_loop(al_car(Pr_1), al_cdr(Pr_1), Ormult);
                        false -> case (Hn =:= "case") of
                            true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                true -> error("Sandbox improper list in code position");
                                false ->
                                    Cpr = xa_sb_check_case_cls(
                                        al_cdr(Args),
                                        Depth,
                                        al_cons(al_cons(al_car(Args), (Depth + 1)), Rem),
                                        (Nodes + 1)
                                    ),
                                    xa_sb_ast_loop(al_car(Cpr), al_cdr(Cpr), Ormult)
                            end;
                            false -> case (Hn =:= "match") of
                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                    true -> error("Sandbox improper list in code position");
                                    false ->
                                        Mpr = xa_sb_check_match_cls(
                                            al_cdr(Args),
                                            Depth,
                                            al_cons(al_cons(al_car(Args), (Depth + 1)), Rem),
                                            (Nodes + 1),
                                            Ormult
                                        ),
                                        xa_sb_ast_loop(al_nth(0, Mpr), al_nth(1, Mpr), al_nth(2, Mpr))
                                end;
                                false -> case (Hn =:= "recv-match") of
                                    true -> Rpr = xa_sb_check_recv_cls(Args, Depth, Rem, (Nodes + 1), Ormult),
                                    xa_sb_ast_loop(al_nth(0, Rpr), al_nth(1, Rpr), al_nth(2, Rpr));
                                    false -> case (Hn =:= "lambda") of
                                        true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                            true -> error("Sandbox improper list in code position");
                                            false ->
                                                Nn_2 = xa_sb_check_lam_params(al_car(Args), Depth, Nodes),
                                                Lh = xa_parse_lambda_hdr(Args),
                                                Rn = case al_truthy(al_nth(2, Lh)) of
                                                    true -> xa_sb_check_decl_loop([al_cons(al_nth(3, Lh), (Depth + 1))], Nn_2);
                                                    false -> Nn_2
                                                end,
                                                Pr_2 = xa_sb_push_list_checked(al_nth(4, Lh), (Depth + 1), Rem, Rn),
                                                xa_sb_ast_loop(al_car(Pr_2), al_cdr(Pr_2), Ormult)
                                        end;
                                        false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                            true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                true -> error("Sandbox improper list in code position");
                                                false ->
                                                    Nn_3 = xa_sb_check_lam_params(al_car(Args), Depth, Nodes),
                                                    Pr_3 = xa_sb_push_list_checked(al_cdr(Args), (Depth + 1), Rem, Nn_3),
                                                    xa_sb_ast_loop(al_car(Pr_3), al_cdr(Pr_3), Ormult)
                                            end;
                                            false -> case ((Hn =:= "defun") orelse (Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                                                true -> Fn0 = case (is_list(Args) andalso Args =/= []) of
                                                    true -> xa_def_hdr_name(al_car(Args));
                                                    false -> nil
                                                end,
                                                case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                    (Fn0 =:= nil orelse Fn0 =:= []) orelse
                                                    al_null(al_pairp(al_cdr(Args)))) of
                                                    true -> error("Sandbox improper list in code position");
                                                    false -> case al_truthy(xa_sb_std_or_int_name_p(al_str(Fn0))) of
                                                        true -> error("Sandbox forbids redefining stdlib/internal functions");
                                                        false -> Hn0 = case al_pairp(al_car(Args)) of
                                                            true -> xa_sb_check_decl_loop([al_cons(al_car(Args), (Depth + 1))], (Nodes + 1));
                                                            false -> (Nodes + 1)
                                                        end,
                                                        Pn = xa_sb_check_typed_params(al_nth(1, Args), Depth, Hn0),
                                                        Rest = al_cdr(al_cdr(Args)),
                                                        case al_truthy(xa_defun_has_ret_p(Rest)) of
                                                            true ->
                                                                Rn_1 = xa_sb_check_decl_loop([al_cons(al_nth(1, Rest), (Depth + 1))], Pn),
                                                                Pr_4 = xa_sb_push_list_checked(al_cdr(al_cdr(Rest)), (Depth + 1), Rem, Rn_1),
                                                                xa_sb_ast_loop(al_car(Pr_4), al_cdr(Pr_4), Ormult);
                                                            false ->
                                                                Pr_5 = xa_sb_push_list_checked(Rest, (Depth + 1), Rem, Pn),
                                                                xa_sb_ast_loop(al_car(Pr_5), al_cdr(Pr_5), Ormult)
                                                        end
                                                    end
                                                end;
                                                false -> case (Hn =:= "defvar") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(is_atom(al_car(Args)))) of
                                                        true -> error("Sandbox improper list in code position");
                                                        false -> case al_truthy(xa_sb_std_or_int_name_p(al_str(al_car(Args)))) of
                                                            true -> error("Sandbox forbids redefining stdlib/internal functions");
                                                            false -> Pr_6 = xa_sb_push_list_checked(al_cdr(Args), (Depth + 1), Rem, (Nodes + 1)),
                                                            xa_sb_ast_loop(al_car(Pr_6), al_cdr(Pr_6), Ormult)
                                                        end
                                                    end;
                                                    false -> case ((Hn =:= "defstruct") orelse (Hn =:= "struct") orelse (Hn =:= "data") orelse (Hn =:= "type")) of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                            (al_null(is_atom(al_car(Args))) andalso
                                                                (not (al_pairp(al_car(Args)) andalso is_atom(al_car(al_car(Args))))))) of
                                                            true -> error("Sandbox improper list in code position");
                                                            false ->
                                                                Tn0 = case is_atom(al_car(Args)) of
                                                                    true -> al_car(Args);
                                                                    false -> al_car(al_car(Args))
                                                                end,
                                                                case al_truthy(xa_sb_std_or_int_name_p(al_str(Tn0))) of
                                                                    true -> error("Sandbox forbids redefining stdlib/internal functions");
                                                                    false ->
                                                                        _Dok = case (Hn =:= "data") of
                                                                            true -> xa_sb_check_data_vars(al_cdr(Args));
                                                                            false -> true
                                                                        end,
                                                                        Dpr = xa_sb_push_list_checked(
                                                                            case al_pairp(al_car(Args)) of
                                                                                true -> Args;
                                                                                false -> al_cdr(Args)
                                                                            end,
                                                                            (Depth + 1),
                                                                            nil,
                                                                            (Nodes + 1)
                                                                        ),
                                                                        Nn_4 = xa_sb_check_decl_loop(al_car(Dpr), al_cdr(Dpr)),
                                                                        xa_sb_ast_loop(Rem, Nn_4, Ormult)
                                                                end
                                                        end;
                                                        false -> Pr_7 = xa_sb_push_list_checked(Args, (Depth + 1), Rem, Nodes),
                                                        xa_sb_ast_loop(al_car(Pr_7), al_cdr(Pr_7), Ormult)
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

%% Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps.
xa_sb_ast_loop(Stk, Nodes, Ormult) ->
    case (Nodes > 32768) of
        true -> error("Sandbox AST node limit exceeded");
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> Nodes;
            false -> Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Node = al_car(Top),
            Depth = al_cdr(Top),
            case (Depth > 128) of
                true -> error("Sandbox AST depth limit exceeded");
                false -> case al_null((is_list(Node) andalso Node =/= [])) of
                    true -> xa_sb_ast_loop(Rem, Nodes, Ormult);
                    false -> Hd = al_car(Node),
                    case is_atom(Hd) of
                        true -> xa_sb_ast_form(Hd, string:lowercase(al_str(Hd)), al_cdr(Node), Depth, Rem, Nodes, Ormult);
                        false ->
                            Pr = xa_sb_push_list_checked(Node, (Depth + 1), Rem, Nodes),
                            xa_sb_ast_loop(al_car(Pr), al_cdr(Pr), Ormult)
                    end
                end
            end
        end
    end.

%% Entry point validating raw user forms against all sandbox AST resource and redefinition invariants.
xa_sb_validate_ast(Forms) ->
    Init = xa_sb_push_list_checked(Forms, 0, nil, 0),
    xa_sb_ast_loop(al_car(Init), al_cdr(Init), 0).

%% Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack.
xa_pure_push_items(Xs, Bnd, Istop, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_pure_push_items(al_cdr(Xs), Bnd, Istop, al_cons([al_car(Xs), Bnd, Istop], Stk))
    end.

%% Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking.
xa_pure_param_names(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            Sym0 = case (is_list(P) andalso P =/= []) of
                true -> al_car(P);
                false -> P
            end,
            Nacc = case is_atom(Sym0) of
                true -> al_cons(Sym0, Acc);
                false -> Acc
            end,
            xa_pure_param_names(al_cdr(Ps), Nacc)
    end.

%% Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope.
xa_pure_push_param_preds(Ps, Bnd, Stk) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Stk;
        false ->
            P = al_car(Ps),
            Ns = case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                true -> al_cons([al_nth(2, P), Bnd, nil], Stk);
                false -> Stk
            end,
            xa_pure_push_param_preds(al_cdr(Ps), Bnd, Ns)
    end.

%% Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope.
xa_pure_push_let(Bnds, Bnd, Body, Stk, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_pure_push_items(Body, xa_sym_set_add_list(Acc, Bnd), nil, Stk);
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true ->
                    Bv = xa_mac_bnd_var(B),
                    Nacc = case is_atom(Bv) of
                        true -> al_cons(Bv, Acc);
                        false -> Acc
                    end,
                    xa_pure_push_let(al_cdr(Bnds), Bnd, Body, al_cons([al_nth(1, B), Bnd, nil], Stk), Nacc);
                false -> xa_pure_push_let(al_cdr(Bnds), Bnd, Body, Stk, Acc)
            end
    end.

%% Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body.
xa_pure_push_letstar(Bnds, Bnd, Body, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_pure_push_items(Body, Bnd, nil, Stk);
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true ->
                    Bv = xa_mac_bnd_var(B),
                    Nbnd = case is_atom(Bv) of
                        true -> xa_avl_put(al_str(Bv), true, Bnd);
                        false -> Bnd
                    end,
                    xa_pure_push_letstar(al_cdr(Bnds), Nbnd, Body, al_cons([al_nth(1, B), Bnd, nil], Stk));
                false -> xa_pure_push_letstar(al_cdr(Bnds), Bnd, Body, Stk)
            end
    end.

%% Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack.
xa_pure_push_cond(Cls, Bnd, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            Ns = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_pure_push_items(Cl, Bnd, nil, Stk);
                false -> Stk
            end,
            xa_pure_push_cond(al_cdr(Cls), Bnd, Ns)
    end.

%% Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys.
xa_pure_push_case(Cls, Bnd, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            Ns = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_pure_push_items(al_cdr(Cl), Bnd, nil, Stk);
                false -> Stk
            end,
            xa_pure_push_case(al_cdr(Cls), Bnd, Ns)
    end.

%% Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope.
xa_pure_push_match(Cls, Bnd, Isrecv, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xa_pure_push_match(al_cdr(Cls), Bnd, Isrecv, Stk);
                false ->
                    Pat = al_car(Cl),
                    Crest = al_cdr(Cl),
                    case (al_truthy(Isrecv) andalso
                        (is_list(Pat) andalso Pat =/= []) andalso
                        is_atom(al_car(Pat)) andalso
                        (string:lowercase(al_str(al_car(Pat))) =:= ":after")) of
                        true ->
                            S1 = case al_pairp(al_cdr(Pat)) of
                                true -> al_cons([al_nth(1, Pat), Bnd, nil], Stk);
                                false -> Stk
                            end,
                            xa_pure_push_match(al_cdr(Cls), Bnd, Isrecv, xa_pure_push_items(Crest, Bnd, nil, S1));
                        false ->
                            Pvs = xa_mac_avl_vals_stk([xa_mac_pat_flat_vars_loop([Pat], nil, nil, nil)], nil),
                            Pbnd = xa_sym_set_add_list(Pvs, Bnd),
                            Exprs = case ((is_list(Crest) andalso Crest =/= []) andalso
                                is_atom(al_car(Crest)) andalso
                                (string:lowercase(al_str(al_car(Crest))) =:= ":when")) of
                                true -> al_cdr(Crest);
                                false -> Crest
                            end,
                            xa_pure_push_match(al_cdr(Cls), Bnd, Isrecv, xa_pure_push_items(Exprs, Pbnd, nil, Stk))
                    end
            end
    end.

%% Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
%% `--pure` checking.
xa_pure_top_skip_p(Hn) ->
    ((Hn =:= "import") orelse
        (Hn =:= "export") orelse
        (Hn =:= "extern-c") orelse
        (Hn =:= "export-c") orelse
        (Hn =:= "defstruct") orelse
        (Hn =:= "struct") orelse
        (Hn =:= "data") orelse
        (Hn =:= "type") orelse
        (Hn =:= "__xa_struct_meta") orelse
        (Hn =:= "__xa_data_meta") orelse
        (Hn =:= "__xa_type_meta") orelse
        (Hn =:= "__xa_newtype_meta") orelse
        (Hn =:= "__xa_mod_priv_meta")).

%% Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
%% `lambda`/`bind` params.
xa_pure_syntax_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Bnd = al_nth(1, It),
            Istop = al_nth(2, It),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_pure_syntax_loop(Rem);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_pure_syntax_loop(xa_pure_push_items(Expr, Bnd, nil, Rem));
                        false ->
                            Raw = al_str(Hd),
                            Hn = string:lowercase(Raw),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_pure_syntax_loop(Rem);
                                false -> case (Hn =:= "quasiquote") of
                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                        true -> xa_pure_syntax_loop(al_cons([xa_qq_expand_args(Args), Bnd, nil], Rem));
                                        false -> xa_pure_syntax_loop(Rem)
                                    end;
                                    false -> case (al_truthy(Istop) andalso (Hn =:= "defmacro")) of
                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                            al_null(al_pairp(al_cdr(Args))) orelse
                                            al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                            true -> xa_pure_syntax_loop(Rem);
                                            false -> xa_pure_syntax_loop(xa_pure_push_items(al_cdr(al_cdr(Args)), Bnd, nil, Rem))
                                        end;
                                        false -> case (al_truthy(Istop) andalso (Hn =:= "module")) of
                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                true -> xa_pure_syntax_loop(xa_pure_push_items(al_cdr(Args), Bnd, true, Rem));
                                                false -> xa_pure_syntax_loop(Rem)
                                            end;
                                            false -> case (al_truthy(Istop) andalso (Hn =:= "__xa_mod_top")) of
                                                true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> xa_pure_syntax_loop(al_cons([al_nth(1, Args), Bnd, true], Rem));
                                                    false -> xa_pure_syntax_loop(Rem)
                                                end;
                                                false -> case (al_truthy(Istop) andalso al_truthy(xa_pure_top_skip_p(Hn))) of
                                                    true -> xa_pure_syntax_loop(Rem);
                                                    false -> case (Hn =:= "defvar") of
                                                        true -> error("Pure error: Alien is strictly pure; defvar is not supported");
                                                        false -> case (Hn =:= "setq") of
                                                            true -> error("Pure error: Alien is strictly pure; setq is not supported");
                                                            false -> case (Hn =:= "while") of
                                                                true -> error("Pure error: Alien is strictly pure; while is not supported");
                                                                false -> case ((Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "def") orelse (Hn =:= "def-")) of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                                        al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                                                        true -> xa_pure_syntax_loop(Rem);
                                                                        false ->
                                                                            Ps = al_nth(1, Args),
                                                                            Fntps = case al_pairp(al_car(Args)) of
                                                                                true -> xa_str_list_to_avl(al_nth(2, xa_parse_fn_hdr(al_car(Args), "Function error")), nil);
                                                                                false -> nil
                                                                            end,
                                                                            Nbnd = xa_sym_set_add_list(xa_pure_param_names(Ps, nil), Bnd),
                                                                            Sig = xa_split_defun_sig(al_cdr(al_cdr(Args))),
                                                                            S1 = xa_pure_push_items(al_nth(4, Sig), Nbnd, nil, xa_pure_push_param_preds(Ps, Nbnd, Rem)),
                                                                            Sp = case (al_truthy(al_car(Sig)) andalso al_pairp(al_nth(1, Sig))) of
                                                                                true -> xa_split_ret_refinement_tp(al_nth(1, Sig), nil, nil, Fntps);
                                                                                false -> [nil]
                                                                            end,
                                                                            S2 = case al_null(al_cdr(Sp)) of
                                                                                true -> S1;
                                                                                false -> al_cons([al_cdr(Sp), xa_avl_put("result", true, Nbnd), nil], S1)
                                                                            end,
                                                                            xa_pure_syntax_loop(S2)
                                                                    end;
                                                                    false -> case ((Hn =:= "let") orelse (Hn =:= "par-let")) of
                                                                        true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                            true -> xa_pure_syntax_loop(Rem);
                                                                            false -> case al_truthy(xa_proper_list_p(al_car(Args))) of
                                                                                true -> xa_pure_syntax_loop(xa_pure_push_let(al_car(Args), Bnd, al_cdr(Args), Rem, nil));
                                                                                false -> xa_pure_syntax_loop(xa_pure_push_items(Args, Bnd, nil, Rem))
                                                                            end
                                                                        end;
                                                                        false -> case (Hn =:= "let*") of
                                                                            true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                                true -> xa_pure_syntax_loop(Rem);
                                                                                false -> xa_pure_syntax_loop(xa_pure_push_letstar(al_car(Args), Bnd, al_cdr(Args), Rem))
                                                                            end;
                                                                            false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                                    true -> xa_pure_syntax_loop(Rem);
                                                                                    false ->
                                                                                        Nbnd_1 = xa_sym_set_add_list(xa_pure_param_names(xa_pure_id_chk(al_car(Args)), nil), Bnd),
                                                                                        xa_pure_syntax_loop(al_cons([al_nth(1, Args), Bnd, nil], xa_pure_push_items(al_cdr(al_cdr(Args)), Nbnd_1, nil, Rem)))
                                                                                end;
                                                                                false -> case (Hn =:= "lambda") of
                                                                                    true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                                        true -> xa_pure_syntax_loop(Rem);
                                                                                        false ->
                                                                                            _Idok = xa_pure_id_chk(xa_ref_lam_strip_preds(al_car(Args))),
                                                                                            Lh = xa_parse_lambda_hdr(Args),
                                                                                            _Retok = case (al_truthy(al_nth(2, Lh)) andalso al_truthy(xa_lam_ret_has_uniq_p(al_nth(3, Lh)))) of
                                                                                                true -> error("Type error: uniqueness annotation ! is not supported in lambda return type");
                                                                                                false -> true
                                                                                            end,
                                                                                            Nbnd_2 = xa_sym_set_add_list(al_nth(1, Lh), Bnd),
                                                                                            xa_pure_syntax_loop(xa_pure_push_items(al_nth(4, Lh), Nbnd_2, nil, Rem))
                                                                                    end;
                                                                                    false -> case (Hn =:= "cond") of
                                                                                        true -> xa_pure_syntax_loop(xa_pure_push_cond(Args, Bnd, Rem));
                                                                                        false -> case (Hn =:= "case") of
                                                                                            true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                                                true -> xa_pure_syntax_loop(Rem);
                                                                                                false -> xa_pure_syntax_loop(al_cons([al_car(Args), Bnd, nil], xa_pure_push_case(al_cdr(Args), Bnd, Rem)))
                                                                                            end;
                                                                                            false -> case (Hn =:= "match") of
                                                                                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                                                    true -> xa_pure_syntax_loop(Rem);
                                                                                                    false -> xa_pure_syntax_loop(al_cons([al_car(Args), Bnd, nil], xa_pure_push_match(al_cdr(Args), Bnd, nil, Rem)))
                                                                                                end;
                                                                                                false -> case (Hn =:= "recv-match") of
                                                                                                    true -> xa_pure_syntax_loop(xa_pure_push_match(Args, Bnd, true, Rem));
                                                                                                    false -> xa_pure_syntax_loop(xa_pure_push_items(Args, Bnd, nil, Rem))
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

%% Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation.
xa_pure_typed_binder_p(Ps) ->
    case (is_list(Ps) andalso Ps =/= []) of
        true ->
            case al_pairp(al_car(Ps)) of
                true -> true;
                false -> xa_pure_typed_binder_p(al_cdr(Ps))
            end;
        false -> nil
    end.

%% Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types.
xa_pure_id_chk_loop(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> error("Malformed lambda/bind parameter specification");
            false -> P = al_car(Ps),
            case (is_atom(P) andalso al_null((P =:= nil orelse P =:= []))) of
                true -> xa_pure_id_chk_loop(al_cdr(Ps));
                false -> case ((is_list(P) andalso P =/= []) andalso
                    al_truthy(xa_proper_list_p(P)) andalso
                    is_atom(al_car(P)) andalso
                    al_null(al_null(al_car(P))) andalso
                    al_pairp(al_cdr(P)) andalso
                    al_null(al_cdr(al_cdr(P)))) of
                    true -> case al_truthy(xa_type_is_unique_p(al_nth(1, P))) of
                        true -> error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
                        false ->
                            _B = xa_bor_chk_lambda_param(al_nth(1, P)),
                            xa_pure_id_chk_loop(al_cdr(Ps))
                    end;
                    false -> error("Malformed lambda/bind parameter specification")
                end
            end
        end
    end.

%% Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders.
xa_pure_id_chk(Ps) ->
    _Ok = xa_pure_id_chk_loop(Ps),
    Ps.

%% Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
%% typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
xa_chk_binder_uniq_loop(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> true;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_pairp(al_cdr(al_car(Ps))) andalso
            al_truthy(xa_type_is_unique_p(al_nth(1, al_car(Ps))))) of
            true -> error("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)");
            false -> case (al_pairp(al_car(Ps)) andalso al_pairp(al_cdr(al_car(Ps)))) of
                true -> _B = xa_bor_chk_lambda_param(al_nth(1, al_car(Ps))),
                xa_chk_binder_uniq_loop(al_cdr(Ps));
                false -> xa_chk_binder_uniq_loop(al_cdr(Ps))
            end
        end
    end.

%% Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
%% `--no-typecheck`.
xa_chk_binder_not_values_loop(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> true;
        false -> case (al_pairp(al_car(Ps)) andalso al_pairp(al_cdr(al_car(Ps)))) of
            true -> _Ok = xa_chk_not_values_type(al_nth(1, al_car(Ps))),
            xa_chk_binder_not_values_loop(al_cdr(Ps));
            false -> xa_chk_binder_not_values_loop(al_cdr(Ps))
        end
    end.

%% Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
%% `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
xa_chk_lam_hdr_types(Lh) ->
    Ps = al_nth(0, Lh),
    _Uq = xa_chk_binder_uniq_loop(Ps),
    _Nv = xa_chk_binder_not_values_loop(Ps),
    case (al_truthy(al_nth(2, Lh)) andalso al_truthy(xa_lam_ret_has_uniq_p(al_nth(3, Lh)))) of
        true -> error("Type error: uniqueness annotation ! is not supported in lambda/bind");
        false -> case al_truthy(al_nth(2, Lh)) of
            true -> xa_bor_chk_not_here(al_nth(3, Lh));
            false -> true
        end
    end.

%% Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`).
xa_check_pure_syntax(Forms) ->
    xa_pure_syntax_loop(xa_pure_push_items(Forms, nil, true, nil)).

%% True when raw AST worklist `stk` contains a vector object or `__xa_vec_lit` symbol (failing closed to sandbox
%% so quoted vector literals `'#(1 2)` compile as true vectors rather than lists).
% local
xa_fev_has_veclit_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                true -> true;
                false -> case is_atom(X) of
                    true -> case (string:lowercase(al_str(X)) =:= "__xa_vec_lit") of
                        true -> true;
                        false -> xa_fev_has_veclit_p(Rem)
                    end;
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xa_fev_has_veclit_p([al_car(X) | al_cons(al_cdr(X), Rem)]);
                        false -> xa_fev_has_veclit_p(Rem)
                    end
                end
            end
    end.

%% Verify a quasiquote template is structurally valid (and contains no vector literals) before calling `xa-qq-expand-args`.
% local
xa_fev_qq_ok_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            D = al_cdr(It),
            case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                true -> nil;
                false -> case (not (is_list(E) andalso E =/= [])) of
                    true -> xa_fev_qq_ok_p(Rem);
                    false -> Hd = al_car(E),
                    Tl = al_cdr(E),
                    case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit")) of
                        true -> nil;
                        false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "unquote")) of
                            true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                                true ->
                                    case (D =:= 0) of
                                        true -> xa_fev_qq_ok_p(Rem);
                                        false -> xa_fev_qq_ok_p(al_cons(al_cons(al_car(Tl), al_wrap((D - 1))), Rem))
                                    end;
                                false -> nil
                            end;
                            false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) of
                                true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl)) andalso (D > 0)) of
                                    true -> xa_fev_qq_ok_p(al_cons(al_cons(al_car(Tl), al_wrap((D - 1))), Rem));
                                    false -> nil
                                end;
                                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote")) of
                                    true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                                        true -> xa_fev_qq_ok_p(al_cons(al_cons(al_car(Tl), al_wrap((D + 1))), Rem));
                                        false -> nil
                                    end;
                                    false -> case ((D =:= 0) andalso
                                        (is_list(Hd) andalso Hd =/= []) andalso
                                        is_atom(al_car(Hd)) andalso
                                        (string:lowercase(al_str(al_car(Hd))) =:= "unquote-splicing")) of
                                        true -> case (al_pairp(al_cdr(Hd)) andalso al_null(al_cdr(al_cdr(Hd)))) of
                                            true -> xa_fev_qq_ok_p(al_cons(al_cons(Tl, 0), Rem));
                                            false -> nil
                                        end;
                                        false -> xa_fev_qq_ok_p([al_cons(Hd, D) | al_cons(al_cons(Tl, D), Rem)])
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Lower a `->>` pipeline `(x step1 ...)` into nested calls; returns `(t . lowered)` or `nil` on malformed step.
% local
xa_fev_thread_loop(Cur, Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> al_cons(true, Cur);
        false ->
            St = al_car(Steps),
            case (is_atom(St) andalso (not (St =:= nil orelse St =:= [])) andalso (not (St =:= true))) of
                true -> xa_fev_thread_loop([St, Cur], al_cdr(Steps));
                false -> case ((is_list(St) andalso St =/= []) andalso (xa_fev_plen(St, 0) >= 1)) of
                    true -> xa_fev_thread_loop(xa_append_fast(St, [Cur]), al_cdr(Steps));
                    false -> nil
                end
            end
    end.

%% True when `hn` is a supported direct-host builtin and `argc` matches its exact arity.
% local
xa_fev_bi_arity_ok_p(Hn, Argc) ->
    case al_truthy(xa_str_in(Hn, "list", "append", "cat", "string-append")) of
        true -> true;
        false -> case al_truthy(xa_str_in(
            Hn,
            "car",
            "cdr",
            "caar",
            "cadr",
            "cdar",
            "cddr",
            "reverse",
            "null",
            "not",
            "pairp",
            "symbolp",
            "stringp",
            "numberp",
            "f64p",
            "vecp",
            "str",
            "sym",
            "string-to-symbol",
            "string-downcase",
            "len",
            "length",
            "string-length",
            "format-sexp",
            "error",
            "__xam_spl",
            "xa-std-proper-list-p"
        )) of
            true -> (Argc =:= 1);
            false -> case al_truthy(xa_str_in(
                Hn,
                "cons",
                "nth",
                "eq",
                "equal",
                "member",
                "assoc",
                "char-code-at",
                "at",
                "byte",
                "fx+",
                "fx-",
                "fx*",
                "fx/",
                "fxmod",
                "fx=",
                "fx<",
                "fx>",
                "fx<=",
                "fx>=",
                "+",
                "-",
                "*",
                "/",
                "mod",
                "=",
                "<",
                ">",
                "<=",
                ">=",
                "__xam_mg",
                "__xam_len",
                "__xam_drop"
            )) of
                true -> (Argc =:= 2);
                false -> case al_truthy(xa_str_in(Hn, "sub", "substring", "string-find", "string-eq-at")) of
                    true -> (Argc =:= 3);
                    false -> nil
                end
            end
        end
    end.

%% True when every binding in a `let`/`let*` header is a plain `(sym init)` form (rejecting duplicate binders in `let`).
% local
xa_fev_let_bnds_ok_p(Bs, IsStar, Seen) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> true;
        false -> case ((is_list(Bs) andalso Bs =/= []) andalso
            al_pairp(al_car(Bs)) andalso
            (xa_fev_plen(al_car(Bs), 0) =:= 2) andalso
            is_atom(al_car(al_car(Bs))) andalso
            (not al_null(al_car(al_car(Bs)))) andalso
            (not (al_car(al_car(Bs)) =:= true))) of
            true -> Bn = string:lowercase(al_str(al_car(al_car(Bs)))),
            case (al_truthy(xa_chk_bad_bind_p(Bn, nil)) orelse
                ((not al_truthy(IsStar)) andalso maps:is_key(Bn, Seen))) of
                true -> nil;
                false ->
                    xa_fev_let_bnds_ok_p(
                        al_cdr(Bs),
                        IsStar,
                        case al_truthy(IsStar) of
                            true -> Seen;
                            false -> al_put(Seen, Bn, true)
                        end
                    )
            end;
            false -> nil
        end
    end.

%% Insert a list of lowercase variable names into lexical scope map `lex`, returning `nil` on duplicates.
% local
xa_fev_put_names(Xs, Lex) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Lex;
        false -> case maps:is_key(al_car(Xs), Lex) of
            true -> nil;
            false -> xa_fev_put_names(al_cdr(Xs), al_put(Lex, al_car(Xs), true))
        end
    end.

%% Record one atomic `case` datum key into `seen`, returning `nil` on duplicate or unsupported key so the sandbox handles it.
% local
xa_fev_case_add_atom(K, Seen) ->
    case ((K =:= nil orelse K =:= []) orelse
        (is_list(K) andalso K =/= []) orelse
        (is_tuple(K) andalso element(1, K) =:= al_vec)) of
        true -> nil;
        false -> case (is_atom(K) orelse is_number(K) orelse is_float(K) orelse is_list(K)) of
            true -> Nk = case is_atom(K) of
                true -> al_sym(string:lowercase(al_str(K)));
                false -> K
            end,
            case maps:is_key(Nk, Seen) of
                true -> nil;
                false -> al_put(Seen, Nk, true)
            end;
            false -> nil
        end
    end.

%% Record a list of `case` datum keys into `seen`, returning updated `seen` or `nil` on duplicate/malformed key.
% local
xa_fev_case_add_list(Ks, Seen) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Seen;
        false -> case (not (is_list(Ks) andalso Ks =/= [])) of
            true -> nil;
            false -> S1 = xa_fev_case_add_atom(al_car(Ks), Seen),
            case (S1 =:= nil orelse S1 =:= []) of
                true -> nil;
                false -> xa_fev_case_add_list(al_cdr(Ks), S1)
            end
        end
    end.

%% Validate one `case` clause key spec (atom, proper key list, or last-only `t`/`else`) and update duplicate-key set `seen`.
% local
xa_fev_case_key_add(K, IsLast, Seen) ->
    case (K =:= nil orelse K =:= []) of
        true -> Seen;
        false -> case (is_atom(K) andalso ((K =:= true) orelse (string:lowercase(al_str(K)) =:= "else"))) of
            true -> case al_truthy(IsLast) of
                true -> Seen;
                false -> nil
            end;
            false -> case (is_list(K) andalso K =/= []) of
                true -> xa_fev_case_add_list(K, Seen);
                false -> xa_fev_case_add_atom(K, Seen)
            end
        end
    end.

%% Pre-pass one expression for the direct host macro evaluator, lowering `quasiquote` and `->>`, checking static lexical
%% bindings, shadowed builtin/helper call heads, duplicate `let`/`case` keys, and exact call arities; returns `(t . expr)` or `nil`.
% local
xa_fev_prep_ev(E, Lex, Harity, Kstk) ->
    case ((E =:= nil orelse E =:= []) orelse
        (E =:= true) orelse
        is_number(E) orelse
        is_float(E) orelse
        is_list(E)) of
        true -> xa_fev_prep_co(E, Harity, Kstk);
        false -> case is_atom(E) of
            true -> case maps:is_key(string:lowercase(al_str(E)), Lex) of
                true -> xa_fev_prep_co(E, Harity, Kstk);
                false -> nil
            end;
            false -> case (not (is_list(E) andalso E =/= [])) of
                true -> nil;
                false -> case ((not is_atom(al_car(E))) orelse al_null(al_car(E)) orelse (xa_fev_plen(E, 0) < 1)) of
                    true -> nil;
                    false -> Hd = al_car(E),
                    Args = al_cdr(E),
                    Hn = string:lowercase(al_str(al_car(E))),
                    case (Hn =:= "quote") of
                        true -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_null(al_cdr(Args)) andalso
                            (not al_truthy(xa_fev_has_veclit_p([al_car(Args)])))) of
                            true -> xa_fev_prep_co(E, Harity, Kstk);
                            false -> nil
                        end;
                        false -> case (Hn =:= "quasiquote") of
                            true -> case ((is_list(Args) andalso Args =/= []) andalso
                                al_null(al_cdr(Args)) andalso
                                al_truthy(xa_fev_qq_ok_p([al_cons(al_car(Args), 0)]))) of
                                true -> xa_fev_prep_ev(xa_qq_expand_args(Args), Lex, Harity, Kstk);
                                false -> nil
                            end;
                            false -> case (Hn =:= "->>") of
                                true -> case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        Th = xa_fev_thread_loop(al_car(Args), al_cdr(Args)),
                                        case (Th =:= nil orelse Th =:= []) of
                                            true -> nil;
                                            false -> xa_fev_prep_ev(al_cdr(Th), Lex, Harity, Kstk)
                                        end;
                                    false -> nil
                                end;
                                false -> case (Hn =:= "if") of
                                    true -> N = xa_fev_plen(Args, 0),
                                    case ((N =:= 2) orelse (N =:= 3)) of
                                        true -> xa_fev_prep_list(Args, Lex, Harity, al_cons([1, Hd], Kstk));
                                        false -> nil
                                    end;
                                    false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn")) of
                                        true -> xa_fev_prep_list(Args, Lex, Harity, al_cons([1, Hd], Kstk));
                                        false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                            true -> IsSt = (Hn =:= "let*"),
                                            case ((is_list(Args) andalso Args =/= []) andalso
                                                al_pairp(al_cdr(Args)) andalso
                                                al_truthy(xa_fev_let_bnds_ok_p(al_car(Args), IsSt, #{}))) of
                                                true -> xa_fev_prep_bnds(al_car(Args), nil, al_cdr(Args), Hd, Lex, Lex, IsSt, Harity, Kstk);
                                                false -> nil
                                            end;
                                            false -> case (Hn =:= "cond") of
                                                true -> xa_fev_prep_cond(Args, nil, Hd, Lex, Harity, Kstk);
                                                false -> case (Hn =:= "case") of
                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                        true -> xa_fev_prep_ev(al_car(Args), Lex, Harity, al_cons([4, Hd, al_cdr(Args), Lex], Kstk));
                                                        false -> nil
                                                    end;
                                                    false -> case maps:is_key(Hn, Lex) of
                                                        true -> nil;
                                                        false -> case maps:is_key(Hn, Harity) of
                                                            true -> case (xa_fev_plen(Args, 0) =:= maps:get(Hn, Harity, nil)) of
                                                                true -> xa_fev_prep_list(Args, Lex, Harity, al_cons([1, Hd], Kstk));
                                                                false -> nil
                                                            end;
                                                            false -> case al_truthy(xa_fev_bi_arity_ok_p(Hn, xa_fev_plen(Args, 0))) of
                                                                true -> xa_fev_prep_list(Args, Lex, Harity, al_cons([1, Hd], Kstk));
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
    end.

%% Pre-pass a list of argument/body expressions under `lex` onto continuation stack `kstk`.
% local
xa_fev_prep_list(Xs, Lex, Harity, Kstk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_fev_prep_co(nil, Harity, Kstk);
        false -> xa_fev_prep_ev(al_car(Xs), Lex, Harity, al_cons([0, nil, al_cdr(Xs), Lex], Kstk))
    end.

%% Pre-pass `let`/`let*` binding initializers then body expressions tracking static lexical bindings.
% local
xa_fev_prep_bnds(Bs, Done, Body, Hd, Olex, Blex, IsSt, Harity, Kstk) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> xa_fev_prep_list(Body, Blex, Harity, al_cons([2, Hd, lists:reverse(Done)], Kstk));
        false ->
            B = al_car(Bs),
            Bn = string:lowercase(al_str(al_car(B))),
            Ilev = case al_truthy(IsSt) of
                true -> Blex;
                false -> Olex
            end,
            xa_fev_prep_ev(
                al_nth(1, B),
                Ilev,
                Harity,
                al_cons([3, Hd, al_car(B), Done, al_cdr(Bs), Body, Olex, al_put(Blex, Bn, true), IsSt], Kstk)
            )
    end.

%% Pre-pass `cond` clauses validating non-empty clauses and honoring lexical shadowing of `else`.
% local
xa_fev_prep_cond(Cls, Done, Hd, Lex, Harity, Kstk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_fev_prep_co(al_cons(Hd, lists:reverse(Done)), Harity, Kstk);
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso (xa_fev_plen(Cl, 0) >= 1)) of
                true ->
                    Ct = al_car(Cl),
                    case (is_atom(Ct) andalso
                        (string:lowercase(al_str(Ct)) =:= "else") andalso
                        (not maps:is_key("else", Lex))) of
                        true ->
                            case al_null(al_cdr(Cl)) of
                                true -> nil;
                                false ->
                                    xa_fev_prep_list(
                                        al_cdr(Cl),
                                        Lex,
                                        Harity,
                                        [[1, Ct] | al_cons([5, Hd, Done, al_cdr(Cls), Lex], Kstk)]
                                    )
                            end;
                        false -> xa_fev_prep_list(Cl, Lex, Harity, al_cons([5, Hd, Done, al_cdr(Cls), Lex], Kstk))
                    end;
                false -> nil
            end
    end.

%% Pre-pass `case` clauses validating key specs (rejecting duplicates) and pre-passing clause body forms under `lex`.
% local
xa_fev_prep_case(Cls, Done, Hd, Scrut, Lex, Harity, Seen, Kstk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_fev_prep_co([Hd | al_cons(Scrut, lists:reverse(Done))], Harity, Kstk);
        false ->
            Cl = al_car(Cls),
            Rest = al_cdr(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso (xa_fev_plen(Cl, 0) >= 2)) of
                true ->
                    S1 = xa_fev_case_key_add(al_car(Cl), (Rest =:= nil orelse Rest =:= []), Seen),
                    case (S1 =:= nil orelse S1 =:= []) of
                        true -> nil;
                        false ->
                            xa_fev_prep_list(
                                al_cdr(Cl),
                                Lex,
                                Harity,
                                al_cons([6, Hd, Scrut, al_car(Cl), Done, Rest, Lex, S1], Kstk)
                            )
                    end;
                false -> nil
            end
    end.

%% Continuation dispatcher for `xa-fev-prep-ev`.
% local
xa_fev_prep_co(Val, Harity, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> al_cons(true, Val);
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            K = al_car(Fr),
            case (K =:= 0) of
                true -> Nd = al_cons(Val, al_nth(1, Fr)),
                Td = al_nth(2, Fr),
                case (Td =:= nil orelse Td =:= []) of
                    true -> xa_fev_prep_co(lists:reverse(Nd), Harity, Rem);
                    false -> xa_fev_prep_ev(al_car(Td), al_nth(3, Fr), Harity, al_cons([0, Nd, al_cdr(Td), al_nth(3, Fr)], Rem))
                end;
                false -> case (K =:= 1) of
                    true -> xa_fev_prep_co(al_cons(al_nth(1, Fr), Val), Harity, Rem);
                    false -> case (K =:= 2) of
                        true -> xa_fev_prep_co([al_nth(1, Fr) | al_cons(al_nth(2, Fr), Val)], Harity, Rem);
                        false -> case (K =:= 3) of
                            true -> xa_fev_prep_bnds(
                                al_nth(4, Fr),
                                al_cons([al_nth(2, Fr), Val], al_nth(3, Fr)),
                                al_nth(5, Fr),
                                al_nth(1, Fr),
                                al_nth(6, Fr),
                                al_nth(7, Fr),
                                al_nth(8, Fr),
                                Harity,
                                Rem
                            );
                            false -> case (K =:= 4) of
                                true -> xa_fev_prep_case(al_nth(2, Fr), nil, al_nth(1, Fr), Val, al_nth(3, Fr), Harity, #{}, Rem);
                                false -> case (K =:= 5) of
                                    true -> xa_fev_prep_cond(
                                        al_nth(3, Fr),
                                        al_cons(Val, al_nth(2, Fr)),
                                        al_nth(1, Fr),
                                        al_nth(4, Fr),
                                        Harity,
                                        Rem
                                    );
                                    false -> xa_fev_prep_case(
                                        al_nth(5, Fr),
                                        al_cons(al_cons(al_nth(3, Fr), Val), al_nth(4, Fr)),
                                        al_nth(1, Fr),
                                        al_nth(2, Fr),
                                        al_nth(6, Fr),
                                        Harity,
                                        al_nth(7, Fr),
                                        Rem
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Normalize a simple scalar/list type annotation (`i64`, `str`, `bool`, `sym`, `any`, `list`) to a tag, else `nil`.
% local
xa_fev_scalar_ty(Rawt) ->
    case (is_atom(Rawt) andalso (not (Rawt =:= nil orelse Rawt =:= []))) of
        true ->
            S = string:lowercase(al_str(Rawt)),
            case ((S =:= "i64") orelse
                (S =:= "str") orelse
                (S =:= "bool") orelse
                (S =:= "sym") orelse
                (S =:= "any") orelse
                (S =:= "list")) of
                true -> S;
                false -> nil
            end;
        false -> nil
    end.

%% Parse helper parameter specs (bare symbols or 2-elem `(sym ScalarType)`) into `(names . tys)`, else `nil`.
% local
xa_fev_parse_hparams(Ps, Nacc, Tacc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(lists:reverse(Nacc), lists:reverse(Tacc));
        false -> case (not (is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> P = al_car(Ps),
            case (is_atom(P) andalso
                (not (P =:= nil orelse P =:= [])) andalso
                (not (P =:= true)) andalso
                (not (string:lowercase(al_str(P)) =:= "&rest"))) of
                true -> Bn = string:lowercase(al_str(P)),
                case al_truthy(xa_chk_bad_bind_p(Bn, nil)) of
                    true -> nil;
                    false -> xa_fev_parse_hparams(al_cdr(Ps), al_cons(Bn, Nacc), al_cons(nil, Tacc))
                end;
                false -> case ((is_list(P) andalso P =/= []) andalso
                    (xa_fev_plen(P, 0) =:= 2) andalso
                    is_atom(al_car(P)) andalso
                    (not al_null(al_car(P))) andalso
                    (not (al_car(P) =:= true))) of
                    true -> Bn_1 = string:lowercase(al_str(al_car(P))),
                    Ty = xa_fev_scalar_ty(al_nth(1, P)),
                    case ((Ty =:= nil orelse Ty =:= []) orelse al_truthy(xa_chk_bad_bind_p(Bn_1, nil))) of
                        true -> nil;
                        false -> xa_fev_parse_hparams(al_cdr(Ps), al_cons(Bn_1, Nacc), al_cons(Ty, Tacc))
                    end;
                    false -> nil
                end
            end
        end
    end.

%% True when helper form head `hhd` is a type/data/struct declaration ignored unless its ops are actually called.
% local
xa_fev_type_decl_p(Hhd) ->
    ((Hhd =:= "struct") orelse
        (Hhd =:= "defstruct") orelse
        (Hhd =:= "data") orelse
        (Hhd =:= "type")).

%% Collect eligible helper names and exact arities into `harity`, recording struct/data generated ops as `-1`
%% (so any call fails closed to sandbox) and returning `nil` on duplicate or malformed helpers.
% local
xa_fev_collect_hnames(Helpers, Harity) ->
    case ((Helpers =:= nil orelse Helpers =:= []) orelse (Harity =:= nil orelse Harity =:= [])) of
        true -> Harity;
        false ->
            Hf = al_car(Helpers),
            case ((is_list(Hf) andalso Hf =/= []) andalso is_atom(al_car(Hf))) of
                true ->
                    Hhd = string:lowercase(al_str(al_car(Hf))),
                    case al_truthy(xa_fev_type_decl_p(Hhd)) of
                        true -> xa_fev_collect_hnames(al_cdr(Helpers), xa_umac_fev_add_tdecl(Hhd, Hf, Harity));
                        false -> case ((xa_fev_plen(Hf, 0) >= 4) andalso
                            is_atom(al_nth(1, Hf)) andalso
                            (not al_null(al_nth(1, Hf))) andalso
                            ((Hhd =:= "def") orelse
                                (Hhd =:= "defun") orelse
                                (Hhd =:= "def-") orelse
                                (Hhd =:= "defun-local"))) of
                            true -> Hnm = string:lowercase(al_str(al_nth(1, Hf))),
                            Np = xa_fev_plen(al_nth(2, Hf), 0),
                            case ((Np < 0) orelse maps:is_key(Hnm, Harity)) of
                                true -> nil;
                                false -> xa_fev_collect_hnames(al_cdr(Helpers), al_put(Harity, Hnm, Np))
                            end;
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% True when any helper parameter type list contains an explicit non-nil type annotation.
% local
xa_fev_any_ty_p(Tys) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> nil;
        false -> case (not al_null(al_car(Tys))) of
            true -> true;
            false -> xa_fev_any_ty_p(al_cdr(Tys))
        end
    end.

%% Index eligible pure helpers into `(fn-map . has-typed-p)`, checking lexical scope, arity, and rejecting vector literals.
% local
xa_fev_index_helpers(Helpers, Harity, FnMap, TypedP) ->
    case (Helpers =:= nil orelse Helpers =:= []) of
        true -> al_cons(FnMap, TypedP);
        false ->
            Hf = al_car(Helpers),
            Hhd = string:lowercase(al_str(al_car(Hf))),
            case al_truthy(xa_fev_type_decl_p(Hhd)) of
                true -> xa_fev_index_helpers(al_cdr(Helpers), Harity, FnMap, TypedP);
                false ->
                    Hnm = string:lowercase(al_str(al_nth(1, Hf))),
                    Pinfo = xa_fev_parse_hparams(al_nth(2, Hf), nil, nil),
                    Lex0 = case (Pinfo =:= nil orelse Pinfo =:= []) of
                        true -> nil;
                        false -> xa_fev_put_names(al_car(Pinfo), #{})
                    end,
                    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(Hf)))),
                    Cs = xa_split_defun_contracts(al_nth(4, Sig), nil, nil, nil),
                    Rty = case al_truthy(al_car(Sig)) of
                        true -> xa_fev_scalar_ty(al_nth(1, Sig));
                        false -> none
                    end,
                    Body = al_nth(4, Sig),
                    case ((Lex0 =:= nil orelse Lex0 =:= []) orelse
                        (Rty =:= nil orelse Rty =:= []) orelse
                        al_truthy(al_nth(2, Sig)) orelse
                        al_truthy(xa_fev_has_veclit_p(Body)) orelse
                        (not al_null(al_nth(0, Cs))) orelse
                        (not al_null(al_nth(1, Cs))) orelse
                        (not al_null(al_nth(2, Cs))) orelse
                        (Body =:= nil orelse Body =:= [])) of
                        true -> nil;
                        false ->
                            B0 = case al_null(al_cdr(Body)) of
                                true -> al_car(Body);
                                false -> al_cons(progn, Body)
                            end,
                            Bp = xa_fev_prep_ev(B0, Lex0, Harity, nil),
                            case (Bp =:= nil orelse Bp =:= []) of
                                true -> nil;
                                false ->
                                    Rty1 = case (Rty =:= none) of
                                        true -> nil;
                                        false -> Rty
                                    end,
                                    xa_fev_index_helpers(
                                        al_cdr(Helpers),
                                        Harity,
                                        al_put(FnMap, Hnm, [al_car(Pinfo), al_cdr(Pinfo), Rty1, al_cdr(Bp)]),
                                        case TypedP of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                case (not (Rty1 =:= nil orelse Rty1 =:= [])) of
                                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                    _ ->
                                                        xa_fev_any_ty_p(al_cdr(Pinfo))
                                                end
                                        end
                                    )
                            end
                    end
            end
    end.

%% Lower symbolic names in a `defmacro` fixed parameter list to lowercase strings.
% local
xa_fev_sym_names(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_fev_sym_names(al_cdr(Xs), al_cons(string:lowercase(al_str(al_car(Xs))), Acc))
    end.

%% Index eligible ready `defmacro` definitions into `mac-map`, rejecting empty macro names and vector literals.
% local
xa_fev_index_macros(Ready, Harity, MacMap) ->
    case (Ready =:= nil orelse Ready =:= []) of
        true -> MacMap;
        false ->
            Mf = al_car(Ready),
            Mname = string:lowercase(al_str(al_nth(1, Mf))),
            Ps = xa_umac_parse_params_loop(al_nth(2, Mf), nil, nil, Mname),
            Fixed = xa_fev_sym_names(al_car(Ps), nil),
            Rname = case al_null(al_cdr(Ps)) of
                true -> nil;
                false -> string:lowercase(al_str(al_cdr(Ps)))
            end,
            Lex0 = xa_fev_put_names(
                Fixed,
                case (Rname =:= nil orelse Rname =:= []) of
                    true -> al_put(#{}, "__xam_mid", true);
                    false -> al_put(al_put(#{}, "__xam_mid", true), Rname, true)
                end
            ),
            RawBody = al_cdr(al_cdr(al_cdr(Mf))),
            B0 = case al_null(al_cdr(RawBody)) of
                true -> al_car(RawBody);
                false -> al_cons(progn, RawBody)
            end,
            B1 = xa_umac_rw_gs_eval(B0, nil, 0, nil),
            Bp = case ((al_len(Mname) =:= 0) orelse
                (Lex0 =:= nil orelse Lex0 =:= []) orelse
                al_truthy(xa_fev_has_veclit_p(RawBody))) of
                true -> nil;
                false -> xa_fev_prep_ev(B1, Lex0, Harity, nil)
            end,
            case (Bp =:= nil orelse Bp =:= []) of
                true -> nil;
                false ->
                    xa_fev_index_macros(
                        al_cdr(Ready),
                        Harity,
                        al_put(MacMap, Mname, [Fixed, Rname, xa_fev_plen(Fixed, 0), al_cdr(Bp)])
                    )
            end
    end.

%% True when static type `act` is compatible with declared target type `exp` under Alien gradual typing.
% local
xa_fev_ty_compat_p(Act, Exp) ->
    case ((Exp =:= nil orelse Exp =:= []) orelse
        (Exp =:= "any") orelse
        (Act =:= "any") orelse
        (Act =:= "bot") orelse
        (Act =:= Exp)) of
        true -> true;
        false -> case ((Act =:= "nil") andalso ((Exp =:= "bool") orelse (Exp =:= "list"))) of
            true -> true;
            false -> case ((Act =:= "pair") andalso (Exp =:= "list")) of
                true -> true;
                false -> nil
            end
        end
    end.

%% Join two branch static types conservatively.
% local
xa_fev_ty_join(T1, T2) ->
    case (T1 =:= "bot") of
        true -> T2;
        false -> case (T2 =:= "bot") of
            true -> T1;
            false -> case (T1 =:= T2) of
                true -> T1;
                false -> case ((T1 =:= "unk") orelse (T2 =:= "unk")) of
                    true -> "unk";
                    false -> case (((T1 =:= "pair") orelse (T1 =:= "list")) andalso ((T2 =:= "pair") orelse (T2 =:= "list"))) of
                        true -> "list";
                        false -> case ((T1 =:= "nil") andalso ((T2 =:= "bool") orelse (T2 =:= "list"))) of
                            true -> T2;
                            false -> case ((T2 =:= "nil") andalso ((T1 =:= "bool") orelse (T1 =:= "list"))) of
                                true -> T1;
                                false -> "any"
                            end
                        end
                    end
                end
            end
        end
    end.

%% Join a list of branch static types conservatively into `acc`.
% local
xa_fev_ty_join_all(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> Acc;
        false -> xa_fev_ty_join_all(al_cdr(Ts), xa_fev_ty_join(Acc, al_car(Ts)))
    end.

%% Check every argument type in `atys` against helper parameter types `ptys`.
% local
xa_fev_tchk_args_p(Atys, Ptys) ->
    case ((Atys =:= nil orelse Atys =:= []) andalso (Ptys =:= nil orelse Ptys =:= [])) of
        true -> true;
        false -> case ((Atys =:= nil orelse Atys =:= []) orelse (Ptys =:= nil orelse Ptys =:= [])) of
            true -> nil;
            false -> case al_truthy(xa_fev_ty_compat_p(al_car(Atys), al_car(Ptys))) of
                true -> xa_fev_tchk_args_p(al_cdr(Atys), al_cdr(Ptys));
                false -> nil
            end
        end
    end.

%% Check every argument type in `atys` against a uniform expected type `exp`.
% local
xa_fev_tchk_all_p(Atys, Exp) ->
    case (Atys =:= nil orelse Atys =:= []) of
        true -> true;
        false -> case al_truthy(xa_fev_ty_compat_p(al_car(Atys), Exp)) of
            true -> xa_fev_tchk_all_p(al_cdr(Atys), Exp);
            false -> nil
        end
    end.

%% Static type check + result type for builtin `hn` applied to `atys`; returns type string or `nil` on mismatch.
% local
xa_fev_bi_tchk(Hn, Atys) ->
    case (Hn =:= "error") of
        true -> "bot";
        false -> case al_truthy(xa_str_in(Hn, "cat", "string-append", "string-downcase")) of
            true -> case al_truthy(xa_fev_tchk_all_p(Atys, "str")) of
                true -> "str";
                false -> nil
            end;
            false -> case al_truthy(xa_str_in(Hn, "sub", "substring")) of
                true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["str", "i64", "i64"])) of
                    true -> "str";
                    false -> nil
                end;
                false -> case (Hn =:= "string-find") of
                    true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["str", "str", "i64"])) of
                        true -> "i64";
                        false -> nil
                    end;
                    false -> case (Hn =:= "string-eq-at") of
                        true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["str", "i64", "str"])) of
                            true -> "bool";
                            false -> nil
                        end;
                        false -> case al_truthy(xa_str_in(Hn, "char-code-at", "byte")) of
                            true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["str", "i64"])) of
                                true -> "i64";
                                false -> nil
                            end;
                            false -> case (Hn =:= "string-length") of
                                true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["str"])) of
                                    true -> "i64";
                                    false -> nil
                                end;
                                false -> case al_truthy(xa_str_in(Hn, "len", "length")) of
                                    true -> "i64";
                                    false -> case (Hn =:= "at") of
                                        true -> case al_truthy(xa_fev_ty_compat_p(al_nth(1, Atys), "i64")) of
                                            true ->
                                                case (al_car(Atys) =:= "str") of
                                                    true -> "i64";
                                                    false -> case (al_car(Atys) =:= "unk") of
                                                        true -> "unk";
                                                        false -> "any"
                                                    end
                                                end;
                                            false -> nil
                                        end;
                                        false -> case al_truthy(xa_str_in(Hn, "str", "format-sexp")) of
                                            true -> "str";
                                            false -> case al_truthy(xa_str_in(Hn, "sym", "string-to-symbol")) of
                                                true -> "sym";
                                                false -> case al_truthy(xa_str_in(Hn, "fx+", "fx-", "fx*", "fx/", "fxmod", "+", "-", "*", "/", "mod")) of
                                                    true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["i64", "i64"])) of
                                                        true -> "i64";
                                                        false -> nil
                                                    end;
                                                    false -> case al_truthy(xa_str_in(Hn, "fx=", "fx<", "fx>", "fx<=", "fx>=", "=", "<", ">", "<=", ">=")) of
                                                        true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["i64", "i64"])) of
                                                            true -> "bool";
                                                            false -> nil
                                                        end;
                                                        false -> case al_truthy(xa_str_in(
                                                            Hn,
                                                            "null",
                                                            "not",
                                                            "pairp",
                                                            "symbolp",
                                                            "stringp",
                                                            "numberp",
                                                            "f64p",
                                                            "vecp",
                                                            "eq",
                                                            "equal",
                                                            "xa-std-proper-list-p"
                                                        )) of
                                                            true -> "bool";
                                                            false -> case (Hn =:= "nth") of
                                                                true -> case al_truthy(xa_fev_ty_compat_p(al_car(Atys), "i64")) of
                                                                    true -> "any";
                                                                    false -> nil
                                                                end;
                                                                false -> case (Hn =:= "__xam_mg") of
                                                                    true -> case al_truthy(xa_fev_tchk_args_p(Atys, ["i64", "str"])) of
                                                                        true -> "sym";
                                                                        false -> nil
                                                                    end;
                                                                    false -> case (Hn =:= "__xam_len") of
                                                                        true -> case al_truthy(xa_fev_ty_compat_p(al_nth(1, Atys), "i64")) of
                                                                            true -> "i64";
                                                                            false -> nil
                                                                        end;
                                                                        false -> case (Hn =:= "__xam_drop") of
                                                                            true -> case al_truthy(xa_fev_ty_compat_p(al_car(Atys), "i64")) of
                                                                                true -> "any";
                                                                                false -> nil
                                                                            end;
                                                                            false -> case al_truthy(xa_str_in(Hn, "list", "reverse")) of
                                                                                true -> "list";
                                                                                false -> case (Hn =:= "cons") of
                                                                                    true -> "pair";
                                                                                    false -> "any"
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

%% Tail-recursive conservative static type checker over pre-passed expressions (invoked only when typed helpers exist
%% so dead-branch call/return mismatches fall back cleanly to the sandbox compiler).
% local
xa_fev_tchk_ev(E, Tenv, FnMap, Req, Kstk) ->
    case (E =:= nil orelse E =:= []) of
        true -> xa_fev_tchk_co("nil", FnMap, Req, Kstk);
        false -> case (E =:= true) of
            true -> xa_fev_tchk_co("bool", FnMap, Req, Kstk);
            false -> case is_float(E) of
                true -> xa_fev_tchk_co("f64", FnMap, Req, Kstk);
                false -> case is_number(E) of
                    true -> xa_fev_tchk_co(
                        begin
                            D = xa_typ_int_lit_type(E),
                            case (D =:= 1) of
                                true -> "i64";
                                false -> case (D =:= 0) of
                                    true -> "any";
                                    false -> "int"
                                end
                            end
                        end,
                        FnMap,
                        Req,
                        Kstk
                    );
                    false -> case is_list(E) of
                        true -> xa_fev_tchk_co("str", FnMap, Req, Kstk);
                        false -> case is_atom(E) of
                            true -> xa_fev_tchk_co(
                                begin
                                    V = maps:get(string:lowercase(al_str(E)), Tenv, nil),
                                    case (V =:= nil orelse V =:= []) of
                                        true -> "any";
                                        false -> V
                                    end
                                end,
                                FnMap,
                                Req,
                                Kstk
                            );
                            false -> Hn = string:lowercase(al_str(al_car(E))),
                            Args = al_cdr(E),
                            case (Hn =:= "quote") of
                                true -> Q = al_car(Args),
                                xa_fev_tchk_co(
                                    case (Q =:= nil orelse Q =:= []) of
                                        true -> "nil";
                                        false -> case (Q =:= true) of
                                            true -> "bool";
                                            false -> case is_atom(Q) of
                                                true -> "sym";
                                                false -> case is_list(Q) of
                                                    true -> "str";
                                                    false -> case is_float(Q) of
                                                        true -> "f64";
                                                        false -> case is_number(Q) of
                                                            true -> D_1 = xa_typ_int_lit_type(Q),
                                                            case (D_1 =:= 1) of
                                                                true -> "i64";
                                                                false -> case (D_1 =:= 0) of
                                                                    true -> "any";
                                                                    false -> "int"
                                                                end
                                                            end;
                                                            false -> case (is_list(Q) andalso Q =/= []) of
                                                                true -> "list";
                                                                false -> "any"
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end,
                                    FnMap,
                                    Req,
                                    Kstk
                                );
                                false -> case (Hn =:= "if") of
                                    true -> xa_fev_tchk_ev(
                                        al_car(Args),
                                        Tenv,
                                        FnMap,
                                        nil,
                                        al_cons([
                                            0,
                                            al_nth(1, Args),
                                            case al_pairp(al_cdr(al_cdr(Args))) of
                                                true -> al_nth(2, Args);
                                                false -> nil
                                            end,
                                            Tenv,
                                            Req
                                        ], Kstk)
                                    );
                                    false -> case (Hn =:= "progn") of
                                        true -> xa_fev_tchk_seq(Args, Tenv, FnMap, Req, Kstk);
                                        false -> case ((Hn =:= "and") orelse (Hn =:= "or")) of
                                            true -> case (Args =:= nil orelse Args =:= []) of
                                                true -> xa_fev_tchk_co("bool", FnMap, Req, Kstk);
                                                false -> xa_fev_tchk_list(Args, Tenv, FnMap, al_cons([7, (Hn =:= "or"), Req], Kstk))
                                            end;
                                            false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                true -> Bs = al_car(Args),
                                                Body = al_cdr(Args),
                                                case (Bs =:= nil orelse Bs =:= []) of
                                                    true -> xa_fev_tchk_seq(Body, Tenv, FnMap, Req, Kstk);
                                                    false ->
                                                        xa_fev_tchk_ev(
                                                            al_nth(1, al_car(Bs)),
                                                            Tenv,
                                                            FnMap,
                                                            nil,
                                                            al_cons([
                                                                2,
                                                                string:lowercase(al_str(al_car(al_car(Bs)))),
                                                                al_cdr(Bs),
                                                                Body,
                                                                Tenv,
                                                                Tenv,
                                                                (Hn =:= "let*"),
                                                                Req
                                                            ], Kstk)
                                                        )
                                                end;
                                                false -> case (Hn =:= "cond") of
                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                        true -> xa_fev_tchk_co("nil", FnMap, Req, Kstk);
                                                        false -> xa_fev_tchk_cond(Args, "bot", nil, Tenv, FnMap, Req, Kstk)
                                                    end;
                                                    false -> case (Hn =:= "case") of
                                                        true -> xa_fev_tchk_ev(al_car(Args), Tenv, FnMap, nil, al_cons([4, al_cdr(Args), Tenv, Req], Kstk));
                                                        false -> case (Args =:= nil orelse Args =:= []) of
                                                            true -> xa_fev_tchk_call(Hn, nil, FnMap, Req, Kstk);
                                                            false -> xa_fev_tchk_list(Args, Tenv, FnMap, al_cons([6, Hn, Req], Kstk))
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

%% Type-check a sequence of body expressions, enforcing `req` only on the tail expression.
% local
xa_fev_tchk_seq(Xs, Tenv, FnMap, Req, Kstk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_fev_tchk_co("nil", FnMap, Req, Kstk);
        false -> case al_null(al_cdr(Xs)) of
            true -> xa_fev_tchk_ev(al_car(Xs), Tenv, FnMap, Req, Kstk);
            false -> xa_fev_tchk_ev(al_car(Xs), Tenv, FnMap, nil, al_cons([8, al_cdr(Xs), Tenv, Req], Kstk))
        end
    end.

%% Type-check a list of expressions under `tenv`, delivering reversed types to `kstk`.
% local
xa_fev_tchk_list(Xs, Tenv, FnMap, Kstk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_fev_tchk_co(nil, FnMap, nil, Kstk);
        false -> xa_fev_tchk_ev(al_car(Xs), Tenv, FnMap, nil, al_cons([5, nil, al_cdr(Xs), Tenv], Kstk))
    end.

%% Type-check `cond` clauses, checking each clause body against `req` and accounting for implicit nil fallthrough.
% local
xa_fev_tchk_cond(Cls, AccTy, HasDef, Tenv, FnMap, Req, Kstk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            case ((not al_truthy(HasDef)) andalso
                (not (Req =:= nil orelse Req =:= [])) andalso
                (not al_truthy(xa_fev_ty_compat_p("nil", Req)))) of
                true -> nil;
                false ->
                    xa_fev_tchk_co(
                        case al_truthy(HasDef) of
                            true ->
                                case (AccTy =:= "bot") of
                                    true -> "nil";
                                    false -> AccTy
                                end;
                            false -> xa_fev_ty_join(AccTy, "nil")
                        end,
                        FnMap,
                        Req,
                        Kstk
                    )
            end;
        false ->
            Cl = al_car(Cls),
            Ct = al_car(Cl),
            Cb = al_cdr(Cl),
            case (is_atom(Ct) andalso
                (string:lowercase(al_str(Ct)) =:= "else") andalso
                (not maps:is_key("else", Tenv))) of
                true -> xa_fev_tchk_seq(Cb, Tenv, FnMap, Req, al_cons([3, al_cdr(Cls), AccTy, true, Tenv, Req], Kstk));
                false ->
                    xa_fev_tchk_ev(
                        Ct,
                        Tenv,
                        FnMap,
                        nil,
                        al_cons([
                            9,
                            Cb,
                            al_cdr(Cls),
                            AccTy,
                            case HasDef of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Ct =:= true) end,
                            Tenv,
                            Req
                        ], Kstk)
                    )
            end
    end.

%% Type-check `case` clause bodies against `req` and account for implicit nil fallthrough when no default clause exists.
% local
xa_fev_tchk_case(Cls, AccTy, HasDef, Tenv, FnMap, Req, Kstk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            case ((not al_truthy(HasDef)) andalso
                (not (Req =:= nil orelse Req =:= [])) andalso
                (not al_truthy(xa_fev_ty_compat_p("nil", Req)))) of
                true -> nil;
                false ->
                    xa_fev_tchk_co(
                        case al_truthy(HasDef) of
                            true ->
                                case (AccTy =:= "bot") of
                                    true -> "nil";
                                    false -> AccTy
                                end;
                            false -> xa_fev_ty_join(AccTy, "nil")
                        end,
                        FnMap,
                        Req,
                        Kstk
                    )
            end;
        false ->
            Cl = al_car(Cls),
            Ck = al_car(Cl),
            DefP = case HasDef of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (is_atom(Ck) andalso ((Ck =:= true) orelse (string:lowercase(al_str(Ck)) =:= "else")))
            end,
            xa_fev_tchk_seq(
                al_cdr(Cl),
                Tenv,
                FnMap,
                Req,
                al_cons([10, al_cdr(Cls), AccTy, DefP, Tenv, Req], Kstk)
            )
    end.

%% Verify call `(hn . atys)` against helper signature or builtin table.
% local
xa_fev_tchk_call(Hn, Atys, FnMap, Req, Kstk) ->
    case maps:is_key(Hn, FnMap) of
        true ->
            Hf = maps:get(Hn, FnMap, nil),
            case al_truthy(xa_fev_tchk_args_p(Atys, al_nth(1, Hf))) of
                true ->
                    xa_fev_tchk_co(
                        begin
                            Rt = al_nth(2, Hf),
                            case (Rt =:= nil orelse Rt =:= []) of
                                true ->
                                    It = al_nth(4, Hf),
                                    case (It =:= nil orelse It =:= []) of
                                        true -> "bot";
                                        false -> It
                                    end;
                                false -> Rt
                            end
                        end,
                        FnMap,
                        Req,
                        Kstk
                    );
                false -> nil
            end;
        false ->
            Rt_1 = xa_fev_bi_tchk(Hn, Atys),
            case (Rt_1 =:= nil orelse Rt_1 =:= []) of
                true -> nil;
                false -> xa_fev_tchk_co(Rt_1, FnMap, Req, Kstk)
            end
    end.

%% Continuation dispatcher for `xa-fev-tchk-ev`, failing closed (`nil`) on any type mismatch against `req`.
% local
xa_fev_tchk_co(Ty, FnMap, Req, Kstk) ->
    case ((not (Req =:= nil orelse Req =:= [])) andalso (not al_truthy(xa_fev_ty_compat_p(Ty, Req)))) of
        true -> nil;
        false -> case (Kstk =:= nil orelse Kstk =:= []) of
            true -> Ty;
            false -> Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            K = al_car(Fr),
            case (K =:= 0) of
                true -> xa_fev_tchk_ev(
                    al_nth(1, Fr),
                    al_nth(3, Fr),
                    FnMap,
                    al_nth(4, Fr),
                    al_cons([1, al_nth(2, Fr), al_nth(3, Fr), al_nth(4, Fr)], Rem)
                );
                false -> case (K =:= 1) of
                    true -> xa_fev_tchk_ev(
                        al_nth(1, Fr),
                        al_nth(2, Fr),
                        FnMap,
                        al_nth(3, Fr),
                        al_cons([11, Ty, al_nth(3, Fr)], Rem)
                    );
                    false -> case (K =:= 2) of
                        true -> IsSt = al_nth(6, Fr),
                        Td = al_nth(2, Fr),
                        Nenv = al_put(al_nth(5, Fr), al_nth(1, Fr), Ty),
                        case (Td =:= nil orelse Td =:= []) of
                            true -> xa_fev_tchk_seq(al_nth(3, Fr), Nenv, FnMap, al_nth(7, Fr), Rem);
                            false ->
                                xa_fev_tchk_ev(
                                    al_nth(1, al_car(Td)),
                                    case al_truthy(IsSt) of
                                        true -> Nenv;
                                        false -> al_nth(4, Fr)
                                    end,
                                    FnMap,
                                    nil,
                                    al_cons([
                                        2,
                                        string:lowercase(al_str(al_car(al_car(Td)))),
                                        al_cdr(Td),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        Nenv,
                                        IsSt,
                                        al_nth(7, Fr)
                                    ], Rem)
                                )
                        end;
                        false -> case (K =:= 3) of
                            true -> xa_fev_tchk_cond(
                                al_nth(1, Fr),
                                xa_fev_ty_join(al_nth(2, Fr), Ty),
                                al_nth(3, Fr),
                                al_nth(4, Fr),
                                FnMap,
                                al_nth(5, Fr),
                                Rem
                            );
                            false -> case (K =:= 4) of
                                true -> xa_fev_tchk_case(al_nth(1, Fr), "bot", nil, al_nth(2, Fr), FnMap, al_nth(3, Fr), Rem);
                                false -> case (K =:= 5) of
                                    true -> Nd = al_cons(Ty, al_nth(1, Fr)),
                                    Td_1 = al_nth(2, Fr),
                                    case (Td_1 =:= nil orelse Td_1 =:= []) of
                                        true -> xa_fev_tchk_co(lists:reverse(Nd), FnMap, nil, Rem);
                                        false ->
                                            xa_fev_tchk_ev(
                                                al_car(Td_1),
                                                al_nth(3, Fr),
                                                FnMap,
                                                nil,
                                                al_cons([5, Nd, al_cdr(Td_1), al_nth(3, Fr)], Rem)
                                            )
                                    end;
                                    false -> case (K =:= 6) of
                                        true -> xa_fev_tchk_call(al_nth(1, Fr), Ty, FnMap, al_nth(2, Fr), Rem);
                                        false -> case (K =:= 7) of
                                            true -> xa_fev_tchk_co(
                                                case al_truthy(al_nth(1, Fr)) of
                                                    true -> xa_fev_ty_join_all(Ty, "bot");
                                                    false -> case (al_car(lists:reverse(Ty)) =:= "bool") of
                                                        true -> "bool";
                                                        false -> "any"
                                                    end
                                                end,
                                                FnMap,
                                                al_nth(2, Fr),
                                                Rem
                                            );
                                            false -> case (K =:= 8) of
                                                true -> xa_fev_tchk_seq(al_nth(1, Fr), al_nth(2, Fr), FnMap, al_nth(3, Fr), Rem);
                                                false -> case (K =:= 9) of
                                                    true -> case al_null(al_nth(1, Fr)) of
                                                        true ->
                                                            xa_fev_tchk_cond(
                                                                al_nth(2, Fr),
                                                                xa_fev_ty_join(al_nth(3, Fr), Ty),
                                                                al_nth(4, Fr),
                                                                al_nth(5, Fr),
                                                                FnMap,
                                                                al_nth(6, Fr),
                                                                Rem
                                                            );
                                                        false ->
                                                            xa_fev_tchk_seq(
                                                                al_nth(1, Fr),
                                                                al_nth(5, Fr),
                                                                FnMap,
                                                                al_nth(6, Fr),
                                                                al_cons([3, al_nth(2, Fr), al_nth(3, Fr), al_nth(4, Fr), al_nth(5, Fr), al_nth(6, Fr)], Rem)
                                                            )
                                                    end;
                                                    false -> case (K =:= 10) of
                                                        true -> xa_fev_tchk_case(
                                                            al_nth(1, Fr),
                                                            xa_fev_ty_join(al_nth(2, Fr), Ty),
                                                            al_nth(3, Fr),
                                                            al_nth(4, Fr),
                                                            FnMap,
                                                            al_nth(5, Fr),
                                                            Rem
                                                        );
                                                        false -> xa_fev_tchk_co(xa_fev_ty_join(al_nth(1, Fr), Ty), FnMap, al_nth(2, Fr), Rem)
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

%% Build initial parameter type map for `xa-fev-tchk-ev`.
% local
xa_fev_tchk_penv(Pnames, Ptys, Env) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Env;
        false ->
            xa_fev_tchk_penv(
                al_cdr(Pnames),
                case (Ptys =:= nil orelse Ptys =:= []) of
                    true -> nil;
                    false -> al_cdr(Ptys)
                end,
                al_put(Env, al_car(Pnames), case ((Ptys =:= nil orelse Ptys =:= []) orelse al_null(al_car(Ptys))) of
                    true -> "any";
                    false -> al_car(Ptys)
                end)
            )
    end.

%% Type-check every indexed helper body in `fn-map`.
% local
xa_fev_tchk_helpers(Ks, FnMap) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Hf = maps:get(al_car(Ks), FnMap, nil),
            Tenv = xa_fev_tchk_penv(al_nth(0, Hf), al_nth(1, Hf), #{}),
            case al_null(xa_fev_tchk_ev(al_nth(3, Hf), Tenv, FnMap, al_nth(2, Hf), nil)) of
                true -> nil;
                false -> xa_fev_tchk_helpers(al_cdr(Ks), FnMap)
            end
    end.

%% Type-check every indexed macro body in `mac-map` against `fn-map`.
% local
xa_fev_tchk_macros(Ks, MacMap, FnMap) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Mf = maps:get(al_car(Ks), MacMap, nil),
            T0 = al_put(#{}, "__xam_mid", "i64"),
            T1 = case al_null(al_nth(1, Mf)) of
                true -> T0;
                false -> al_put(T0, al_nth(1, Mf), "list")
            end,
            Tenv = xa_fev_tchk_penv(al_nth(0, Mf), nil, T1),
            case al_null(xa_fev_tchk_ev(al_nth(3, Mf), Tenv, FnMap, nil, nil)) of
                true -> nil;
                false -> xa_fev_tchk_macros(al_cdr(Ks), MacMap, FnMap)
            end
    end.

%% One untyped-helper inference pass: slot 4 := body type under `src` (`unk` on error; uninferred callees read `bot`).
% local
xa_fev_infer_pass(Ks, Src, Fm, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Fm, Chg);
        false ->
            Hf = maps:get(al_car(Ks), Src, nil),
            Ty = case al_null(al_nth(2, Hf)) of
                true -> xa_fev_tchk_ev(al_nth(3, Hf), xa_fev_tchk_penv(al_nth(0, Hf), al_nth(1, Hf), #{}), Src, nil, nil);
                false -> true
            end,
            It = case (Ty =:= nil orelse Ty =:= []) of
                true -> "unk";
                false -> Ty
            end,
            case (Ty =:= true) of
                true -> xa_fev_infer_pass(al_cdr(Ks), Src, Fm, Chg);
                false ->
                    xa_fev_infer_pass(
                        al_cdr(Ks),
                        Src,
                        al_put(Fm, al_car(Ks), [al_nth(0, Hf), al_nth(1, Hf), nil, al_nth(3, Hf), It]),
                        case Chg of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (not (It =:= al_nth(4, Hf)))
                        end
                    )
            end
    end.

%% Infer untyped helper result types (the sandbox compiler infers them) to a fixpoint within `n` passes, else `nil`.
% local
xa_fev_infer_rtys(Fm, N) ->
    R = xa_fev_infer_pass(maps:keys(Fm), Fm, Fm, nil),
    case (not al_truthy(al_cdr(R))) of
        true -> al_car(R);
        false -> case (N > 0) of
            true -> xa_fev_infer_rtys(al_car(R), al_wrap((N - 1)));
            false -> nil
        end
    end.

%% Build `(fn-map . mac-map)` for direct host macro evaluation when no builtins are shadowed, all ready macros and
%% helpers lie inside the pure Stage-0 subset, and static checks pass; returns `nil` to fall back to sandbox JIT.
xa_fev_build_env(Ready, Helpers, Forms) ->
    case (not al_null(xa_prep_shadow_names(Forms, nil))) of
        true -> nil;
        false ->
            Hset = xa_fev_collect_hnames(Helpers, #{}),
            case (Hset =:= nil orelse Hset =:= []) of
                true -> nil;
                false ->
                    Hres = xa_fev_index_helpers(Helpers, Hset, #{}, nil),
                    case (Hres =:= nil orelse Hres =:= []) of
                        true -> nil;
                        false ->
                            TypedP = al_cdr(Hres),
                            FnMap = case al_truthy(TypedP) of
                                true -> xa_fev_infer_rtys(al_car(Hres), 6);
                                false -> al_car(Hres)
                            end,
                            MacMap = xa_fev_index_macros(Ready, Hset, #{}),
                            case ((FnMap =:= nil orelse FnMap =:= []) orelse (MacMap =:= nil orelse MacMap =:= [])) of
                                true -> nil;
                                false -> case (al_truthy(TypedP) andalso
                                    (al_null(xa_fev_tchk_helpers(maps:keys(FnMap), FnMap)) orelse
                                        al_null(xa_fev_tchk_macros(maps:keys(MacMap), MacMap, FnMap)))) of
                                    true -> nil;
                                    false -> al_cons(FnMap, MacMap)
                                end
                            end
                    end
            end
    end.

%% Check whether runtime value `v` satisfies scalar/list guard `ty`, charging fuel on `list` checks; returns remaining fuel or -1.
% local
xa_fev_val_ty_fuel(V, Ty, Fuel) ->
    case ((Ty =:= nil orelse Ty =:= []) orelse (Ty =:= "any")) of
        true -> Fuel;
        false -> case (Ty =:= "bool") of
            true -> case ((V =:= nil orelse V =:= []) orelse (V =:= true)) of
                true -> Fuel;
                false -> -1
            end;
            false -> case (Ty =:= "i64") of
                true -> case (is_number(V) andalso (not is_float(V)) andalso al_truthy(xa_fixnum_fits(V))) of
                    true -> Fuel;
                    false -> -1
                end;
                false -> case (Ty =:= "str") of
                    true -> case is_list(V) of
                        true -> Fuel;
                        false -> -1
                    end;
                    false -> case (Ty =:= "sym") of
                        true -> case is_atom(V) of
                            true -> Fuel;
                            false -> -1
                        end;
                        false -> case (Ty =:= "list") of
                            true -> Pl = xa_fev_plen_lim(V, 0, Fuel),
                            case (Pl >= 0) of
                                true -> al_wrap((Fuel - al_wrap((Pl + 1))));
                                false -> -1
                            end;
                            false -> -1
                        end
                    end
                end
            end
        end
    end.

%% Bind helper arguments `vals` to `pnames` checking scalar/list guards and charging fuel; returns `(cons env rem-fuel)` or `nil`.
% local
xa_fev_bind_hargs(Pnames, Ptys, Vals, Env, Fuel) ->
    case ((Pnames =:= nil orelse Pnames =:= []) andalso (Vals =:= nil orelse Vals =:= [])) of
        true -> al_cons(Env, Fuel);
        false -> case ((Pnames =:= nil orelse Pnames =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
            true -> nil;
            false -> F1 = xa_fev_val_ty_fuel(al_car(Vals), al_car(Ptys), Fuel),
            case (F1 =< 0) of
                true -> nil;
                false ->
                    xa_fev_bind_hargs(
                        al_cdr(Pnames),
                        al_cdr(Ptys),
                        al_cdr(Vals),
                        al_put(Env, al_car(Pnames), al_car(Vals)),
                        F1
                    )
            end
        end
    end.

%% Bind macro call arguments `args` against `(fixed-names rest-name)` plus `__xam_mid`, returning env or `nil` on arity error.
% local
xa_fev_bind_margs(Fixed, RestName, Args, Env) ->
    case (Fixed =:= nil orelse Fixed =:= []) of
        true -> case (not (RestName =:= nil orelse RestName =:= [])) of
            true -> al_put(Env, RestName, Args);
            false -> case (Args =:= nil orelse Args =:= []) of
                true -> Env;
                false -> nil
            end
        end;
        false -> case al_null((is_list(Args) andalso Args =/= [])) of
            true -> nil;
            false -> xa_fev_bind_margs(al_cdr(Fixed), RestName, al_cdr(Args), al_put(Env, al_car(Fixed), al_car(Args)))
        end
    end.

%% Fuel-charged `case` key match: returns `(list t matched-bool rem-fuel)` or `nil` on fuel exhaustion (NEVER silently returns miss!).
% local
xa_fev_case_match(K, V, Fuel) ->
    case (Fuel =< 0) of
        true -> nil;
        false -> case (K =:= nil orelse K =:= []) of
            true -> [true, nil, al_wrap((Fuel - 1))];
            false -> case (is_atom(K) andalso ((K =:= true) orelse (string:lowercase(al_str(K)) =:= "else"))) of
                true -> [true, true, al_wrap((Fuel - 1))];
                false -> case (is_list(K) andalso K =/= []) of
                    true -> M = xa_fev_safe_member(V, K, Fuel),
                    case (M =:= nil orelse M =:= []) of
                        true -> nil;
                        false -> [true, (not al_null(al_nth(1, M))), al_nth(2, M)]
                    end;
                    false -> xa_fev_safe_equal([al_cons(K, V)], Fuel)
                end
            end
        end
    end.

%% Dispatch a `case` scrutinee value `v` against `clauses` in the CESK evaluator, bailing to sandbox on fuel exhaustion.
% local
xa_fev_case_step(V, Cls, Env, FnMap, Fuel, Mem, Depth, Kstk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_fev_co(nil, FnMap, Fuel, Mem, Depth, Kstk);
        false ->
            Cl = al_car(Cls),
            Mr = xa_fev_case_match(al_car(Cl), V, Fuel),
            case (Mr =:= nil orelse Mr =:= []) of
                true -> nil;
                false -> case al_truthy(al_nth(1, Mr)) of
                    true -> xa_fev_eval_seq(al_cdr(Cl), Env, FnMap, al_nth(2, Mr), Mem, Depth, Kstk);
                    false -> xa_fev_case_step(V, al_cdr(Cls), Env, FnMap, al_nth(2, Mr), Mem, Depth, Kstk)
                end
            end
    end.

%% Evaluate a non-empty sequence of body expressions in tail position (only the last expression is in tail position).
% local
xa_fev_eval_seq(Xs, Env, FnMap, Fuel, Mem, Depth, Kstk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_fev_co(nil, FnMap, Fuel, Mem, Depth, Kstk);
        false -> case al_null(al_cdr(Xs)) of
            true -> xa_fev_eval(al_car(Xs), Env, FnMap, Fuel, Mem, Depth, Kstk);
            false -> xa_fev_eval(al_car(Xs), Env, FnMap, Fuel, Mem, Depth, al_cons([4, al_cdr(Xs), Env], Kstk))
        end
    end.

%% Tail-recursive fuel- and memory-bounded CESK expression evaluator for pure Stage-0 macro bodies and helpers.
% local
xa_fev_eval(E, Env, FnMap, Fuel, Mem, Depth, Kstk) ->
    case ((Fuel =< 0) orelse (Mem =< 0)) of
        true -> nil;
        false ->
            F1 = al_wrap((Fuel - 1)),
            case ((E =:= nil orelse E =:= []) orelse
                (E =:= true) orelse
                is_number(E) orelse
                is_float(E) orelse
                is_list(E)) of
                true -> xa_fev_co(E, FnMap, F1, Mem, Depth, Kstk);
                false -> case is_atom(E) of
                    true -> Nm = string:lowercase(al_str(E)),
                    case maps:is_key(Nm, Env) of
                        true -> xa_fev_co(maps:get(Nm, Env, nil), FnMap, F1, Mem, Depth, Kstk);
                        false -> nil
                    end;
                    false -> case (not (is_list(E) andalso E =/= [])) of
                        true -> nil;
                        false -> Hn = string:lowercase(al_str(al_car(E))),
                        Args = al_cdr(E),
                        case (Hn =:= "quote") of
                            true -> xa_fev_co(al_car(Args), FnMap, F1, Mem, Depth, Kstk);
                            false -> case (Hn =:= "if") of
                                true -> xa_fev_eval(
                                    al_car(Args),
                                    Env,
                                    FnMap,
                                    F1,
                                    Mem,
                                    Depth,
                                    al_cons([
                                        0,
                                        al_nth(1, Args),
                                        case al_pairp(al_cdr(al_cdr(Args))) of
                                            true -> al_nth(2, Args);
                                            false -> nil
                                        end,
                                        Env
                                    ], Kstk)
                                );
                                false -> case (Hn =:= "cond") of
                                    true -> case (Args =:= nil orelse Args =:= []) of
                                        true -> xa_fev_co(nil, FnMap, F1, Mem, Depth, Kstk);
                                        false ->
                                            Ct = al_car(al_car(Args)),
                                            Cb = al_cdr(al_car(Args)),
                                            case (is_atom(Ct) andalso
                                                (string:lowercase(al_str(Ct)) =:= "else") andalso
                                                (not maps:is_key("else", Env))) of
                                                true -> xa_fev_eval_seq(Cb, Env, FnMap, F1, Mem, Depth, Kstk);
                                                false -> xa_fev_eval(Ct, Env, FnMap, F1, Mem, Depth, al_cons([1, Cb, al_cdr(Args), Env], Kstk))
                                            end
                                    end;
                                    false -> case (Hn =:= "and") of
                                        true -> case (Args =:= nil orelse Args =:= []) of
                                            true -> xa_fev_co(true, FnMap, F1, Mem, Depth, Kstk);
                                            false -> case al_null(al_cdr(Args)) of
                                                true -> xa_fev_eval(al_car(Args), Env, FnMap, F1, Mem, Depth, Kstk);
                                                false -> xa_fev_eval(al_car(Args), Env, FnMap, F1, Mem, Depth, al_cons([2, al_cdr(Args), Env], Kstk))
                                            end
                                        end;
                                        false -> case (Hn =:= "or") of
                                            true -> case (Args =:= nil orelse Args =:= []) of
                                                true -> xa_fev_co(nil, FnMap, F1, Mem, Depth, Kstk);
                                                false -> case al_null(al_cdr(Args)) of
                                                    true -> xa_fev_eval(al_car(Args), Env, FnMap, F1, Mem, Depth, Kstk);
                                                    false -> xa_fev_eval(al_car(Args), Env, FnMap, F1, Mem, Depth, al_cons([3, al_cdr(Args), Env], Kstk))
                                                end
                                            end;
                                            false -> case (Hn =:= "progn") of
                                                true -> xa_fev_eval_seq(Args, Env, FnMap, F1, Mem, Depth, Kstk);
                                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                    true -> Bs = al_car(Args),
                                                    Body = al_cdr(Args),
                                                    case (Bs =:= nil orelse Bs =:= []) of
                                                        true -> xa_fev_eval_seq(Body, Env, FnMap, F1, Mem, Depth, Kstk);
                                                        false ->
                                                            xa_fev_eval(
                                                                al_nth(1, al_car(Bs)),
                                                                Env,
                                                                FnMap,
                                                                F1,
                                                                al_wrap((Mem - 64)),
                                                                Depth,
                                                                al_cons([5, string:lowercase(al_str(al_car(al_car(Bs)))), nil, al_cdr(Bs), Body, Env, Env, (Hn =:= "let*")], Kstk)
                                                            )
                                                    end;
                                                    false -> case (Hn =:= "case") of
                                                        true -> xa_fev_eval(al_car(Args), Env, FnMap, F1, Mem, Depth, al_cons([6, al_cdr(Args), Env], Kstk));
                                                        false -> case (Args =:= nil orelse Args =:= []) of
                                                            true -> xa_fev_apply_call(Hn, nil, FnMap, F1, Mem, Depth, Kstk);
                                                            false -> xa_fev_eval(
                                                                al_car(Args),
                                                                Env,
                                                                FnMap,
                                                                F1,
                                                                Mem,
                                                                Depth,
                                                                al_cons([7, Hn, nil, al_cdr(Args), Env], Kstk)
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
    end.

%% Bind parallel `let` results `(name . val)` onto `env`.
% local
xa_fev_bind_pairs(Ps, Env) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Env;
        false -> xa_fev_bind_pairs(al_cdr(Ps), al_put(Env, al_car(al_car(Ps)), al_cdr(al_car(Ps))))
    end.

%% Apply evaluated call `(hn . vals)` to a pure builtin or helper in `fn-map` with tail-call frame reuse.
% local
xa_fev_apply_call(Hn, Vals, FnMap, Fuel, Mem, Depth, Kstk) ->
    case maps:is_key(Hn, FnMap) of
        true ->
            Hf = maps:get(Hn, FnMap, nil),
            Br = xa_fev_bind_hargs(al_nth(0, Hf), al_nth(1, Hf), Vals, #{}, Fuel),
            case (Br =:= nil orelse Br =:= []) of
                true -> nil;
                false ->
                    Nenv = al_car(Br),
                    F1 = al_cdr(Br),
                    M1 = al_wrap((Mem - 64)),
                    Rty = al_nth(2, Hf),
                    TailOk = ((Rty =:= nil orelse Rty =:= []) orelse
                        ((is_list(Kstk) andalso Kstk =/= []) andalso
                            (al_car(al_car(Kstk)) =:= 8) andalso
                            (al_nth(1, al_car(Kstk)) =:= Rty))),
                    case (M1 =< 0) of
                        true -> nil;
                        false -> case (al_truthy(TailOk) andalso
                            ((Kstk =:= nil orelse Kstk =:= []) orelse (al_car(al_car(Kstk)) =:= 8))) of
                            true -> xa_fev_eval(al_nth(3, Hf), Nenv, FnMap, F1, M1, Depth, Kstk);
                            false -> case (Depth >= 64) of
                                true -> nil;
                                false -> xa_fev_eval(
                                    al_nth(3, Hf),
                                    Nenv,
                                    FnMap,
                                    F1,
                                    M1,
                                    al_wrap((Depth + 1)),
                                    al_cons([8, Rty, Depth], Kstk)
                                )
                            end
                        end
                    end
            end;
        false ->
            R = xa_fev_apply_bi(Hn, Vals, Fuel, Mem),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> xa_fev_co(al_nth(1, R), FnMap, al_nth(2, R), al_nth(3, R), Depth, Kstk)
            end
    end.

%% Continuation dispatcher for `xa-fev-eval`; returns `(list t val rem-fuel rem-mem)` on success or `nil` on fallback.
% local
xa_fev_co(Val, FnMap, Fuel, Mem, Depth, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> [true, Val, Fuel, Mem];
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            K = al_car(Fr),
            case (K =:= 0) of
                true -> xa_fev_eval(
                    case (Val =:= nil orelse Val =:= []) of
                        true -> al_nth(2, Fr);
                        false -> al_nth(1, Fr)
                    end,
                    al_nth(3, Fr),
                    FnMap,
                    Fuel,
                    Mem,
                    Depth,
                    Rem
                );
                false -> case (K =:= 1) of
                    true -> case (not (Val =:= nil orelse Val =:= [])) of
                        true ->
                            Cb = al_nth(1, Fr),
                            case (Cb =:= nil orelse Cb =:= []) of
                                true -> xa_fev_co(Val, FnMap, Fuel, Mem, Depth, Rem);
                                false -> xa_fev_eval_seq(Cb, al_nth(3, Fr), FnMap, Fuel, Mem, Depth, Rem)
                            end;
                        false ->
                            Rc = al_nth(2, Fr),
                            case (Rc =:= nil orelse Rc =:= []) of
                                true -> xa_fev_co(nil, FnMap, Fuel, Mem, Depth, Rem);
                                false ->
                                    Ct = al_car(al_car(Rc)),
                                    Cb_1 = al_cdr(al_car(Rc)),
                                    case (is_atom(Ct) andalso
                                        (string:lowercase(al_str(Ct)) =:= "else") andalso
                                        (not maps:is_key("else", al_nth(3, Fr)))) of
                                        true -> xa_fev_eval_seq(Cb_1, al_nth(3, Fr), FnMap, Fuel, Mem, Depth, Rem);
                                        false ->
                                            xa_fev_eval(
                                                Ct,
                                                al_nth(3, Fr),
                                                FnMap,
                                                Fuel,
                                                Mem,
                                                Depth,
                                                al_cons([1, Cb_1, al_cdr(Rc), al_nth(3, Fr)], Rem)
                                            )
                                    end
                            end
                    end;
                    false -> case (K =:= 2) of
                        true -> case (Val =:= nil orelse Val =:= []) of
                            true -> xa_fev_co(nil, FnMap, Fuel, Mem, Depth, Rem);
                            false ->
                                Rs = al_nth(1, Fr),
                                case al_null(al_cdr(Rs)) of
                                    true -> xa_fev_eval(al_car(Rs), al_nth(2, Fr), FnMap, Fuel, Mem, Depth, Rem);
                                    false ->
                                        xa_fev_eval(
                                            al_car(Rs),
                                            al_nth(2, Fr),
                                            FnMap,
                                            Fuel,
                                            Mem,
                                            Depth,
                                            al_cons([2, al_cdr(Rs), al_nth(2, Fr)], Rem)
                                        )
                                end
                        end;
                        false -> case (K =:= 3) of
                            true -> case (not (Val =:= nil orelse Val =:= [])) of
                                true -> xa_fev_co(Val, FnMap, Fuel, Mem, Depth, Rem);
                                false ->
                                    Rs_1 = al_nth(1, Fr),
                                    case al_null(al_cdr(Rs_1)) of
                                        true -> xa_fev_eval(al_car(Rs_1), al_nth(2, Fr), FnMap, Fuel, Mem, Depth, Rem);
                                        false ->
                                            xa_fev_eval(
                                                al_car(Rs_1),
                                                al_nth(2, Fr),
                                                FnMap,
                                                Fuel,
                                                Mem,
                                                Depth,
                                                al_cons([3, al_cdr(Rs_1), al_nth(2, Fr)], Rem)
                                            )
                                    end
                            end;
                            false -> case (K =:= 4) of
                                true -> xa_fev_eval_seq(al_nth(1, Fr), al_nth(2, Fr), FnMap, Fuel, Mem, Depth, Rem);
                                false -> case (K =:= 5) of
                                    true -> IsSt = al_nth(7, Fr),
                                    Td = al_nth(3, Fr),
                                    Nenv = case al_truthy(IsSt) of
                                        true -> al_put(al_nth(6, Fr), al_nth(1, Fr), Val);
                                        false -> al_nth(6, Fr)
                                    end,
                                    Nd = case al_truthy(IsSt) of
                                        true -> nil;
                                        false -> al_cons(al_cons(al_nth(1, Fr), Val), al_nth(2, Fr))
                                    end,
                                    case (Td =:= nil orelse Td =:= []) of
                                        true ->
                                            xa_fev_eval_seq(
                                                al_nth(4, Fr),
                                                case al_truthy(IsSt) of
                                                    true -> Nenv;
                                                    false -> xa_fev_bind_pairs(lists:reverse(Nd), al_nth(5, Fr))
                                                end,
                                                FnMap,
                                                Fuel,
                                                Mem,
                                                Depth,
                                                Rem
                                            );
                                        false ->
                                            B = al_car(Td),
                                            xa_fev_eval(
                                                al_nth(1, B),
                                                case al_truthy(IsSt) of
                                                    true -> Nenv;
                                                    false -> al_nth(5, Fr)
                                                end,
                                                FnMap,
                                                Fuel,
                                                Mem,
                                                Depth,
                                                al_cons([5, string:lowercase(al_str(al_car(B))), Nd, al_cdr(Td), al_nth(4, Fr), al_nth(5, Fr), Nenv, IsSt], Rem)
                                            )
                                    end;
                                    false -> case (K =:= 6) of
                                        true -> xa_fev_case_step(Val, al_nth(1, Fr), al_nth(2, Fr), FnMap, Fuel, Mem, Depth, Rem);
                                        false -> case (K =:= 7) of
                                            true -> Nd_1 = al_cons(Val, al_nth(2, Fr)),
                                            Td_1 = al_nth(3, Fr),
                                            case (Td_1 =:= nil orelse Td_1 =:= []) of
                                                true -> xa_fev_apply_call(al_nth(1, Fr), lists:reverse(Nd_1), FnMap, Fuel, Mem, Depth, Rem);
                                                false ->
                                                    xa_fev_eval(
                                                        al_car(Td_1),
                                                        al_nth(4, Fr),
                                                        FnMap,
                                                        Fuel,
                                                        Mem,
                                                        Depth,
                                                        al_cons([7, al_nth(1, Fr), Nd_1, al_cdr(Td_1), al_nth(4, Fr)], Rem)
                                                    )
                                            end;
                                            false -> F1 = xa_fev_val_ty_fuel(Val, al_nth(1, Fr), Fuel),
                                            case (F1 =< 0) of
                                                true -> nil;
                                                false -> xa_fev_co(Val, FnMap, F1, Mem, al_nth(2, Fr), Rem)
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

%% Invoke macro `mname` directly on raw unevaluated `args` at gensym id `mid` under step budget `fuel` and allocation
%% byte cap `mem`; returns `(list t expanded-form rem-fuel rem-mem)` on success or `nil` to fall back to sandbox JIT.
xa_fev_call_macro(Mname, Args, Mid, Fenv, Fuel, Mem) ->
    FnMap = al_car(Fenv),
    MacMap = al_cdr(Fenv),
    Mspec = maps:get(Mname, MacMap, nil),
    case (Mspec =:= nil orelse Mspec =:= []) of
        true -> nil;
        false ->
            Menv = xa_fev_bind_margs(al_nth(0, Mspec), al_nth(1, Mspec), Args, al_put(#{}, "__xam_mid", Mid)),
            case (Menv =:= nil orelse Menv =:= []) of
                true -> nil;
                false -> xa_fev_eval(al_nth(3, Mspec), Menv, FnMap, Fuel, Mem, 0, nil)
            end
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

