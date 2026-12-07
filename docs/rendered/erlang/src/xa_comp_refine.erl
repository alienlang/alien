% [Alien pure view (erlang) | 196 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_ref_low/1, xa_ref_low2/1, xa_ref_prefix_p/2, xa_ref_binder_sym_p/1, xa_ref_bind_pred/3, xa_ref_conj_list/1, xa_ref_conj/2, xa_ref_type_head_p/2, xa_ref_preds_shape_p/1, xa_ref_param_head_p/1, xa_ref_base_ok_p/2, xa_ref_base_atomic_p/2, xa_ref_spec_kind/3, xa_ref_chk_spec/3, xa_ref_collect_tnames/2, xa_ref_hdr_tpset/1, xa_ref_fv_lim/0, xa_ref_fv_binder_head_p/1, xa_ref_fv_opaque_head_p/1, xa_ref_fv_unmodelled_head_p/1, xa_ref_fv_push_case/3, xa_ref_fv_push_case_cls/3, xa_ref_fv_literal_sym_p/1, xa_ref_fv_bnd_name/1, xa_ref_fv_add_names/2, xa_ref_fv_push_inits/3, xa_ref_fv_push_inits_seq/3, xa_ref_fv_push_body/3, xa_ref_fv_lam_body/1, xa_ref_fv_scan/4, xa_ref_fv_chk_preds/3, xa_ref_collect_refs/5, xa_ref_chain_loop/5, xa_ref_resolve_one/3, xa_ref_resolve_all/4, xa_ref_level_pred/2, xa_ref_levels_pred/3, xa_ref_alias_pred/3, xa_ref_unwrap_opt/2, xa_ref_rewrap_opt/2, xa_ref_type_pred_base/6, xa_ref_type_pred/6, xa_ref_rw_binder/5, xa_ref_rw_binders/6, xa_ref_rw_ret/5, xa_ref_rw_ret_spec/5, xa_ref_rw_values_slots/8, xa_ref_values_ret_p/1, xa_ref_rw_def/3, xa_ref_rw_struct/3, xa_ref_rw_variant/5, xa_ref_rw_vars/6, xa_ref_rw_data/3, xa_ref_rw_type_form/2, xa_ref_len_idx_p/1, xa_ref_ctr_parts/2, xa_ref_talias_target_p/2, xa_ref_ctr_alias_entry/3, xa_ref_collect_ctr_aliases/3, xa_ref_ctr_acyclic_p/4, xa_ref_ctr_prune/3, xa_ref_el_var/0, xa_ref_el_lam/5, xa_ref_ctr_uniq_chk/3, xa_ref_ctr_pred/6, xa_ref_ctr_type_pred/6, xa_ref_ctr_alias_pred/6, xa_ref_ctab_final/3, xa_ref_ctr_strip/3, xa_ref_ctr_strip_items/4, xa_ref_ctr_scan_p/1, xa_ref_ctr_scan_loop/2, xa_ref_ctr_scan_rec/2, xa_ref_ctr_used/2, xa_ref_ctr_helper/1, xa_ref_defines_p/2, xa_ref_ctr_add_helpers/1, xa_ref_ctr_helpers_for/4, xa_ref_wr_var/0, xa_ref_wr_parts/3, xa_ref_wr_bnd/2, xa_ref_wr_env_add/2, xa_ref_wr_recv/1, xa_ref_wr_let_bnd/2, xa_ref_wr_env_lets/3, xa_ref_wr_env_adds/3, xa_ref_wr_env_shadow/2, xa_ref_wr_items/3, xa_ref_wr_let_items/3, xa_ref_wr_letstar_items/3, xa_ref_wr_clause_items/4, xa_ref_wr_cond_items/3, xa_ref_wr_lam_items/2, xa_ref_wr_plan_bind/3, xa_ref_wr_plan/2, xa_ref_wr_wrap/5, xa_ref_wr_fix/3, xa_ref_wr_fix_direct/3, xa_ref_wr_wrap_all/5, xa_ref_wr_eval/4, xa_ref_wr_step/2, xa_ref_wr_cont/3, xa_ref_wr_any_ctr_p/3, xa_ref_wr_binders_p/2, xa_ref_wr_body/6, xa_ref_mark_lim/0, xa_ref_mark_clean_p/2, xa_ref_mark_err/1, xa_ref_chk_level/2, xa_ref_chk_levels/2, xa_ref_chk_mark/2, xa_ref_mark_top_type_p/1, xa_ref_chk_type_mark/3, xa_ref_mark_shape_p/1, xa_ref_foreign_raw/3, xa_ref_plain_ctr_target/1, xa_ref_foreign_resolve/4, xa_ref_foreign_levels/3, xa_ref_foreign_tabs/3, xa_ref_add_foreign/3, xa_ref_foreign_ctr_aliases/2, xa_ref_foreign_rec_aliases/2, xa_ref_foreign_split/5, xa_ref_build_tabs/2, xa_ref_fv_chk_type_forms/2, xa_ref_fv_chk_type/4, xa_ref_own_mark/3, xa_ref_ctr_final_form/2, xa_ref_ctab_opt_p/3, xa_ref_export_marks/2, xa_ref_export_loop/4, xa_ref_lam_guard/2, xa_ref_lam_params/5, xa_ref_lam_plist_p/1, xa_ref_lam_form_p/1, xa_ref_lam_ret_guard/2, xa_ref_lam_ret_pred/3, xa_ref_rw_lam/3, xa_ref_mk_assert/3, xa_ref_rw_let_bnds/6, xa_ref_fold_letstar/4, xa_ref_rw_let_form/4, xa_ref_rw_bind_vars/6, xa_ref_rw_bind_form/4, xa_ref_lam_fix/3, xa_ref_lam_eval/4, xa_ref_lam_cont/4, xa_ref_rw_lams/4, xa_ref_def_head_p/1, xa_ref_spec_maybe_p/1, xa_ref_ty_refined_loop/2, xa_ref_ty_refined_p/1, xa_ref_binders_refined_p/1, xa_ref_lam_binders_need_p/1, xa_ref_lam_strip_preds/1, xa_ref_lam_strip_loop/2, xa_ref_vars_refined_p/1, xa_ref_ret_refined_p/1, xa_ref_needs_top_p/1, xa_ref_let_bnds_refined_p/1, xa_ref_has_upper_p/3, xa_ref_lam_head_kind/1, xa_ref_lam_push_spine/2, xa_ref_lam_refined_p/1, xa_ref_needs_p/1, xa_ref_rw_top/4, xa_ref_names_alias_loop/3, xa_ref_self_hit_lvs/2, xa_ref_chk_no_self/2, xa_ref_rw_member_def/3, xa_ref_rw_members/4, xa_ref_refined_names/1, xa_ref_refined_names_loop/3, xa_ref_desugar/1, xa_ref_desugar_if/2, xa_ref_field_pred/1, xa_ref_field_tail_ok_p/1, xa_ref_mk_param/1, xa_ref_acc_ret/1, xa_ref_upd_param/2, xa_ref_type_nm/1, xa_ref_vecset_seal/2, xa_ref_union_mem_nm/2, xa_ref_seal_lim/0, xa_ref_union_parts/1, xa_ref_vecset_seal_stk/4, xa_ref_vecset_or_seal/3, xa_ta_sub_eff_tok/2, xa_ta_sub_eff_list/3, xa_ta_sub_eff/2, xa_ref_has_assert_p/1, xa_ref_lower_assert_ev/3, xa_ref_lower_assert_cont/3, xa_ref_lower_check/2, xa_ref_lower_asserts/2, xa_parse_uint_str/3]).

%% Lowercased print name of a symbol, the spelling every declaration table in the compiler is keyed by.
xa_ref_low(X) ->
    string:lowercase(al_str(X)).

%% `xa-ref-low` for a candidate binder of any shape: a non-symbol can never match a declaration name.
xa_ref_low2(X) ->
    case is_atom(X) of
        true -> xa_ref_low(X);
        false -> ""
    end.

%% True when `s` starts with `pfx`, used for the generated `<struct>-with-<field>` updater exemption.
xa_ref_prefix_p(S, Pfx) ->
    case (al_len(S) >= al_len(Pfx)) of true -> string_eq_at(S, 0, Pfx); false -> nil end.

%% True when `x` can bind a refinement predicate: a plain non-reserved symbol, never a keyword, number,
%% effect token, qualified name or list.
xa_ref_binder_sym_p(X) ->
    case is_atom(X) of
        true ->
            case (not (X =:= nil orelse X =:= [])) of
                true ->
                    case (not (X =:= true)) of
                        true ->
                            begin
                                S = xa_ref_low(X),
                                ((al_len(S) > 0) andalso
                                    (not (al_at(S, 0) =:= 33)) andalso
                                    (not (S =:= "_")) andalso
                                    (not (S =:= "nil")) andalso
                                    (string_find(S, "/", 0) < 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Binds a refinement predicate's binder to the value it constrains with a `let` instead of renaming the binder
%% inside the predicate. That is capture-avoiding in both directions: a binding inside the predicate that
%% shadows the binder keeps its own meaning, and a predicate that mentions the target name reads the target it
%% always meant, so no rename can turn a predicate into a tautology.
xa_ref_bind_pred(Pred, Bsym, To) ->
    case (Pred =:= nil orelse Pred =:= []) of
        true -> nil;
        false -> ['let', [[Bsym, To]], Pred]
    end.

%% Folds a predicate list into one expression: `nil` for none, the predicate itself for one, an `and` chain
%% otherwise, so a single-predicate alias keeps the exact shape the user wrote.
xa_ref_conj_list(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Ps)) of
            true -> al_car(Ps);
            false -> al_cons('and', Ps)
        end
    end.

%% Conjoins an alias predicate with an inline one, dropping either side when it is absent.
xa_ref_conj(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> B;
        false -> case (B =:= nil orelse B =:= []) of
            true -> A;
            false -> ['and', A, B]
        end
    end.

%% True when `hd` heads a type expression rather than a predicate call, so `(map k (vec k))` is never read as a
%% refinement of `map` and `(> p 0)` always is.
xa_ref_type_head_p(Hd, Tnames) ->
    case is_atom(Hd) of
        true ->
            begin
                S = xa_ref_low(Hd),
                case xa_builtin_type_name_p(S) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case xa_numeric_type_name_p(S) of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                (not al_null(xa_sb_has_p(S, Tnames)))
                        end
                end
            end;
        false -> nil
    end.

%% True when every element of `ps` is a call-shaped predicate form, the locked refinement grammar for the
%% predicates of a refinement spec (several predicates mean their conjunction).
xa_ref_preds_shape_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Ps)) andalso
                al_truthy(xa_proper_list_p(al_car(Ps))) andalso
                is_atom(al_car(al_car(Ps)))) of
                true -> xa_ref_preds_shape_p(al_cdr(Ps));
                false -> nil
            end
        end
    end.

%% Names a type head that takes type arguments or structure, so it can never be the base of a refinement spec;
%% `(map k (vec k))` and `(fn (a) bool)` stay type applications; Wave-T18 borrow heads (`&vec`, `&strbuf` ...) too.
xa_ref_param_head_p(S) ->
    case xa_bor_head_p(S) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_str_in(
                S,
                "fn",
                "function",
                "values",
                "struct",
                "data",
                "type",
                "module",
                "import",
                "?",
                "tuple",
                "or",
                "opt",
                "map",
                "vec",
                "vector",
                "pvec",
                "list",
                "pair",
                "future",
                "pid",
                "t",
                "nil",
                "_",
                "any",
                "record",
                "!record"
            )
    end.

%% True when `hd` can be the base of a refinement spec: a symbol naming an atomic type, a 0-arity declared type
%% or another refinement alias, per the locked Wave-T12 refinement grammar (never a compound type expression).
xa_ref_base_ok_p(Hd, Tnames) ->
    case is_atom(Hd) of
        true ->
            case (not (Hd =:= nil orelse Hd =:= [])) of
                true ->
                    begin
                        S = xa_ref_low(Hd),
                        case (al_len(S) > 0) of
                            true ->
                                case (not (al_at(S, 0) =:= 33)) of
                                    true ->
                                        case al_null(xa_ref_param_head_p(S)) of
                                            true ->
                                                begin
                                                    Ar = xa_sb_get_val(S, Tnames),
                                                    ((Ar =:= nil orelse Ar =:= []) orelse (Ar =:= 0))
                                                end;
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
    end.

%% True when the base of a refinement spec provably takes no type arguments: an atomic builtin or numeric
%% type, or a type this unit declares with arity 0. Such a base can never head a type application, so a
%% binder that merely shares a declared type's name (`(type Port (i64 p ...))`, whose own folded name is the
%% binder, or a binder named after a sibling struct) is still a binder, not a type argument.
xa_ref_base_atomic_p(Hd, Tnames) ->
    case is_atom(Hd) of
        true ->
            begin
                S = xa_ref_low(Hd),
                case xa_builtin_type_name_p(S) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case xa_numeric_type_name_p(S) of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                (xa_sb_get_val(S, Tnames) =:= 0)
                        end
                end
            end;
        false -> nil
    end.

%% Classifies a type expression: 2 for a well-formed refinement spec `(Base binder pred ...)`, 1 for an attempt
%% whose binder is unusable (rejected by the caller), 0 for a plain or parameterized type.
xa_ref_spec_kind(Texpr, Tnames, Tpset) ->
    case (al_null((is_list(Texpr) andalso Texpr =/= [])) orelse
        al_null(xa_proper_list_p(Texpr)) orelse
        (xa_list_len(Texpr) < 3)) of
        true -> 0;
        false ->
            B = al_nth(1, Texpr),
            Ps = al_cdr(al_cdr(Texpr)),
            Atomic = xa_ref_base_atomic_p(al_car(Texpr), Tnames),
            case al_null(xa_ref_base_ok_p(al_car(Texpr), Tnames)) of
                true -> 0;
                false -> case al_null(xa_ref_preds_shape_p(Ps)) of
                    true -> 0;
                    false -> case (not al_null(xa_sb_has_p(xa_ref_low2(B), Tpset))) of
                        true -> 0;
                        false -> case ((Atomic =:= nil orelse Atomic =:= []) andalso
                            (not al_null(xa_sb_has_p(xa_ref_low2(B), Tnames)))) of
                            true -> 0;
                            false -> case ((Atomic =:= nil orelse Atomic =:= []) andalso
                                is_atom(B) andalso
                                al_truthy(xa_ref_type_head_p(B, Tnames))) of
                                true -> 0;
                                false -> case al_null(xa_ref_binder_sym_p(B)) of
                                    true -> 1;
                                    false -> 2
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Rejects a refinement spec whose binder is not a plain variable symbol, keeping a malformed alias or field
%% from silently compiling as an unconstrained type.
xa_ref_chk_spec(Kind, Texpr, Ctx) ->
    case (Kind =:= 1) of
        true -> error(("Type error: refinement binder must be a variable symbol in " ++ (Ctx ++ (": " ++ format_sexp(Texpr)))));
        false -> true
    end.

%% Collects every declared struct, ADT and type-alias name of the unit with its arity, the vocabulary that keeps
%% a refinement spec apart from a parameterized type application.
xa_ref_collect_tnames(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F)) andalso
                al_truthy(xa_str_in(xa_ref_low(al_car(F)), "type", "struct", "defstruct", "data"))) of
                true ->
                    H = xa_parse_type_hdr(al_nth(1, F), "Type error"),
                    xa_ref_collect_tnames(al_cdr(Forms), xa_avl_put(al_nth(0, H), al_nth(1, H), Acc));
                false -> xa_ref_collect_tnames(al_cdr(Forms), Acc)
            end
    end.

%% Type parameters of a `(type (Name a) ...)` header as a lookup set, so a generic alias body never reads its own
%% parameter as a refinement binder.
xa_ref_hdr_tpset(Hdr) ->
    xa_str_list_to_avl(al_nth(2, xa_parse_type_hdr(Hdr, "Type error")), nil).

%% Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
%% the check never turns a pathological but legal predicate into a compile error.
xa_ref_fv_lim() ->
    2048.

%% Binding special forms the free-variable scan models exactly.
xa_ref_fv_binder_head_p(S) ->
    xa_str_in(S, "let", "let*", "par-let", "lambda").

%% Heads whose sub-expression the free-variable scan skips: `quote` and `quasiquote`, whose datum is data, not
%% an expression.
xa_ref_fv_opaque_head_p(S) ->
    xa_str_in(S, "quote", "quasiquote").

%% Binding forms the free-variable scan cannot read (`bind`, `mv-let`, `match`, `recv-match`, `for`): a predicate
%% using one fails closed, since skipping it would let a free name inside capture a use-site binding.
xa_ref_fv_unmodelled_head_p(S) ->
    xa_str_in(S, "bind", "mv-let", "match", "recv-match", "for").

%% Pushes the scrutinee and every clause body of a `case` (its keys are data) onto the scan worklist.
xa_ref_fv_push_case(E, Sc, Stk) ->
    xa_ref_fv_push_case_cls(
        al_cdr(al_cdr(E)),
        Sc,
        case al_pairp(al_cdr(E)) of
            true -> al_cons(al_cons(al_nth(1, E), Sc), Stk);
            false -> Stk
        end
    ).

%% Clause-body worker of `xa-ref-fv-push-case`.
xa_ref_fv_push_case_cls(Cls, Sc, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            xa_ref_fv_push_case_cls(
                al_cdr(Cls),
                Sc,
                case al_pairp(al_car(Cls)) of
                    true -> xa_ref_fv_push_body(al_cdr(al_car(Cls)), Sc, Stk);
                    false -> Stk
                end
            )
    end.

%% Names that are values in their own right rather than references: `t`, `nil`, a keyword, an effect token.
xa_ref_fv_literal_sym_p(X) ->
    case (X =:= nil orelse X =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (X =:= true) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    begin
                        S = xa_ref_low(X),
                        ((S =:= "t") orelse
                            (S =:= "nil") orelse
                            (S =:= "_") orelse
                            ((al_len(S) > 0) andalso ((al_at(S, 0) =:= 58) orelse (al_at(S, 0) =:= 33))))
                    end
            end
    end.

%% Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
xa_ref_fv_bnd_name(B) ->
    case is_atom(B) of
        true -> B;
        false -> case al_null((is_list(B) andalso B =/= [])) of
            true -> nil;
            false -> case is_atom(al_car(B)) of
                true -> al_car(B);
                false -> case (al_pairp(al_car(B)) andalso is_atom(al_car(al_car(B)))) of
                    true -> al_car(al_car(B));
                    false -> nil
                end
            end
        end
    end.

%% Adds every name a binding or parameter list introduces to the scope set.
xa_ref_fv_add_names(Bs, Sc) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Sc;
        false ->
            Nm = xa_ref_fv_bnd_name(al_car(Bs)),
            xa_ref_fv_add_names(
                al_cdr(Bs),
                case is_atom(Nm) of
                    true -> xa_avl_put(xa_ref_low(Nm), true, Sc);
                    false -> Sc
                end
            )
    end.

%% Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
xa_ref_fv_push_inits(Bs, Sc, Stk) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Stk;
        false ->
            B = al_car(Bs),
            xa_ref_fv_push_inits(
                al_cdr(Bs),
                Sc,
                case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                    true -> al_cons(al_cons(al_nth(1, B), Sc), Stk);
                    false -> Stk
                end
            )
    end.

%% Pushes every initializer of a `let*` binding list under the scope in effect AT that binding: the names
%% earlier bindings introduce and no later one. Extending the scope with all of them upfront would let a
%% later binding back-shadow a free name in an earlier initializer, so `(let* ((a y) (y 1)) (= p a))` read
%% the use site's `y` while the scan called it bound.
xa_ref_fv_push_inits_seq(Bs, Sc, Stk) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Stk;
        false ->
            B = al_car(Bs),
            Nm = xa_ref_fv_bnd_name(B),
            Nstk = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_cons(al_cons(al_nth(1, B), Sc), Stk);
                false -> Stk
            end,
            xa_ref_fv_push_inits_seq(
                al_cdr(Bs),
                case is_atom(Nm) of
                    true -> xa_avl_put(xa_ref_low(Nm), true, Sc);
                    false -> Sc
                end,
                Nstk
            )
    end.

%% Pushes every form of a body list onto the scan worklist under scope `sc`.
xa_ref_fv_push_body(Es, Sc, Stk) ->
    case al_null((is_list(Es) andalso Es =/= [])) of
        true -> Stk;
        false -> xa_ref_fv_push_body(al_cdr(Es), Sc, al_cons(al_cons(al_car(Es), Sc), Stk))
    end.

%% Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
%% tokens are types rather than expressions.
xa_ref_fv_lam_body(E) ->
    Rest = al_cdr(al_cdr(E)),
    case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (xa_ref_low(al_car(Rest)) =:= "->")) of
        true -> al_cdr(al_cdr(Rest));
        false -> Rest
    end.

%% Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
%% inside the predicate and a call head (a function name) may appear. A refined alias is expanded at every
%% use site, so a free name would silently capture whatever the use site happens to bind under that name
%% (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
xa_ref_fv_scan(Stk, Bsym, Ctx, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > xa_ref_fv_lim()) of
            true -> true;
            false -> It = al_car(Stk),
            E = al_car(It),
            Sc = al_cdr(It),
            Rem = al_cdr(Stk),
            case al_truthy(xa_ref_fv_literal_sym_p(E)) of
                true -> xa_ref_fv_scan(Rem, Bsym, Ctx, (N + 1));
                false -> case is_atom(E) of
                    true -> case ((xa_ref_low(E) =:= xa_ref_low(Bsym)) orelse (not al_null(xa_sb_has_p(xa_ref_low(E), Sc)))) of
                        true -> xa_ref_fv_scan(Rem, Bsym, Ctx, (N + 1));
                        false -> error(("Type error: refinement predicate in " ++ (Ctx ++ (" references free variable " ++ (al_str(E) ++ ("; only the binder " ++ (al_str(Bsym) ++ " and function names may appear")))))))
                    end;
                    false -> case al_null((is_list(E) andalso E =/= [])) of
                        true -> xa_ref_fv_scan(Rem, Bsym, Ctx, (N + 1));
                        false -> case al_null(xa_proper_list_p(E)) of
                            true -> xa_ref_fv_scan(Rem, Bsym, Ctx, (N + 1));
                            false -> case al_null(is_atom(al_car(E))) of
                                true -> xa_ref_fv_scan(xa_ref_fv_push_body(E, Sc, Rem), Bsym, Ctx, (N + 1));
                                false -> case al_truthy(xa_ref_fv_opaque_head_p(xa_ref_low(al_car(E)))) of
                                    true -> xa_ref_fv_scan(Rem, Bsym, Ctx, (N + 1));
                                    false -> case al_truthy(xa_ref_fv_unmodelled_head_p(xa_ref_low(al_car(E)))) of
                                        true -> error(("Type error: refinement predicate in " ++ (Ctx ++ (" uses " ++ (xa_ref_low(al_car(E)) ++ ", whose binders the capture check does not model")))));
                                        false -> case (xa_ref_low(al_car(E)) =:= "case") of
                                            true -> xa_ref_fv_scan(xa_ref_fv_push_case(E, Sc, Rem), Bsym, Ctx, (N + 1));
                                            false -> case al_truthy(xa_ref_fv_binder_head_p(xa_ref_low(al_car(E)))) of
                                                true -> Hs = xa_ref_low(al_car(E)),
                                                Bs = al_nth(1, E),
                                                Nsc = xa_ref_fv_add_names(Bs, Sc),
                                                case (Hs =:= "lambda") of
                                                    true -> xa_ref_fv_scan(xa_ref_fv_push_body(xa_ref_fv_lam_body(E), Nsc, Rem), Bsym, Ctx, (N + 1));
                                                    false -> case al_truthy(xa_str_in(Hs, "let", "par-let")) of
                                                        true -> xa_ref_fv_scan(
                                                            xa_ref_fv_push_inits(Bs, Sc, xa_ref_fv_push_body(al_cdr(al_cdr(E)), Nsc, Rem)),
                                                            Bsym,
                                                            Ctx,
                                                            (N + 1)
                                                        );
                                                        false -> xa_ref_fv_scan(
                                                            xa_ref_fv_push_inits_seq(Bs, Sc, xa_ref_fv_push_body(al_cdr(al_cdr(E)), Nsc, Rem)),
                                                            Bsym,
                                                            Ctx,
                                                            (N + 1)
                                                        )
                                                    end
                                                end;
                                                false -> xa_ref_fv_scan(xa_ref_fv_push_body(al_cdr(E), Sc, Rem), Bsym, Ctx, (N + 1))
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

%% Runs the free-variable check over every predicate of one refined alias.
xa_ref_fv_chk_preds(Ps, Bsym, Ctx) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> true;
        false ->
            _R = xa_ref_fv_scan([[al_car(Ps)]], Bsym, Ctx, 0),
            xa_ref_fv_chk_preds(al_cdr(Ps), Bsym, Ctx)
    end.

%% Collects the unit's refined `(type Name (Base b pred ...))` aliases into `(table plain-table order)`:
%% each refined alias records `(binder preds base)` and each plain `(type A B)` records its target, so a plain
%% alias of a refined one inherits the refinement.
xa_ref_collect_refs(Forms, Tnames, Tab, Plains, Order) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Tab, Plains, lists:reverse(Order)];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (xa_ref_low(al_car(F)) =:= "type") andalso
                al_truthy(xa_proper_list_p(F)) andalso
                (xa_list_len(F) =:= 3)) of
                true ->
                    Hdr = al_nth(1, F),
                    Nm = al_nth(0, xa_parse_type_hdr(Hdr, "Type error")),
                    Tgt = al_nth(2, F),
                    Kind = xa_ref_spec_kind(Tgt, Tnames, xa_ref_hdr_tpset(Hdr)),
                    _Chk = xa_ref_chk_spec(Kind, Tgt, ("type " ++ Nm)),
                    case (Kind =:= 2) of
                        true -> case (not al_null(xa_sb_has_p(Nm, Tab))) of
                            true -> error(("Type error: duplicate type alias " ++ Nm));
                            false ->
                                _Fv = xa_ref_fv_chk_preds(al_cdr(al_cdr(Tgt)), al_nth(1, Tgt), ("type " ++ Nm)),
                                xa_ref_collect_refs(
                                    al_cdr(Forms),
                                    Tnames,
                                    xa_avl_put(Nm, [al_nth(1, Tgt), al_cdr(al_cdr(Tgt)), al_car(Tgt)], Tab),
                                    Plains,
                                    al_cons(Nm, Order)
                                )
                        end;
                        false -> case (is_atom(Tgt) andalso (not (Tgt =:= nil orelse Tgt =:= []))) of
                            true -> xa_ref_collect_refs(al_cdr(Forms), Tnames, Tab, xa_avl_put(Nm, Tgt, Plains), al_cons(Nm, Order));
                            false -> xa_ref_collect_refs(al_cdr(Forms), Tnames, Tab, Plains, Order)
                        end
                    end;
                false -> xa_ref_collect_refs(al_cdr(Forms), Tnames, Tab, Plains, Order)
            end
    end.

%% Walks an alias chain from `nm`, collecting each level as `(binder . predicates)` from the innermost base
%% outward; a plain alias is followed through, a chain ending at a foreign refined alias (the `" ?foreign"` table of
%% `tab`) takes its serialized levels first, and a repeated name is a cycle and fails closed.
xa_ref_chain_loop(Nm, Tab, Plains, Seen, Acc) ->
    case (not al_null(xa_sb_has_p(Nm, Seen))) of
        true -> error(("Type error: cyclic refined type alias " ++ Nm));
        false -> Ent = xa_sb_get_val(Nm, Tab),
        Pl = xa_sb_get_val(Nm, Plains),
        case (not (Ent =:= nil orelse Ent =:= [])) of
            true -> xa_ref_chain_loop(
                xa_ref_low(al_nth(2, Ent)),
                Tab,
                Plains,
                xa_avl_put(Nm, true, Seen),
                al_cons(al_cons(al_nth(0, Ent), al_nth(1, Ent)), Acc)
            );
            false -> case (not (Pl =:= nil orelse Pl =:= [])) of
                true -> xa_ref_chain_loop(xa_ref_low(Pl), Tab, Plains, xa_avl_put(Nm, true, Seen), Acc);
                false -> xa_append_fast(xa_sb_get_val(Nm, xa_sb_get_val(" ?foreign", Tab)), Acc)
            end
        end
    end.

%% Resolves one alias to its base-first list of `(binder . predicates)` levels, so a chained alias such as
%% `(type PrivPort (Port p (<= p 1023)))` carries `Port`'s range ahead of its own bound.
xa_ref_resolve_one(Nm, Tab, Plains) ->
    xa_ref_chain_loop(Nm, Tab, Plains, nil, nil).

%% Builds the resolved refinement table keyed by alias name; a plain alias of a refined one resolves to the
%% same levels, so `(type MyPort Port)` keeps `Port`'s predicate.
xa_ref_resolve_all(Names, Tab, Plains, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            xa_ref_resolve_all(
                al_cdr(Names),
                Tab,
                Plains,
                xa_avl_put(al_car(Names), xa_ref_resolve_one(al_car(Names), Tab, Plains), Acc)
            )
    end.

%% Conjoins the predicates of one chain level under a `let` binding its own binder to `to`.
xa_ref_level_pred(Lv, To) ->
    xa_ref_bind_pred(xa_ref_conj_list(al_cdr(Lv)), al_car(Lv), To).

%% Folds every chain level of a resolved alias into one predicate over `to`.
xa_ref_levels_pred(Lvs, To, Acc) ->
    case (Lvs =:= nil orelse Lvs =:= []) of
        true -> Acc;
        false -> xa_ref_levels_pred(al_cdr(Lvs), To, xa_ref_conj(Acc, xa_ref_level_pred(al_car(Lvs), To)))
    end.

%% Predicate of refined alias `nm` over the value `to`, or nil when `nm` carries no refinement.
xa_ref_alias_pred(Nm, To, Rtab) ->
    Lvs = xa_sb_get_val(Nm, Rtab),
    case (Lvs =:= nil orelse Lvs =:= []) of
        true -> nil;
        false -> xa_ref_levels_pred(Lvs, To, nil)
    end.

%% Peels outer nullable `(? ...)` wrappers off `rawt`, returning `(inner . depth)` tail-recursively.
xa_ref_unwrap_opt(Rawt, Depth) ->
    case ((is_list(Rawt) andalso Rawt =/= []) andalso
        al_truthy(xa_proper_list_p(Rawt)) andalso
        (xa_list_len(Rawt) =:= 2) andalso
        is_atom(al_car(Rawt)) andalso
        (xa_ref_low(al_car(Rawt)) =:= "?")) of
        true -> xa_ref_unwrap_opt(al_nth(1, Rawt), (Depth + 1));
        false -> al_cons(Rawt, Depth)
    end.

%% Re-applies `depth` nullable `(? ...)` type wrappers around `base` tail-recursively.
xa_ref_rewrap_opt(Base, Depth) ->
    case (Depth =< 0) of
        true -> Base;
        false -> xa_ref_rewrap_opt(['?', Base], (Depth - 1))
    end.

%% Splits a non-nullable type annotation into `(base-type . predicate-for-target)`, handling a refined alias
%% name, an inline refinement spec, and an inline spec stacked on a refined alias; nil when unrefined.
xa_ref_type_pred_base(Rawt, To, Rtab, Tnames, Tpset, Ctx) ->
    case (not al_null(xa_rec_refine_target(Rawt, xa_sb_get_val(" ?recalias", Rtab)))) of
        true -> xa_rec_refine_pred(Rawt, To, Rtab, Tnames, Tpset, Ctx, xa_sb_get_val(" ?recalias", Rtab));
        false -> case (is_atom(Rawt) andalso (not (Rawt =:= nil orelse Rawt =:= []))) of
            true -> P = xa_ref_alias_pred(xa_ref_low(Rawt), To, Rtab),
            case (P =:= nil orelse P =:= []) of
                true -> xa_ref_ctr_alias_pred(Rawt, To, Rtab, Tnames, Tpset, Ctx);
                false -> al_cons(Rawt, P)
            end;
            false -> case (not al_null(xa_ref_ctr_parts(Rawt, Tnames))) of
                true -> xa_ref_ctr_type_pred(Rawt, To, Rtab, Tnames, Tpset, Ctx);
                false -> Kind = xa_ref_spec_kind(Rawt, Tnames, Tpset),
                _Chk = xa_ref_chk_spec(Kind, Rawt, Ctx),
                case (not (Kind =:= 2)) of
                    true -> nil;
                    false ->
                        Base = al_car(Rawt),
                        Inner = xa_ref_bind_pred(xa_ref_conj_list(al_cdr(al_cdr(Rawt))), al_nth(1, Rawt), To),
                        Outer = case is_atom(Base) of
                            true -> xa_ref_alias_pred(xa_ref_low(Base), To, Rtab);
                            false -> nil
                        end,
                        al_cons(Base, xa_ref_conj(Outer, Inner))
                end
            end
        end
    end.

%% Splits a type annotation into `(base-type . predicate-for-target)`, including nullable `(? T)` wrappers
%% whose predicate is guarded by `(if (null to) t <pred>)`; nil when unrefined.
xa_ref_type_pred(Rawt, To, Rtab, Tnames, Tpset, Ctx) ->
    Uw = xa_ref_unwrap_opt(Rawt, 0),
    R = xa_ref_type_pred_base(al_car(Uw), To, Rtab, Tnames, Tpset, Ctx),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> case (al_cdr(Uw) > 0) of
            true -> [xa_ref_rewrap_opt(al_car(R), al_cdr(Uw)) | ['if', [null, To], true, al_cdr(R)]];
            false -> R
        end
    end.

%% Rewrites one `(x T)` / `(x T pred)` binder spec so a refined type contributes its predicate to the inline
%% refinement slot; every other shape is kept verbatim for the existing parameter validation.
xa_ref_rw_binder(P, Rtab, Tnames, Tpset, Ctx) ->
    case (al_null((is_list(P) andalso P =/= [])) orelse
        al_null(xa_proper_list_p(P)) orelse
        al_null(is_atom(al_car(P))) orelse
        al_null(al_pairp(al_cdr(P))) orelse
        (xa_list_len(P) > 3)) of
        true -> P;
        false ->
            Nm = al_car(P),
            Old = case al_pairp(al_cdr(al_cdr(P))) of
                true -> al_nth(2, P);
                false -> nil
            end,
            R = xa_ref_type_pred(al_nth(1, P), Nm, Rtab, Tnames, Tpset, Ctx),
            case (R =:= nil orelse R =:= []) of
                true -> P;
                false -> [Nm, al_car(R), xa_ref_conj(al_cdr(R), Old)]
            end
    end.

%% Rewrites every parameter or field spec of a list, keeping an improper tail or `&rest` marker verbatim.
xa_ref_rw_binders(Ps, Rtab, Tnames, Tpset, Ctx, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> xa_rev_prepend(Acc, Ps);
            false -> xa_ref_rw_binders(
                al_cdr(Ps),
                Rtab,
                Tnames,
                Tpset,
                Ctx,
                al_cons(xa_ref_rw_binder(al_car(Ps), Rtab, Tnames, Tpset, Ctx), Acc)
            )
        end
    end.

%% Rewrites a `->` return annotation so a refined return type (including nullable `(? Port)`) becomes the
%% `(T pred)` refinement the contract lowering already turns into an `ensures` over `result`.
xa_ref_rw_ret(Rawret, Rtab, Tnames, Tpset, Ctx) ->
    case (is_atom(Rawret) andalso (not (Rawret =:= nil orelse Rawret =:= []))) of
        true -> P = case xa_ref_alias_pred(xa_ref_low(Rawret), result, Rtab) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case al_cdr(xa_rec_refine_pred(Rawret, result, Rtab, Tnames, Tpset, Ctx, xa_sb_get_val(" ?recalias", Rtab))) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        al_cdr(xa_ref_ctr_alias_pred(Rawret, result, Rtab, Tnames, Tpset, Ctx))
                end
        end,
        case (P =:= nil orelse P =:= []) of
            true -> Rawret;
            false -> [Rawret, P]
        end;
        false -> case ((is_list(Rawret) andalso Rawret =/= []) andalso
            al_truthy(xa_proper_list_p(Rawret)) andalso
            (xa_list_len(Rawret) =:= 2)) of
            true -> R = xa_ref_type_pred(al_car(Rawret), result, Rtab, Tnames, Tpset, Ctx),
            case (R =:= nil orelse R =:= []) of
                true -> xa_ref_rw_ret_spec(Rawret, Rtab, Tnames, Tpset, Ctx);
                false -> [al_car(R), xa_ref_conj(al_cdr(R), al_nth(1, Rawret))]
            end;
            false -> xa_ref_rw_ret_spec(Rawret, Rtab, Tnames, Tpset, Ctx)
        end
    end.

%% Return-position half of `xa-ref-type-pred`: rewrites an inline refinement spec in a `->` annotation.
xa_ref_rw_ret_spec(Rawret, Rtab, Tnames, Tpset, Ctx) ->
    R = xa_ref_type_pred(Rawret, result, Rtab, Tnames, Tpset, Ctx),
    case (R =:= nil orelse R =:= []) of
        true -> Rawret;
        false -> [al_car(R), al_cdr(R)]
    end.

%% Rewrites each slot of a `-> (values T0 T1 ...)` return type into `(base-values . ensures-forms)`, binding
%% slot `idx` to `result` / `__xa_cr<idx>` to match `xa-contract-result-names`.
xa_ref_rw_values_slots(Slots, Idx, Rtab, Tnames, Tpset, Ctx, Bacc, Eacc) ->
    case al_null((is_list(Slots) andalso Slots =/= [])) of
        true -> al_cons(al_cons(values, lists:reverse(Bacc)), lists:reverse(Eacc));
        false ->
            Rsym = case (Idx =:= 0) of
                true -> result;
                false -> al_sym(("__xa_cr" ++ al_str(Idx)))
            end,
            R = xa_ref_type_pred(al_car(Slots), Rsym, Rtab, Tnames, Tpset, Ctx),
            case (R =:= nil orelse R =:= []) of
                true ->
                    xa_ref_rw_values_slots(
                        al_cdr(Slots),
                        (Idx + 1),
                        Rtab,
                        Tnames,
                        Tpset,
                        Ctx,
                        al_cons(al_car(Slots), Bacc),
                        Eacc
                    );
                false ->
                    xa_ref_rw_values_slots(
                        al_cdr(Slots),
                        (Idx + 1),
                        Rtab,
                        Tnames,
                        Tpset,
                        Ctx,
                        al_cons(al_car(R), Bacc),
                        al_cons([ensures, al_cdr(R)], Eacc)
                    )
            end
    end.

%% True when `rawret` is a multi-value `(values T0 ...)` return annotation.
xa_ref_values_ret_p(Rawret) ->
    case (is_list(Rawret) andalso Rawret =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(Rawret)) of
                true ->
                    ((xa_list_len(Rawret) >= 2) andalso
                        is_atom(al_car(Rawret)) andalso
                        (xa_ref_low(al_car(Rawret)) =:= "values"));
                false -> nil
            end;
        false -> nil
    end.

%% Rewrites one `def` / `def-` / `defun` / `defun-local`: parameter refinements and the return refinement
%% (including `(? Port)` and multi-value `(values Port ...)` slots), leaving capabilities and body intact.
xa_ref_rw_def(F, Rtab, Tnames) ->
    Hdr = al_nth(1, F),
    Tps = case (is_list(Hdr) andalso Hdr =/= []) of
        true -> al_nth(2, xa_parse_fn_hdr(Hdr, "Function error"));
        false -> nil
    end,
    Tpset = xa_str_list_to_avl(Tps, nil),
    Ctx = (xa_ref_low(al_car(F)) ++ (" " ++ al_str(xa_def_hdr_name(Hdr)))),
    Nps = xa_ref_rw_binders(al_nth(2, F), Rtab, Tnames, Tpset, Ctx, nil),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
    Hasret = al_nth(0, Sig),
    Rawret = case al_truthy(Hasret) of
        true -> al_nth(1, Sig);
        false -> nil
    end,
    Isvals = case al_truthy(Hasret) of true -> xa_ref_values_ret_p(Rawret); false -> nil end,
    Vr = case al_truthy(Isvals) of
        true -> xa_ref_rw_values_slots(al_cdr(Rawret), 0, Rtab, Tnames, Tpset, Ctx, nil, nil);
        false -> nil
    end,
    Nret = case al_truthy(Isvals) of
        true -> al_car(Vr);
        false -> case al_truthy(Hasret) of
            true -> xa_ref_rw_ret(Rawret, Rtab, Tnames, Tpset, Ctx);
            false -> nil
        end
    end,
    Wbody = xa_ref_wr_body(al_nth(4, Sig), al_nth(2, F), Rtab, Tnames, Tpset, Ctx),
    Body = case (al_truthy(Isvals) andalso (not al_null(al_cdr(Vr)))) of
        true -> xa_append_fast(al_cdr(Vr), Wbody);
        false -> Wbody
    end,
    Withcap = case al_truthy(al_nth(2, Sig)) of
        true -> al_cons(al_nth(3, Sig), Body);
        false -> Body
    end,
    Nrest = case al_truthy(Hasret) of
        true -> ['->' | al_cons(Nret, Withcap)];
        false -> Withcap
    end,
    [al_car(F) | [Hdr | al_cons(Nps, Nrest)]].

%% Rewrites a `struct` / `defstruct` declaration's field specs, giving every refined field the third-element
%% predicate the generated constructor, updater and accessor read.
xa_ref_rw_struct(F, Rtab, Tnames) ->
    Hdr = al_nth(1, F),
    Tpset = xa_ref_hdr_tpset(Hdr),
    Ctx = ("struct " ++ al_nth(0, xa_parse_type_hdr(Hdr, "Struct error"))),
    [al_car(F) | al_cons(Hdr, xa_ref_rw_binders(al_cdr(al_cdr(F)), Rtab, Tnames, Tpset, Ctx, nil))].

%% Rewrites one ADT variant's field specs; a bare variant symbol and an improper variant tail pass through.
xa_ref_rw_variant(V, Rtab, Tnames, Tpset, Ctx) ->
    case al_null((is_list(V) andalso V =/= [])) of
        true -> V;
        false -> al_cons(al_car(V), xa_ref_rw_binders(al_cdr(V), Rtab, Tnames, Tpset, Ctx, nil))
    end.

%% Rewrites every variant of a `data` declaration.
xa_ref_rw_vars(Vs, Rtab, Tnames, Tpset, Ctx, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Vs) andalso Vs =/= [])) of
            true -> xa_rev_prepend(Acc, Vs);
            false -> xa_ref_rw_vars(
                al_cdr(Vs),
                Rtab,
                Tnames,
                Tpset,
                Ctx,
                al_cons(xa_ref_rw_variant(al_car(Vs), Rtab, Tnames, Tpset, Ctx), Acc)
            )
        end
    end.

%% Rewrites a `data` declaration's variant field specs so ADT constructors inherit their field invariants.
xa_ref_rw_data(F, Rtab, Tnames) ->
    Hdr = al_nth(1, F),
    Tpset = xa_ref_hdr_tpset(Hdr),
    Ctx = ("data " ++ al_nth(0, xa_parse_type_hdr(Hdr, "Data error"))),
    [al_car(F) | al_cons(Hdr, xa_ref_rw_vars(al_cdr(al_cdr(F)), Rtab, Tnames, Tpset, Ctx, nil))].

%% Replaces a refined `(type Name (Base b pred ...))` declaration with the plain `(type Name Base)` alias the
%% existing expander validates and expands; the predicate lives on in the refinement table. A record-valued alias
%% keeps its record with inline field refinements stripped (`xa-rec-strip-ref`); the record alias table holds them.
xa_ref_rw_type_form(F, Tnames) ->
    case (al_null(xa_proper_list_p(F)) orelse (not (xa_list_len(F) =:= 3))) of
        true -> F;
        false ->
            Hdr = al_nth(1, F),
            Tgt = al_nth(2, F),
            Tpset = xa_ref_hdr_tpset(Hdr),
            Kind = xa_ref_spec_kind(Tgt, Tnames, Tpset),
            case (Kind =:= 2) of
                true -> [al_car(F), Hdr, al_car(Tgt)];
                false -> case (al_truthy(xa_rec_type_p(Tgt)) orelse (not al_null(xa_ref_ctr_parts(Tgt, Tnames)))) of
                    true -> [al_car(F), Hdr, xa_rec_strip_ref(Tgt, Tnames, Tpset)];
                    false -> F
                end
            end
    end.

%% True for the length index of a length-indexed `(vec E N)`: an integer literal or a length variable symbol.
xa_ref_len_idx_p(X) ->
    ((is_number(X) andalso (not is_float(X))) orelse
        (is_atom(X) andalso (not (X =:= nil orelse X =:= [])))).

%% Splits a container annotation whose element types may carry refinements into `(kind key-type elem-type)`:
%% `(list E)`, `(vec E)`, a length-indexed `(vec E N)` and `(pvec E)` give a nil key type and `(map K V)` gives
%% both; a unique `(!vec E)` / `(!vec E N)` / `(!map K V)` reports kind `"uniq"`. Nil for every other type,
%% including a head the unit declares itself.
xa_ref_ctr_parts(Rawt, Tnames) ->
    case ((is_list(Rawt) andalso Rawt =/= []) andalso
        al_truthy(xa_proper_list_p(Rawt)) andalso
        is_atom(al_car(Rawt)) andalso
        (not al_null(al_car(Rawt)))) of
        true ->
            H = xa_ref_low(al_car(Rawt)),
            N = xa_list_len(Rawt),
            case (not al_null(xa_sb_has_p(H, Tnames))) of
                true -> nil;
                false -> case ((N =:= 2) andalso al_truthy(xa_str_in(H, "list", "vec", "pvec"))) of
                    true -> [H, nil, al_nth(1, Rawt)];
                    false -> case ((N =:= 2) andalso (H =:= "vector")) of
                        true -> ["vec", nil, al_nth(1, Rawt)];
                        false -> case ((N =:= 3) andalso
                            al_truthy(xa_str_in(H, "vec", "vector")) andalso
                            al_truthy(xa_ref_len_idx_p(al_nth(2, Rawt)))) of
                            true -> ["vec", nil, al_nth(1, Rawt)];
                            false -> case ((N =:= 3) andalso (H =:= "map")) of
                                true -> ["map", al_nth(1, Rawt), al_nth(2, Rawt)];
                                false -> case ((N =:= 2) andalso (H =:= "!vec")) of
                                    true -> ["uniq", nil, al_nth(1, Rawt)];
                                    false -> case ((N =:= 3) andalso (H =:= "!vec") andalso al_truthy(xa_ref_len_idx_p(al_nth(2, Rawt)))) of
                                        true -> ["uniq", nil, al_nth(1, Rawt)];
                                        false -> case ((N =:= 3) andalso (H =:= "!map")) of
                                            true -> ["uniq", al_nth(1, Rawt), al_nth(2, Rawt)];
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end;
        false -> nil
    end.

%% True for an alias target the container-alias table follows: a container form (whose head the unit does not
%% redeclare), a nullable `(? T)`, or another alias name (`(type MorePorts Ports)`).
xa_ref_talias_target_p(Tgt, Tnames) ->
    case (not al_null(xa_ref_ctr_parts(Tgt, Tnames))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_atom(Tgt) andalso (not (Tgt =:= nil orelse Tgt =:= [])) andalso (not (Tgt =:= true))) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (is_list(Tgt) andalso Tgt =/= []) of
                        true ->
                            case al_truthy(xa_proper_list_p(Tgt)) of
                                true ->
                                    case (xa_list_len(Tgt) =:= 2) of true -> xa_rec_sym_is_p(al_car(Tgt), "?"); false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Container-alias table entry of a 0-arity `(type Name T)` whose target `xa-ref-talias-target-p` accepts.
xa_ref_ctr_alias_entry(F, Tnames, Acc) ->
    case ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        (xa_ref_low(al_car(F)) =:= "type") andalso
        al_truthy(xa_proper_list_p(F)) andalso
        (xa_list_len(F) =:= 3) andalso
        is_atom(al_nth(1, F)) andalso
        (not al_null(al_nth(1, F))) andalso
        al_truthy(xa_ref_talias_target_p(al_nth(2, F), Tnames))) of
        true -> xa_avl_put(xa_ref_low(al_nth(1, F)), al_nth(2, F), Acc);
        false -> Acc
    end.

%% Collects the unit's container-valued aliases (`(type Ports (vec Port))`) so a parameter typed by the alias
%% name carries the element refinement of its target.
xa_ref_collect_ctr_aliases(Forms, Tnames, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            xa_ref_collect_ctr_aliases(
                al_cdr(Forms),
                Tnames,
                xa_ref_ctr_alias_entry(al_car(Forms), Tnames, Acc)
            )
    end.

%% True when following container alias names from `stk` (a worklist of raw types) never revisits `seen`
%% aliases, so the element-predicate recursion over container aliases is finite. Bounded by a node budget.
xa_ref_ctr_acyclic_p(Stk, Ctab, Seen, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > 4096) of
            true -> nil;
            false -> case (is_atom(al_car(Stk)) andalso (not al_null(al_car(Stk)))) of
                true -> Nm = xa_ref_low(al_car(Stk)),
                Tgt = xa_sb_get_val(Nm, Ctab),
                case (Tgt =:= nil orelse Tgt =:= []) of
                    true -> xa_ref_ctr_acyclic_p(al_cdr(Stk), Ctab, Seen, (N + 1));
                    false -> case (not al_null(xa_sb_has_p(Nm, Seen))) of
                        true -> nil;
                        false -> xa_ref_ctr_acyclic_p(al_cons(Tgt, al_cdr(Stk)), Ctab, xa_avl_put(Nm, true, Seen), (N + 1))
                    end
                end;
                false -> case (al_pairp(al_car(Stk)) andalso al_truthy(xa_proper_list_p(al_car(Stk)))) of
                    true -> xa_ref_ctr_acyclic_p(xa_append_fast(al_cdr(al_car(Stk)), al_cdr(Stk)), Ctab, Seen, (N + 1));
                    false -> xa_ref_ctr_acyclic_p(al_cdr(Stk), Ctab, Seen, (N + 1))
                end
            end
        end
    end.

%% Keeps only the container aliases whose expansion through other container aliases is acyclic; a cyclic one is
%% left for the alias validator to reject with its own diagnostic.
xa_ref_ctr_prune(Names, Ctab, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            xa_ref_ctr_prune(
                al_cdr(Names),
                Ctab,
                case al_truthy(xa_ref_ctr_acyclic_p([al_car(Names)], Ctab, nil, 0)) of
                    true -> xa_avl_put(al_car(Names), xa_sb_get_val(al_car(Names), Ctab), Acc);
                    false -> Acc
                end
            )
    end.

%% Element variable of the generated element-check `lambda`; each nesting level rebinds the same reserved name,
%% and the reserved `__xa_` namespace keeps user code from capturing it.
xa_ref_el_var() ->
    '__xa_re'.

%% `(lambda ((__xa_re any)) pred)` checking one element against `etype`, or nil when the element type is
%% unrefined. The binder is typed `any` (the container's own guard already checks element kinds), so
%% `--strict-types` accepts the lambda and no alias inside a generated predicate needs expanding.
xa_ref_el_lam(Etype, Rtab, Tnames, Tpset, Ctx) ->
    case (Etype =:= nil orelse Etype =:= []) of
        true -> nil;
        false ->
            R = xa_ref_type_pred(Etype, xa_ref_el_var(), Rtab, Tnames, Tpset, Ctx),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> [lambda, [[xa_ref_el_var(), any]], al_cdr(R)]
            end
    end.

%% Rejects an element refinement inside a unique `!vec` / `!map`: the generated all-elements check would read a
%% linear value outside its single owner, so it fails closed rather than dropping the predicate.
xa_ref_ctr_uniq_chk(Lk, Lv, Ctx) ->
    case ((Lk =:= nil orelse Lk =:= []) andalso (Lv =:= nil orelse Lv =:= [])) of
        true -> true;
        false -> error(("Type error: refined element type in a unique container is not supported in " ++ (Ctx ++ "; use (vec T) / (map K V)")))
    end.

%% All-elements predicate over `to` of a container split by `xa-ref-ctr-parts`: a call of the shadow-proof,
%% tail-recursive `__xa_ref_all_<kind>` loop the desugaring appends to the unit, or nil when no element (or map
%% key) type is refined.
xa_ref_ctr_pred(Parts, To, Rtab, Tnames, Tpset, Ctx) ->
    Kind = al_nth(0, Parts),
    Lk = xa_ref_el_lam(al_nth(1, Parts), Rtab, Tnames, Tpset, Ctx),
    Lv = xa_ref_el_lam(al_nth(2, Parts), Rtab, Tnames, Tpset, Ctx),
    case (Kind =:= "uniq") of
        true -> _U = xa_ref_ctr_uniq_chk(Lk, Lv, Ctx),
        nil;
        false -> case ((Lk =:= nil orelse Lk =:= []) andalso (Lv =:= nil orelse Lv =:= [])) of
            true -> nil;
            false -> case (Kind =:= "list") of
                true -> ['__xa_ref_all_list', To, Lv];
                false -> case (Kind =:= "vec") of
                    true -> ['__xa_ref_all_vec', To, Lv, 0, ['__xa_b_len', To]];
                    false -> case (Kind =:= "pvec") of
                        true -> ['__xa_ref_all_pvec', To, Lv];
                        false -> ['__xa_ref_all_map', To, ['__xa_b_map-keys', To], Lk, Lv]
                    end
                end
            end
        end
    end.

%% `(base . pred)` of a container annotation with a refined element type, the base keeping its spelling with inline
%% element refinements stripped (`xa-rec-strip-ref`); nil when nothing inside is refined.
xa_ref_ctr_type_pred(Rawt, To, Rtab, Tnames, Tpset, Ctx) ->
    Parts = xa_ref_ctr_parts(Rawt, Tnames),
    case (Parts =:= nil orelse Parts =:= []) of
        true -> nil;
        false ->
            P = xa_ref_ctr_pred(Parts, To, Rtab, Tnames, Tpset, Ctx),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> al_cons(xa_rec_strip_ref(Rawt, Tnames, Tpset), P)
            end
    end.

%% `(Name . pred)` for an alias name of the container-alias table (`Ports` from `(type Ports (vec Port))`, a chained
%% `(type MorePorts Ports)`, a nullable `(type OptPorts (? (vec Port)))`), or nil. The table is pruned acyclic, so
%% the recursion through `xa-ref-type-pred` is finite.
xa_ref_ctr_alias_pred(Rawt, To, Rtab, Tnames, Tpset, Ctx) ->
    Tgt = xa_sb_get_val(xa_ref_low(Rawt), xa_sb_get_val(" ?ctralias", Rtab)),
    case (Tgt =:= nil orelse Tgt =:= []) of
        true -> nil;
        false ->
            R = xa_ref_type_pred(Tgt, To, Rtab, Tnames, Tpset, Ctx),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> al_cons(Rawt, al_cdr(R))
            end
    end.

%% Final non-alias target of a container-alias chain from `t0` (following alias names and peeling `(? ...)`),
%% bounded by 32 hops; `t0` itself when it is no alias.
xa_ref_ctab_final(T0, Rtab, N) ->
    T1 = al_car(xa_ref_unwrap_opt(T0, 0)),
    case (is_atom(T1) andalso (not (T1 =:= nil orelse T1 =:= [])) andalso (N < 32)) of
        true ->
            Tgt = xa_sb_get_val(xa_ref_low(T1), xa_sb_get_val(" ?ctralias", Rtab)),
            case (Tgt =:= nil orelse Tgt =:= []) of
                true -> T1;
                false -> xa_ref_ctab_final(Tgt, Rtab, (N + 1))
            end;
        false -> T1
    end.

%% Strips inline element refinements out of a container annotation (`(vec (i64 p (> p 0)))` -> `(vec i64)`) at
%% any depth, through `xa-rec-strip-ref` so records nested in elements and containers nested in record fields agree.
xa_ref_ctr_strip(Rawt, Tnames, Tpset) ->
    al_cons(al_car(Rawt), xa_ref_ctr_strip_items(al_cdr(Rawt), Tnames, Tpset, nil)).

%% Strips each type argument of a container annotation.
xa_ref_ctr_strip_items(Xs, Tnames, Tpset, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_ref_ctr_strip_items(
                al_cdr(Xs),
                Tnames,
                Tpset,
                al_cons(xa_rec_strip_ref(al_car(Xs), Tnames, Tpset), Acc)
            )
    end.

%% True when a type nests a list of 3+ items inside a container element position (also under `(? ...)` and
%% record fields), the shallow signal that an inline element refinement may be present.
xa_ref_ctr_scan_p(Typ) ->
    xa_ref_ctr_scan_loop([[Typ]], 0).

%% Worklist worker of `xa-ref-ctr-scan-p`; each item is `(type . inside-element-p)`.
xa_ref_ctr_scan_loop(Stk, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 4096)) of
        true -> nil;
        false ->
            X = al_car(al_car(Stk)),
            Inel = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            Parts = xa_ref_ctr_parts(X, nil),
            case (not (Parts =:= nil orelse Parts =:= [])) of
                true -> xa_ref_ctr_scan_loop(
                    [al_cons(al_nth(2, Parts), true) | al_cons(al_cons(al_nth(1, Parts), true), Rem)],
                    (N + 1)
                );
                false -> case al_null(case (is_list(X) andalso X =/= []) of true -> xa_proper_list_p(X); false -> nil end) of
                    true -> xa_ref_ctr_scan_loop(Rem, (N + 1));
                    false -> case ((xa_list_len(X) =:= 2) andalso al_truthy(xa_rec_sym_is_p(al_car(X), "?"))) of
                        true -> xa_ref_ctr_scan_loop(al_cons(al_cons(al_nth(1, X), Inel), Rem), (N + 1));
                        false -> case al_truthy(xa_rec_type_p(X)) of
                            true -> xa_ref_ctr_scan_loop(xa_ref_ctr_scan_rec(al_cdr(X), Rem), (N + 1));
                            false -> case (al_truthy(Inel) andalso al_truthy(xa_ref_spec_maybe_p(X))) of
                                true -> true;
                                false -> xa_ref_ctr_scan_loop(Rem, (N + 1))
                            end
                        end
                    end
                end
            end
    end.

%% Pushes the field types of a record's items onto the container scan worklist (not as element positions).
xa_ref_ctr_scan_rec(Items, Stk) ->
    case al_null((is_list(Items) andalso Items =/= [])) of
        true -> Stk;
        false -> case (al_pairp(al_car(Items)) andalso
            al_truthy(xa_proper_list_p(al_car(Items))) andalso
            (xa_list_len(al_car(Items)) >= 2)) of
            true -> xa_ref_ctr_scan_rec(al_cdr(Items), al_cons([al_car(lists:reverse(al_car(Items)))], Stk));
            false -> xa_ref_ctr_scan_rec(al_cdr(Items), Stk)
        end
    end.

%% Collects, as a lookup set, every generated `__xa_ref_all_<kind>` loop name the worklist `stk` of rewritten forms
%% mentions outside quoted data.
xa_ref_ctr_used(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case al_pairp(al_car(Stk)) of
            true -> X = al_car(Stk),
            case (is_atom(al_car(X)) andalso al_truthy(xa_str_in(xa_ref_low(al_car(X)), "quote", "quasiquote"))) of
                true -> xa_ref_ctr_used(al_cdr(Stk), Acc);
                false -> xa_ref_ctr_used([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))], Acc)
            end;
            false -> case (is_atom(al_car(Stk)) andalso
                (not al_null(al_car(Stk))) andalso
                al_truthy(xa_ref_prefix_p(al_str(al_car(Stk)), "__xa_ref_all_"))) of
                true -> xa_ref_ctr_used(al_cdr(Stk), xa_avl_put(al_str(al_car(Stk)), true, Acc));
                false -> xa_ref_ctr_used(al_cdr(Stk), Acc)
            end
        end
    end.

%% Generated all-elements loop of one container kind: tail recursive, element reads through the shadow-proof
%% `__xa_b_` builtins (a `pvec` through the private stdlib readers `xa-pvec-len` / `xa-pvec-ref`, which no user
%% definition may replace, read inside the top-level helper so no local binding can shadow them either), and a map
%% checks each key and value test that is present.
xa_ref_ctr_helper(Nm) ->
    case (Nm =:= "__xa_ref_all_list") of
        true -> [
            'def-',
            '__xa_ref_all_list',
            [xs, f],
            [
                'if',
                ['__xa_b_pairp', xs],
                ['if', ['__xa_b_funcall', f, ['__xa_b_car', xs]], ['__xa_ref_all_list', ['__xa_b_cdr', xs], f], nil],
                true
            ]
        ];
        false -> case (Nm =:= "__xa_ref_all_vec") of
            true -> [
                'def-',
                '__xa_ref_all_vec',
                [v, f, i, n],
                [
                    'if',
                    ['__xa_b_fx<', i, n],
                    [
                        'if',
                        ['__xa_b_funcall', f, ['__xa_b_at', v, i]],
                        ['__xa_ref_all_vec', v, f, ['__xa_b_fx+', i, 1], n],
                        nil
                    ],
                    true
                ]
            ];
            false -> case (Nm =:= "__xa_ref_all_pvec") of
                true -> ['def-', '__xa_ref_all_pvec', [v, f], ['__xa_ref_all_pvec_l', v, f, 0, ['xa-pvec-len', v]]];
                false -> case (Nm =:= "__xa_ref_all_pvec_l") of
                    true -> [
                        'def-',
                        '__xa_ref_all_pvec_l',
                        [v, f, i, n],
                        [
                            'if',
                            ['__xa_b_fx<', i, n],
                            [
                                'if',
                                ['__xa_b_funcall', f, ['xa-pvec-ref', v, i]],
                                ['__xa_ref_all_pvec_l', v, f, ['__xa_b_fx+', i, 1], n],
                                nil
                            ],
                            true
                        ]
                    ];
                    false -> [
                        'def-',
                        '__xa_ref_all_map',
                        [m, ks, kf, vf],
                        [
                            'if',
                            ['__xa_b_pairp', ks],
                            [
                                'if',
                                ['if', ['__xa_b_null', kf], true, ['__xa_b_funcall', kf, ['__xa_b_car', ks]]],
                                [
                                    'if',
                                    ['if', ['__xa_b_null', vf], true, ['__xa_b_funcall', vf, ['__xa_b_map-get', m, ['__xa_b_car', ks]]]],
                                    ['__xa_ref_all_map', m, ['__xa_b_cdr', ks], kf, vf],
                                    nil
                                ],
                                nil
                            ],
                            true
                        ]
                    ]
                end
            end
        end
    end.

%% True when the unit already defines `nm` at top level (a second desugaring run over its own output).
xa_ref_defines_p(Forms, Nm) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso
            al_pairp(al_cdr(al_car(Forms))) andalso
            is_atom(al_nth(1, al_car(Forms))) andalso
            (al_str(al_nth(1, al_car(Forms))) =:= Nm)) of
            true -> true;
            false -> xa_ref_defines_p(al_cdr(Forms), Nm)
        end
    end.

%% Appends the generated loop of every container kind the rewritten unit references and does not define yet.
xa_ref_ctr_add_helpers(Forms) ->
    Used = xa_ref_ctr_used(Forms, nil),
    case (Used =:= nil orelse Used =:= []) of
        true -> Forms;
        false ->
            xa_append_fast(
                Forms,
                xa_ref_ctr_helpers_for(
                    [
                        "__xa_ref_all_list",
                        "__xa_ref_all_vec",
                        "__xa_ref_all_pvec",
                        "__xa_ref_all_pvec_l",
                        "__xa_ref_all_map"
                    ],
                    Used,
                    Forms,
                    nil
                )
            )
    end.

%% Helper definitions for the used, not yet defined loop names of `nms`.
xa_ref_ctr_helpers_for(Nms, Used, Forms, Acc) ->
    case (Nms =:= nil orelse Nms =:= []) of
        true -> lists:reverse(Acc);
        false -> case (((not al_null(xa_sb_has_p(al_car(Nms), Used))) orelse
                ((al_car(Nms) =:= "__xa_ref_all_pvec_l") andalso
                    (not al_null(xa_sb_has_p("__xa_ref_all_pvec", Used))))) andalso
            al_null(xa_ref_defines_p(Forms, al_car(Nms)))) of
            true -> xa_ref_ctr_helpers_for(al_cdr(Nms), Used, Forms, al_cons(xa_ref_ctr_helper(al_car(Nms)), Acc));
            false -> xa_ref_ctr_helpers_for(al_cdr(Nms), Used, Forms, Acc)
        end
    end.

%% Value variable of a generated write check; reserved, so user code can neither bind nor capture it.
xa_ref_wr_var() ->
    '__xa_rv'.

%% Container parts `(kind key-type elem-type)` a declared binder type denotes, peeling `(? ...)` and following
%% container-alias chains; nil when the type is no container.
xa_ref_wr_parts(Rawt, Rtab, Tnames) ->
    xa_ref_ctr_parts(xa_ref_ctab_final(Rawt, Rtab, 0), Tnames).

%% Name a `let` / `let*` binding, `lambda` parameter or `bind` variable entry introduces (`x`, `(x T)`, `(x init)`,
%% `((x T) init)`), with its declared type when the entry carries one: `(name . type-or-nil)`, or nil.
xa_ref_wr_bnd(B, LetP) ->
    case (is_atom(B) andalso (not (B =:= nil orelse B =:= []))) of
        true -> [B];
        false -> case al_null((is_list(B) andalso B =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(B)) andalso is_atom(al_car(al_car(B))) andalso al_pairp(al_cdr(al_car(B)))) of
                true -> al_cons(al_car(al_car(B)), al_nth(1, al_car(B)));
                false -> case (is_atom(al_car(B)) andalso al_truthy(LetP)) of
                    true -> [al_car(B)];
                    false -> case (is_atom(al_car(B)) andalso al_pairp(al_cdr(B))) of
                        true -> al_cons(al_car(B), al_nth(1, B));
                        false -> case is_atom(al_car(B)) of
                            true -> [al_car(B)];
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Extends the write-check scope with one binder: a typed binder records its declared type, an untyped one
%% shadows any outer tracked binder of the same name.
xa_ref_wr_env_add(Env, Nb) ->
    case ((Nb =:= nil orelse Nb =:= []) orelse al_null(al_car(Nb))) of
        true -> Env;
        false ->
            xa_avl_put(
                xa_ref_low(al_car(Nb)),
                case al_null(al_cdr(Nb)) of
                    true -> " ?sh";
                    false -> al_cdr(Nb)
                end,
                Env
            )
    end.

%% Receiver a write or alias names, seen through `(progn ... last)` wrappers: the symbol or the original form.
xa_ref_wr_recv(C) ->
    case ((is_list(C) andalso C =/= []) andalso
        is_atom(al_car(C)) andalso
        (xa_ref_low(al_car(C)) =:= "progn") andalso
        al_pairp(al_cdr(C)) andalso
        al_truthy(xa_proper_list_p(C))) of
        true -> xa_ref_wr_recv(al_car(lists:reverse(C)));
        false -> C
    end.

%% One `let` binding `(nm init)` as a scope entry: an untyped binding whose initializer names a tracked binder of
%% `oenv` (directly or through `progn`) inherits that binder's declared type, so `(let ((ys xs)) ...)` keeps the
%% write check; every other entry goes through `xa-ref-wr-bnd`.
xa_ref_wr_let_bnd(B, Oenv) ->
    Init = case ((is_list(B) andalso B =/= []) andalso
        is_atom(al_car(B)) andalso
        al_pairp(al_cdr(B)) andalso
        al_null(al_cdr(al_cdr(B)))) of
        true -> xa_ref_wr_recv(al_nth(1, B));
        false -> nil
    end,
    Ty = case (is_atom(Init) andalso (not (Init =:= nil orelse Init =:= []))) of
        true -> xa_sb_get_val(xa_ref_low(Init), Oenv);
        false -> nil
    end,
    case ((Ty =:= nil orelse Ty =:= []) orelse (Ty =:= " ?sh")) of
        true -> xa_ref_wr_bnd(B, true);
        false -> al_cons(al_car(B), Ty)
    end.

%% Extends `env` with every binding of a parallel `let` list, initializers read in the outer scope `oenv`.
xa_ref_wr_env_lets(Env, Bs, Oenv) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Env;
        false -> xa_ref_wr_env_lets(xa_ref_wr_env_add(Env, xa_ref_wr_let_bnd(al_car(Bs), Oenv)), al_cdr(Bs), Oenv)
    end.

%% Extends the scope with every entry of a binding or parameter list.
xa_ref_wr_env_adds(Env, Bs, LetP) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> Env;
        false -> xa_ref_wr_env_adds(xa_ref_wr_env_add(Env, xa_ref_wr_bnd(al_car(Bs), LetP)), al_cdr(Bs), LetP)
    end.

%% Shadows every symbol of a pattern (a `match` / `recv-match` clause head or a loop spec): conservative, since
%% a pattern binds names in shapes this pass does not model.
xa_ref_wr_env_shadow(Stk, Env) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Env;
        false -> case al_pairp(al_car(Stk)) of
            true -> xa_ref_wr_env_shadow([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], Env);
            false -> case (is_atom(al_car(Stk)) andalso (not al_null(al_car(Stk)))) of
                true -> xa_ref_wr_env_shadow(al_cdr(Stk), xa_avl_put(xa_ref_low(al_car(Stk)), " ?sh", Env));
                false -> xa_ref_wr_env_shadow(al_cdr(Stk), Env)
            end
        end
    end.

%% Plan items walking every element of `xs` as an expression under `env` (an improper tail stays verbatim).
xa_ref_wr_items(Xs, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> xa_rev_prepend(Acc, [al_cons(tail, Xs)]);
            false -> xa_ref_wr_items(al_cdr(Xs), Env, al_cons([e, al_car(Xs), Env], Acc))
        end
    end.

%% Plan items of a parallel `let` binding list: each initializer under the outer scope.
xa_ref_wr_let_items(Bs, Env, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Bs) andalso Bs =/= [])) of
            true -> xa_rev_prepend(Acc, [al_cons(tail, Bs)]);
            false -> case (al_pairp(al_car(Bs)) andalso
                al_truthy(xa_proper_list_p(al_car(Bs))) andalso
                (xa_list_len(al_car(Bs)) =:= 2)) of
                true -> xa_ref_wr_let_items(
                    al_cdr(Bs),
                    Env,
                    al_cons([s, [al_cons(r, al_car(al_car(Bs))), [e, al_nth(1, al_car(Bs)), Env]]], Acc)
                );
                false -> xa_ref_wr_let_items(al_cdr(Bs), Env, al_cons(al_cons(r, al_car(Bs)), Acc))
            end
        end
    end.

%% Plan items of a sequential `let*` binding list: each initializer under the scope its predecessors extend;
%% returns `(items . body-env)`.
xa_ref_wr_letstar_items(Bs, Env, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_cons(lists:reverse(Acc), Env);
        false -> case al_null((is_list(Bs) andalso Bs =/= [])) of
            true -> al_cons(xa_rev_prepend(Acc, [al_cons(tail, Bs)]), Env);
            false -> case (al_pairp(al_car(Bs)) andalso
                al_truthy(xa_proper_list_p(al_car(Bs))) andalso
                (xa_list_len(al_car(Bs)) =:= 2)) of
                true -> xa_ref_wr_letstar_items(
                    al_cdr(Bs),
                    xa_ref_wr_env_add(Env, xa_ref_wr_let_bnd(al_car(Bs), Env)),
                    al_cons([s, [al_cons(r, al_car(al_car(Bs))), [e, al_nth(1, al_car(Bs)), Env]]], Acc)
                );
                false -> xa_ref_wr_letstar_items(
                    al_cdr(Bs),
                    xa_ref_wr_env_add(Env, xa_ref_wr_bnd(al_car(Bs), true)),
                    al_cons(al_cons(r, al_car(Bs)), Acc)
                )
            end
        end
    end.

%% Plan items of `match` / `case` / `recv-match` clauses: a clause head stays verbatim and its body is walked,
%% under a scope where every pattern symbol is shadowed when `pat-p`.
xa_ref_wr_clause_items(Cls, Env, PatP, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> xa_rev_prepend(Acc, [al_cons(tail, Cls)]);
            false -> case (al_pairp(al_car(Cls)) andalso al_truthy(xa_proper_list_p(al_car(Cls)))) of
                true -> Cenv = case al_truthy(PatP) of
                    true -> xa_ref_wr_env_shadow([al_car(al_car(Cls))], Env);
                    false -> Env
                end,
                xa_ref_wr_clause_items(
                    al_cdr(Cls),
                    Env,
                    PatP,
                    al_cons([s, al_cons(al_cons(r, al_car(al_car(Cls))), xa_ref_wr_items(al_cdr(al_car(Cls)), Cenv, nil))], Acc)
                );
                false -> xa_ref_wr_clause_items(al_cdr(Cls), Env, PatP, al_cons(al_cons(r, al_car(Cls)), Acc))
            end
        end
    end.

%% Plan items of `cond` clauses: every element of a clause (test and body) is walked as an expression, but the
%% clause list itself is never a call, so `(cond (vec-set xs 0 0) ...)` is not mistaken for a write.
xa_ref_wr_cond_items(Cls, Env, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> xa_rev_prepend(Acc, [al_cons(tail, Cls)]);
            false -> case al_pairp(al_car(Cls)) of
                true -> xa_ref_wr_cond_items(al_cdr(Cls), Env, al_cons([s, xa_ref_wr_items(al_car(Cls), Env, nil)], Acc));
                false -> xa_ref_wr_cond_items(al_cdr(Cls), Env, al_cons(al_cons(r, al_car(Cls)), Acc))
            end
        end
    end.

%% Plan items of a `lambda`: parameters and an optional `-> T` stay verbatim, the body is walked under the
%% parameters' scope (a typed refined-container parameter is tracked).
xa_ref_wr_lam_items(X, Env) ->
    Benv = xa_ref_wr_env_adds(Env, al_nth(1, X), nil),
    Rest = al_cdr(al_cdr(X)),
    Arrow = ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (xa_ref_low(al_car(Rest)) =:= "->") andalso
        al_pairp(al_cdr(Rest))),
    [al_cons(r, al_car(X)) | al_cons(al_cons(r, al_nth(1, X)), case al_truthy(Arrow) of
    true -> [al_cons(r, al_car(Rest)) | al_cons(al_cons(r, al_nth(1, Rest)), xa_ref_wr_items(al_cdr(al_cdr(Rest)), Benv, nil))];
    false -> xa_ref_wr_items(Rest, Benv, nil)
end)].

%% Plan of the binding forms (`let`, `let*`, `par-let`, `lambda`, `bind`, `mv-let`) for the write-check walk.
xa_ref_wr_plan_bind(X, Hs, Env) ->
    case (Hs =:= "lambda") of
        true -> xa_ref_wr_lam_items(X, Env);
        false -> case al_truthy(xa_str_in(Hs, "let", "par-let")) of
            true -> [al_cons(r, al_car(X)) | al_cons([s, xa_ref_wr_let_items(al_nth(1, X), Env, nil)], xa_ref_wr_items(al_cdr(al_cdr(X)), xa_ref_wr_env_lets(Env, al_nth(1, X), Env), nil))];
            false -> case (Hs =:= "let*") of
                true -> R = xa_ref_wr_letstar_items(al_nth(1, X), Env, nil),
                [al_cons(r, al_car(X)) | al_cons([s, al_car(R)], xa_ref_wr_items(al_cdr(al_cdr(X)), al_cdr(R), nil))];
                false -> [al_cons(r, al_car(X)) | [al_cons(r, al_nth(1, X)) | al_cons([e, al_nth(2, X), Env], xa_ref_wr_items(al_cdr(al_cdr(al_cdr(X))), xa_ref_wr_env_adds(Env, al_nth(1, X), nil), nil))]]
            end
        end
    end.

%% Plan items of one pair node: how each element is rebuilt (`r` verbatim, `e` walked under a scope, `s` a nested
%% list of items, `tail` an improper tail). Quoted data is never walked; binding forms extend the scope.
xa_ref_wr_plan(X, Env) ->
    Hs = case is_atom(al_car(X)) of
        true -> xa_ref_low(al_car(X));
        false -> ""
    end,
    case al_null(xa_proper_list_p(X)) of
        true -> xa_ref_wr_items(X, Env, nil);
        false -> case al_truthy(xa_str_in(Hs, "quote", "quasiquote")) of
            true -> nil;
            false -> case (al_truthy(xa_str_in(Hs, "let", "let*", "par-let", "lambda")) andalso
                al_pairp(al_cdr(X)) andalso
                al_pairp(al_cdr(al_cdr(X)))) of
                true -> xa_ref_wr_plan_bind(X, Hs, Env);
                false -> case (al_truthy(xa_str_in(Hs, "bind", "mv-let")) andalso (xa_list_len(X) >= 3)) of
                    true -> xa_ref_wr_plan_bind(X, Hs, Env);
                    false -> case (al_truthy(xa_str_in(Hs, "match", "case")) andalso al_pairp(al_cdr(X))) of
                        true -> [al_cons(r, al_car(X)) | al_cons([e, al_nth(1, X), Env], xa_ref_wr_clause_items(al_cdr(al_cdr(X)), Env, (Hs =:= "match"), nil))];
                        false -> case (Hs =:= "recv-match") of
                            true -> al_cons(al_cons(r, al_car(X)), xa_ref_wr_clause_items(al_cdr(X), Env, true, nil));
                            false -> case (Hs =:= "cond") of
                                true -> al_cons(al_cons(r, al_car(X)), xa_ref_wr_cond_items(al_cdr(X), Env, nil));
                                false -> case (al_truthy(xa_str_in(Hs, "for", "dolist", "dotimes", "do")) andalso al_pairp(al_cdr(X))) of
                                    true -> Benv = xa_ref_wr_env_shadow([al_nth(1, X)], Env),
                                    [al_cons(r, al_car(X)) | al_cons(al_cons(r, al_nth(1, X)), xa_ref_wr_items(al_cdr(al_cdr(X)), Benv, nil))];
                                    false -> xa_ref_wr_items(X, Env, nil)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Wraps a written element `expr` in the `__xa_contract_check` marker testing it against `etype` (lowered to an
%% active check under `--check-contracts`, to `expr` itself otherwise); unchanged when `etype` is unrefined.
xa_ref_wr_wrap(Expr, Etype, Cx, Hs, Nm) ->
    P = case (Etype =:= nil orelse Etype =:= []) of
        true -> nil;
        false -> xa_ref_type_pred(Etype, xa_ref_wr_var(), al_nth(0, Cx), al_nth(1, Cx), al_nth(2, Cx), al_nth(3, Cx))
    end,
    case (P =:= nil orelse P =:= []) of
        true -> Expr;
        false ->
            [
                '__xa_contract_check',
                Expr,
                xa_ref_wr_var(),
                al_cdr(P),
                ("Contract violation: " ++ (Hs ++ (" element written into " ++ (al_str(Nm) ++ " failed refinement check"))))
            ]
    end.

%% Rewrites one rebuilt write `(vec-set c i v)`, `(put c k v)`, `(map-put m k v)`, `(pvec-set c i v)`,
%% `(pvec-push c v)` or `(map-merge m other)`, also called through `(funcall vec-set ...)`, whose container is a
%% binder in scope with a refined-element container type, so the written key and element are checked; every other
%% node is returned unchanged. A write through any other receiver expression is checked at the next refined boundary.
xa_ref_wr_fix(Node, Env, Cx) ->
    Hs = case ((is_list(Node) andalso Node =/= []) andalso is_atom(al_car(Node))) of
        true -> xa_ref_low(al_car(Node));
        false -> ""
    end,
    case ((Hs =:= "funcall") andalso
        al_pairp(al_cdr(Node)) andalso
        is_atom(al_nth(1, Node)) andalso
        (not al_null(al_nth(1, Node))) andalso
        al_null(xa_sb_get_val("funcall", Env))) of
        true -> al_cons(al_car(Node), xa_ref_wr_fix_direct(al_cdr(Node), Env, Cx));
        false -> xa_ref_wr_fix_direct(Node, Env, Cx)
    end.

%% `xa-ref-wr-fix` of a direct call node (also the callee-and-arguments tail of `(funcall vec-set ...)`): the
%% container is a refined binder in scope, named directly or through `progn` (and an untyped `let` alias of one,
%% see `xa-ref-wr-let-bnd`). `(map-merge m other)` into a refined map checks every key and value of `other`.
xa_ref_wr_fix_direct(Node, Env, Cx) ->
    Hs = case ((is_list(Node) andalso Node =/= []) andalso is_atom(al_car(Node))) of
        true -> xa_ref_low(al_car(Node));
        false -> ""
    end,
    N = case al_truthy(xa_str_in(Hs, "vec-set", "put", "map-put", "pvec-set", "pvec-push", "map-merge")) of
        true -> xa_list_len(Node);
        false -> 0
    end,
    C = case (N > 2) of
        true -> al_nth(1, Node);
        false -> nil
    end,
    Rc = xa_ref_wr_recv(C),
    Ty = case (is_atom(Rc) andalso
        (not (Rc =:= nil orelse Rc =:= [])) andalso
        al_null(xa_sb_get_val(Hs, Env))) of
        true -> xa_sb_get_val(xa_ref_low(Rc), Env);
        false -> nil
    end,
    Parts = case ((Ty =:= nil orelse Ty =:= []) orelse (Ty =:= " ?sh")) of
        true -> nil;
        false -> xa_ref_wr_parts(Ty, al_nth(0, Cx), al_nth(1, Cx))
    end,
    Kind = case (Parts =:= nil orelse Parts =:= []) of
        true -> "";
        false -> al_nth(0, Parts)
    end,
    case ((N =:= 4) andalso (Kind =:= "vec") andalso al_truthy(xa_str_in(Hs, "vec-set", "put"))) of
        true -> [al_car(Node), C, al_nth(2, Node), xa_ref_wr_wrap(al_nth(3, Node), al_nth(2, Parts), Cx, Hs, Rc)];
        false -> case ((N =:= 4) andalso (Kind =:= "map") andalso al_truthy(xa_str_in(Hs, "put", "map-put"))) of
            true -> [
                al_car(Node),
                C,
                xa_ref_wr_wrap(al_nth(2, Node), al_nth(1, Parts), Cx, Hs, Rc),
                xa_ref_wr_wrap(al_nth(3, Node), al_nth(2, Parts), Cx, Hs, Rc)
            ];
            false -> case ((N =:= 4) andalso (Kind =:= "pvec") andalso (Hs =:= "pvec-set")) of
                true -> [al_car(Node), C, al_nth(2, Node), xa_ref_wr_wrap(al_nth(3, Node), al_nth(2, Parts), Cx, Hs, Rc)];
                false -> case ((N =:= 3) andalso (Kind =:= "pvec") andalso (Hs =:= "pvec-push")) of
                    true -> [al_car(Node), C, xa_ref_wr_wrap(al_nth(2, Node), al_nth(2, Parts), Cx, Hs, Rc)];
                    false -> case ((N =:= 3) andalso (Kind =:= "map") andalso (Hs =:= "map-merge")) of
                        true -> [al_car(Node), C, xa_ref_wr_wrap_all(al_nth(2, Node), Parts, Cx, Hs, Rc)];
                        false -> Node
                    end
                end
            end
        end
    end.

%% Wraps a whole merged-in map `expr` in a `__xa_contract_check` of the refined map's all-entries predicate.
xa_ref_wr_wrap_all(Expr, Parts, Cx, Hs, Nm) ->
    P = xa_ref_ctr_pred(Parts, xa_ref_wr_var(), al_nth(0, Cx), al_nth(1, Cx), al_nth(2, Cx), al_nth(3, Cx)),
    case (P =:= nil orelse P =:= []) of
        true -> Expr;
        false ->
            [
                '__xa_contract_check',
                Expr,
                xa_ref_wr_var(),
                P,
                ("Contract violation: " ++ (Hs ++ (" entries merged into " ++ (al_str(Nm) ++ " failed refinement check"))))
            ]
    end.

%% Starts walking expression `x` under scope `env`: a leaf or quoted datum is a finished value, a pair pushes a
%% node frame `(n items acc env tail)` holding its rebuild plan.
xa_ref_wr_eval(X, Env, Cx, Kstk) ->
    case al_null((is_list(X) andalso X =/= [])) of
        true -> xa_ref_wr_cont(X, Cx, Kstk);
        false -> case (is_atom(al_car(X)) andalso al_truthy(xa_str_in(xa_ref_low(al_car(X)), "quote", "quasiquote"))) of
            true -> xa_ref_wr_cont(X, Cx, Kstk);
            false -> xa_ref_wr_step(Cx, al_cons([n, xa_ref_wr_plan(X, Env), nil, Env, nil], Kstk))
        end
    end.

%% Advances the top frame by one plan item; a finished node frame is rebuilt and passed through
%% `xa-ref-wr-fix`, a finished nested list frame is rebuilt as is.
xa_ref_wr_step(Cx, Kstk) ->
    Fr = al_car(Kstk),
    Items = al_nth(1, Fr),
    Acc = al_nth(2, Fr),
    Rem = al_cdr(Kstk),
    case (Items =:= nil orelse Items =:= []) of
        true ->
            V = xa_rev_prepend(Acc, al_nth(4, Fr)),
            xa_ref_wr_cont(
                case (al_car(Fr) =:= n) of
                    true -> xa_ref_wr_fix(V, al_nth(3, Fr), Cx);
                    false -> V
                end,
                Cx,
                Rem
            );
        false ->
            It = al_car(Items),
            Nfr = [al_car(Fr), al_cdr(Items), Acc, al_nth(3, Fr), al_nth(4, Fr)],
            case (al_car(It) =:= r) of
                true -> xa_ref_wr_step(
                    Cx,
                    al_cons([al_car(Fr), al_cdr(Items), al_cons(al_cdr(It), Acc), al_nth(3, Fr), al_nth(4, Fr)], Rem)
                );
                false -> case (al_car(It) =:= tail) of
                    true -> xa_ref_wr_step(Cx, al_cons([al_car(Fr), al_cdr(Items), Acc, al_nth(3, Fr), al_cdr(It)], Rem));
                    false -> case (al_car(It) =:= s) of
                        true -> xa_ref_wr_step(Cx, [[s, al_nth(1, It), nil, nil, nil] | al_cons(Nfr, Rem)]);
                        false -> xa_ref_wr_eval(al_nth(1, It), al_nth(2, It), Cx, al_cons(Nfr, Rem))
                    end
                end
            end
    end.

%% Hands a finished value to the frame below it (or returns it when the stack is empty).
xa_ref_wr_cont(V, Cx, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> V;
        false ->
            Fr = al_car(Kstk),
            xa_ref_wr_step(
                Cx,
                al_cons([al_car(Fr), al_nth(1, Fr), al_cons(V, al_nth(2, Fr)), al_nth(3, Fr), al_nth(4, Fr)], al_cdr(Kstk))
            )
    end.

%% True when a definition's parameters declare a container type, the cheap gate for the write-check walk.
xa_ref_wr_any_ctr_p(Ps, Rtab, Tnames) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_pairp(al_cdr(al_car(Ps))) andalso
            (not al_null(xa_ref_wr_parts(al_nth(1, al_car(Ps)), Rtab, Tnames)))) of
            true -> true;
            false -> xa_ref_wr_any_ctr_p(al_cdr(Ps), Rtab, Tnames)
        end
    end.

%% True when a body mentions a lambda or typed binder that may declare a container (a cheap textual gate: any
%% `lambda`, `let`, `let*`, `par-let`, `bind` or `mv-let` head outside quoted data).
xa_ref_wr_binders_p(Stk, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 200000)) of
        true -> (N > 200000);
        false -> case al_pairp(al_car(Stk)) of
            true -> X = al_car(Stk),
            case (is_atom(al_car(X)) andalso al_truthy(xa_str_in(xa_ref_low(al_car(X)), "quote", "quasiquote"))) of
                true -> xa_ref_wr_binders_p(al_cdr(Stk), (N + 1));
                false -> case (is_atom(al_car(X)) andalso
                    al_truthy(xa_str_in(xa_ref_low(al_car(X)), "lambda", "let", "let*", "par-let", "bind", "mv-let"))) of
                    true -> true;
                    false -> xa_ref_wr_binders_p([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))], (N + 1))
                end
            end;
            false -> xa_ref_wr_binders_p(al_cdr(Stk), (N + 1))
        end
    end.

%% Write-check walk of one definition body (a list of forms) under the scope of its raw parameter list `ps`.
xa_ref_wr_body(Body, Ps, Rtab, Tnames, Tpset, Ctx) ->
    case (al_null(xa_ref_wr_any_ctr_p(Ps, Rtab, Tnames)) andalso al_null(xa_ref_wr_binders_p([Body], 0))) of
        true -> Body;
        false -> xa_ref_wr_eval(Body, xa_ref_wr_env_adds(nil, Ps, nil), [Rtab, Tnames, Tpset, Ctx], nil)
    end.

%% Node budget of one serialized refinement mark, so a hostile interface record cannot make validation loop.
xa_ref_mark_lim() ->
    4096.

%% True when the worklist `stk` holds no symbol in the reserved `__xa_` namespace and fits the node budget.
xa_ref_mark_clean_p(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > xa_ref_mark_lim()) of
            true -> nil;
            false -> case al_pairp(al_car(Stk)) of
                true -> xa_ref_mark_clean_p([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], (N + 1));
                false -> case (is_atom(al_car(Stk)) andalso
                    (not al_null(al_car(Stk))) andalso
                    al_truthy(xa_ref_prefix_p(xa_ref_low(al_car(Stk)), "__xa_"))) of
                    true -> nil;
                    false -> xa_ref_mark_clean_p(al_cdr(Stk), (N + 1))
                end
            end
        end
    end.

%% Fails closed on a malformed refinement mark of foreign alias `nm`.
xa_ref_mark_err(Nm) ->
    error(("Type error: malformed refinement predicate in __xa_type_meta record for " ++ Nm)).

%% Validates one serialized chain level `(binder pred ...)` of foreign alias `nm` exactly as a local refined alias
%% is validated (binder shape, predicate grammar, free variables, and the frontend's internal-op scan).
xa_ref_chk_level(Lv, Nm) ->
    case al_null(case (is_list(Lv) andalso Lv =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(Lv)) of
                true ->
                    case (xa_list_len(Lv) >= 2) of
                        true ->
                            case al_truthy(xa_ref_binder_sym_p(al_car(Lv))) of
                                true ->
                                    xa_ref_preds_shape_p(al_cdr(Lv));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end) of
        true -> xa_ref_mark_err(Nm);
        false ->
            _Fv = xa_ref_fv_chk_preds(al_cdr(Lv), al_car(Lv), ("type " ++ Nm)),
            _Fe = xa_fe_scan_forms_opts(al_cdr(Lv), nil),
            true
    end.

%% Validates every chain level of a `(refine lv ...)` mark.
xa_ref_chk_levels(Lvs, Nm) ->
    case (Lvs =:= nil orelse Lvs =:= []) of
        true -> true;
        false -> case al_null((is_list(Lvs) andalso Lvs =/= [])) of
            true -> xa_ref_mark_err(Nm);
            false -> _L = xa_ref_chk_level(al_car(Lvs), Nm),
            xa_ref_chk_levels(al_cdr(Lvs), Nm)
        end
    end.

%% Validates slot 5 of a foreign `__xa_type_meta`: `(refine lv ...)` (a refined alias with its base-first chain
%% levels) or `(ctr T)` (a container alias whose raw target carries element refinements); returns the mark.
xa_ref_chk_mark(Nm, Mark) ->
    case al_null(case (is_list(Mark) andalso Mark =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(Mark)) of
                true ->
                    case al_pairp(al_cdr(Mark)) of true -> xa_ref_mark_clean_p([Mark], 0); false -> nil end;
                false -> nil
            end;
        false -> nil
    end) of
        true -> xa_ref_mark_err(Nm);
        false -> case (is_atom(al_car(Mark)) andalso (xa_ref_low(al_car(Mark)) =:= "refine")) of
            true -> _C = xa_ref_chk_levels(al_cdr(Mark), Nm),
            Mark;
            false -> case (is_atom(al_car(Mark)) andalso
                (xa_ref_low(al_car(Mark)) =:= "ctr") andalso
                al_null(al_cdr(al_cdr(Mark))) andalso
                al_truthy(xa_ref_mark_top_type_p(al_nth(1, Mark)))) of
                true -> _T = xa_ref_chk_type_mark([al_nth(1, Mark)], Nm, 0),
                Mark;
                false -> xa_ref_mark_err(Nm)
            end
        end
    end.

%% True for the top of a `(ctr T)` mark: a container, a nullable `(? container)` or `(? Name)`, or a record form.
xa_ref_mark_top_type_p(X) ->
    Uw = xa_ref_unwrap_opt(X, 0),
    T0 = al_car(Uw),
    case xa_rec_type_p(T0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (((al_cdr(Uw) > 0) andalso
                    is_atom(T0) andalso
                    (not (T0 =:= nil orelse T0 =:= [])) andalso
                    (not (T0 =:= true))) orelse
                ((not al_null(xa_ref_ctr_parts(T0, nil))) andalso
                    (not (al_car(xa_ref_ctr_parts(T0, nil)) =:= "uniq"))))
    end.

%% Validates every type node of a `(ctr T)` mark: names, length indices, containers (never unique), `(? T)`,
%% record forms and inline refinement specs, each spec's predicates checked like a `(refine ...)` level.
xa_ref_chk_type_mark(Stk, Nm, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (N > xa_ref_mark_lim()) of
                true -> xa_ref_mark_err(Nm);
                false -> case (is_atom(X) orelse al_truthy(xa_ref_len_idx_p(X))) of
                    true -> xa_ref_chk_type_mark(Rem, Nm, (N + 1));
                    false -> case al_null(case (is_list(X) andalso X =/= []) of true -> xa_proper_list_p(X); false -> nil end) of
                        true -> xa_ref_mark_err(Nm);
                        false -> case (not al_null(xa_ref_ctr_parts(X, nil))) of
                            true -> case (al_car(xa_ref_ctr_parts(X, nil)) =:= "uniq") of
                                true -> xa_ref_mark_err(Nm);
                                false -> xa_ref_chk_type_mark(xa_append_fast(al_cdr(X), Rem), Nm, (N + 1))
                            end;
                            false -> case ((xa_list_len(X) =:= 2) andalso al_truthy(xa_rec_sym_is_p(al_car(X), "?"))) of
                                true -> xa_ref_chk_type_mark(al_cons(al_nth(1, X), Rem), Nm, (N + 1));
                                false -> case al_truthy(xa_rec_type_p(X)) of
                                    true -> xa_ref_chk_type_mark(xa_rec_ref_scan_items(al_cdr(X), Rem), Nm, (N + 1));
                                    false -> case (xa_ref_spec_kind(X, nil, nil) =:= 2) of
                                        true -> _L = xa_ref_chk_level(al_cons(al_nth(1, X), al_cdr(al_cdr(X))), Nm),
                                        xa_ref_chk_type_mark(al_cons(al_car(X), Rem), Nm, (N + 1));
                                        false -> xa_ref_mark_err(Nm)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Shallow shape of a slot-5 refinement mark, the interface-reader check (`xa-ta-valid-meta-p`); the full
%% validation runs when a unit's refinement pass seeds itself from the record (`xa-ref-chk-mark`).
xa_ref_mark_shape_p(Mark) ->
    case (is_list(Mark) andalso Mark =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(Mark)) of
                true ->
                    case is_atom(al_car(Mark)) of
                        true ->
                            case al_pairp(al_cdr(Mark)) of
                                true ->
                                    xa_str_in(xa_ref_low(al_car(Mark)), "refine", "ctr");
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Raw foreign alias tables `(alias-table . container-table)` read from the sibling interface metas `ifm`: every
%% `__xa_type_meta` maps to `(own-levels . target)` (own levels from a validated `(refine ...)` mark, else nil), and a
%% validated `(ctr T)` mark maps the alias to its raw container target.
xa_ref_foreign_raw(Ifm, At, Ct) ->
    case al_null((is_list(Ifm) andalso Ifm =/= [])) of
        true -> al_cons(At, Ct);
        false ->
            M = al_car(Ifm),
            case ((is_list(M) andalso M =/= []) andalso
                is_atom(al_car(M)) andalso
                (xa_ref_low(al_car(M)) =:= "__xa_type_meta") andalso
                al_truthy(xa_proper_list_p(M)) andalso
                (xa_list_len(M) >= 5) andalso
                is_list(al_nth(1, M))) of
                true ->
                    Nm = string:lowercase(al_nth(1, M)),
                    Mark = case ((xa_list_len(M) =:= 6) andalso al_pairp(al_nth(5, M))) of
                        true -> xa_ref_chk_mark(Nm, al_nth(5, M));
                        false -> nil
                    end,
                    Refp = ((not (Mark =:= nil orelse Mark =:= [])) andalso (xa_ref_low(al_car(Mark)) =:= "refine")),
                    At1 = xa_avl_put(
                        Nm,
                        al_cons(case al_truthy(Refp) of
                            true -> al_cdr(Mark);
                            false -> nil
                        end, al_nth(4, M)),
                        At
                    ),
                    Ctgt = case al_truthy(Refp) of
                        true -> nil;
                        false -> case (not (Mark =:= nil orelse Mark =:= [])) of
                            true -> al_nth(1, Mark);
                            false -> xa_ref_plain_ctr_target(al_nth(4, M))
                        end
                    end,
                    xa_ref_foreign_raw(
                        al_cdr(Ifm),
                        At1,
                        case (Ctgt =:= nil orelse Ctgt =:= []) of
                            true -> Ct;
                            false -> xa_avl_put(Nm, Ctgt, Ct)
                        end
                    );
                false -> xa_ref_foreign_raw(al_cdr(Ifm), At, Ct)
            end
    end.

%% Container-alias table target an UNMARKED foreign alias contributes: its target when it is an alias name, a
%% nullable, container or record form carrying no inline refinement spec (an interface written before a sibling's
%% refined element alias was known keeps that name, so the importer still resolves it); else nil.
xa_ref_plain_ctr_target(Tgt) ->
    case (is_atom(Tgt) andalso (not (Tgt =:= nil orelse Tgt =:= [])) andalso (not (Tgt =:= true))) of
        true -> Tgt;
        false -> case (al_null(xa_ref_mark_top_type_p(Tgt)) orelse
            al_truthy(xa_ref_ctr_scan_p(Tgt)) orelse
            al_truthy(xa_rec_ref_scan_p(Tgt))) of
            true -> nil;
            false -> case al_null(xa_ref_mark_clean_p([Tgt], 0)) of
                true -> nil;
                false -> Tgt
            end
        end
    end.

%% Base-first refinement levels of foreign alias `nm`: its own serialized levels after those of the foreign alias
%% its target names, followed through plain and refined foreign aliases alike (an interface written before its
%% siblings were known keeps a chained base unexpanded); a cycle stops the walk for the alias validator to reject.
xa_ref_foreign_resolve(Nm, At, Seen, Acc) ->
    E = xa_sb_get_val(Nm, At),
    case ((E =:= nil orelse E =:= []) orelse (not al_null(xa_sb_has_p(Nm, Seen)))) of
        true -> Acc;
        false ->
            Acc1 = xa_append_fast(al_car(E), Acc),
            Tg = al_cdr(E),
            case (is_atom(Tg) andalso (not (Tg =:= nil orelse Tg =:= []))) of
                true -> xa_ref_foreign_resolve(xa_ref_low(Tg), At, xa_avl_put(Nm, true, Seen), Acc1);
                false -> Acc1
            end
    end.

%% Resolved foreign levels table over every name of the raw alias table, keeping the refined ones.
xa_ref_foreign_levels(Names, At, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Lvs = xa_ref_foreign_resolve(al_car(Names), At, nil, nil),
            xa_ref_foreign_levels(
                al_cdr(Names),
                At,
                case (Lvs =:= nil orelse Lvs =:= []) of
                    true -> Acc;
                    false -> xa_avl_put(al_car(Names), Lvs, Acc)
                end
            )
    end.

%% Foreign refinement tables `(levels-table . container-table)` seeded from the sibling interface metas `ifm`,
%% validating every serialized mark; nil tables when no sibling publishes a refinement.
xa_ref_foreign_tabs(Ifm, Lt, Ct) ->
    Raw = xa_ref_foreign_raw(Ifm, nil, Ct),
    At = al_car(Raw),
    al_cons(case (At =:= nil orelse At =:= []) of
    true -> Lt;
    false -> xa_ref_foreign_levels(xa_avl_keys_stk([At], nil), At, Lt)
end, al_cdr(Raw)).

%% Copies every foreign alias's levels into the resolved table unless the unit resolved that name itself.
xa_ref_add_foreign(Names, Lt, Rtab) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Rtab;
        false ->
            xa_ref_add_foreign(
                al_cdr(Names),
                Lt,
                case al_null(xa_sb_has_p(al_car(Names), Rtab)) of
                    true -> xa_avl_put(al_car(Names), xa_sb_get_val(al_car(Names), Lt), Rtab);
                    false -> Rtab
                end
            )
    end.

%% Foreign container-alias table entries (every non-record target of the foreign table `ct`).
xa_ref_foreign_ctr_aliases(Ct, Tnames) ->
    xa_ref_foreign_split(xa_avl_keys_stk([Ct], nil), Ct, nil, Tnames, nil).

%% Record alias table seeded with the record-form targets of the foreign table `ct`.
xa_ref_foreign_rec_aliases(Ct, Ratab) ->
    xa_ref_foreign_split(xa_avl_keys_stk([Ct], nil), Ct, true, nil, Ratab).

%% Worker of the two foreign splits: copies the record-form targets when `rec-p`, every other accepted target
%% otherwise, keeping an entry the unit already declares.
xa_ref_foreign_split(Names, Ct, RecP, Tnames, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Tg = xa_sb_get_val(al_car(Names), Ct),
            Isrec = xa_rec_type_p(Tg),
            Take = case al_null(xa_sb_has_p(al_car(Names), Acc)) of
                true ->
                    case al_truthy(RecP) of
                        true -> Isrec;
                        false ->
                            case (Isrec =:= nil orelse Isrec =:= []) of
                                true ->
                                    xa_ref_talias_target_p(Tg, Tnames);
                                false -> nil
                            end
                    end;
                false -> nil
            end,
            xa_ref_foreign_split(
                al_cdr(Names),
                Ct,
                RecP,
                Tnames,
                case al_truthy(Take) of
                    true -> xa_avl_put(al_car(Names), Tg, Acc);
                    false -> Acc
                end
            )
    end.

%% Builds `(rtab tnames)` for a unit seeded with the foreign tables `ft`: local refined aliases (a local alias whose
%% chain reaches a foreign refined alias inherits its levels), foreign refined aliases, record aliases, and local
%% plus foreign container aliases.
xa_ref_build_tabs(Forms, Ft) ->
    Tnames = xa_ref_collect_tnames(Forms, nil),
    Col = xa_ref_collect_refs(Forms, Tnames, nil, nil, nil),
    Lt = al_car(Ft),
    Tab = case (Lt =:= nil orelse Lt =:= []) of
        true -> al_nth(0, Col);
        false -> xa_avl_put(" ?foreign", Lt, al_nth(0, Col))
    end,
    Rtab00 = xa_ref_resolve_all(al_nth(2, Col), Tab, al_nth(1, Col), nil),
    Rtab0 = case (Lt =:= nil orelse Lt =:= []) of
        true -> Rtab00;
        false -> xa_ref_add_foreign(xa_avl_keys_stk([Lt], nil), Lt, Rtab00)
    end,
    Ratab = xa_ref_foreign_rec_aliases(al_cdr(Ft), xa_rec_collect_aliases(Forms, nil)),
    Ctab0 = xa_ref_collect_ctr_aliases(Forms, Tnames, xa_ref_foreign_ctr_aliases(al_cdr(Ft), Tnames)),
    Ctab = case (Ctab0 =:= nil orelse Ctab0 =:= []) of
        true -> nil;
        false -> xa_ref_ctr_prune(xa_avl_keys_stk([Ctab0], nil), Ctab0, nil)
    end,
    Rtab1 = case (Ratab =:= nil orelse Ratab =:= []) of
        true -> Rtab0;
        false -> xa_avl_put(" ?recalias", Ratab, Rtab0)
    end,
    Rtab = case (Ctab =:= nil orelse Ctab =:= []) of
        true -> Rtab1;
        false -> xa_avl_put(" ?ctralias", Ctab, Rtab1)
    end,
    _Self = xa_ref_chk_no_self(al_nth(2, Col), Rtab),
    _Tfv = xa_ref_fv_chk_type_forms(Forms, Tnames),
    [Rtab, Tnames].

%% Runs the free-variable check over the inline refinement specs nested inside every compound `(type Name T)` target
%% (container elements, `(? ...)`, record fields): an alias is expanded at every use site, so such a predicate may
%% name only its own binder and functions, exactly like a top-level refined alias.
xa_ref_fv_chk_type_forms(Forms, Tnames) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Forms)) andalso
            is_atom(al_car(al_car(Forms))) andalso
            (xa_ref_low(al_car(al_car(Forms))) =:= "type") andalso
            al_truthy(xa_proper_list_p(al_car(Forms))) andalso
            (xa_list_len(al_car(Forms)) =:= 3) andalso
            al_pairp(al_nth(2, al_car(Forms))) andalso
            (not (xa_ref_spec_kind(al_nth(2, al_car(Forms)), Tnames, nil) =:= 2))) of
            true -> _C = xa_ref_fv_chk_type(
                [al_nth(2, al_car(Forms))],
                Tnames,
                ("type " ++ al_str(al_nth(1, al_car(Forms)))),
                0
            ),
            xa_ref_fv_chk_type_forms(al_cdr(Forms), Tnames);
            false -> xa_ref_fv_chk_type_forms(al_cdr(Forms), Tnames)
        end
    end.

%% Worklist worker of `xa-ref-fv-chk-type-forms` over one target's type nodes, bounded by a node budget.
xa_ref_fv_chk_type(Stk, Tnames, Ctx, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 4096)) of
        true -> true;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null(case (is_list(X) andalso X =/= []) of true -> xa_proper_list_p(X); false -> nil end) of
                true -> xa_ref_fv_chk_type(Rem, Tnames, Ctx, (N + 1));
                false -> case (not al_null(xa_ref_ctr_parts(X, Tnames))) of
                    true -> xa_ref_fv_chk_type(xa_append_fast(al_cdr(X), Rem), Tnames, Ctx, (N + 1));
                    false -> case ((xa_list_len(X) =:= 2) andalso al_truthy(xa_rec_sym_is_p(al_car(X), "?"))) of
                        true -> xa_ref_fv_chk_type(al_cons(al_nth(1, X), Rem), Tnames, Ctx, (N + 1));
                        false -> case al_truthy(xa_rec_type_p(X)) of
                            true -> xa_ref_fv_chk_type(xa_rec_ref_scan_items(al_cdr(X), Rem), Tnames, Ctx, (N + 1));
                            false -> case (xa_ref_spec_kind(X, Tnames, nil) =:= 2) of
                                true -> _F = xa_ref_fv_chk_preds(al_cdr(al_cdr(X)), al_nth(1, X), Ctx),
                                xa_ref_fv_chk_type(Rem, Tnames, Ctx, (N + 1));
                                false -> xa_ref_fv_chk_type(Rem, Tnames, Ctx, (N + 1))
                            end
                        end
                    end
                end
            end
    end.

%% Slot-5 mark the unit publishes for its own alias `nm`: `(refine lv ...)` when it resolves to refinement levels
%% (refined, chained, or a plain alias of a refined one), `(ctr T)` with `T` the raw container (or `(? container)`)
%% a container-alias chain ends at, or the raw record form of a record alias, when it carries a refinement; else nil.
xa_ref_own_mark(Nm, Rtab, Tnames) ->
    Lvs = xa_sb_get_val(Nm, Rtab),
    Ctgt = xa_sb_get_val(Nm, xa_sb_get_val(" ?ctralias", Rtab)),
    Cfin = case (Ctgt =:= nil orelse Ctgt =:= []) of
        true -> nil;
        false -> xa_ref_ctr_final_form(Ctgt, Rtab)
    end,
    Rtgt = xa_rec_refine_target(al_sym(Nm), xa_sb_get_val(" ?recalias", Rtab)),
    case (not (Lvs =:= nil orelse Lvs =:= [])) of
        true -> al_cons(refine, Lvs);
        false -> case ((not (Cfin =:= nil orelse Cfin =:= [])) andalso
            (not (al_car(xa_ref_ctr_parts(al_car(xa_ref_unwrap_opt(Cfin, 0)), Tnames)) =:= "uniq")) andalso
            (not al_null(xa_ref_type_pred(Cfin, '__xa_re', Rtab, Tnames, nil, ("type " ++ Nm))))) of
            true -> [ctr, Cfin];
            false -> case ((not (Rtgt =:= nil orelse Rtgt =:= [])) andalso
                (not al_null(xa_rec_refine_pred(
                    Rtgt,
                    '__xa_re',
                    Rtab,
                    Tnames,
                    nil,
                    ("type " ++ Nm),
                    xa_sb_get_val(" ?recalias", Rtab)
                )))) of
                true -> [ctr, Rtgt];
                false -> nil
            end
        end
    end.

%% Raw form a container-alias chain ends at, keeping one `(? ...)` wrapper when any link is nullable: the container
%% form, `(? container)` or `(? Name)` (a nullable refined alias) a `(ctr T)` mark publishes, or nil otherwise.
xa_ref_ctr_final_form(Tgt, Rtab) ->
    Fin = xa_ref_ctab_final(Tgt, Rtab, 0),
    Opt = xa_ref_ctab_opt_p(Tgt, Rtab, 0),
    case (al_truthy(Opt) andalso is_atom(Fin) andalso (not (Fin =:= nil orelse Fin =:= []))) of
        true -> ['?', Fin];
        false -> case al_null(xa_ref_ctr_parts(Fin, nil)) of
            true -> nil;
            false -> case al_truthy(Opt) of
                true -> ['?', Fin];
                false -> Fin
            end
        end
    end.

%% True when some link of a container-alias chain from `t0` is a nullable `(? ...)`.
xa_ref_ctab_opt_p(T0, Rtab, N) ->
    case (N > 32) of
        true -> nil;
        false -> case (al_cdr(xa_ref_unwrap_opt(T0, 0)) > 0) of
            true -> true;
            false -> case (is_atom(T0) andalso (not (T0 =:= nil orelse T0 =:= []))) of
                true -> Tgt = xa_sb_get_val(xa_ref_low(T0), xa_sb_get_val(" ?ctralias", Rtab)),
                case (Tgt =:= nil orelse Tgt =:= []) of
                    true -> nil;
                    false -> xa_ref_ctab_opt_p(Tgt, Rtab, (N + 1))
                end;
                false -> nil
            end
        end
    end.

%% Marks of the unit's own `(type Name ...)` aliases as a table name -> mark, read from the RAW forms (the
%% desugaring rewrites refined aliases into plain ones) under the foreign tables of `ifm`.
xa_ref_export_marks(Forms0, Ifm) ->
    Ft = xa_ref_foreign_tabs(Ifm, nil, nil),
    case (al_null(al_car(Ft)) andalso
        al_null(al_cdr(Ft)) andalso
        al_null(xa_ref_needs_top_p(Forms0)) andalso
        al_null(xa_ref_collect_ctr_aliases(Forms0, nil, nil))) of
        true -> nil;
        false ->
            Bt = xa_ref_build_tabs(Forms0, Ft),
            xa_ref_export_loop(Forms0, al_nth(0, Bt), al_nth(1, Bt), nil)
    end.

%% Worker of `xa-ref-export-marks`.
xa_ref_export_loop(Forms, Rtab, Tnames, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (xa_ref_low(al_car(F)) =:= "type") andalso
                al_truthy(xa_proper_list_p(F)) andalso
                (xa_list_len(F) =:= 3)) of
                true ->
                    Nm = string:lowercase(al_nth(0, xa_parse_type_hdr(al_nth(1, F), "Type error"))),
                    Mk = xa_ref_own_mark(Nm, Rtab, Tnames),
                    xa_ref_export_loop(
                        al_cdr(Forms),
                        Rtab,
                        Tnames,
                        case (Mk =:= nil orelse Mk =:= []) of
                            true -> Acc;
                            false -> xa_avl_put(Nm, Mk, Acc)
                        end
                    );
                false -> xa_ref_export_loop(al_cdr(Forms), Rtab, Tnames, Acc)
            end
    end.

%% Builds the always-on parameter check a refined `lambda` binder lowers to. A lambda already validates its
%% declared parameter types at run time, so its refinement is checked the same way rather than being skipped.
xa_ref_lam_guard(Nm, Pred) ->
    [
        'if',
        Pred,
        nil,
        ['__xa_b_error', ("Type error: lambda parameter " ++ (al_str(Nm) ++ " failed refinement check"))]
    ].

%% Collects the guard statements of a refined lambda parameter list and the de-refined parameter list itself,
%% returning `(params . guards)`. The reserved element binder of a generated element-check lambda is kept as is:
%% its predicate is the lambda's whole body already.
xa_ref_lam_params(Ps, Rtab, Tnames, Pacc, Gacc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(lists:reverse(Pacc), lists:reverse(Gacc));
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> al_cons(xa_rev_prepend(Pacc, Ps), lists:reverse(Gacc));
            false -> case (al_pairp(al_car(Ps)) andalso (al_car(al_car(Ps)) =:= xa_ref_el_var())) of
                true -> xa_ref_lam_params(al_cdr(Ps), Rtab, Tnames, al_cons(al_car(Ps), Pacc), Gacc);
                false -> P = al_car(Ps),
                Np = xa_ref_rw_binder(P, Rtab, Tnames, nil, "lambda"),
                case (al_null((is_list(Np) andalso Np =/= [])) orelse
                    al_null(al_pairp(al_cdr(Np))) orelse
                    al_null(al_pairp(al_cdr(al_cdr(Np))))) of
                    true -> xa_ref_lam_params(al_cdr(Ps), Rtab, Tnames, al_cons(P, Pacc), Gacc);
                    false ->
                        xa_ref_lam_params(
                            al_cdr(Ps),
                            Rtab,
                            Tnames,
                            al_cons([al_car(Np), al_nth(1, Np)], Pacc),
                            al_cons(xa_ref_lam_guard(al_car(Np), al_nth(2, Np)), Gacc)
                        )
                end
            end
        end
    end.

%% True for a plausible `lambda` parameter list: every entry is a bare symbol or a `(name T [pred])` spec. It
%% keeps a `case` clause keyed on the bare symbol `lambda` from being rewritten as a lambda form.
xa_ref_lam_plist_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> case (is_atom(al_car(Ps)) andalso (not al_null(al_car(Ps)))) of
                true -> xa_ref_lam_plist_p(al_cdr(Ps));
                false -> case (al_pairp(al_car(Ps)) andalso
                    al_truthy(xa_proper_list_p(al_car(Ps))) andalso
                    is_atom(al_car(al_car(Ps))) andalso
                    (not al_null(al_car(al_car(Ps)))) andalso
                    al_pairp(al_cdr(al_car(Ps))) andalso
                    (xa_list_len(al_car(Ps)) =< 3)) of
                    true -> xa_ref_lam_plist_p(al_cdr(Ps));
                    false -> nil
                end
            end
        end
    end.

%% True when `x` is a `lambda` form whose parameter list may carry a refined binder. A null parameter list
%% counts: `(lambda () -> Port 0)` carries no refined binder but still declares a refined RETURN, and
%% rejecting the form here left that return unenforced.
xa_ref_lam_form_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case is_atom(al_car(X)) of
                true ->
                    case (xa_ref_low(al_car(X)) =:= "lambda") of
                        true ->
                            case al_pairp(al_cdr(X)) of
                                true ->
                                    case al_null(al_nth(1, X)) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case al_pairp(al_nth(1, X)) of true -> xa_ref_lam_plist_p(al_nth(1, X)); false -> nil end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Wraps a refined `lambda` return in its always-on check, mirroring how a lambda already validates its
%% declared return type at run time.
xa_ref_lam_ret_guard(Body, Pred) ->
    [
        'let',
        [['__xa_lrr', xa_mac_mk_progn(Body)]],
        ['if', Pred, '__xa_lrr', ['__xa_b_error', "Type error: lambda return failed refinement check"]]
    ].

%% Base type and predicate of a `lambda` return annotation. Besides the inline spec `xa-ref-type-pred`
%% reads, it accepts the two-element `(T pred)` form a `def` return already accepts (`T` a refined alias, a
%% container alias or a refined container), so
%% `-> (Port (>= result 80))` enforces the alias range and the inline bound together instead of dropping
%% both. The inline predicate names its value `result`, exactly as on a `def`.
xa_ref_lam_ret_pred(Rawret, Rtab, Tnames) ->
    R = xa_ref_type_pred(Rawret, '__xa_lrr', Rtab, Tnames, nil, "lambda"),
    case (not (R =:= nil orelse R =:= [])) of
        true -> R;
        false -> case al_null(case (is_list(Rawret) andalso Rawret =/= []) of
            true ->
                case al_truthy(xa_proper_list_p(Rawret)) of
                    true ->
                        ((xa_list_len(Rawret) =:= 2) andalso (not al_null(al_car(Rawret))));
                    false -> nil
                end;
            false -> nil
        end) of
            true -> nil;
            false -> R2 = xa_ref_type_pred(al_car(Rawret), '__xa_lrr', Rtab, Tnames, nil, "lambda"),
            case (R2 =:= nil orelse R2 =:= []) of
                true -> nil;
                false -> al_cons(al_car(R2), xa_ref_conj(al_cdr(R2), xa_ref_bind_pred(al_nth(1, Rawret), result, '__xa_lrr')))
            end
        end
    end.

%% Rewrites one `lambda`: strips refinements off its parameters and its return type and attaches their run-time
%% checks, leaving the capability annotation in place.
xa_ref_rw_lam(X, Rtab, Tnames) ->
    R = xa_ref_lam_params(al_nth(1, X), Rtab, Tnames, nil, nil),
    Gs = al_cdr(R),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(X))),
    Rr = case al_truthy(al_nth(0, Sig)) of
        true -> xa_ref_lam_ret_pred(al_nth(1, Sig), Rtab, Tnames);
        false -> nil
    end,
    case ((Gs =:= nil orelse Gs =:= []) andalso (Rr =:= nil orelse Rr =:= [])) of
        true -> X;
        false ->
            Body0 = case (Rr =:= nil orelse Rr =:= []) of
                true -> al_nth(4, Sig);
                false -> [xa_ref_lam_ret_guard(al_nth(4, Sig), al_cdr(Rr))]
            end,
            Body = xa_append_fast(Gs, Body0),
            Withcap = case al_truthy(al_nth(2, Sig)) of
                true -> al_cons(al_nth(3, Sig), Body);
                false -> Body
            end,
            Rett = case (Rr =:= nil orelse Rr =:= []) of
                true -> al_nth(1, Sig);
                false -> al_car(Rr)
            end,
            Tail = case al_truthy(al_nth(0, Sig)) of
                true -> ['->' | al_cons(Rett, Withcap)];
                false -> Withcap
            end,
            [al_car(X) | al_cons(al_car(R), Tail)]
    end.

%% Builds one contract-assertion marker for a refined `let`/`let*`/`bind` binder, lowered to an `if`/`__xa_contract_fail`
%% check under `--check-contracts` and erased to `nil` otherwise.
xa_ref_mk_assert(Pred, Who, Nm) ->
    [
        '__xa_contract_assert',
        Pred,
        ("Contract violation: " ++ (Who ++ (" binder " ++ (al_str(Nm) ++ " failed refinement check"))))
    ].

%% Rewrites one parallel `let`/`par-let` binding list, checking each refined binding inside its own initializer
%% expression `(let (((nm Base) init)) (__xa_contract_assert ...) nm)` so parallel sibling bindings cannot
%% capture top-level function calls in the refinement predicate. Returns `(rewritten-bnds . changed-p)`.
xa_ref_rw_let_bnds(Bnds, Who, Rtab, Tnames, Bacc, Chg) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> al_cons(lists:reverse(Bacc), Chg);
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso
                al_truthy(xa_proper_list_p(B)) andalso
                (xa_list_len(B) =:= 2) andalso
                al_pairp(al_car(B)) andalso
                al_truthy(xa_proper_list_p(al_car(B))) andalso
                (xa_list_len(al_car(B)) =:= 2) andalso
                is_atom(al_car(al_car(B))) andalso
                (not al_null(al_car(al_car(B))))) of
                true ->
                    Nm = al_car(al_car(B)),
                    R = xa_ref_type_pred(al_nth(1, al_car(B)), Nm, Rtab, Tnames, nil, Who),
                    case (R =:= nil orelse R =:= []) of
                        true -> xa_ref_rw_let_bnds(al_cdr(Bnds), Who, Rtab, Tnames, al_cons(B, Bacc), Chg);
                        false ->
                            Wrapped = ['let', [[[Nm, al_car(R)], al_nth(1, B)]], xa_ref_mk_assert(al_cdr(R), Who, Nm), Nm],
                            xa_ref_rw_let_bnds(al_cdr(Bnds), Who, Rtab, Tnames, al_cons([[Nm, al_car(R)], Wrapped], Bacc), true)
                    end;
                false -> xa_ref_rw_let_bnds(al_cdr(Bnds), Who, Rtab, Tnames, al_cons(B, Bacc), Chg)
            end
    end.

%% Wraps sequential `let*` bindings from right to left so each refined binder's assertion runs immediately after
%% its own binding, before any subsequent initializer can read it.
xa_ref_fold_letstar(Rbnds, Body, Rtab, Tnames) ->
    case (Rbnds =:= nil orelse Rbnds =:= []) of
        true -> Body;
        false ->
            B = al_car(Rbnds),
            G = case ((is_list(B) andalso B =/= []) andalso
                al_truthy(xa_proper_list_p(B)) andalso
                (xa_list_len(B) =:= 2) andalso
                al_pairp(al_car(B)) andalso
                al_truthy(xa_proper_list_p(al_car(B))) andalso
                (xa_list_len(al_car(B)) =:= 2) andalso
                is_atom(al_car(al_car(B))) andalso
                (not al_null(al_car(al_car(B))))) of
                true ->
                    Nm = al_car(al_car(B)),
                    R = xa_ref_type_pred(al_nth(1, al_car(B)), Nm, Rtab, Tnames, nil, "let*"),
                    case (R =:= nil orelse R =:= []) of
                        true -> nil;
                        false -> al_cons([[Nm, al_car(R)], al_nth(1, B)], xa_ref_mk_assert(al_cdr(R), "let*", Nm))
                    end;
                false -> nil
            end,
            Nb = case (G =:= nil orelse G =:= []) of
                true -> B;
                false -> al_car(G)
            end,
            Nbody = case (G =:= nil orelse G =:= []) of
                true -> [['let' | al_cons([Nb], Body)]];
                false -> [['let' | [[Nb] | al_cons(al_cdr(G), Body)]]]
            end,
            xa_ref_fold_letstar(al_cdr(Rbnds), Nbody, Rtab, Tnames)
    end.

%% Rewrites a `let`, `let*`, or `par-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
xa_ref_rw_let_form(Node, Hn, Rtab, Tnames) ->
    case (al_null(xa_proper_list_p(Node)) orelse
        (xa_list_len(Node) < 3) orelse
        al_null(al_pairp(al_nth(1, Node))) orelse
        al_null(xa_proper_list_p(al_nth(1, Node)))) of
        true -> Node;
        false ->
            R = xa_ref_rw_let_bnds(al_nth(1, Node), Hn, Rtab, Tnames, nil, nil),
            case al_null(al_cdr(R)) of
                true -> Node;
                false -> case (Hn =:= "let*") of
                    true -> al_car(xa_ref_fold_letstar(lists:reverse(al_nth(1, Node)), al_cdr(al_cdr(Node)), Rtab, Tnames));
                    false -> [al_car(Node) | al_cons(al_car(R), al_cdr(al_cdr(Node)))]
                end
            end
    end.

%% Rewrites a `bind`/`mv-let` binder list, returning `(rewritten-vars . guards)`.
xa_ref_rw_bind_vars(Vars, Who, Rtab, Tnames, Vacc, Gacc) ->
    case al_null((is_list(Vars) andalso Vars =/= [])) of
        true -> al_cons(lists:reverse(Vacc), lists:reverse(Gacc));
        false ->
            V = al_car(Vars),
            case ((is_list(V) andalso V =/= []) andalso
                al_truthy(xa_proper_list_p(V)) andalso
                (xa_list_len(V) =:= 2) andalso
                is_atom(al_car(V)) andalso
                (not al_null(al_car(V)))) of
                true ->
                    Nm = al_car(V),
                    R = xa_ref_type_pred(al_nth(1, V), Nm, Rtab, Tnames, nil, Who),
                    case (R =:= nil orelse R =:= []) of
                        true -> xa_ref_rw_bind_vars(al_cdr(Vars), Who, Rtab, Tnames, al_cons(V, Vacc), Gacc);
                        false ->
                            xa_ref_rw_bind_vars(
                                al_cdr(Vars),
                                Who,
                                Rtab,
                                Tnames,
                                al_cons([Nm, al_car(R)], Vacc),
                                al_cons(xa_ref_mk_assert(al_cdr(R), Who, Nm), Gacc)
                            )
                    end;
                false -> xa_ref_rw_bind_vars(al_cdr(Vars), Who, Rtab, Tnames, al_cons(V, Vacc), Gacc)
            end
    end.

%% Rewrites a `bind` or `mv-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
xa_ref_rw_bind_form(Node, Hn, Rtab, Tnames) ->
    case (al_null(xa_proper_list_p(Node)) orelse
        (xa_list_len(Node) < 4) orelse
        al_null(al_pairp(al_nth(1, Node))) orelse
        al_null(xa_proper_list_p(al_nth(1, Node)))) of
        true -> Node;
        false ->
            R = xa_ref_rw_bind_vars(al_nth(1, Node), Hn, Rtab, Tnames, nil, nil),
            case al_null(al_cdr(R)) of
                true -> Node;
                false -> [al_car(Node) | [al_car(R) | al_cons(al_nth(2, Node), xa_append_fast(al_cdr(R), al_cdr(al_cdr(al_cdr(Node)))))]]
            end
    end.

%% Rewrites a rebuilt node when it is a `lambda` or a refined `let`/`let*`/`par-let`/`bind`/`mv-let`, after its
%% own children are done, so guards this pass synthesizes are never walked again.
xa_ref_lam_fix(Node, Rtab, Tnames) ->
    case al_truthy(xa_ref_lam_form_p(Node)) of
        true -> xa_ref_rw_lam(Node, Rtab, Tnames);
        false -> case ((is_list(Node) andalso Node =/= []) andalso is_atom(al_car(Node))) of
            true -> Hn = xa_ref_low(al_car(Node)),
            case al_truthy(xa_str_in(Hn, "let", "let*", "par-let")) of
                true -> xa_ref_rw_let_form(Node, Hn, Rtab, Tnames);
                false -> case al_truthy(xa_str_in(Hn, "bind", "mv-let")) of
                    true -> xa_ref_rw_bind_form(Node, Hn, Rtab, Tnames);
                    false -> Node
                end
            end;
            false -> Node
        end
    end.

%% Explicit-stack post-order walk rewriting every `lambda` and refined `let`/`bind` reachable in an expression
%% tree, skipping quoted and quasiquoted data/templates.
xa_ref_lam_eval(X, Rtab, Tnames, Kstk) ->
    case al_null((is_list(X) andalso X =/= [])) of
        true -> xa_ref_lam_cont(X, Rtab, Tnames, Kstk);
        false -> case (is_atom(al_car(X)) andalso al_truthy(xa_str_in(xa_ref_low(al_car(X)), "quote", "quasiquote"))) of
            true -> xa_ref_lam_cont(X, Rtab, Tnames, Kstk);
            false -> xa_ref_lam_eval(al_car(X), Rtab, Tnames, al_cons([0, al_cdr(X)], Kstk))
        end
    end.

%% Continuation machine of `xa-ref-lam-eval` rebuilding each visited cons cell and rewriting completed lambdas.
xa_ref_lam_cont(Val, Rtab, Tnames, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            case (al_car(Fr) =:= 0) of
                true -> xa_ref_lam_eval(al_nth(1, Fr), Rtab, Tnames, al_cons([1, Val], Rem));
                false -> xa_ref_lam_cont(xa_ref_lam_fix(al_cons(al_nth(1, Fr), Val), Rtab, Tnames), Rtab, Tnames, Rem)
            end
    end.

%% Rewrites refined `lambda` binders across every top-level form of the unit.
xa_ref_rw_lams(Forms, Rtab, Tnames, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_ref_rw_lams(
                al_cdr(Forms),
                Rtab,
                Tnames,
                al_cons(xa_ref_lam_eval(al_car(Forms), Rtab, Tnames, nil), Acc)
            )
    end.

%% True for the definition heads whose signature carries refinable parameters and return types.
xa_ref_def_head_p(Hn) ->
    xa_str_in(Hn, "def", "def-", "defun", "defun-local").

%% True when `ty` could be a refinement spec `(Base b pred ...)` (never false-negative: matches every form for which
%% `xa-ref-spec-kind` returns 1 or 2, while rejecting plain compound types like `(map K V)`, `(pair A B)` and `(fn ...)`).
xa_ref_spec_maybe_p(Ty) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(Ty)) of
                true ->
                    case (xa_list_len(Ty) >= 3) of
                        true ->
                            case is_atom(al_car(Ty)) of
                                true ->
                                    case (not al_null(al_car(Ty))) of
                                        true ->
                                            case al_truthy(begin
                                                S = xa_ref_low(al_car(Ty)),
                                                ((al_len(S) > 0) andalso (not (al_at(S, 0) =:= 33)) andalso al_null(xa_ref_param_head_p(S)))
                                            end) of
                                                true ->
                                                    xa_ref_preds_shape_p(al_cdr(al_cdr(Ty)));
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

%% Explicit-stack check: true when any type on `stk` may hold an inline refinement spec (directly, inside `values`,
%% `?`, `or`, a record field or a container element). Conservatively returns `t` if the node budget is exceeded.
xa_ref_ty_refined_loop(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case (N > 4096) of
            true -> true;
            false -> Ty = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xa_proper_list_p(Ty)))) of
                true -> xa_ref_ty_refined_loop(Rem, (N + 1));
                false -> case al_truthy(xa_ref_spec_maybe_p(Ty)) of
                    true -> true;
                    false -> case (is_atom(al_car(Ty)) andalso al_truthy(xa_str_in(xa_ref_low(al_car(Ty)), "values", "or", "?"))) of
                        true -> xa_ref_ty_refined_loop(xa_append_fast(al_cdr(Ty), Rem), (N + 1));
                        false -> case (al_truthy(xa_rec_ref_scan_p(Ty)) orelse al_truthy(xa_ref_ctr_scan_p(Ty))) of
                            true -> true;
                            false -> xa_ref_ty_refined_loop(Rem, (N + 1))
                        end
                    end
                end
            end
        end
    end.

%% True when raw type `ty` may hold an inline refinement spec at any depth.
xa_ref_ty_refined_p(Ty) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            xa_ref_ty_refined_loop([Ty], 0);
        false -> nil
    end.

%% True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
%% without refined aliases still need the pass.
xa_ref_binders_refined_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_pairp(al_cdr(al_car(Ps))) andalso
            al_truthy(xa_ref_ty_refined_p(al_nth(1, al_car(Ps))))) of
            true -> true;
            false -> xa_ref_binders_refined_p(al_cdr(Ps))
        end
    end.

%% True when a `lambda` parameter list carries refinement syntax: a nested inline spec on a binder type or an
%% inline predicate written directly on the binder (`(x Port (> x 1023))`, `(x i64 strict)`).
xa_ref_lam_binders_need_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_truthy(xa_proper_list_p(al_car(Ps))) andalso
            (xa_list_len(al_car(Ps)) =:= 3) andalso
            is_atom(al_car(al_car(Ps)))) of
            true -> true;
            false -> case al_truthy(xa_ref_binders_refined_p([al_car(Ps)])) of
                true -> true;
                false -> xa_ref_lam_binders_need_p(al_cdr(Ps))
            end
        end
    end.

%% Shape view of a `lambda` parameter list for the pre-macro check: an inline predicate written directly on a
%% binder (`(x T pred)`) is dropped so the binder is checked like `(x T)`; the refinement pass rewrites the
%% predicate into the lambda's always-on entry check later. Every other entry, and an improper tail, is kept.
xa_ref_lam_strip_preds(Ps) ->
    xa_ref_lam_strip_loop(Ps, nil).

%% Worker of `xa-ref-lam-strip-preds`.
xa_ref_lam_strip_loop(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> xa_rev_prepend(Acc, Ps);
            false -> case (al_pairp(al_car(Ps)) andalso
                al_truthy(xa_proper_list_p(al_car(Ps))) andalso
                (xa_list_len(al_car(Ps)) =:= 3) andalso
                is_atom(al_car(al_car(Ps)))) of
                true -> xa_ref_lam_strip_loop(al_cdr(Ps), al_cons([al_car(al_car(Ps)), al_nth(1, al_car(Ps))], Acc));
                false -> xa_ref_lam_strip_loop(al_cdr(Ps), al_cons(al_car(Ps), Acc))
            end
        end
    end.

%% True when any variant of a `data` form nests an inline refined field spec.
xa_ref_vars_refined_p(Vs) ->
    case al_null((is_list(Vs) andalso Vs =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Vs)) andalso al_truthy(xa_ref_binders_refined_p(al_cdr(al_car(Vs))))) of
            true -> true;
            false -> xa_ref_vars_refined_p(al_cdr(Vs))
        end
    end.

%% True when a definition's `->` return annotation nests an inline refinement spec (also on a record field).
xa_ref_ret_refined_p(Rest) ->
    Sig = xa_split_defun_sig(Rest),
    case al_truthy(al_nth(0, Sig)) of true -> xa_ref_ty_refined_p(al_nth(1, Sig)); false -> nil end.

%% Shallow scan of the unit's top-level declarations for refinement syntax: a refined alias, struct, ADT, or
%% a refined parameter or return on a definition.
xa_ref_needs_top_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case (al_null((is_list(F) andalso F =/= [])) orelse
                al_null(is_atom(al_car(F))) orelse
                al_null(al_pairp(al_cdr(F)))) of
                true -> xa_ref_needs_top_p(al_cdr(Forms));
                false ->
                    Hn = xa_ref_low(al_car(F)),
                    case ((Hn =:= "type") andalso
                        al_truthy(xa_proper_list_p(F)) andalso
                        (xa_list_len(F) =:= 3) andalso
                        al_truthy(xa_ref_ty_refined_p(al_nth(2, F)))) of
                        true -> true;
                        false -> case (al_truthy(xa_str_in(Hn, "struct", "defstruct")) andalso
                            al_truthy(xa_ref_binders_refined_p(al_cdr(al_cdr(F))))) of
                            true -> true;
                            false -> case ((Hn =:= "data") andalso al_truthy(xa_ref_vars_refined_p(al_cdr(al_cdr(F))))) of
                                true -> true;
                                false -> case (al_truthy(xa_ref_def_head_p(Hn)) andalso
                                    al_pairp(al_cdr(al_cdr(F))) andalso
                                    (al_truthy(xa_ref_binders_refined_p(al_nth(2, F))) orelse
                                        al_truthy(xa_ref_ret_refined_p(al_cdr(al_cdr(al_cdr(F))))))) of
                                    true -> true;
                                    false -> xa_ref_needs_top_p(al_cdr(Forms))
                                end
                            end
                        end
                    end
            end
    end.

%% True when a `let` / `let*` / `par-let` binding list has a typed binder `((x T) init)` whose type nests an inline
%% refinement spec (directly, in a record field or in a container element).
xa_ref_let_bnds_refined_p(Bs) ->
    case al_null((is_list(Bs) andalso Bs =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Bs)) andalso
            al_truthy(xa_proper_list_p(al_car(Bs))) andalso
            (xa_list_len(al_car(Bs)) =:= 2) andalso
            al_pairp(al_car(al_car(Bs))) andalso
            is_atom(al_car(al_car(al_car(Bs)))) andalso
            al_truthy(xa_ref_binders_refined_p([al_car(al_car(Bs))]))) of
            true -> true;
            false -> xa_ref_let_bnds_refined_p(al_cdr(Bs))
        end
    end.

%% True when string `s` contains an ASCII uppercase letter from index `i` onward.
xa_ref_has_upper_p(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            C = al_at(S, I),
            ((C >= 65) andalso (C =< 90))
        end) of
            true -> true;
            false -> xa_ref_has_upper_p(S, al_wrap((I + 1)), N)
        end
    end.

%% Classifies a form head symbol for `xa-ref-lam-refined-p` without allocating on common lowercase symbols:
%% 1 quote/quasiquote, 2 lambda, 3 let/let*/par-let, 4 bind/mv-let, 0 other.
xa_ref_lam_head_kind(C) ->
    case ((C =:= nil orelse C =:= []) orelse (not is_atom(C))) of
        true -> 0;
        false -> case ((C =:= quote) orelse (C =:= quasiquote)) of
            true -> 1;
            false -> case (C =:= lambda) of
                true -> 2;
                false -> case ((C =:= 'let') orelse (C =:= 'let*') orelse (C =:= 'par-let')) of
                    true -> 3;
                    false -> case ((C =:= bind) orelse (C =:= 'mv-let')) of
                        true -> 4;
                        false -> S = al_str(C),
                        N = al_len(S),
                        case ((N >= 3) andalso (N =< 10) andalso al_truthy(xa_ref_has_upper_p(S, 0, N))) of
                            true ->
                                Hs = string:lowercase(S),
                                case al_truthy(xa_str_in(Hs, "quote", "quasiquote")) of
                                    true -> 1;
                                    false -> case (Hs =:= "lambda") of
                                        true -> 2;
                                        false -> case al_truthy(xa_str_in(Hs, "let", "let*", "par-let")) of
                                            true -> 3;
                                            false -> case al_truthy(xa_str_in(Hs, "bind", "mv-let")) of
                                                true -> 4;
                                                false -> 0
                                            end
                                        end
                                    end
                                end;
                            false -> 0
                        end
                    end
                end
            end
        end
    end.

%% Pushes every compound element (and improper pair tail) of list spine `xs` onto `rem`, never treating spine tails
%% as form heads.
xa_ref_lam_push_spine(Xs, Rem) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Rem;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> Rem;
            false -> case al_pairp(al_car(Xs)) of
                true -> xa_ref_lam_push_spine(al_cdr(Xs), al_cons(al_car(Xs), Rem));
                false -> xa_ref_lam_push_spine(al_cdr(Xs), Rem)
            end
        end
    end.

%% True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
%% return, or some typed `let` / `bind` binder carries one. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
%% inside a `lambda`, and only this deeper worklist scan sees it; without it the lambda pass never ran and
%% the refinement was silently dropped. Quoted data is skipped: it is not code.
xa_ref_lam_refined_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case al_null(al_pairp(al_car(Stk))) of
            true -> xa_ref_lam_refined_p(al_cdr(Stk));
            false -> X = al_car(Stk),
            Rem = al_cdr(Stk),
            Hk = xa_ref_lam_head_kind(al_car(X)),
            case (Hk =:= 1) of
                true -> xa_ref_lam_refined_p(Rem);
                false -> case ((Hk =:= 2) andalso
                    al_pairp(al_cdr(X)) andalso
                    al_pairp(al_cdr(al_cdr(X))) andalso
                    al_truthy(xa_ref_lam_plist_p(al_nth(1, X))) andalso
                    (al_truthy(xa_ref_lam_binders_need_p(al_nth(1, X))) orelse
                        al_truthy(xa_ref_ret_refined_p(al_cdr(al_cdr(X)))))) of
                    true -> true;
                    false -> case ((Hk =:= 3) andalso
                        al_pairp(al_cdr(X)) andalso
                        al_pairp(al_cdr(al_cdr(X))) andalso
                        al_truthy(xa_ref_let_bnds_refined_p(al_nth(1, X)))) of
                        true -> true;
                        false -> case ((Hk =:= 4) andalso
                            al_pairp(al_cdr(X)) andalso
                            al_pairp(al_cdr(al_cdr(X))) andalso
                            al_pairp(al_cdr(al_cdr(al_cdr(X)))) andalso
                            al_truthy(xa_ref_binders_refined_p(al_nth(1, X)))) of
                            true -> true;
                            false -> Rem1 = xa_ref_lam_push_spine(al_cdr(X), Rem),
                            xa_ref_lam_refined_p(
                                case al_pairp(al_car(X)) of
                                    true -> al_cons(al_car(X), Rem1);
                                    false -> Rem1
                                end
                            )
                        end
                    end
                end
            end
        end
    end.

%% Decides whether a unit uses any refinement syntax at all, so an ordinary program pays one top-level pass
%% and, only when that finds nothing, one read-only tree scan for inline `lambda` refinements.
xa_ref_needs_p(Forms) ->
    case al_null(xa_ref_needs_top_p(Forms)) of
        true -> xa_ref_lam_refined_p(Forms);
        false -> true
    end.

%% Rewrites all top-level declarations of the unit under the resolved refinement table.
xa_ref_rw_top(Forms, Rtab, Tnames, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case (al_null((is_list(F) andalso F =/= [])) orelse
                al_null(is_atom(al_car(F))) orelse
                al_null(al_pairp(al_cdr(F)))) of
                true -> xa_ref_rw_top(al_cdr(Forms), Rtab, Tnames, al_cons(F, Acc));
                false ->
                    Hn = xa_ref_low(al_car(F)),
                    case (Hn =:= "type") of
                        true -> xa_ref_rw_top(al_cdr(Forms), Rtab, Tnames, al_cons(xa_ref_rw_type_form(F, Tnames), Acc));
                        false -> case al_truthy(xa_str_in(Hn, "struct", "defstruct")) of
                            true -> xa_ref_rw_top(al_cdr(Forms), Rtab, Tnames, al_cons(xa_ref_rw_struct(F, Rtab, Tnames), Acc));
                            false -> case (Hn =:= "data") of
                                true -> xa_ref_rw_top(al_cdr(Forms), Rtab, Tnames, al_cons(xa_ref_rw_data(F, Rtab, Tnames), Acc));
                                false -> case (al_truthy(xa_ref_def_head_p(Hn)) andalso al_pairp(al_cdr(al_cdr(F)))) of
                                    true -> xa_ref_rw_top(al_cdr(Forms), Rtab, Tnames, al_cons(xa_ref_rw_def(F, Rtab, Tnames), Acc));
                                    false -> case al_truthy(xa_str_in(Hn, "impl", "trait")) of
                                        true -> xa_ref_rw_top(al_cdr(Forms), Rtab, Tnames, al_cons(xa_ref_rw_members(F, Rtab, Tnames, nil), Acc));
                                        false -> xa_ref_rw_top(al_cdr(Forms), Rtab, Tnames, al_cons(F, Acc))
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Scans a worklist for a symbol naming a refined alias, skipping quoted data and the level's own binder,
%% whose name may legitimately coincide with a declared alias (`(type P (i64 p (>= p 1)))` folds both to `p`).
xa_ref_names_alias_loop(Stk, Rtab, Skip) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case al_pairp(al_car(Stk)) of
            true -> X = al_car(Stk),
            case (is_atom(al_car(X)) andalso (xa_ref_low(al_car(X)) =:= "quote")) of
                true -> xa_ref_names_alias_loop(al_cdr(Stk), Rtab, Skip);
                false -> xa_ref_names_alias_loop([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))], Rtab, Skip)
            end;
            false -> case (is_atom(al_car(Stk)) andalso
                (not al_null(al_car(Stk))) andalso
                al_null((xa_ref_low(al_car(Stk)) =:= Skip)) andalso
                (not al_null(xa_sb_has_p(xa_ref_low(al_car(Stk)), Rtab)))) of
                true -> xa_ref_low(al_car(Stk));
                false -> xa_ref_names_alias_loop(al_cdr(Stk), Rtab, Skip)
            end
        end
    end.

%% Scans one resolved alias level by level, so each level's predicates are checked with that level's own
%% binder exempted; returns the offending alias name or nil.
xa_ref_self_hit_lvs(Lvs, Rtab) ->
    case (Lvs =:= nil orelse Lvs =:= []) of
        true -> nil;
        false ->
            Hit = xa_ref_names_alias_loop(al_cdr(al_car(Lvs)), Rtab, xa_ref_low(al_car(al_car(Lvs)))),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_ref_self_hit_lvs(al_cdr(Lvs), Rtab);
                false -> Hit
            end
    end.

%% Rejects a refinement predicate that names a refined alias. Such a predicate is only meaningful as an
%% annotation inside the predicate itself (a `lambda` binder, say), and expanding it would re-enter the very
%% alias being expanded, so it fails closed instead of growing without bound.
xa_ref_chk_no_self(Names, Rtab) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Nm = al_car(Names),
            Lvs = xa_sb_get_val(Nm, Rtab),
            Hit = xa_ref_self_hit_lvs(Lvs, Rtab),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_ref_chk_no_self(al_cdr(Names), Rtab);
                false -> error(("Type error: refinement predicate of " ++ (Nm ++ (" may not name the refined type alias " ++ Hit))))
            end
    end.

%% Rewrites one `trait` or `impl` member definition. Parameter refinements are desugared exactly as on a
%% top-level definition. A refined RETURN becomes a leading `ensures` instead of the `(T pred)` return slot:
%% the slot changes the member's declared return type, which both the trait/impl signature comparison and
%% the type-alias expander read verbatim (`-> Port` would turn into the type application `(Port pred)`),
%% while an `ensures` leaves the declared type byte-identical and reaches the same contract lowering. So
%% `(impl (HasPort Svc) (def get-port ((x Svc)) -> Port ...))` enforces `Port` under `--check-contracts`
%% exactly as the same definition does at top level.
xa_ref_rw_member_def(F, Rtab, Tnames) ->
    Hdr = al_nth(1, F),
    Tps = case (is_list(Hdr) andalso Hdr =/= []) of
        true -> al_nth(2, xa_parse_fn_hdr(Hdr, "Function error"));
        false -> nil
    end,
    Tpset = xa_str_list_to_avl(Tps, nil),
    Ctx = (xa_ref_low(al_car(F)) ++ (" " ++ al_str(xa_def_hdr_name(Hdr)))),
    Nps = xa_ref_rw_binders(al_nth(2, F), Rtab, Tnames, Tpset, Ctx, nil),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
    Hasret = al_nth(0, Sig),
    Rawret = case al_truthy(Hasret) of
        true -> al_nth(1, Sig);
        false -> nil
    end,
    Isvals = case al_truthy(Hasret) of true -> xa_ref_values_ret_p(Rawret); false -> nil end,
    Vr = case al_truthy(Isvals) of
        true -> xa_ref_rw_values_slots(al_cdr(Rawret), 0, Rtab, Tnames, Tpset, Ctx, nil, nil);
        false -> nil
    end,
    Nr = case (al_truthy(Hasret) andalso (Isvals =:= nil orelse Isvals =:= [])) of
        true -> xa_ref_rw_ret(Rawret, Rtab, Tnames, Tpset, Ctx);
        false -> nil
    end,
    Refined = case al_truthy(Hasret) of
        true ->
            case (Isvals =:= nil orelse Isvals =:= []) of
                true ->
                    case al_null((Nr =:= Rawret)) of
                        true ->
                            case (is_list(Nr) andalso Nr =/= []) of
                                true ->
                                    case al_truthy(xa_proper_list_p(Nr)) of true -> (xa_list_len(Nr) =:= 2); false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Wbody = xa_ref_wr_body(al_nth(4, Sig), al_nth(2, F), Rtab, Tnames, Tpset, Ctx),
    Body = case (al_truthy(Isvals) andalso (not al_null(al_cdr(Vr)))) of
        true -> xa_append_fast(al_cdr(Vr), Wbody);
        false -> case al_truthy(Refined) of
            true -> al_cons([ensures, al_nth(1, Nr)], Wbody);
            false -> Wbody
        end
    end,
    Withcap = case al_truthy(al_nth(2, Sig)) of
        true -> al_cons(al_nth(3, Sig), Body);
        false -> Body
    end,
    Nret = case al_truthy(Isvals) of
        true -> al_car(Vr);
        false -> case al_truthy(Refined) of
            true -> al_car(Nr);
            false -> Rawret
        end
    end,
    Nrest = case al_truthy(Hasret) of
        true -> ['->' | al_cons(Nret, Withcap)];
        false -> Withcap
    end,
    [al_car(F) | [Hdr | al_cons(Nps, Nrest)]].

%% Rewrites the member definitions of a `trait` or `impl` body, so an `impl` method and a trait default method
%% carry the same synthesized contracts a top-level definition does, parameters and return alike.
xa_ref_rw_members(F, Rtab, Tnames, Acc) ->
    case (F =:= nil orelse F =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_car(F),
            xa_ref_rw_members(
                al_cdr(F),
                Rtab,
                Tnames,
                al_cons(case ((is_list(M) andalso M =/= []) andalso
                    is_atom(al_car(M)) andalso
                    al_truthy(xa_ref_def_head_p(xa_ref_low(al_car(M)))) andalso
                    al_pairp(al_cdr(M)) andalso
                    al_pairp(al_cdr(al_cdr(M)))) of
                    true -> xa_ref_rw_member_def(M, Rtab, Tnames);
                    false -> M
                end, Acc)
            )
    end.

%% Lowercased names of the unit's own REFINED `(type Name (Base b pred ...))` aliases, read from the RAW
%% forms. The desugaring rewrites each into a plain `(type Name Base)`, so the interface writer has no other
%% way to tell a published refined alias apart from a plain one.
xa_ref_refined_names(Forms) ->
    xa_ref_refined_names_loop(Forms, xa_ref_collect_tnames(Forms, nil), nil).

%% Worker of `xa-ref-refined-names` with the unit's declared type names resolved once.
xa_ref_refined_names_loop(Forms, Tnames, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (xa_ref_low(al_car(F)) =:= "type") andalso
                al_truthy(xa_proper_list_p(F)) andalso
                (xa_list_len(F) =:= 3) andalso
                (xa_ref_spec_kind(al_nth(2, F), Tnames, xa_ref_hdr_tpset(al_nth(1, F))) =:= 2)) of
                true ->
                    xa_ref_refined_names_loop(
                        al_cdr(Forms),
                        Tnames,
                        al_cons(string:lowercase(al_nth(0, xa_parse_type_hdr(al_nth(1, F), "Type error"))), Acc)
                    );
                false -> xa_ref_refined_names_loop(al_cdr(Forms), Tnames, Acc)
            end
    end.

%% Desugars every refinement type alias, refined parameter, return and struct/ADT field of a unit into the
%% inline refinement slots the rest of the pipeline already lowers, before type-alias expansion and therefore
%% before contract lowering. Idempotent: a desugared unit declares no refined alias and is returned unchanged.
xa_ref_desugar(Forms) ->
    xa_ref_desugar_if(Forms, nil).

%% `xa-ref-desugar` seeded with the sibling interface metas `ifm`, so an alias refined in another compilation unit
%% keeps its predicate here; a unit with foreign refinement marks always runs the pass, which also validates them.
xa_ref_desugar_if(Forms, Ifm) ->
    Ft = xa_ref_foreign_tabs(Ifm, nil, nil),
    case (al_null(al_car(Ft)) andalso al_null(al_cdr(Ft)) andalso al_null(xa_ref_needs_p(Forms))) of
        true -> Forms;
        false ->
            Bt = xa_ref_build_tabs(Forms, Ft),
            Top = xa_ref_rw_top(Forms, al_nth(0, Bt), al_nth(1, Bt), nil),
            xa_mpat_ref_mark(
                xa_ref_ctr_add_helpers(xa_ref_rw_lams(Top, al_nth(0, Bt), al_nth(1, Bt), nil)),
                al_nth(0, Bt)
            )
    end.

%% Refinement predicate carried by a field spec `(f T pred)`, or nil for a plain field.
xa_ref_field_pred(Sp) ->
    case ((is_list(Sp) andalso Sp =/= []) andalso
        al_pairp(al_cdr(Sp)) andalso
        al_pairp(al_cdr(al_cdr(Sp)))) of
        true -> al_nth(2, Sp);
        false -> nil
    end.

%% True for the field-spec tail shapes `xa-mac-validate-fields` accepts: nothing, or exactly one refinement
%% predicate.
xa_ref_field_tail_ok_p(Tl) ->
    ((Tl =:= nil orelse Tl =:= []) orelse
        ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl)) andalso al_pairp(al_car(Tl)))).

%% Constructor parameter of one field spec, carrying the field invariant as an inline refinement so the
%% generated `make-<T>` gets a `requires` for every refined field.
xa_ref_mk_param(Sp) ->
    case al_null(((is_list(Sp) andalso Sp =/= []) andalso al_pairp(al_cdr(Sp)))) of
        true -> xa_mac_field_name(Sp);
        false -> case al_null(xa_ref_field_pred(Sp)) of
            true -> [al_car(Sp), al_nth(1, Sp)];
            false -> [al_car(Sp), al_nth(1, Sp), xa_ref_field_pred(Sp)]
        end
    end.

%% Accessor return annotation of one field spec: a refined field returns `(T pred)`, which the contract lowering
%% turns into an `ensures` over `result`.
xa_ref_acc_ret(Sp) ->
    P = xa_ref_field_pred(Sp),
    case (P =:= nil orelse P =:= []) of
        true -> al_nth(1, Sp);
        false -> [al_nth(1, Sp), xa_ref_bind_pred(P, al_car(Sp), result)]
    end.

%% Updater value parameter of one field spec: a refined field gives `<T>-with-<field>` a `requires` on the new
%% value under the updater's own binder name.
xa_ref_upd_param(Sp, Vsym) ->
    P = xa_ref_field_pred(Sp),
    case (P =:= nil orelse P =:= []) of
        true -> [Vsym, al_nth(1, Sp)];
        false -> [Vsym, al_nth(1, Sp), xa_ref_bind_pred(P, al_car(Sp), Vsym)]
    end.

%% Declared type name inside a `"struct:<name>"` tag, the spelling the encapsulation diagnostic names.
xa_ref_type_nm(V) ->
    case (is_list(V) andalso (al_len(V) >= 7) andalso al_truthy(string_eq_at(V, 0, "struct:"))) of
        true -> al_sub(V, 7, al_len(V));
        false -> V
    end.

%% Rejects `vec-set` / `put` into a declared struct or ADT value, sealing the forgery hole that let a write
%% build a value of a declared type that its constructor would never produce. No caller is exempt: the
%% generated updater rebuilds the value through its constructor op instead of storing into it.
xa_ref_vecset_seal(Hn, Name) ->
    error(("Type error: " ++ (Hn ++ (" cannot mutate or forge struct/ADT value of type " ++ (Name ++ ("; use constructor or " ++ (Name ++ "-with-<field>"))))))).

%% Declared struct or ADT name of one closed-union member, or nil when the member names no declared type.
xa_ref_union_mem_nm(M, St0) ->
    Nm = case (is_list(M) andalso al_truthy(xa_ref_prefix_p(M, "struct:"))) of
        true -> al_sub(M, 7, al_len(M));
        false -> case ((is_list(M) andalso M =/= []) andalso (al_car(M) =:= "g") andalso is_list(al_nth(1, M))) of
            true -> al_nth(1, M);
            false -> nil
        end
    end,
    case ((Nm =:= nil orelse Nm =:= []) orelse al_null(xa_sb_get_val((" ?typmeta:" ++ Nm), St0))) of
        true -> nil;
        false -> Nm
    end.

%% Node budget of the write-seal type walk, so a pathological type code can never make the seal loop.
xa_ref_seal_lim() ->
    4096.

%% Direct children of a union-shaped type code: the member list of a closed union `("or" (m ...))`, both
%% sides of the two-sided join `("u" t1 t2)` that `pfold` and friends build, and the inner type of a
%% nullable `("?" t)`. Nil for every other type code, which the struct and ADT paths own.
xa_ref_union_parts(T0) ->
    case al_null((is_list(T0) andalso T0 =/= [])) of
        true -> nil;
        false -> case ((al_car(T0) =:= "or") andalso al_pairp(al_cdr(T0)) andalso al_pairp(al_nth(1, T0))) of
            true -> al_nth(1, T0);
            false -> case ((al_car(T0) =:= "u") andalso al_pairp(al_cdr(T0))) of
                true -> al_cdr(T0);
                false -> case ((al_car(T0) =:= "?") andalso al_pairp(al_cdr(T0))) of
                    true -> al_cdr(T0);
                    false -> nil
                end
            end
        end
    end.

%% Seals the first declared struct or ADT reachable through the union wrappers of a written type, opening
%% `("or" ...)`, `("u" t1 t2)` and `("?" ...)` as it goes. A worklist rather than recursion, so a union
%% nested inside a union (a `pfold` accumulator joined with an optional, say) is opened to the same depth.
xa_ref_vecset_seal_stk(Stk, Hn, St0, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > xa_ref_seal_lim()) of
            true -> true;
            false -> M = al_car(Stk),
            Nm = xa_ref_union_mem_nm(M, St0),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_ref_vecset_seal_stk(xa_append_fast(xa_ref_union_parts(M), al_cdr(Stk)), Hn, St0, (N + 1));
                false -> xa_ref_vecset_seal(Hn, Nm)
            end
        end
    end.

%% Union entry point of the write seal; a non-union type is left to the struct and ADT paths.
xa_ref_vecset_or_seal(Hn, T0, St0) ->
    xa_ref_vecset_seal_stk(xa_ref_union_parts(T0), Hn, St0, 0).

%% Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
%% instantiation bound to it, or the token unchanged when the alias does not parameterize it.
xa_ta_sub_eff_tok(X, Submap) ->
    case al_null(is_atom(X)) of
        true -> X;
        false ->
            Hit = xa_avl_get(string:lowercase(al_str(X)), Submap),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> X;
                false -> al_cdr(Hit)
            end
    end.

%% Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
%% argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
xa_ta_sub_eff_list(Xs, Submap, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            V = xa_ta_sub_eff_tok(al_car(Xs), Submap),
            case (V =:= nil orelse V =:= []) of
                true -> xa_ta_sub_eff_list(al_cdr(Xs), Submap, Acc);
                false -> case (is_atom(V) andalso (string:lowercase(al_str(V)) =:= "!pure")) of
                    true -> xa_ta_sub_eff_list(al_cdr(Xs), Submap, Acc);
                    false -> case ((is_list(V) andalso V =/= []) andalso al_truthy(xa_proper_list_p(V))) of
                        true -> xa_ta_sub_eff_list(al_cdr(Xs), Submap, xa_rev_prepend(V, Acc));
                        false -> xa_ta_sub_eff_list(al_cdr(Xs), Submap, al_cons(V, Acc))
                    end
                end
            end
    end.

%% Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
%% alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
%% and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
%% which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
xa_ta_sub_eff(Eff, Submap) ->
    case (Submap =:= nil orelse Submap =:= []) of
        true -> Eff;
        false ->
            R = case is_atom(Eff) of
                true -> xa_ta_sub_eff_tok(Eff, Submap);
                false -> case ((is_list(Eff) andalso Eff =/= []) andalso al_truthy(xa_proper_list_p(Eff))) of
                    true -> L = xa_ta_sub_eff_list(Eff, Submap, nil),
                    case (L =:= nil orelse L =:= []) of
                        true -> '!pure';
                        false -> L
                    end;
                    false -> Eff
                end
            end,
            case al_truthy(xa_fn_eff_syntax_p(R)) of
                true -> R;
                false -> error("Type error: a type alias effect parameter needs an effect argument")
            end
    end.

%% Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` or `__xa_contract_check` marker.
xa_ref_has_assert_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case al_null(al_pairp(al_car(Stk))) of
            true -> xa_ref_has_assert_p(al_cdr(Stk));
            false -> X = al_car(Stk),
            Rem = al_cdr(Stk),
            Hd = al_car(X),
            case ((Hd =:= quote) orelse (Hd =:= quasiquote)) of
                true -> xa_ref_has_assert_p(Rem);
                false -> case ((Hd =:= '__xa_contract_assert') orelse (Hd =:= '__xa_contract_check')) of
                    true -> true;
                    false -> case (is_atom(Hd) andalso
                        (not (Hd =:= nil orelse Hd =:= [])) andalso
                        (xa_ref_lam_head_kind(Hd) =:= 1)) of
                        true -> xa_ref_has_assert_p(Rem);
                        false -> Rem1 = xa_ref_lam_push_spine(al_cdr(X), Rem),
                        xa_ref_has_assert_p(
                            case (is_list(Hd) andalso Hd =/= []) of
                                true -> al_cons(Hd, Rem1);
                                false -> Rem1
                            end
                        )
                    end
                end
            end
        end
    end.

%% Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
%% `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise, and
%% every `__xa_contract_check` write-check marker through `xa-ref-lower-check`.
xa_ref_lower_assert_ev(X, CheckP, Kstk) ->
    case al_null((is_list(X) andalso X =/= [])) of
        true -> xa_ref_lower_assert_cont(X, CheckP, Kstk);
        false -> case (is_atom(al_car(X)) andalso al_truthy(xa_str_in(xa_ref_low(al_car(X)), "quote", "quasiquote"))) of
            true -> xa_ref_lower_assert_cont(X, CheckP, Kstk);
            false -> xa_ref_lower_assert_ev(al_car(X), CheckP, al_cons([0, al_cdr(X)], Kstk))
        end
    end.

%% Continuation machine of `xa-ref-lower-assert-ev`, rewriting completed `__xa_contract_assert` nodes.
xa_ref_lower_assert_cont(Val, CheckP, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            case (al_car(Fr) =:= 0) of
                true -> xa_ref_lower_assert_ev(al_nth(1, Fr), CheckP, al_cons([1, Val], Rem));
                false ->
                    Node = al_cons(al_nth(1, Fr), Val),
                    Out = case (is_atom(al_car(Node)) andalso
                        (al_str(al_car(Node)) =:= "__xa_contract_assert") andalso
                        al_pairp(al_cdr(Node)) andalso
                        al_pairp(al_cdr(al_cdr(Node)))) of
                        true -> case al_truthy(CheckP) of
                            true -> ['if', al_nth(1, Node), nil, ['__xa_contract_fail', al_nth(2, Node)]];
                            false -> nil
                        end;
                        false -> case (is_atom(al_car(Node)) andalso
                            (al_str(al_car(Node)) =:= "__xa_contract_check") andalso
                            al_truthy(xa_proper_list_p(Node)) andalso
                            (xa_list_len(Node) =:= 5)) of
                            true -> xa_ref_lower_check(Node, CheckP);
                            false -> Node
                        end
                    end,
                    xa_ref_lower_assert_cont(Out, CheckP, Rem)
            end
    end.

%% Lowers one `(__xa_contract_check expr var pred msg)` write-check marker: under `--check-contracts` the value is
%% bound once to `var` and returned only when `pred` holds, otherwise the marker erases to `expr` itself.
xa_ref_lower_check(Node, CheckP) ->
    case al_truthy(CheckP) of
        true ->
            [
                'let',
                [[al_nth(2, Node), al_nth(1, Node)]],
                ['if', al_nth(3, Node), al_nth(2, Node), ['__xa_contract_fail', al_nth(4, Node)]]
            ];
        false -> al_nth(1, Node)
    end.

%% Entry point lowering `__xa_contract_assert` markers inside `x` only when the fast pre-scan finds one.
xa_ref_lower_asserts(X, CheckP) ->
    case al_truthy(xa_ref_has_assert_p([X])) of
        true -> xa_ref_lower_assert_ev(X, CheckP, nil);
        false -> X
    end.

%% Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value.
xa_parse_uint_str(S, Idx, Acc) ->
    case (Idx >= al_len(S)) of
        true -> Acc;
        false ->
            C = (char_code(al_sub(S, Idx, (Idx + 1))) - 48),
            case ((C >= 0) andalso (C =< 9)) of
                true -> xa_parse_uint_str(S, (Idx + 1), ((Acc * 10) + C));
                false -> Acc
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

