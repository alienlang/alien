% [Alien pure view (erlang) | 95 fns, 0 structs | 16 effectful]
-module(alien_mod).
-export([xa_mod_own_trait_methods/2, xa_mod_spec_heads/3, xa_mod_trait_elem_name/1, xa_mod_kw_name_p/1, xa_list_tail_safe/2, xa_list_nth_safe/2, xa_mod_uses_bind_names/2, xa_mod_uses_bind_name/1, xa_mod_uses_bind_one/2, xa_mod_uses_pat_names/2, xa_mod_uses_push/3, xa_mod_uses_clauses/4, xa_mod_pat_vars/1, xa_mod_uses_loop/2, xa_mod_uses_let/4, xa_mod_uses_let_inits/4, xa_mod_uses_steps/3, xa_mod_uses_cond_clauses/3, xa_mod_def_body/1, xa_mod_eff_form_p/1, xa_mod_bang_name_p/1, xa_mod_uses_param_names/2, xa_mod_form_uses/2, xa_mod_uses_specs/3, xa_mod_uses_variant_specs/2, xa_mod_trait_uses/2, xa_mod_impl_uses/2, xa_mod_body_uses/2, xa_mod_scope_binds/6, xa_mod_import_binds/5, xa_mod_scope_binds_all/3, xa_mod_scope_bind_map/2, xa_mod_chk_scope_traits/3, xa_umac_chk_scope_traits/2, xa_mod_trait_forms/2, xa_mod_unit_privmap/3, xa_mod_priv_union/3, xa_mod_privmeta_src_ex/3, xa_mod_privmeta_src/2, xa_mod_priv_alist/3, xa_mod_has_privmeta_p/1, xa_mod_xao_xme_meta/1, xa_mod_xao_privmeta/1, xa_mod_xao_privmeta_loop/5, xa_mod_priv_from_src/2, xa_mod_priv_put_alist/2, xa_mpp_split/2, xa_mpp_no_mods_p/1, xa_mpp_keep_defs/4, xa_mpp_hdrs/3, xa_mpp_drop_syms/3, xa_mpp_expand_body/1, xa_mpp_module/2, xa_mpp_modules/3, xa_mpp_imports/2, xa_mpp_drop/2, xa_mpp_source/2, xa_mod_priv_hit/2, xa_xif_pub_trait_metas/4, xa_expand_program_source/1, xa_expand_program_source_cacheable/1, xa_expand_program_source_mode/2, xa_mod_flat_drops_privacy_p/2, xa_mod_priv_owners/3, xa_mod_flat_decl_p/2, xa_mod_decl_owner_p/2, xa_mod_nocache_marker/0, xa_mod_priv_fail/3, xa_expand_program_pm/2, xa_expand_program_if/2, xa_umac_chk_trait_names/2, xa_compile_xao_a64_xme/3, xa_compile_xao7_a64_xme/3, xa_compile_xao_air_x64_xme/3, xa_compile_xao7_air_x64_xme/3, xa_xao_iface_with_xme/2, xa_xao_iface_xme/1, xa_xme_vec_aliases/1, xa_xme_vec_p/1, xa_xme_vec_elems/1, xa_xme_raw_elems/3, xa_xme_alias_find/3, xa_xme_alias_scan/4, xa_xme_alias_index/3, xa_xme_restore_aliases/2, xa_xme_restore_kids/2, xa_xme_restore_loop/5, xa_xao_expand_unit_xme/3, xa_esq_find/3, xa_esq_plen/2, xa_esq_key/1, xa_esq_vec_p/1, xa_esq_note/2, xa_esq_loop/2, xa_mod_chk_priv_uniq/5]).

%% Lowercase method names of the `(trait ...)` forms in a module body, as an AVL set.
xa_mod_own_trait_methods(Body, Acc) ->
    case al_null((is_list(Body) andalso Body =/= [])) of
        true -> Acc;
        false ->
            xa_mod_own_trait_methods(
                al_cdr(Body),
                case (xa_mpm_head(al_car(Body)) =:= "trait") of
                    true -> xa_mpm_put_syms(xa_mod_spec_heads(xa_list_tail_safe(al_car(Body), 2), nil, nil), Acc);
                    false -> Acc
                end
            )
    end.

%% Method names a trait body declares: a signature names itself by its head, a default method by the name after
%% `def`, while a `:super` keyword and the supertrait spec that follows it name no method at all.
xa_mod_spec_heads(Ms, Skip, Acc) ->
    case al_null((is_list(Ms) andalso Ms =/= [])) of
        true -> Acc;
        false ->
            X = al_car(Ms),
            Kw = case is_atom(X) of
                true ->
                    case (not (X =:= nil orelse X =:= [])) of true -> xa_mod_kw_name_p(al_str(X)); false -> nil end;
                false -> nil
            end,
            Nm = case (al_truthy(Skip) orelse al_truthy(Kw)) of
                true -> nil;
                false -> xa_mod_trait_elem_name(X)
            end,
            xa_mod_spec_heads(
                al_cdr(Ms),
                Kw,
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false -> al_cons(Nm, Acc)
                end
            )
    end.

%% Method name of one trait body element, or nil when it declares none.
xa_mod_trait_elem_name(X) ->
    case al_null((is_list(X) andalso X =/= [])) of
        true -> nil;
        false -> case al_null(is_atom(al_car(X))) of
            true -> nil;
            false -> case al_truthy(xa_str_in(string:lowercase(al_str(al_car(X))), "def", "def-", "defun", "defun-local")) of
                true -> xa_def_hdr_name(xa_list_nth_safe(X, 1));
                false -> case (string_find(al_str(al_car(X)), "/", 0) >= 0) of
                    true -> nil;
                    false -> al_car(X)
                end
            end
        end
    end.

%% Whether a symbol name is a keyword (`:super`).
xa_mod_kw_name_p(S) ->
    ((al_len(S) > 1) andalso (al_sub(S, 0, 1) =:= ":")).

%% Tail of `x` after `n` elements, or nil when the structure runs out (improper lists included).
xa_list_tail_safe(X, N) ->
    case al_null((is_list(X) andalso X =/= [])) of
        true -> nil;
        false -> case (N =< 0) of
            true -> X;
            false -> xa_list_tail_safe(al_cdr(X), (N - 1))
        end
    end.

%% Element `n` of `x`, or nil when `x` is shorter or improper.
xa_list_nth_safe(X, N) ->
    Tl = xa_list_tail_safe(X, N),
    case (is_list(Tl) andalso Tl =/= []) of
        true -> al_car(Tl);
        false -> nil
    end.

%% Adds the lowercase names a `let`-style binding list binds to `bnd`, typed binders `((name T) init)` included.
xa_mod_uses_bind_names(Bs, Bnd) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Bnd;
        false -> xa_mod_uses_bind_names(al_cdr(Bs), xa_mod_uses_bind_one(xa_mod_uses_bind_name(al_car(Bs)), Bnd))
    end.

%% The name one binding pair binds, plain `(name init)` or typed `((name T) init)`, or nil.
xa_mod_uses_bind_name(B) ->
    case al_null((is_list(B) andalso B =/= [])) of
        true -> nil;
        false ->
            H = al_car(B),
            case (is_atom(H) andalso (not (H =:= nil orelse H =:= []))) of
                true -> H;
                false -> case ((is_list(H) andalso H =/= []) andalso is_atom(al_car(H)) andalso (not al_null(al_car(H)))) of
                    true -> al_car(H);
                    false -> nil
                end
            end
    end.

%% Adds one binder name to `bnd`.
xa_mod_uses_bind_one(Nm, Bnd) ->
    case (Nm =:= nil orelse Nm =:= []) of
        true -> Bnd;
        false -> xa_avl_put(string:lowercase(al_str(Nm)), true, Bnd)
    end.

%% Adds every lowercase symbol of a parameter list or match pattern to `bnd`.
xa_mod_uses_pat_names(Stk, Bnd) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Bnd;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
                true -> xa_mod_uses_pat_names(Rem, xa_avl_put(string:lowercase(al_str(X)), true, Bnd));
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_mod_uses_pat_names([al_car(X) | al_cons(al_cdr(X), Rem)], Bnd);
                    false -> xa_mod_uses_pat_names(Rem, Bnd)
                end
            end
    end.

%% Pushes each element of `xs` onto the call-head work stack under binder set `bnd`.
xa_mod_uses_push(Xs, Bnd, Stk) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Stk;
        false -> xa_mod_uses_push(al_cdr(Xs), Bnd, al_cons(al_cons(al_car(Xs), Bnd), Stk))
    end.

%% Pushes each clause body of a `match` (`patp`: under the pattern's variables, never its constructor head) or of a
%% `case` (its keys are data, and bind nothing).
xa_mod_uses_clauses(Cs, Bnd, Patp, Stk) ->
    case al_null((is_list(Cs) andalso Cs =/= [])) of
        true -> Stk;
        false ->
            xa_mod_uses_clauses(
                al_cdr(Cs),
                Bnd,
                Patp,
                begin
                    C = al_car(Cs),
                    case al_null((is_list(C) andalso C =/= [])) of
                        true -> Stk;
                        false ->
                            xa_mod_uses_push(
                                xa_list_tail_safe(C, 1),
                                case al_truthy(Patp) of
                                    true -> xa_mod_uses_pat_names(xa_mod_pat_vars(al_car(C)), Bnd);
                                    false -> Bnd
                                end,
                                case al_truthy(Patp) of
                                    true -> xa_mod_uses_push(xa_mpat_dflt_exprs(al_car(C)), Bnd, Stk);
                                    false -> Stk
                                end
                            )
                    end
                end
            )
    end.

%% The variable positions of a match pattern: every element but a constructor head, which names a data variant.
xa_mod_pat_vars(P) ->
    case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso (not al_null(al_car(P)))) of
        true -> xa_list_tail_safe(P, 1);
        false -> [P]
    end.

%% Lowercase names called in head position by the work stack's expressions, as an AVL set. Lexically bound names
%% (parameters, `let` / `bind` / `lambda` / `match` binders) and quoted data never count: only a call of a free name
%% can be captured by a module-scope binding of that name. Threading steps (`->>`, `->`) name functions in argument
%% position, and `quasiquote` templates are code wherever they unquote, so both are scanned.
xa_mod_uses_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            It = al_car(Stk),
            X = al_car(It),
            Bnd = al_cdr(It),
            Rem = al_cdr(Stk),
            Hn = case (is_list(X) andalso X =/= []) of
                true -> xa_mpm_head(X);
                false -> ""
            end,
            case al_null((is_list(X) andalso X =/= [])) of
                true -> xa_mod_uses_loop(Rem, Acc);
                false -> case al_truthy(xa_str_in(Hn, "quote", "__xa_vec_lit")) of
                    true -> xa_mod_uses_loop(Rem, Acc);
                    false -> case (Hn =:= "quasiquote") of
                        true -> xa_mod_uses_loop(
                            xa_mod_uses_push(xa_chk_push_qq_unq_raw([al_cons(xa_list_nth_safe(X, 1), 0)], nil), Bnd, Rem),
                            Acc
                        );
                        false -> case al_truthy(xa_str_in(Hn, "let", "let*", "par-let")) of
                            true -> xa_mod_uses_loop(xa_mod_uses_let(X, Hn, Bnd, Rem), Acc);
                            false -> case al_truthy(xa_str_in(Hn, "lambda", "bind", "mv-let")) of
                                true -> xa_mod_uses_loop(
                                    xa_mod_uses_push(
                                        xa_list_tail_safe(
                                            X,
                                            case (Hn =:= "lambda") of
                                                true -> 2;
                                                false -> 3
                                            end
                                        ),
                                        xa_mod_uses_pat_names([xa_list_nth_safe(X, 1)], Bnd),
                                        case (Hn =:= "lambda") of
                                            true -> Rem;
                                            false -> xa_mod_uses_push([xa_list_nth_safe(X, 2)], Bnd, Rem)
                                        end
                                    ),
                                    Acc
                                );
                                false -> case al_truthy(xa_str_in(Hn, "match", "recv-match")) of
                                    true -> xa_mod_uses_loop(
                                        xa_mod_uses_clauses(
                                            xa_list_tail_safe(X, 2),
                                            Bnd,
                                            true,
                                            xa_mod_uses_push([xa_list_nth_safe(X, 1)], Bnd, Rem)
                                        ),
                                        Acc
                                    );
                                    false -> case (Hn =:= "case") of
                                        true -> xa_mod_uses_loop(
                                            xa_mod_uses_clauses(
                                                xa_list_tail_safe(X, 2),
                                                Bnd,
                                                nil,
                                                xa_mod_uses_push([xa_list_nth_safe(X, 1)], Bnd, Rem)
                                            ),
                                            Acc
                                        );
                                        false -> case (Hn =:= "cond") of
                                            true -> xa_mod_uses_loop(xa_mod_uses_cond_clauses(xa_list_tail_safe(X, 1), Bnd, Rem), Acc);
                                            false -> case al_truthy(xa_str_in(Hn, "->>", "->")) of
                                                true -> xa_mod_uses_loop(xa_mod_uses_steps(xa_list_tail_safe(X, 1), Bnd, Rem), Acc);
                                                false -> H = al_car(X),
                                                Nm = case (is_atom(H) andalso (not (H =:= nil orelse H =:= []))) of
                                                    true -> string:lowercase(al_str(H));
                                                    false -> nil
                                                end,
                                                Acc2 = case ((Nm =:= nil orelse Nm =:= []) orelse (not al_null(xa_sb_has_p(Nm, Bnd)))) of
                                                    true -> Acc;
                                                    false -> xa_avl_put(Nm, true, Acc)
                                                end,
                                                xa_mod_uses_loop(
                                                    xa_mod_uses_push(
                                                        case (is_list(H) andalso H =/= []) of
                                                            true -> X;
                                                            false -> xa_list_tail_safe(X, 1)
                                                        end,
                                                        Bnd,
                                                        Rem
                                                    ),
                                                    Acc2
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
    end.

%% Pushes a `let` family form: the body sees every binder, while a `let*` initializer sees only the binders before
%% it and a `let` or `par-let` initializer only the outer ones.
xa_mod_uses_let(X, Hn, Bnd, Rem) ->
    Bs = xa_list_nth_safe(X, 1),
    Nb = xa_mod_uses_bind_names(Bs, Bnd),
    xa_mod_uses_let_inits(Bs, (Hn =:= "let*"), Bnd, xa_mod_uses_push(xa_list_tail_safe(X, 2), Nb, Rem)).

%% Pushes each initializer of a binding list under the binders in scope for it.
xa_mod_uses_let_inits(Bs, Seq, Bnd, Stk) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Stk;
        false ->
            xa_mod_uses_let_inits(
                al_cdr(Bs),
                Seq,
                case al_truthy(Seq) of
                    true -> xa_mod_uses_bind_one(xa_mod_uses_bind_name(al_car(Bs)), Bnd);
                    false -> Bnd
                end,
                xa_mod_uses_push(xa_list_tail_safe(al_car(Bs), 1), Bnd, Stk)
            )
    end.

%% Pushes the steps of a `->>` / `->` chain: a bare symbol step names the function the chain calls.
xa_mod_uses_steps(Xs, Bnd, Stk) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Stk;
        false ->
            xa_mod_uses_steps(
                al_cdr(Xs),
                Bnd,
                case (is_atom(al_car(Xs)) andalso (not al_null(al_car(Xs)))) of
                    true -> al_cons(al_cons([al_car(Xs)], Bnd), Stk);
                    false -> al_cons(al_cons(al_car(Xs), Bnd), Stk)
                end
            )
    end.

%% Pushes every element of each `cond` clause: a clause is a test plus body forms, never a call.
xa_mod_uses_cond_clauses(Cs, Bnd, Stk) ->
    case al_null((is_list(Cs) andalso Cs =/= [])) of
        true -> Stk;
        false ->
            xa_mod_uses_cond_clauses(
                al_cdr(Cs),
                Bnd,
                case al_pairp(al_car(Cs)) of
                    true -> xa_mod_uses_push(al_car(Cs), Bnd, Stk);
                    false -> Stk
                end
            )
    end.

%% Body forms of a definition: the `-> <type>` return annotation and the effect tags that follow it name types and
%% effects, not calls, so the scanner starts after them.
xa_mod_def_body(Rest) ->
    case al_null((is_list(Rest) andalso Rest =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Rest)) andalso (al_str(al_car(Rest)) =:= "->")) of
            true -> xa_mod_def_body(xa_list_tail_safe(Rest, 2));
            false -> case al_truthy(xa_mod_eff_form_p(al_car(Rest))) of
                true -> xa_mod_def_body(al_cdr(Rest));
                false -> Rest
            end
        end
    end.

%% Whether a form is an effect tag (`!io`) or a list of them.
xa_mod_eff_form_p(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
        true -> xa_mod_bang_name_p(al_str(X));
        false -> case ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X)) andalso (not al_null(al_car(X)))) of
            true -> xa_mod_bang_name_p(al_str(al_car(X)));
            false -> nil
        end
    end.

%% Whether a symbol name starts with `!`.
xa_mod_bang_name_p(S) ->
    ((al_len(S) > 1) andalso (al_sub(S, 0, 1) =:= "!")).

%% Adds the lowercase parameter names of a definition header's parameter list to `bnd`.
xa_mod_uses_param_names(Ps, Bnd) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Bnd;
        false ->
            xa_mod_uses_param_names(
                al_cdr(Ps),
                begin
                    P = al_car(Ps),
                    case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
                        true -> xa_avl_put(string:lowercase(al_str(P)), true, Bnd);
                        false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso (not al_null(al_car(P)))) of
                            true -> xa_avl_put(string:lowercase(al_str(al_car(P))), true, Bnd);
                            false -> Bnd
                        end
                    end
                end
            )
    end.

%% Call heads of one module-body form: a definition's body under its parameter names, an impl block's methods, or a
%% top-level expression. A `defmacro` body is walked raw (every symbol of a template can become a call head), and
%% declarations and `import` / `export` clauses name nothing the body calls.
xa_mod_form_uses(F, Acc) ->
    Hn = xa_mpm_head(F),
    case al_truthy(xa_str_in(Hn, "import", "export", "type")) of
        true -> Acc;
        false -> case al_truthy(xa_str_in(Hn, "struct", "defstruct")) of
            true -> xa_mod_uses_loop(xa_mod_uses_specs(xa_list_tail_safe(F, 2), nil, nil), Acc);
            false -> case (Hn =:= "data") of
                true -> xa_mod_uses_loop(xa_mod_uses_variant_specs(xa_list_tail_safe(F, 2), nil), Acc);
                false -> case (Hn =:= "trait") of
                    true -> xa_mod_trait_uses(xa_list_tail_safe(F, 2), Acc);
                    false -> case ((Hn =:= "defmacro") andalso al_pairp(al_cdr(F))) of
                        true -> xa_mpm_sym_set_loop([xa_list_tail_safe(F, 2)], Acc);
                        false -> case (al_truthy(xa_str_in(Hn, "def", "def-", "defun", "defun-local")) andalso al_pairp(al_cdr(F))) of
                            true -> Bnd = xa_mod_uses_param_names(xa_list_nth_safe(F, 2), nil),
                            xa_mod_uses_loop(
                                xa_mod_uses_push(
                                    xa_mod_def_body(xa_list_tail_safe(F, 3)),
                                    Bnd,
                                    xa_mod_uses_specs(xa_list_nth_safe(F, 2), Bnd, nil)
                                ),
                                Acc
                            );
                            false -> case ((Hn =:= "impl") andalso al_pairp(al_cdr(F))) of
                                true -> xa_mod_impl_uses(xa_list_tail_safe(F, 2), Acc);
                                false -> xa_mod_uses_loop([[F]], Acc)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Pushes the refinement predicate of each `(name type pred ...)` spec: a predicate is code, a type is not.
xa_mod_uses_specs(Ps, Bnd, Stk) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Stk;
        false ->
            xa_mod_uses_specs(
                al_cdr(Ps),
                Bnd,
                case al_pairp(al_car(Ps)) of
                    true -> xa_mod_uses_push(xa_list_tail_safe(al_car(Ps), 2), Bnd, Stk);
                    false -> Stk
                end
            )
    end.

%% Pushes the refinement predicates of every variant's fields in a `data` declaration.
xa_mod_uses_variant_specs(Vs, Stk) ->
    case al_null((is_list(Vs) andalso Vs =/= [])) of
        true -> Stk;
        false ->
            xa_mod_uses_variant_specs(
                al_cdr(Vs),
                case al_pairp(al_car(Vs)) of
                    true -> xa_mod_uses_specs(xa_list_tail_safe(al_car(Vs), 1), nil, Stk);
                    false -> Stk
                end
            )
    end.

%% Call heads of the default method bodies a trait declaration carries; its signatures declare no calls.
xa_mod_trait_uses(Ms, Acc) ->
    case al_null((is_list(Ms) andalso Ms =/= [])) of
        true -> Acc;
        false ->
            xa_mod_trait_uses(
                al_cdr(Ms),
                case (al_pairp(al_car(Ms)) andalso
                    is_atom(al_car(al_car(Ms))) andalso
                    al_truthy(xa_str_in(string:lowercase(al_str(al_car(al_car(Ms)))), "def", "def-", "defun", "defun-local"))) of
                    true -> xa_mod_form_uses(al_car(Ms), Acc);
                    false -> Acc
                end
            )
    end.

%% Call heads of an impl block's method definitions.
xa_mod_impl_uses(Ms, Acc) ->
    case al_null((is_list(Ms) andalso Ms =/= [])) of
        true -> Acc;
        false ->
            xa_mod_impl_uses(
                al_cdr(Ms),
                case al_pairp(al_car(Ms)) of
                    true -> xa_mod_form_uses(al_car(Ms), Acc);
                    false -> Acc
                end
            )
    end.

%% Call heads of a whole module body.
xa_mod_body_uses(Body, Acc) ->
    case al_null((is_list(Body) andalso Body =/= [])) of
        true -> Acc;
        false -> xa_mod_body_uses(al_cdr(Body), xa_mod_form_uses(al_car(Body), Acc))
    end.

%% Adds each name of `ks` the module body calls to `acc` as `name -> "<what> in module <mname>"`, skipping the
%% methods of its own traits (`own`), which shadow a top-level trait's method of the same name by design; `pfx` is
%% nil for the body's own definitions and macros or the module an unqualified import binds `ks` from.
xa_mod_scope_binds(Ks, Own, Uses, Pfx, Mname, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xa_mod_scope_binds(
                al_cdr(Ks),
                Own,
                Uses,
                Pfx,
                Mname,
                case (al_truthy(xa_sb_has_p(al_car(Ks), Own)) orelse al_null(xa_sb_has_p(al_car(Ks), Uses))) of
                    true -> Acc;
                    false ->
                        xa_avl_put(
                            al_car(Ks),
                            (case (Pfx =:= nil orelse Pfx =:= []) of
                                true -> ("the definition of " ++ al_car(Ks));
                                false -> ("imported " ++ (Pfx ++ ("/" ++ al_car(Ks))))
                            end ++ (" in module " ++ Mname)),
                            Acc
                        )
                end
            )
    end.

%% Adds the names each unqualified `(import ...)` clause of a module body binds and calls (`:only` names, or every
%% export when there is neither `:as` nor `:only`) to `acc` through `xa-mod-scope-binds`.
xa_mod_import_binds(Body, Modmap, Uses, Mname, Acc) ->
    case al_null((is_list(Body) andalso Body =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Body),
            Tname = case ((xa_mpm_head(F) =:= "import") andalso al_pairp(al_cdr(F)) andalso is_atom(al_nth(1, F))) of
                true -> string:lowercase(al_str(al_nth(1, F)));
                false -> nil
            end,
            Mhit = case (Tname =:= nil orelse Tname =:= []) of
                true -> nil;
                false -> xa_avl_get(Tname, Modmap)
            end,
            Expmap = case (Mhit =:= nil orelse Mhit =:= []) of
                true -> nil;
                false -> al_nth(0, al_cdr(Mhit))
            end,
            Opts = case (Mhit =:= nil orelse Mhit =:= []) of
                true -> nil;
                false -> xa_mod_parse_imp_opts(al_cdr(al_cdr(F)), Tname, Expmap, nil, nil, nil)
            end,
            Ks = case ((Opts =:= nil orelse Opts =:= []) orelse (not al_null(al_nth(0, Opts)))) of
                true -> nil;
                false ->
                    xa_avl_keys_stk(
                        [
                            case al_truthy(al_nth(2, Opts)) of
                                true -> al_nth(1, Opts);
                                false -> Expmap
                            end
                        ],
                        nil
                    )
            end,
            xa_mod_import_binds(
                al_cdr(Body),
                Modmap,
                Uses,
                Mname,
                xa_mod_scope_binds(Ks, nil, Uses, Tname, Mname, Acc)
            )
    end.

%% Every unqualified name the `(module ...)` bodies of `forms` bind and call, merged into one map
%% `name -> "<what> in module <m>"` for the trait-method capture checks.
xa_mod_scope_binds_all(Forms, Modmap, Acc) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Mname = case ((xa_mpm_head(F) =:= "module") andalso al_pairp(al_cdr(F)) andalso is_atom(al_nth(1, F))) of
                true -> string:lowercase(al_str(al_nth(1, F)));
                false -> nil
            end,
            Mhit = case (Mname =:= nil orelse Mname =:= []) of
                true -> nil;
                false -> xa_avl_get(Mname, Modmap)
            end,
            Body = case (Mhit =:= nil orelse Mhit =:= []) of
                true -> nil;
                false -> al_cdr(al_cdr(F))
            end,
            Uses = case (Mhit =:= nil orelse Mhit =:= []) of
                true -> nil;
                false -> xa_mod_body_uses(Body, nil)
            end,
            xa_mod_scope_binds_all(
                al_cdr(Forms),
                Modmap,
                case (Uses =:= nil orelse Uses =:= []) of
                    true -> Acc;
                    false ->
                        xa_mod_import_binds(
                            Body,
                            Modmap,
                            Uses,
                            Mname,
                            xa_mod_scope_binds(
                                xa_avl_keys_stk([al_nth(1, al_cdr(Mhit))], nil),
                                xa_mod_own_trait_methods(Body, nil),
                                Uses,
                                nil,
                                Mname,
                                Acc
                            )
                        )
                end
            )
    end.

%% Module-scope bindings of a unit's own modules, collected before macro expansion flattens them so every wave's
%% macro-generated top-level `(trait ...)` is checked against them too (`xa-umac-chk-scope-traits`).
xa_mod_scope_bind_map(Forms, Ifm) ->
    OuterTypes = xa_mod_ifm_types(Ifm, nil),
    SeedMods = xa_mod_ifm_mods(Ifm, nil),
    GlobalTypes = xa_mod_prescan_types(Forms, OuterTypes),
    GlobalDecls = xa_mod_put_tdecls(xa_avl_keys_stk([GlobalTypes], nil), GlobalTypes, nil),
    ModExptyps = xa_mod_prescan_mod_exptyps(
        Forms,
        xa_mod_seed_exptyps(xa_avl_keys_stk([SeedMods], nil), SeedMods, nil)
    ),
    Col = xa_mod_collect_loop(Forms, SeedMods, nil, nil, nil, GlobalDecls, ModExptyps),
    xa_mod_scope_binds_all(Forms, al_nth(0, Col), nil).

%% A trait method visible in a module body (a top-level trait's, or one a sibling interface seeds) may not be called
%% there under a name an unqualified binding of that body takes (a definition, a macro or an unqualified import),
%% exactly as at the top level: the binding would silently capture the call.
xa_mod_chk_scope_traits(Forms, Ifm, Modmap) ->
    Binds = case (Modmap =:= nil orelse Modmap =:= []) of
        true -> nil;
        false -> xa_mod_scope_binds_all(Forms, Modmap, nil)
    end,
    case (Binds =:= nil orelse Binds =:= []) of
        true -> true;
        false ->
            xa_umac_chk_scope_traits(
                case (Ifm =:= nil orelse Ifm =:= []) of
                    true -> Forms;
                    false -> xa_append_fast(Forms, Ifm)
                end,
                Binds
            )
    end.

%% Rejects any top-level trait of `forms`, written or emitted by a macro wave, whose method name a module-scope
%% binding of `binds` takes and calls.
xa_umac_chk_scope_traits(Forms, Binds) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> true;
        false ->
            Hit = xa_tr_macro_hit(xa_mod_trait_forms(Forms, nil), Binds),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> true;
                false -> error(("Trait error: method " ++ (al_car(Hit) ++ (" of trait " ++ (al_cdr(Hit) ++ (" collides with " ++ al_cdr(xa_avl_get(al_car(Hit), Binds))))))))
            end
    end.

%% The top-level `(trait ...)` forms and seeded `__xa_trait_meta` records of `forms`, in order.
xa_mod_trait_forms(Forms, Acc) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Hn = xa_mpm_head(al_car(Forms)),
            xa_mod_trait_forms(
                al_cdr(Forms),
                case al_truthy(xa_str_in(Hn, "trait", "__xa_trait_meta", "__xa_trait_meta2")) of
                    true -> al_cons(al_car(Forms), Acc);
                    false -> Acc
                end
            )
    end.

%% Union the unit's written module privacy with its authenticated expansion metadata; written ownership wins.
xa_mod_unit_privmap(Forms, Ifm, Xme) ->
    Own = case al_truthy(xa_mod_has_forms_p(Forms)) of
        true -> al_cdr(xa_mod_unit_iface(Forms, Ifm));
        false -> nil
    end,
    case (Xme =:= nil orelse Xme =:= []) of
        true -> Own;
        false -> xa_mod_priv_union(xa_avl_keys_stk([Xme], nil), Xme, Own)
    end.

%% Adds the entries of `src` that `dst` does not already own.
xa_mod_priv_union(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            xa_mod_priv_union(
                al_cdr(Ks),
                Src,
                case al_null(xa_avl_get(al_car(Ks), Dst)) of
                    true -> xa_avl_put(al_car(Ks), al_cdr(xa_avl_get(al_car(Ks), Src)), Dst);
                    false -> Dst
                end
            )
    end.

%% Write privacy, optional vector aliases, and optional module interface metas in the authenticated XME payload.
xa_mod_privmeta_src_ex(Privmap, Aliases, ModMetas) ->
    case ((Privmap =:= nil orelse Privmap =:= []) andalso
        (Aliases =:= nil orelse Aliases =:= []) andalso
        (ModMetas =:= nil orelse ModMetas =:= [])) of
        true -> nil;
        false ->
            Pm = [quote, xa_mod_priv_alist(xa_avl_keys_stk([Privmap], nil), Privmap, nil)],
            case (not (ModMetas =:= nil orelse ModMetas =:= [])) of
                true -> ['__xa_mod_priv_meta', Pm, [quote, Aliases], [quote, xa_xao_mod_metas_to_entries(ModMetas, nil)]];
                false -> case (Aliases =:= nil orelse Aliases =:= []) of
                    true -> ['__xa_mod_priv_meta', Pm];
                    false -> ['__xa_mod_priv_meta', Pm, [quote, Aliases]]
                end
            end
    end.

%% Write privacy and optional vector aliases only in the authenticated XME payload, never ordinary source text.
xa_mod_privmeta_src(Privmap, Aliases) ->
    xa_mod_privmeta_src_ex(Privmap, Aliases, nil).

%% `((name . owner) ...)` of a privacy map, in canonical key order.
xa_mod_priv_alist(Ks, Privmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_mod_priv_alist(
                al_cdr(Ks),
                Privmap,
                al_cons(al_cons(al_car(Ks), al_cdr(xa_avl_get(al_car(Ks), Privmap))), Acc)
            )
    end.

%% Whether `forms` carry a top-level privacy record.
xa_mod_has_privmeta_p(Forms) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false -> case (xa_mpm_head(al_car(Forms)) =:= "__xa_mod_priv_meta") of
            true -> true;
            false -> xa_mod_has_privmeta_p(al_cdr(Forms))
        end
    end.

%% Decode authenticated XME records into `(list forms privmap mod-metas)` with shared vector identity restored.
xa_mod_xao_xme_meta(Forms) ->
    case al_null(xa_mod_has_privmeta_p(Forms)) of
        true -> [Forms, nil, nil];
        false -> xa_mod_xao_privmeta_loop(Forms, nil, nil, nil, nil)
    end.

%% Decode the authenticated XME records, returning `(forms . privmap)` with shared vector identity restored.
xa_mod_xao_privmeta(Forms) ->
    R = xa_mod_xao_xme_meta(Forms),
    al_cons(al_nth(0, R), al_nth(1, R)).

%% Separate metadata from code before restoring aliases; ordinary compiler entry points reject the record.
xa_mod_xao_privmeta_loop(Forms, Pm, Aliases, Mods, Acc) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> [xa_xme_restore_aliases(lists:reverse(Acc), Aliases), Pm, Mods];
        false ->
            F = al_car(Forms),
            case (xa_mpm_head(F) =:= "__xa_mod_priv_meta") of
                true ->
                    A = xa_list_nth_safe(F, 2),
                    M = xa_list_nth_safe(F, 3),
                    Nmods = case ((is_list(M) andalso M =/= []) andalso (al_car(M) =:= quote)) of
                        true -> xa_append_fast(Mods, xa_xao_read_pre_mods(xa_list_nth_safe(M, 1), nil));
                        false -> Mods
                    end,
                    xa_mod_xao_privmeta_loop(
                        al_cdr(Forms),
                        xa_mod_priv_from_src(xa_list_nth_safe(F, 1), Pm),
                        case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= quote)) of
                            true -> xa_list_nth_safe(A, 1);
                            false -> Aliases
                        end,
                        Nmods,
                        Acc
                    );
                false -> xa_mod_xao_privmeta_loop(al_cdr(Forms), Pm, Aliases, Mods, al_cons(F, Acc))
            end
    end.

%% Rebuilds a privacy map from the `((name . owner) ...)` alist a printed record carries; entries of any other shape
%% are ignored, and a hand-written record can only make more names private, never fewer.
xa_mod_priv_from_src(X, Pm) ->
    xa_mod_priv_put_alist(
        case ((xa_mpm_head(X) =:= "quote") andalso al_pairp(al_cdr(X))) of
            true -> xa_list_nth_safe(X, 1);
            false -> X
        end,
        Pm
    ).

%% Accumulating half of `xa-mod-priv-from-src`.
xa_mod_priv_put_alist(Al, Pm) ->
    case al_null((is_list(Al) andalso Al =/= [])) of
        true -> Pm;
        false ->
            xa_mod_priv_put_alist(
                al_cdr(Al),
                begin
                    E = al_car(Al),
                    case ((is_list(E) andalso E =/= []) andalso is_list(al_car(E)) andalso is_list(al_cdr(E))) of
                        true -> xa_avl_put(al_car(E), al_cdr(E), Pm);
                        false -> error("Module error: malformed module privacy record")
                    end
                end
            )
    end.

%% Leading `(module ...)` forms of `forms` and the forms after them: `(mods . rest)`.
xa_mpp_split(Forms, Acc) ->
    case ((is_list(Forms) andalso Forms =/= []) andalso (xa_mpm_head(al_car(Forms)) =:= "module")) of
        true -> xa_mpp_split(al_cdr(Forms), al_cons(al_car(Forms), Acc));
        false -> al_cons(lists:reverse(Acc), Forms)
    end.

%% True when no form of `forms` is a `(module ...)` declaration.
xa_mpp_no_mods_p(Forms) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> true;
        false -> case (xa_mpm_head(al_car(Forms)) =:= "module") of
            true -> nil;
            false -> xa_mpp_no_mods_p(al_cdr(Forms))
        end
    end.

%% Body forms of module `mname` without the definitions the reference expansion pruned (`mname/name` absent from
%% `rdefs`, e.g. helpers only its macros called).
xa_mpp_keep_defs(Body, Mname, Rdefs, Acc) ->
    case al_null((is_list(Body) andalso Body =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Nm = xa_umac_any_def_name(al_car(Body)),
            xa_mpp_keep_defs(
                al_cdr(Body),
                Mname,
                Rdefs,
                case ((not (Nm =:= nil orelse Nm =:= [])) andalso al_null(xa_avl_get((Mname ++ ("/" ++ Nm)), Rdefs))) of
                    true -> Acc;
                    false -> al_cons(al_car(Body), Acc)
                end
            )
    end.

%% Header clauses with the macro names of `mset` dropped from every `(export ...)`: the expansion consumed the macros.
xa_mpp_hdrs(Hdrs, Mset, Acc) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Hdrs),
            xa_mpp_hdrs(
                al_cdr(Hdrs),
                Mset,
                al_cons(case (xa_mpm_head(F) =:= "export") of
                    true -> al_cons(al_car(F), xa_mpp_drop_syms(al_cdr(F), Mset, nil));
                    false -> F
                end, Acc)
            )
    end.

%% Elements of `syms` other than symbols naming a key of `mset`.
xa_mpp_drop_syms(Syms, Mset, Acc) ->
    case al_null((is_list(Syms) andalso Syms =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_mpp_drop_syms(
                al_cdr(Syms),
                Mset,
                case (is_atom(al_car(Syms)) andalso
                    (not al_null(al_car(Syms))) andalso
                    (not al_null(xa_avl_get(string:lowercase(al_str(al_car(Syms))), Mset)))) of
                    true -> Acc;
                    false -> al_cons(al_car(Syms), Acc)
                end
            )
    end.

%% Expands a module body's own macros in isolation, as Tier 1 does (`xa-mpm-body-prep`, the waves, `xa-mpm-body-post`),
%% returning `(t . expanded-body)`, or nil when any step rejects the body.
% !caps: (!try !jit)
xa_mpp_expand_body(Body) ->
    Pr = al_try(fun() -> xa_mpm_body_prep(Body) end),
    case (not (al_at(Pr, 0) =:= ok)) of
        true -> nil;
        false ->
            Res = xa_umac_run_pass_try_mpm(
                Body,
                al_at(Pr, 1),
                0,
                nil,
                xa_umac_total_fuel(),
                nil,
                nil,
                xa_mpm_sym_set_loop([Body], nil)
            ),
            case al_null(al_car(Res)) of
                true -> nil;
                false ->
                    Po = al_try(fun() -> xa_mpm_body_post(al_car(al_cdr(Res)), al_cdr(al_cdr(Res))) end),
                    case (al_at(Po, 0) =:= ok) of
                        true -> al_cons(true, al_at(Po, 1));
                        false -> nil
                    end
            end
    end.

%% Module form `mf` with its own macros expanded inside its body and the definitions the reference expansion pruned
%% dropped (`xa-mpp-keep-defs`), or nil when its body cannot be expanded on its own.
% !caps: (!try !jit)
xa_mpp_module(Mf, Rdefs) ->
    Sp = al_try(fun() -> xa_mpm_split_body(al_cdr(al_cdr(Mf)), nil, nil) end),
    case (not (al_at(Sp, 0) =:= ok)) of
        true -> nil;
        false ->
            Hdrs = al_car(al_at(Sp, 1)),
            Body = al_cdr(al_at(Sp, 1)),
            Mset = xa_mpm_macro_names(Body, nil),
            Eb = case (Mset =:= nil orelse Mset =:= []) of
                true -> al_cons(true, Body);
                false -> xa_mpp_expand_body(Body)
            end,
            case (Eb =:= nil orelse Eb =:= []) of
                true -> nil;
                false ->
                    [module | al_cons(al_nth(1, Mf), xa_append_fast(
    xa_mpp_hdrs(Hdrs, Mset, nil),
    xa_mpp_keep_defs(al_cdr(Eb), string:lowercase(al_str(al_nth(1, Mf))), Rdefs, nil)
))]
            end
    end.

%% `xa-mpp-module` of every leading module form, `(t . modules)`, or nil if any of them fails.
% !caps: (!try !jit)
xa_mpp_modules(Mods, Rdefs, Acc) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            M2 = xa_mpp_module(al_car(Mods), Rdefs),
            case (M2 =:= nil orelse M2 =:= []) of
                true -> nil;
                false -> xa_mpp_modules(al_cdr(Mods), Rdefs, al_cons(M2, Acc))
            end
    end.

%% `(import <mod> :only ())` for each module of `mods`: canonical qualified access with no unqualified binding.
xa_mpp_imports(Mods, Acc) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_mpp_imports(al_cdr(Mods), al_cons([import, al_nth(1, al_car(Mods)), ':only', nil], Acc))
    end.

%% `xs` without its first `n` elements.
xa_mpp_drop(Xs, N) ->
    case ((N =< 0) orelse al_null((is_list(Xs) andalso Xs =/= []))) of
        true -> Xs;
        false -> xa_mpp_drop(al_cdr(Xs), (N - 1))
    end.

%% Module-preserving source of `forms0` equal (up to gensym numbering) to its flattened reference expansion `ref`, or
%% nil: the leading modules stay `(module ...)` forms (own macros expanded inside, as in Tier 1), the rest comes from
%% `ref`. Flattened text loses the privacy only `__xa_mod_priv_meta` gives struct/data/trait helpers, so a Tier-2
%% cached build of it would export what the direct build keeps private; macro-free programs print the same way, so a
%% Tier-1 pre-expanded bundle and its uncached original give identical `--expand-macros` text.
% !caps: (!try !jit)
xa_mpp_source(Forms0, Ref) ->
    Forms = xa_norm_vec_lits(Forms0),
    Sp = xa_mpp_split(Forms, nil),
    Mods = al_car(Sp),
    Mr = case ((Mods =:= nil orelse Mods =:= []) orelse al_null(xa_mpp_no_mods_p(al_cdr(Sp)))) of
        true -> nil;
        false -> xa_mpp_modules(Mods, xa_mpm_def_names(Ref, nil), nil)
    end,
    Fr = case (Mr =:= nil orelse Mr =:= []) of
        true -> nil;
        false -> al_try(fun() -> xa_mpm_flatten(al_cdr(Mr)) end)
    end,
    case ((Fr =:= nil orelse Fr =:= []) orelse (not (al_at(Fr, 0) =:= ok))) of
        true -> nil;
        false ->
            Cand = xa_append_fast(
                al_cdr(Mr),
                xa_append_fast(xa_mpp_imports(Mods, nil), xa_mpp_drop(Ref, xa_list_len(al_at(Fr, 1))))
            ),
            Txt = xa_fmt_src_prog_loop(Cand, nil, xa_std_lparen(), xa_std_rparen()),
            Chk = al_try(fun() -> Back = xa_norm_vec_lits(xa_std_parse_lisp(Txt)),
    case al_truthy(xa_umac_has_defmacro_p(Back)) of
        true -> nil;
        false -> xa_expand_program(Back)
    end end),
            case ((al_at(Chk, 0) =:= ok) andalso
                (not al_null(al_at(Chk, 1))) andalso
                al_truthy(xa_mpm_alpha_eq(xa_norm_vec_lits(Ref), xa_norm_vec_lits(al_at(Chk, 1))))) of
                true -> Txt;
                false -> nil
            end
    end.

%% The private `(name . owning-module)` a lowercase name resolves to in `privmap`, or nil. An impl helper
%% `__xat_impl_*` is as private as the trait it implements, and a specialization or check copy
%% `<mod>/<fn>__xat_<suffix>` as its template `<mod>/<fn>`, so a macro synthesizing such a name reaches nothing
%% the module keeps private.
xa_mod_priv_hit(Low, Privmap) ->
    Hit = xa_avl_get(Low, Privmap),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Low, al_cdr(Hit));
        false ->
            Tr = xa_tr_helper_trait(Low),
            Cut = case (Tr =:= nil orelse Tr =:= []) of
                true -> xa_tr_last_xat(Low, 0, -1);
                false -> -1
            end,
            case (not (Tr =:= nil orelse Tr =:= [])) of
                true -> case (string_find(Tr, "/", 0) < 0) of
                    true -> nil;
                    false -> xa_mod_priv_hit(Tr, Privmap)
                end;
                false -> case ((Cut > 0) andalso (string_find(Low, "/", 0) >= 0)) of
                    true -> xa_mod_priv_hit(al_sub(Low, 0, Cut), Privmap);
                    false -> nil
                end
            end
    end.

%% Drops the `__xa_trait_meta` / impl records of traits a module keeps private, so a sibling unit never sees (or can
%% name) a trait its owner does not export. A private trait named in a public signature stays visible so that
%% signature keeps typechecking, matched by its full `<module>/<trait>` name: an unrelated public type of the same
%% base name must not republish it.
xa_xif_pub_trait_metas(Metas, Privmap, SigTypes, Acc) ->
    case (Privmap =:= nil orelse Privmap =:= []) of
        true -> Metas;
        false -> case al_null((is_list(Metas) andalso Metas =/= [])) of
            true -> lists:reverse(Acc);
            false -> M = al_car(Metas),
            Nm = case ((is_list(M) andalso M =/= []) andalso al_pairp(al_cdr(M)) andalso is_list(al_nth(1, M))) of
                true -> string:lowercase(al_nth(1, M));
                false -> nil
            end,
            Keep = ((Nm =:= nil orelse Nm =:= []) orelse
                al_null(xa_mod_priv_hit(Nm, Privmap)) orelse
                (not al_null(xa_sb_has_p(Nm, SigTypes)))),
            xa_xif_pub_trait_metas(
                al_cdr(Metas),
                Privmap,
                SigTypes,
                case al_truthy(Keep) of
                    true -> al_cons(M, Acc);
                    false -> Acc
                end
            )
        end
    end.

%% Print the canonical macro expansion for tooling, preserving module structure when possible.
% !caps: (!try !jit)
xa_expand_program_source(Forms0) ->
    xa_expand_program_source_mode(Forms0, nil).

%% Return only the nocache marker when the expansion cannot be safely read back for compilation.
% !caps: (!try !jit)
xa_expand_program_source_cacheable(Forms0) ->
    xa_expand_program_source_mode(Forms0, true).

%% Share the source printer, but let tooling request text even when flattening loses privacy or vector identity.
% !caps: (!try !jit)
xa_expand_program_source_mode(Forms0, Cacheable) ->
    Fp = xa_expand_program_pm(Forms0, nil),
    Forms = al_car(Fp),
    case (Forms =:= nil orelse Forms =:= []) of
        true -> "";
        false -> case (al_truthy(Cacheable) andalso al_truthy(xa_esq_loop(Forms, #{}))) of
            true -> ";; xa-nocache: shared vector literal\n";
            false -> Mp = xa_mpp_source(Forms0, Forms),
            case is_list(Mp) of
                true -> Mp;
                false ->
                    LosesP = xa_mod_flat_drops_privacy_p(Forms, al_cdr(Fp)),
                    case (al_truthy(Cacheable) andalso al_truthy(LosesP)) of
                        true -> ";; xa-nocache: flattened module privacy\n";
                        false ->
                            (case al_truthy(LosesP) of
    true -> xa_mod_nocache_marker();
    false -> ""
end ++ xa_fmt_src_prog_loop(Forms, nil, xa_std_lparen(), xa_std_rparen()))
                    end
            end
        end
    end.

%% Whether flattening `forms` loses privacy the expansion knew: a definition keeps it as `defun-local`, but a
%% `struct`, `data`, `trait` or `impl` declaration of a module with private names expands into helpers only the
%% privacy map can mark, so text carrying one is not reusable.
xa_mod_flat_drops_privacy_p(Forms, Privmap) ->
    case (Privmap =:= nil orelse Privmap =:= []) of
        true -> nil;
        false -> xa_mod_flat_decl_p(Forms, xa_mod_priv_owners(xa_avl_keys_stk([Privmap], nil), Privmap, nil))
    end.

%% The set of modules that own a private name.
xa_mod_priv_owners(Ks, Privmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xa_mod_priv_owners(
                al_cdr(Ks),
                Privmap,
                xa_avl_put(al_cdr(xa_avl_get(al_car(Ks), Privmap)), true, Acc)
            )
    end.

%% Whether any flattened declaration belongs to a module of `owners`.
xa_mod_flat_decl_p(Forms, Owners) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_mod_decl_owner_p(al_car(Forms), Owners)) of
            true -> true;
            false -> xa_mod_flat_decl_p(al_cdr(Forms), Owners)
        end
    end.

%% Whether one form declares a `struct`, `data`, `trait` or `impl` owned by a module of `owners`.
xa_mod_decl_owner_p(F, Owners) ->
    Hn = xa_mpm_head(F),
    Hdr = case al_truthy(xa_str_in(Hn, "struct", "defstruct", "data", "trait", "impl")) of
        true -> xa_list_nth_safe(F, 1);
        false -> nil
    end,
    Nm0 = case (is_list(Hdr) andalso Hdr =/= []) of
        true -> al_car(Hdr);
        false -> Hdr
    end,
    Nm = case (is_atom(Nm0) andalso (not (Nm0 =:= nil orelse Nm0 =:= []))) of
        true -> string:lowercase(al_str(Nm0));
        false -> nil
    end,
    Sl = case (Nm =:= nil orelse Nm =:= []) of
        true -> -1;
        false -> xa_mod_last_slash(Nm, 0, -1)
    end,
    ((Sl > 0) andalso (not al_null(xa_sb_has_p(al_sub(Nm, 0, Sl), Owners)))).

%% Leading comment line marking printed source whose module privacy the flattening dropped: the CLI never caches it.
xa_mod_nocache_marker() ->
    ";; xa-mod-flat: module privacy is not preserved in this flattened expansion; not cacheable\n".

%% Checks a symbol against `privmap` (through `xa-mod-priv-hit`) and raises a privacy error if referenced from
%% outside its owning module.
xa_mod_priv_fail(Low, Privmap, Ownmod) ->
    Hit = xa_mod_priv_hit(Low, Privmap),
    case ((Hit =:= nil orelse Hit =:= []) orelse
        ((not (Ownmod =:= nil orelse Ownmod =:= [])) andalso (al_cdr(Hit) =:= Ownmod))) of
        true -> true;
        false ->
            Nm = al_car(Hit),
            Sl = xa_mod_last_slash(Nm, 0, -1),
            Mem = case (Sl < 0) of
                true -> Nm;
                false -> al_sub(Nm, (Sl + 1), al_len(Nm))
            end,
            error(("Module error: symbol " ++ (Mem ++ (" is not exported by module " ++ al_cdr(Hit)))))
    end.

%% Program frontend expansion returning `(forms . privmap)`: the privacy map of this unit's `(module ...)` forms, or
%% the one a cached or cross-unit expansion carried in its `(__xa_mod_priv_meta ...)` record, so the caller can
%% localize the struct, data and trait helpers that `xa-prep-forms-opts` generates after this point.
% !caps: !jit
xa_expand_program_pm(Forms0, Ifm) ->
    case al_truthy(xa_umac_has_defmacro_p(Forms0)) of
        true -> xa_expand_user_macros_pm(Forms0, nil, Ifm);
        false ->
            Forms = xa_norm_vec_lits(Forms0),
            Spm = nil,
            _Chk = xa_check_no_internal_ops(Forms),
            _Chkx = xa_umac_chk_no_xam_defs(Forms),
            _Nchk = xa_mod_chk_nested_modimp(Forms),
            Hasm = xa_mod_has_forms_p(Forms),
            case (Hasm =:= nil orelse Hasm =:= []) of
                true -> al_cons(xa_nt_desugar_forms(Forms), Spm);
                false ->
                    Ex = xa_expand_modules_if(xa_nt_desugar_forms(Forms), Ifm),
                    Pm = al_nth(1, xa_mod_find_privmeta(Ex, nil, nil, nil, nil)),
                    al_cons(xa_mod_enforce_privs(Ex), case (Pm =:= nil orelse Pm =:= []) of
    true -> Spm;
    false -> Pm
end)
            end
    end.

%% Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
% !caps: !jit
xa_expand_program_if(Forms0, Ifm) ->
    al_car(xa_expand_program_pm(Forms0, Ifm)).

%% Rejects a top-level `(trait (Name ...) ...)` that a macro wave produced (or a module macro left in a `__xa_mod_top`
%% wrapper) whose name an unqualified top-level import binds, exactly as module flattening rejects a written one.
xa_umac_chk_trait_names(Forms, Unqual) ->
    case ((Unqual =:= nil orelse Unqual =:= []) orelse al_null((is_list(Forms) andalso Forms =/= []))) of
        true -> true;
        false ->
            F0 = al_car(Forms),
            F = case ((xa_mpm_head(F0) =:= "__xa_mod_top") andalso
                al_pairp(al_cdr(F0)) andalso
                al_pairp(al_cdr(al_cdr(F0)))) of
                true -> al_nth(2, F0);
                false -> F0
            end,
            Hdr = case ((xa_mpm_head(F) =:= "trait") andalso al_pairp(al_cdr(F))) of
                true -> al_nth(1, F);
                false -> nil
            end,
            Tn = case ((is_list(Hdr) andalso Hdr =/= []) andalso
                is_atom(al_car(Hdr)) andalso
                (not al_null(al_car(Hdr)))) of
                true -> string:lowercase(al_str(al_car(Hdr)));
                false -> nil
            end,
            Hit = case (Tn =:= nil orelse Tn =:= []) of
                true -> nil;
                false -> xa_avl_get(Tn, Unqual)
            end,
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_umac_chk_trait_names(al_cdr(Forms), Unqual);
                false -> error(("Module error: top-level definition of " ++ (Tn ++ (" conflicts with imported " ++ al_cdr(al_cdr(Hit))))))
            end
    end.

%% The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
%% here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
% !caps: (!jit !io !try)
xa_compile_xao_a64_xme(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao_a64_core_fmt(Forms, Objid, al_car(U), nil, al_cdr(U), nil, true).

%% `XAO7` sibling of `xa-compile-xao-a64-xme`.
% !caps: (!jit !io !try)
xa_compile_xao7_a64_xme(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao_a64_core_fmt(Forms, Objid, al_car(U), nil, al_cdr(U), true, true).

%% The `.xme` variant `alien-link` calls for a unit it compiles from the authenticated macro-expansion cache: only
%% here is a `(__xa_mod_priv_meta ...)` record read, carrying the privacy of the modules that expansion flattened.
% !caps: (!jit !io !try)
xa_compile_xao_air_x64_xme(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao_air_x64_core_fmt(Forms, Objid, al_car(U), nil, al_cdr(U), nil, true).

%% `XAO7` sibling of `xa-compile-xao-air-x64-xme`.
% !caps: (!jit !io !try)
xa_compile_xao7_air_x64_xme(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao_air_x64_core_fmt(Forms, Objid, al_car(U), nil, al_cdr(U), true, true).

%% The `.xme` variant of `xa-xao-iface-with`: reads the privacy record of an authenticated macro expansion.
% !caps: (!jit !try)
xa_xao_iface_with_xme(Forms0, Extforms) ->
    _Shape = case ((Extforms =:= nil orelse Extforms =:= []) orelse
        ((is_list(Extforms) andalso Extforms =/= []) andalso al_null(al_cdr(Extforms)))) of
        true -> true;
        false -> error("Malformed XAO extforms")
    end,
    Items0 = case (is_list(Extforms) andalso Extforms =/= []) of
        true -> al_car(Extforms);
        false -> nil
    end,
    _Ok = xa_xao_chk_ifitems(Items0),
    Items = xa_nte_items(Items0),
    _T18 = xa_tref_chk_items_t18(Items, nil, nil),
    Ifm = xa_xif_pick_item_metas(Items, nil),
    xa_xao_iface_core(
        Forms0,
        Ifm,
        xa_xif_pick_dbase_pins(Items, nil),
        (Ifm =:= nil orelse Ifm =:= []),
        true
    ).

%% The `.xme` variant of `xa-xao-iface`: reads the privacy record of an authenticated macro expansion.
% !caps: (!jit !try)
xa_xao_iface_xme(Forms0) ->
    xa_xao_iface_core(Forms0, nil, nil, true, true).

%% Expanded source contains every vector in print order, plus a sparse list of `(use prior)` aliases for source
%% objects seen twice. Do not intern equal contents: they only select a bounded identity-lookup bucket.
xa_xme_vec_aliases(Forms) ->
    xa_xme_alias_scan([Forms], #{}, 0, nil).

%% Match the source printer's raw and normalized vector forms, including quoted and nested data.
xa_xme_vec_p(X) ->
    case (is_tuple(X) andalso element(1, X) =:= al_vec) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_fmt_src_is_veclit_p(X)
    end.

%% Return the vector's elements in source order regardless of its representation.
xa_xme_vec_elems(X) ->
    case (is_tuple(X) andalso element(1, X) =:= al_vec) of
        true -> xa_xme_raw_elems(X, al_wrap((al_len(X) - 1)), nil);
        false -> al_cdr(X)
    end.

%% Build the sequence of children without recursion on vector depth.
xa_xme_raw_elems(X, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xa_xme_raw_elems(X, al_wrap((I - 1)), al_cons(al_at(X, I), Acc))
    end.

%% Search only as far as AIR's identity bucket window, keeping the cost bounded even for identical contents.
xa_xme_alias_find(Entries, X, Fuel) ->
    case ((Entries =:= nil orelse Entries =:= []) orelse (Fuel =:= 0)) of
        true -> nil;
        false -> case (al_car(al_car(Entries)) =:= X) of
            true -> al_cdr(al_car(Entries));
            false -> xa_xme_alias_find(al_cdr(Entries), X, al_wrap((Fuel - 1)))
        end
    end.

%% Walk the syntax in the same preorder as the source printer: vector before its children, then left to right.
xa_xme_alias_scan(Stk, Seen, I, Aliases) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(Aliases);
        false ->
            X = al_car(Stk),
            Rest = al_cdr(Stk),
            case al_truthy(xa_xme_vec_p(X)) of
                true -> Key = xa_esq_key(X),
                Ents = maps:get(Key, Seen, nil),
                Hit = xa_xme_alias_find(Ents, X, 256),
                Kids = xa_append_fast(xa_xme_vec_elems(X), Rest),
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> xa_xme_alias_scan(Kids, al_put(Seen, Key, al_cons(al_cons(X, I), Ents)), al_wrap((I + 1)), Aliases);
                    false -> xa_xme_alias_scan(Kids, Seen, al_wrap((I + 1)), al_cons([I, Hit], Aliases))
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_xme_alias_scan([al_car(X) | al_cons(al_cdr(X), Rest)], Seen, I, Aliases);
                    false -> xa_xme_alias_scan(Rest, Seen, I, Aliases)
                end
            end
    end.

%% Index the sparse alias records and mark their referenced ordinals as canonical values to retain during re-read.
xa_xme_alias_index(Aliases, Idx, Prev) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> Idx;
        false ->
            A = case (is_list(Aliases) andalso Aliases =/= []) of
                true -> al_car(Aliases);
                false -> nil
            end,
            case ((is_list(A) andalso A =/= []) andalso
                al_pairp(al_cdr(A)) andalso
                al_null(al_cdr(al_cdr(A))) andalso
                is_number(al_car(A)) andalso
                (not is_float(al_car(A))) andalso
                is_number(al_nth(1, A)) andalso
                (not is_float(al_nth(1, A))) andalso
                (al_car(A) > Prev) andalso
                (al_nth(1, A) >= 0) andalso
                (al_nth(1, A) < al_car(A))) of
                true ->
                    Prior = al_nth(1, A),
                    xa_xme_alias_index(al_cdr(Aliases), al_put(al_put(Idx, Prior, Prior), al_car(A), Prior), al_car(A));
                false -> error("Malformed XME vector identity metadata")
            end
    end.

%% Normalize first: normalizing two shared raw vectors separately would rebuild two distinct literal forms again.
xa_xme_restore_aliases(Forms, Aliases) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> Forms;
        false ->
            xa_xme_restore_loop(
                [al_cons(0, xa_norm_vec_lits(Forms))],
                nil,
                0,
                xa_xme_alias_index(Aliases, #{}, -1),
                #{}
            )
    end.

%% Schedule vector children from right to left so the explicit worklist visits them in source order.
xa_xme_restore_kids(Rev, Stk) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Stk;
        false -> xa_xme_restore_kids(al_cdr(Rev), al_cons(al_cons(0, al_car(Rev)), Stk))
    end.

%% Rebuild just the paths to aliases, retaining the first vector object for each referenced ordinal.
xa_xme_restore_loop(Stk, Vals, I, Pending, Saved) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            case (al_len(Pending) =:= 0) of
                true -> al_car(Vals);
                false -> error("Unresolved XME vector identity metadata")
            end;
        false ->
            Fr = al_car(Stk),
            Kind = al_car(Fr),
            X = al_cdr(Fr),
            Rest = al_cdr(Stk),
            case (Kind =:= 1) of
                true -> A = al_nth(1, Vals),
                D = al_car(Vals),
                xa_xme_restore_loop(
                    Rest,
                    al_cons(case ((A =:= al_car(X)) andalso (D =:= al_cdr(X))) of
                        true -> X;
                        false -> al_cons(A, D)
                    end, al_cdr(al_cdr(Vals))),
                    I,
                    Pending,
                    Saved
                );
                false -> case (Kind =:= 2) of
                    true -> Ord = al_nth(0, X),
                    Orig = al_nth(1, X),
                    Kids = al_nth(2, X),
                    P = xa_nvl_pop_n(xa_list_len(Kids), Vals, nil),
                    Elems = al_car(P),
                    Prior = maps:get(Ord, Pending, nil),
                    case ((not (Prior =:= nil orelse Prior =:= [])) andalso (not (Ord =:= Prior))) of
                        true -> V = maps:get(Prior, Saved, nil),
                        case (V =:= nil orelse V =:= []) of
                            true -> error("Missing XME vector identity target");
                            false -> xa_xme_restore_loop(Rest, al_cons(V, al_cdr(P)), I, maps:remove(Ord, Pending), Saved)
                        end;
                        false -> V_1 = case al_truthy(xa_nvl_same_p(Elems, Kids)) of
                            true -> Orig;
                            false -> case (is_tuple(Orig) andalso element(1, Orig) =:= al_vec) of
                                true -> al_apply(vec, Elems);
                                false -> al_cons('__xa_vec_lit', Elems)
                            end
                        end,
                        case (Prior =:= nil orelse Prior =:= []) of
                            true -> xa_xme_restore_loop(Rest, al_cons(V_1, al_cdr(P)), I, Pending, Saved);
                            false ->
                                xa_xme_restore_loop(
                                    Rest,
                                    al_cons(V_1, al_cdr(P)),
                                    I,
                                    maps:remove(Ord, Pending),
                                    al_put(Saved, Ord, V_1)
                                )
                        end
                    end;
                    false -> case al_truthy(xa_xme_vec_p(X)) of
                        true -> Kids_1 = xa_xme_vec_elems(X),
                        Resume = al_cons([2 | [I, X, Kids_1]], Rest),
                        xa_xme_restore_loop(
                            xa_xme_restore_kids(lists:reverse(Kids_1), Resume),
                            Vals,
                            al_wrap((I + 1)),
                            Pending,
                            Saved
                        );
                        false -> case (is_list(X) andalso X =/= []) of
                            true -> xa_xme_restore_loop(
                                [al_cons(0, al_car(X)) | [al_cons(0, al_cdr(X)) | al_cons(al_cons(1, X), Rest)]],
                                Vals,
                                I,
                                Pending,
                                Saved
                            );
                            false -> xa_xme_restore_loop(Rest, al_cons(X, Vals), I, Pending, Saved)
                        end
                    end
                end
            end
    end.

%% Expand one XAO unit. Attach literal aliases alongside privacy metadata, leaving its source readable by the linker.
% !caps: !jit
xa_xao_expand_unit_xme(UnitForms, PreludeItems, UnitIdxStr) ->
    Res = xa_xao_expand_unit_core(UnitForms, PreludeItems, UnitIdxStr),
    Forms = xa_norm_vec_lits(al_nth(0, Res)),
    Hdr = (";; xao-xme-meta: " ++ (xa_std_format_sexp([al_nth(1, Res), al_nth(2, Res)]) ++ "\n")),
    Meta = xa_mod_privmeta_src_ex(al_nth(3, Res), xa_xme_vec_aliases(Forms), al_nth(4, Res)),
    Out = case (Meta =:= nil orelse Meta =:= []) of
        true -> Forms;
        false -> xa_append_fast(Forms, [Meta])
    end,
    Body = case (Out =:= nil orelse Out =:= []) of
        true -> "";
        false -> xa_fmt_src_prog_loop(Out, nil, xa_std_lparen(), xa_std_rparen())
    end,
    (Hdr ++ Body).

%% Find identical vector datum `d` in bucket `ents`, returning `'hit`, `'miss`, or `'full` after `lim` entries.
xa_esq_find(Ents, D, Lim) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> miss;
        false -> case (Lim =< 0) of
            true -> full;
            false -> case (al_car(Ents) =:= D) of
                true -> hit;
                false -> xa_esq_find(al_cdr(Ents), D, al_wrap((Lim - 1)))
            end
        end
    end.

%% Count the pairs on `x`'s spine (improper tails allowed) for large-vector bucket keys.
xa_esq_plen(X, N) ->
    case (is_list(X) andalso X =/= []) of
        true -> xa_esq_plen(al_cdr(X), al_wrap((N + 1)));
        false -> N
    end.

%% Bucket key for a vector datum: compact printed text when <=128 nodes, else element count or spine length.
xa_esq_key(D) ->
    case al_truthy(xa_air_l_small_sexp_p(D, nil, 128)) of
        true -> ("C:" ++ xa_std_format_sexp(D));
        false -> case (is_tuple(D) andalso element(1, D) =:= al_vec) of
            true -> ("V:" ++ al_str(al_len(D)));
            false -> ("L:" ++ al_str(xa_esq_plen(D, 0)))
        end
    end.

%% Check whether `d` is a vector datum (raw vector or `(__xa_vec_lit ...)` form).
xa_esq_vec_p(D) ->
    ((is_tuple(D) andalso element(1, D) =:= al_vec) orelse
        ((is_list(D) andalso D =/= []) andalso
            is_atom(al_car(D)) andalso
            (al_str(al_car(D)) =:= "__xa_vec_lit"))).

%% Record vector datum `d` in `seen`, failing closed (nil) on a duplicate object or a >256-entry equal-content bucket.
xa_esq_note(D, Seen) ->
    K = xa_esq_key(D),
    Ents = maps:get(K, Seen, nil),
    case (xa_esq_find(Ents, D, 256) =:= miss) of
        true -> al_put(Seen, K, al_cons(D, Ents));
        false -> nil
    end.

%% Walk worklist `stk`; t when one quoted or code-position vector datum object is reached from two sites (or hits cap).
xa_esq_loop(Stk, Seen) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rest = al_cdr(Stk),
            case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                true -> S1 = xa_esq_note(X, Seen),
                case (S1 =:= nil orelse S1 =:= []) of
                    true -> true;
                    false -> xa_esq_loop(Rest, S1)
                end;
                false -> case (not (is_list(X) andalso X =/= [])) of
                    true -> xa_esq_loop(Rest, Seen);
                    false -> case (is_atom(al_car(X)) andalso (al_str(al_car(X)) =:= "quote") andalso al_pairp(al_cdr(X))) of
                        true -> D = al_car(al_cdr(X)),
                        case al_truthy(xa_esq_vec_p(D)) of
                            true ->
                                S1_1 = xa_esq_note(D, Seen),
                                case (S1_1 =:= nil orelse S1_1 =:= []) of
                                    true -> true;
                                    false -> xa_esq_loop(Rest, S1_1)
                                end;
                            false -> xa_esq_loop(Rest, Seen)
                        end;
                        false -> case al_truthy(xa_esq_vec_p(X)) of
                            true -> S1_2 = xa_esq_note(X, Seen),
                            case (S1_2 =:= nil orelse S1_2 =:= []) of
                                true -> true;
                                false -> xa_esq_loop(Rest, S1_2)
                            end;
                            false -> xa_esq_loop([al_car(X) | al_cons(al_cdr(X), Rest)], Seen)
                        end
                    end
                end
            end
    end.

%% Enforces module privacy on `(__xa_uniq kind expr (quote T))`, checking the type quote only when `chk-types-p` is set.
xa_mod_chk_priv_uniq(Args, Rem, Privmap, Ownmod, ChkTypesP) ->
    _Tok = case (al_truthy(ChkTypesP) andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_pairp(al_cdr(al_cdr(Args)))) of
        true -> xa_mod_chk_priv_quote([al_nth(2, Args)], Privmap, Ownmod);
        false -> true
    end,
    Next = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> al_cons(al_nth(1, Args), Rem);
        false -> Rem
    end,
    xa_mod_chk_priv_loop_ex(Next, Privmap, Ownmod, ChkTypesP).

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

