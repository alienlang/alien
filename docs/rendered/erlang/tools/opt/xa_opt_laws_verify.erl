% [Alien pure view (erlang) | 150 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xao_compile_pat_args/3, xao_compile_pat/2, xao_pat_var_seq_loop/2, xao_pat_var_seq/1, xao_pat_size_loop/2, xao_pat_size/1, xao_uniq_syms_loop/2, xao_all_in_list_p/2, xao_make_law_ex/9, xao_total_reqs_for_vars/2, xao_make_law/5, xao_law_name/1, xao_law_bidi/1, xao_law_vars/1, xao_law_lhs/1, xao_law_rhs/1, xao_law_fwd_pure/1, xao_law_bwd_pure/1, xao_law_lhs_sz/1, xao_law_rhs_sz/1, xao_law_fwd_reqs/1, xao_law_bwd_reqs/1, xao_dir_safe_p/2, xao_build_law_map_loop/2, xao_build_law_map/1, xao_parse_law_form/1, xao_ls_pow2/1, xao_ls_fix_wrap/1, xao_ls_fix_op_p/1, xao_ls_eval_args/3, xao_ls_fold/3, xao_ls_apply/2, xao_ls_eval/2, xao_ls_unsupported_args/1, xao_ls_unsupported/1, xao_ls_special/1, xao_ls_sample/2, xao_ls_assign/3, xao_ls_trial/2, xao_law_sanity_loop/3, xao_law_sanity/1, xao_law_unchecked_note/1, xao_parse_law_forms_loop/3, xao_parse_law_forms/1, xao_load_laws_file/1, xao_const_fold_op_p/1, xao_fold_fixnum_result/1, xao_eval_const_fold/3, xao_eval_generic_fold/3, xao_match_sexp_list/3, xao_match_sexp/3, xao_subst_sexp_list/3, xao_subst_sexp/2, xao_int_lit_p/1, xao_var_is_fix_p/2, xao_var_is_int_p/2, xao_var_is_nonfix_typed_p/2, xao_var_is_num_typed_p/2, xao_var_is_list_p/2, xao_last_elem/1, xao_fix_op_p/1, xao_int_ret1_op_p/1, xao_int_expr_list_p/3, xao_int_result_p/3, xao_fix_result_p/3, xao_total_fix_list_p/3, xao_total_fix_p/3, xao_total_int_list_p/3, xao_total_int_p/3, xao_list_result_p/3, xao_total_pred1_op_p/1, xao_total_cmp_int_op_p/1, xao_total_cmp_fix_op_p/1, xao_total_expr_list_ctx_p/4, xao_total_expr_ctx_p/4, xao_total_expr_p/3, xao_expr_satisfies_req_ctx_p/5, xao_expr_satisfies_req_p/4, xao_pat_uses_shadow_list_p/2, xao_pat_uses_shadow_p/2, xao_check_env_pure_ctx/5, xao_check_env_pure/4, xao_check_env_reqs_ctx/5, xao_check_env_reqs/4, xao_type_narrowing_law_p/1, xao_branch_class/3, xao_if_branches_same_class_p/4, xao_trivial_term_p/3, xao_if_drop_ok_p/4, xao_root_narrow_ok_p/6, xao_i64_law_p/1, xao_exact_int_safe_law_p/1, xao_expr_has_nonfix_typed_p/2, xao_expr_has_num_typed_p/2, xao_expr_taint_kind/3, xao_scrutinee_pvar_kind/4, xao_intvars_put_syms/3, xao_intvars_bind_pat_vars/3, xao_env_has_nonfix_typed_p/3, xao_law_exact_int_blocked_p/4, xao_push_ni_exprs/4, xao_push_ni_cond/5, xao_push_ni_case/5, xao_push_ni_match/5, xao_bind_mv_values_loop/6, xao_bind_mv_single_loop/5, xao_bind_update_mv_intvars/6, xao_expr_may_be_non_int_loop_ctx/2, xao_expr_may_be_non_int_ctx_p/4, xao_expr_may_be_non_int_p/3, xao_env_has_non_int_ctx_p/5, xao_env_has_non_int_p/4, xao_law_type_ok_k_ctx_p/7, xao_law_type_ok_k_p/6, xao_verify_root_step/8, xao_verify_root_step_k_ctx/10, xao_verify_root_step_k/9, xao_find_single_diff_loop/3, xao_find_single_bind_diff/3, xao_bind_update_intvars_into_ctx/5, xao_bind_update_intvars_into/4, xao_bind_update_intvars_ctx/4, xao_bind_update_intvars/3, xao_let_update_envs_ctx/6, xao_let_update_envs/5, xao_letstar_step_envs/4, xao_find_single_diff_prefix/4, xao_find_single_bind_diff_iv/4, xao_find_letstar_bind_diff_ctx/7, xao_find_letstar_bind_diff/6, xao_letstar_final_envs_ctx/5, xao_letstar_final_envs/4, xao_binds_rhs_setq_syms/2, xao_vstep_let/9, xao_vstep_letstar/9, xao_vstep_lambda/9, xao_vstep_mv_bind/9, xao_vstep_case/9, xao_vstep_match/10, xao_vstep_cond/9, xao_verify_one_step_ctx_eff/9, xao_verify_one_step_ctx/8, xao_verify_one_step/6, xao_verify_chain_loop/7, xao_verify_chain_loop_k_ctx/9, xao_verify_chain_loop_k/8, xao_verify_rewrite_ctx/7, xao_verify_rewrite_with/5, xao_verify_rewrite/4, al_toplevel/0]).

%% Recursively compile each argument pattern of an operator application pattern.
xao_compile_pat_args(Args, Vars, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_compile_pat_args(al_cdr(Args), Vars, al_cons(xao_compile_pat(al_car(Args), Vars), Acc))
    end.

%% Compile an S-expression rewrite pattern into tagged pvar, plit, and papp nodes.
xao_compile_pat(Sexp, Vars) ->
    case (is_atom(Sexp) andalso al_truthy(member(Sexp, Vars))) of
        true -> al_cons(pvar, Sexp);
        false -> case (not (is_list(Sexp) andalso Sexp =/= [])) of
            true -> al_cons(plit, Sexp);
            false -> case (is_atom(al_car(Sexp)) andalso (al_car(Sexp) =:= quote)) of
                true -> al_cons(plit, Sexp);
                false -> case (is_atom(al_car(Sexp)) andalso al_truthy(xao_proper_list_p(Sexp))) of
                    true -> [papp, al_car(Sexp), xao_compile_pat_args(al_cdr(Sexp), Vars, nil)];
                    false -> al_cons(plit, Sexp)
                end
            end
        end
    end.

%% Collect pattern variables in left-to-right pre-order to detect reordering, duplication, or drops.
xao_pat_var_seq_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(P),
            case (Tag =:= pvar) of
                true -> xao_pat_var_seq_loop(Rem, al_cons(al_cdr(P), Acc));
                false -> case (Tag =:= papp) of
                    true -> xao_pat_var_seq_loop(xao_append_fast(al_nth(2, P), Rem), Acc);
                    false -> xao_pat_var_seq_loop(Rem, Acc)
                end
            end
    end.

%% Return the ordered sequence of pattern variable occurrences in a compiled pattern.
xao_pat_var_seq(Pat) ->
    xao_pat_var_seq_loop([Pat], nil).

%% Count total nodes in a compiled pattern using an explicit stack.
xao_pat_size_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            case (al_car(P) =:= papp) of
                true -> xao_pat_size_loop(xao_append_fast(al_nth(2, P), Rem), al_wrap((Acc + 1)));
                false -> xao_pat_size_loop(Rem, al_wrap((Acc + 1)))
            end
    end.

%% Return the AST node size of a compiled pattern for tiered rewrite scheduling.
xao_pat_size(Pat) ->
    xao_pat_size_loop([Pat], 0).

%% Deduplicate a list of symbols while preserving first-occurrence order.
% -spec xao_uniq_syms_loop(xao_sym_list(), xao_sym_list()) -> xao_sym_list().
xao_uniq_syms_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_uniq_syms_loop(al_cdr(Xs), xao_add_uniq_sym(al_car(Xs), Acc))
    end.

%% Check that every required element appears in a list of available elements.
% -spec xao_all_in_list_p(list(A), list(A)) -> boolean().
xao_all_in_list_p(Need, Have) ->
    case (Need =:= nil orelse Need =:= []) of
        true -> true;
        false -> case al_truthy(member(al_car(Need), Have)) of
            true -> xao_all_in_list_p(al_cdr(Need), Have);
            false -> nil
        end
    end.

%% Construct a compiled 11-slot rewrite law vector with explicit purity and type/totality guards.
% -spec xao_make_law_ex(atom(), boolean(), xao_sym_list(), any(), any(), xao_sym_list(), xao_sym_list(), xao_req_list(), xao_req_list()) -> list().
xao_make_law_ex(Name, IsBidi, Vars, LhsSexp, RhsSexp, Fpure, Bpure, FwdReqs, BwdReqs) ->
    Plhs = xao_compile_pat(LhsSexp, Vars),
    Prhs = xao_compile_pat(RhsSexp, Vars),
    Lseq = xao_pat_var_seq(Plhs),
    Rseq = xao_pat_var_seq(Prhs),
    Luniq = xao_uniq_syms_loop(Lseq, nil),
    Runiq = xao_uniq_syms_loop(Rseq, nil),
    Allv = xao_uniq_syms_loop(xao_append_fast(Luniq, Runiq), nil),
    Lsz = xao_pat_size(Plhs),
    Rsz = xao_pat_size(Prhs),
    al_vec([Name, IsBidi, Allv, Plhs, Prhs, Fpure, Bpure, Lsz, Rsz, FwdReqs, BwdReqs]).

%% Build (var . total) guard requirements for every variable in `vars`.
% -spec xao_total_reqs_for_vars(xao_sym_list(), xao_req_list()) -> xao_req_list().
xao_total_reqs_for_vars(Vars, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_total_reqs_for_vars(al_cdr(Vars), al_cons(al_cons(al_car(Vars), total), Acc))
    end.

%% Construct a custom rewrite law vector, requiring purity and totality for any variable reordered, dropped, or duplicated.
% -spec xao_make_law(atom(), boolean(), xao_sym_list(), any(), any()) -> list().
xao_make_law(Name, IsBidi, Vars, LhsSexp, RhsSexp) ->
    Plhs = xao_compile_pat(LhsSexp, Vars),
    Prhs = xao_compile_pat(RhsSexp, Vars),
    Lseq = xao_pat_var_seq(Plhs),
    Rseq = xao_pat_var_seq(Prhs),
    Luniq = xao_uniq_syms_loop(Lseq, nil),
    Runiq = xao_uniq_syms_loop(Rseq, nil),
    Allv = xao_uniq_syms_loop(xao_append_fast(Luniq, Runiq), nil),
    SameSeq = (Lseq =:= Rseq),
    Fpure = case al_truthy(SameSeq) of
        true -> nil;
        false -> Allv
    end,
    Bpure = case al_truthy(SameSeq) of
        true -> nil;
        false -> Allv
    end,
    Treqs = case al_truthy(SameSeq) of
        true -> nil;
        false -> xao_total_reqs_for_vars(Allv, nil)
    end,
    Lsz = xao_pat_size(Plhs),
    Rsz = xao_pat_size(Prhs),
    al_vec([Name, IsBidi, Allv, Plhs, Prhs, Fpure, Bpure, Lsz, Rsz, Treqs, Treqs]).

%% Return the symbol name of a compiled rewrite law.
% -spec xao_law_name(list()) -> atom().
xao_law_name(Law) ->
    al_at(Law, 0).

%% Return true if a compiled rewrite law is bidirectional.
% -spec xao_law_bidi(list()) -> boolean().
xao_law_bidi(Law) ->
    al_at(Law, 1).

%% Return the deduplicated pattern variable list of a compiled law.
% -spec xao_law_vars(list()) -> xao_sym_list().
xao_law_vars(Law) ->
    al_at(Law, 2).

%% Return the compiled LHS pattern of a rewrite law.
% -spec xao_law_lhs(list()) -> any().
xao_law_lhs(Law) ->
    al_at(Law, 3).

%% Return the compiled RHS pattern of a rewrite law.
% -spec xao_law_rhs(list()) -> any().
xao_law_rhs(Law) ->
    al_at(Law, 4).

%% Return the list of pattern variables that must be pure for forward (LHS->RHS) application.
% -spec xao_law_fwd_pure(list()) -> xao_sym_list().
xao_law_fwd_pure(Law) ->
    al_at(Law, 5).

%% Return the list of pattern variables that must be pure for backward (RHS->LHS) application.
% -spec xao_law_bwd_pure(list()) -> xao_sym_list().
xao_law_bwd_pure(Law) ->
    al_at(Law, 6).

%% Return the compiled LHS pattern node size.
% -spec xao_law_lhs_sz(list()) -> integer().
xao_law_lhs_sz(Law) ->
    al_at(Law, 7).

%% Return the compiled RHS pattern node size.
% -spec xao_law_rhs_sz(list()) -> integer().
xao_law_rhs_sz(Law) ->
    al_at(Law, 8).

%% Return type/totality guard requirements for forward (LHS->RHS) law application.
% -spec xao_law_fwd_reqs(list()) -> xao_req_list().
xao_law_fwd_reqs(Law) ->
    case (al_len(Law) >= 11) of
        true -> al_at(Law, 9);
        false -> nil
    end.

%% Return type/totality guard requirements for backward (RHS->LHS) law application.
% -spec xao_law_bwd_reqs(list()) -> xao_req_list().
xao_law_bwd_reqs(Law) ->
    al_vec_get_or(Law, 10, nil).

%% Reject unsafe rewrite directions with bare-variable LHS or unbound RHS variables.
% -spec xao_dir_safe_p(any(), any()) -> boolean().
xao_dir_safe_p(Pat, Repl) ->
    case (al_car(Pat) =:= pvar) of
        true -> nil;
        false ->
            Lv = xao_pat_var_seq(Pat),
            Rv = xao_pat_var_seq(Repl),
            xao_all_in_list_p(Rv, Lv)
    end.

%% Insert compiled laws into a linear HAMT map keyed by law name.
% -spec xao_build_law_map_loop(list(list()), xao_uniq_law_map()) -> xao_uniq_law_map().
xao_build_law_map_loop(Laws, M) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> M;
        false ->
            Law = al_car(Laws),
            xao_build_law_map_loop(al_cdr(Laws), al_put(M, xao_law_name(Law), Law))
    end.

%% Build a name-indexed lookup map of compiled rewrite laws for the proof verifier and cert emitter.
% -spec xao_build_law_map(list(list())) -> xao_law_map().
xao_build_law_map(Laws) ->
    xao_build_law_map_loop(Laws, #{}).

%% Parse and structurally validate one custom (law ...) or (bidi-law ...) S-expression.
xao_parse_law_form(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xao_list_len_eq(Form, 5)))) of
        true -> al_cons(nil, ("invalid law form (expected 5 elements): " ++ format_sexp(Form)));
        false ->
            Hd = al_nth(0, Form),
            Name = al_nth(1, Form),
            Vars = al_nth(2, Form),
            Lhs = al_nth(3, Form),
            Rhs = al_nth(4, Form),
            case (not ((Hd =:= law) orelse (Hd =:= 'bidi-law'))) of
                true -> al_cons(nil, ("expected law or bidi-law, got: " ++ format_sexp(Hd)));
                false -> case (not is_atom(Name)) of
                    true -> al_cons(nil, ("law name must be symbol: " ++ format_sexp(Name)));
                    false -> case (not (al_truthy(xao_proper_list_p(Vars)) andalso al_truthy(xao_all_symbols_p(Vars)))) of
                        true -> al_cons(nil, ("law vars must be symbol list: " ++ format_sexp(Vars)));
                        false -> IsBidi = (Hd =:= 'bidi-law'),
                        Law = xao_make_law(Name, IsBidi, Vars, Lhs, Rhs),
                        case (not al_truthy(xao_dir_safe_p(xao_law_lhs(Law), xao_law_rhs(Law)))) of
                            true -> al_cons(nil, ("unsafe law LHS->RHS (bare var or unbound RHS var): " ++ al_str(Name)));
                            false -> case (al_truthy(IsBidi) andalso (not al_truthy(xao_dir_safe_p(xao_law_rhs(Law), xao_law_lhs(Law))))) of
                                true -> al_cons(nil, ("unsafe bidi-law RHS->LHS: " ++ al_str(Name)));
                                false -> al_cons(true, Law)
                            end
                        end
                    end
                end
            end
    end.

%% Randomised differential sanity check for USER-SUPPLIED laws.  Both sides are evaluated
%% with the runtime's integer semantics: + - * are unbounded integers, fx+ fx- fx* wrap to the signed 61-bit
%% fixnum range exactly like the native fx ops, fxand/fxor/fxxor act on 61-bit values.  Variables are sampled
%% from 0, +-1, small values, powers of two up to 2^62 (and +-1 around them), values around the fixnum limits and
%% pseudo-random 61-bit integers.  A law whose sides are evaluable and ever differ is rejected.  Laws using any
%% operator or literal we cannot evaluate here are not checked (trusted; a per-law note is printed on stderr).
%% This is a sanity filter, NOT a proof.
%% Compute 2^k as an exact integer for 61-bit fixnum wraparound and differential law sampling.
xao_ls_pow2(K) ->
    case (K =< 0) of
        true -> 1;
        false -> case (K < 60) of
            true -> al_wrap((1 bsl (K band 63)));
            false -> case (K =:= 60) of
                true -> 1152921504606846976;
                false -> case (K =:= 61) of
                    true -> 2305843009213693952;
                    false -> case (K =:= 62) of
                        true -> 4611686018427387904;
                        false -> (2 * xao_ls_pow2(al_wrap((K - 1))))
                    end
                end
            end
        end
    end.

%% Wrap an unbounded integer into Alien's signed 61-bit fixnum range for differential law testing.
xao_ls_fix_wrap(V) ->
    (al_mod((V + 1152921504606846976), 2305843009213693952) - 1152921504606846976).

%% Return true if an operator is a 61-bit wrapping/bitwise fixnum op handled by the law sanity checker.
xao_ls_fix_op_p(Op) ->
    ((Op =:= 'fx+') orelse
        (Op =:= 'fx-') orelse
        (Op =:= 'fx*') orelse
        (Op =:= fxand) orelse
        (Op =:= fxor) orelse
        (Op =:= fxxor)).

%% Evaluate all argument patterns under a sampled integer environment, short-circuiting if unevaluable.
xao_ls_eval_args(Args, Env, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R = xao_ls_eval(al_car(Args), Env),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> xao_ls_eval_args(al_cdr(Args), Env, al_cons(al_cdr(R), Acc))
            end
    end.

%% Fold variadic unbounded +, -, or * across evaluated integer arguments in the law sanity checker.
xao_ls_fold(Op, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (Op =:= '+') of
            true -> xao_ls_fold(Op, al_cdr(Xs), (Acc + al_car(Xs)));
            false -> case (Op =:= '-') of
                true -> xao_ls_fold(Op, al_cdr(Xs), (Acc - al_car(Xs)));
                false -> case (Op =:= '*') of
                    true -> xao_ls_fold(Op, al_cdr(Xs), (Acc * al_car(Xs)));
                    false -> Acc
                end
            end
        end
    end.

%% Apply exact integer or 61-bit wrapping fixnum semantics during differential custom-law testing.
xao_ls_apply(Op, Vs) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> nil;
        false -> case (((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) andalso al_null(al_cdr(Vs))) of
            true -> case (Op =:= '-') of
                true -> al_cons(true, (0 - al_car(Vs)));
                false -> al_cons(true, al_car(Vs))
            end;
            false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                true -> al_cons(true, xao_ls_fold(Op, al_cdr(Vs), al_car(Vs)));
                false -> case al_truthy(xao_ls_fix_op_p(Op)) of
                    true -> case (al_pairp(al_cdr(Vs)) andalso al_null(al_cdr(al_cdr(Vs)))) of
                        true ->
                            A = xao_ls_fix_wrap(al_car(Vs)),
                            B = xao_ls_fix_wrap(al_car(al_cdr(Vs))),
                            al_cons(true, case (Op =:= 'fx+') of
    true -> xao_ls_fix_wrap((A + B));
    false -> case (Op =:= 'fx-') of
        true -> xao_ls_fix_wrap((A - B));
        false -> case (Op =:= 'fx*') of
            true -> xao_ls_fix_wrap((A * B));
            false -> case (Op =:= fxand) of
                true -> (A band B);
                false -> case (Op =:= fxor) of
                    true -> (A bor B);
                    false -> (A bxor B)
                end
            end
        end
    end
end);
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end.

%% pat: compiled pattern; returns (cons t int) or nil when not evaluable
xao_ls_eval(Pat, Env) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> V = maps:get(al_cdr(Pat), Env, nil),
        case (V =:= nil orelse V =:= []) of
            true -> nil;
            false -> al_cons(true, al_car(V))
        end;
        false -> case (Tag =:= plit) of
            true -> case al_truthy(xao_int_lit_p(al_cdr(Pat))) of
                true -> al_cons(true, al_cdr(Pat));
                false -> nil
            end;
            false -> case (Tag =:= papp) of
                true -> Vs = xao_ls_eval_args(al_nth(2, Pat), Env, nil),
                case ((Vs =:= nil orelse Vs =:= []) andalso (not al_null(al_nth(2, Pat)))) of
                    true -> nil;
                    false -> xao_ls_apply(al_nth(1, Pat), Vs)
                end;
                false -> nil
            end
        end
    end.

%% first thing in pat the evaluator cannot handle (operator name / literal text), or nil
xao_ls_unsupported_args(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false ->
            R = xao_ls_unsupported(al_car(Args)),
            case al_truthy(R) of
                true -> R;
                false -> xao_ls_unsupported_args(al_cdr(Args))
            end
    end.

%% Return the first operator or non-integer literal in a pattern that the differential law checker cannot evaluate.
xao_ls_unsupported(Pat) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> nil;
        false -> case (Tag =:= plit) of
            true -> case al_truthy(xao_int_lit_p(al_cdr(Pat))) of
                true -> nil;
                false -> format_sexp(al_cdr(Pat))
            end;
            false -> case (Tag =:= papp) of
                true -> Op = al_nth(1, Pat),
                case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*') orelse al_truthy(xao_ls_fix_op_p(Op))) of
                    true -> xao_ls_unsupported_args(al_nth(2, Pat));
                    false -> al_str(Op)
                end;
                false -> "?"
            end
        end
    end.

%% value pool for sampling: index -> integer
xao_ls_special(K) ->
    M = al_mod(K, 12),
    case (M =:= 0) of
        true -> 0;
        false -> case (M =:= 1) of
            true -> 1;
            false -> case (M =:= 2) of
                true -> -1;
                false -> case (M =:= 3) of
                    true -> 1152921504606846975;
                    false -> case (M =:= 4) of
                        true -> -1152921504606846976;
                        false -> case (M =:= 5) of
                            true -> 1152921504606846974;
                            false -> case (M =:= 6) of
                                true -> -1152921504606846975;
                                false -> case (M =:= 7) of
                                    true -> 2305843009213693952;
                                    false -> case (M =:= 8) of
                                        true -> 4611686018427387904;
                                        false -> case (M =:= 9) of
                                            true -> 2;
                                            false -> case (M =:= 10) of
                                                true -> -2;
                                                false -> 1073741824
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

%% Sample a single integer test value spanning small ints, fixnum boundaries, powers of two, and random 61-bit values.
xao_ls_sample(S2, S3) ->
    Kind = al_mod(al_div(S2, 16), 5),
    Sel = al_mod(al_div(S2, 4096), 4096),
    case (Kind =:= 0) of
        true -> (al_mod(Sel, 41) - 20);
        false -> case (Kind =:= 1) of
            true -> xao_ls_special(Sel);
            false -> case (Kind =:= 2) of
                true -> P = xao_ls_pow2(al_mod(Sel, 63)),
                D = (al_mod(al_div(Sel, 64), 3) - 1),
                V = (P + D),
                case (al_mod(al_div(Sel, 256), 2) =:= 0) of
                    true -> V;
                    false -> (0 - V)
                end;
                false -> case (Kind =:= 3) of
                    true -> xao_ls_fix_wrap(((S3 * 1073741824) + S2));
                    false -> (al_mod(Sel, 9) - 4)
                end
            end
        end
    end.

%% Generate a deterministic pseudo-random integer assignment for all pattern variables of a custom law.
xao_ls_assign(Vars, Seed, Env) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Env;
        false ->
            S2 = al_mod(((Seed * 1103515245) + 12345), 2147483648),
            S3 = al_mod(((S2 * 1103515245) + 12345), 2147483648),
            V = xao_ls_sample(S2, S3),
            xao_ls_assign(al_cdr(Vars), S3, al_put(Env, al_car(Vars), [V]))
    end.

%% Run one differential trial comparing LHS and RHS values of a custom law (1=eq, -1=differ, 0=unevaluable).
xao_ls_trial(Law, I) ->
    Env = xao_ls_assign(xao_law_vars(Law), (977 + (I * 7919)), #{}),
    L = xao_ls_eval(xao_law_lhs(Law), Env),
    R = xao_ls_eval(xao_law_rhs(Law), Env),
    case ((L =:= nil orelse L =:= []) orelse (R =:= nil orelse R =:= [])) of
        true -> 0;
        false -> case (al_cdr(L) == al_cdr(R)) of
            true -> 1;
            false -> -1
        end
    end.

%% returns nil when ok / not checkable, else an error string
xao_law_sanity_loop(Law, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            R = xao_ls_trial(Law, I),
            case (R =:= -1) of
                true -> ("custom law " ++ al_str(xao_law_name(Law)) ++ " rejected: its two sides differ on an integer assignment (randomised differential check)");
                false -> case (R =:= 0) of
                    true -> nil;
                    false -> xao_law_sanity_loop(Law, al_wrap((I + 1)), N)
                end
            end
    end.

%% Run 512 randomized differential integer trials to reject blatantly unsound custom rewrite laws.
xao_law_sanity(Law) ->
    xao_law_sanity_loop(Law, 0, 512).

%% stderr note for a law the check cannot evaluate (it stays trusted)
% !caps: (!io !fs)
xao_law_unchecked_note(Law) ->
    U = begin
        A = xao_ls_unsupported(xao_law_lhs(Law)),
        case al_truthy(A) of
            true -> A;
            false -> xao_ls_unsupported(xao_law_rhs(Law))
        end
    end,
    case (U =:= nil orelse U =:= []) of
        true -> nil;
        false -> xao_write_stderr(("custom law " ++ al_str(xao_law_name(Law)) ++ ": not checked (uses unsupported operator " ++ U ++ "); trusted\n"))
    end.

%% Parse custom law forms, rejecting built-in name collisions and laws failing the differential sanity check.
% -spec xao_parse_law_forms_loop(list(any()), xao_sym_set(), list(list())) -> {boolean(), any()}.
xao_parse_law_forms_loop(Forms, Bmap, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            xao_let_ok(
                (law(xao_parse_law_form(al_car(Forms))))(),
                begin
                    Lname = xao_law_name(law),
                    case ((Lname =:= 'const-fold') orelse maps:is_key(Lname, Bmap)) of
                        true -> al_cons(nil, ("custom law name collides with built-in law: " ++ al_str(Lname)));
                        false ->
                            Bad = xao_law_sanity(law),
                            case (Bad =:= nil orelse Bad =:= []) of
                                true -> xao_parse_law_forms_loop(al_cdr(Forms), Bmap, al_cons(law, Acc));
                                false -> al_cons(nil, Bad)
                            end
                    end
                end
            )
    end.

%% Parse and sanity-check a list of custom law forms against the built-in law name table, rejecting improper/dotted lists.
% -spec xao_parse_law_forms(list(any())) -> {boolean(), any()}.
xao_parse_law_forms(Forms) ->
    Bad = xao_improper_code(Forms),
    case (not (Bad =:= nil orelse Bad =:= [])) of
        true -> al_cons(nil, ("invalid law form (improper/dotted list not allowed): " ++ format_sexp(Bad)));
        false -> xao_parse_law_forms_loop(Forms, xao_builtin_law_names_map(), nil)
    end.

%% Read, parse, and sanity-check a custom --laws file.
% !caps: (!fs-ro !try)
% -spec xao_load_laws_file(string()) -> {boolean(), any()}.
xao_load_laws_file(Path) ->
    case (not al_truthy(xao_regular_file_p(Path))) of
        true -> al_cons(nil, ("laws file not found: " ++ Path));
        false ->
            Rd = al_try(fun() -> read_file(Path) end),
            case (not (al_at(Rd, 0) =:= ok)) of
                true -> al_cons(nil, ("cannot read file: " ++ Path));
                false ->
                    Pres = xao_parse_lisp(al_at(Rd, 1)),
                    case al_null(al_car(Pres)) of
                        true -> al_cons(nil, ("failed to parse laws file " ++ Path ++ ": " ++ al_cdr(Pres)));
                        false -> xao_parse_law_forms(al_cdr(Pres))
                    end
            end
    end.

%% Emit the name-only view from the same declarations without expanding the law forms.
% @macro
xao_law_suite_names(Laws) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> nil;
        false -> [cons, [quote, al_car(al_cdr(al_car(Laws)))], (['xao-law-suite-names'] ++ al_cdr(Laws))]
    end.

%% Preserve the original law construction while deriving the name list from the same declarations.
% @macro
xao_builtin_law_suite(Bindings, Laws) ->
    [progn, [def, 'xao-builtin-law-names', nil, (['xao-law-suite-names'] ++ Laws)], [def, 'xao-builtin-laws', nil, ['let', Bindings, ([list] ++ Laws)]]].

%% Return true if an operator supports constant folding in the e-graph and proof verifier: fixnum ops only, since the
%% compiler types generic + - * results as `any` and a folded i64 literal could expose a static type error.
xao_const_fold_op_p(Op) ->
    case Op of
        'fx+' -> true;
        'fx-' -> true;
        'fx*' -> true;
        _ -> nil
    end.

%% Folding to a boxed literal can change identity through constant pooling.
xao_fold_fixnum_result(R) ->
    case al_truthy(xao_fixnum_fits(R)) of
        true -> al_cons(true, R);
        false -> [nil]
    end.

%% Evaluate a binary fixnum-op constant fold when both operands are integers and the result fits in a tagged fixnum
%% (generic + - * never fold: see xao-const-fold-op-p).
xao_eval_const_fold(Op, A, B) ->
    case (not (al_truthy(xao_int_lit_p(A)) andalso al_truthy(xao_int_lit_p(B)))) of
        true -> [nil];
        false ->
            case Op of
                'fx+' -> xao_fold_fx_bin('+', A, B);
                'fx-' -> xao_fold_fx_bin('-', A, B);
                'fx*' -> xao_fold_fx_bin('*', A, B);
                _ -> [nil]
            end
    end.

%% Generic + - * fold for the root exception and proof emission only (the compiler types generic arithmetic as `any`,
%% so a folded fixnum literal is safe only where the declared return type is i64).
xao_eval_generic_fold(Op, A, B) ->
    case (not (al_truthy(xao_int_lit_p(A)) andalso al_truthy(xao_int_lit_p(B)))) of
        true -> [nil];
        false ->
            case Op of
                '+' -> xao_fold_fixnum_result((A + B));
                '-' -> xao_fold_fixnum_result((A - B));
                '*' -> xao_fold_fixnum_result((A * B));
                _ -> [nil]
            end
    end.

%% Match a list of compiled patterns pointwise against a list of S-expression arguments.
xao_match_sexp_list(Pats, Exprs, Env) ->
    case ((Pats =:= nil orelse Pats =:= []) andalso (Exprs =:= nil orelse Exprs =:= [])) of
        true -> al_cons(true, Env);
        false -> case ((Pats =:= nil orelse Pats =:= []) orelse (Exprs =:= nil orelse Exprs =:= [])) of
            true -> nil;
            false -> R1 = xao_match_sexp(al_car(Pats), al_car(Exprs), Env),
            case (R1 =:= nil orelse R1 =:= []) of
                true -> nil;
                false -> xao_match_sexp_list(al_cdr(Pats), al_cdr(Exprs), al_cdr(R1))
            end
        end
    end.

%% Match a compiled law pattern against a concrete S-expression for zero-trust proof step verification.
xao_match_sexp(Pat, Expr, Env) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> V = al_cdr(Pat),
        case maps:is_key(V, Env) of
            true ->
                case (maps:get(V, Env, nil) =:= Expr) of
                    true -> al_cons(true, Env);
                    false -> nil
                end;
            false -> al_cons(true, al_put(Env, V, Expr))
        end;
        false -> case (Tag =:= plit) of
            true -> case (al_cdr(Pat) =:= Expr) of
                true -> al_cons(true, Env);
                false -> nil
            end;
            false -> case (Tag =:= papp) of
                true -> case ((is_list(Expr) andalso Expr =/= []) andalso
                    is_atom(al_car(Expr)) andalso
                    (al_car(Expr) =:= al_nth(1, Pat)) andalso
                    al_truthy(xao_proper_list_p(al_cdr(Expr)))) of
                    true -> xao_match_sexp_list(al_nth(2, Pat), al_cdr(Expr), Env);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Instantiate a list of compiled argument patterns under a matched substitution environment.
xao_subst_sexp_list(Pats, Env, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            xao_let_ok(
                (v(xao_subst_sexp(al_car(Pats), Env)))(),
                xao_subst_sexp_list(al_cdr(Pats), Env, al_cons(v, Acc))
            )
    end.

%% Instantiate a compiled RHS pattern under a matched substitution environment to check a proof step.
xao_subst_sexp(Pat, Env) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> V = al_cdr(Pat),
        case maps:is_key(V, Env) of
            true -> al_cons(true, maps:get(V, Env, nil));
            false -> [nil]
        end;
        false -> case (Tag =:= plit) of
            true -> al_cons(true, al_cdr(Pat));
            false -> case (Tag =:= papp) of
                true -> xao_let_ok(
                    (args(xao_subst_sexp_list(al_nth(2, Pat), Env, nil)))(),
                    [true | al_cons(al_nth(1, Pat), args)]
                );
                false -> [nil]
            end
        end
    end.

%% Return true if an expression is an exact integer literal (excluding f64 floats).
xao_int_lit_p(Expr) ->
    (is_number(Expr) andalso (not is_float(Expr))).

%% Return true if a variable is statically known to hold a 61-bit fixnum.
% -spec xao_var_is_fix_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_fix_p(S, IntVars) ->
    K = al_map_get_or(IntVars, S, nil),
    ((K =:= fix) orelse (K =:= true)).

%% Return true if a variable is statically known to hold an exact integer (fixnum, BigInt, or a declared `int`).
% -spec xao_var_is_int_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_int_p(S, IntVars) ->
    K = al_map_get_or(IntVars, S, nil),
    ((K =:= int) orelse (K =:= fix) orelse (K =:= 'exact-int') orelse (K =:= true)).

%% Return true if a symbol carries a fail-closed `int`/`num` fact: a binder of declared static type `int` or `num`,
%% or the name of a callee or field accessor whose declared result type is one of them. An exact integer carries no
%% fix61 range and a `num` may be a float, so no fixnum-only rewrite may observe either.
% -spec xao_var_is_nonfix_typed_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_nonfix_typed_p(S, IntVars) ->
    K = al_map_get_or(IntVars, S, nil),
    ((K =:= 'exact-int') orelse (K =:= num) orelse (K =:= 'ret-exact-int') orelse (K =:= 'ret-num')).

%% Return true if a symbol carries a `num` fact, as a binder of declared type `num` or as the name of a callee or
%% field accessor whose declared result type is `num`.
% -spec xao_var_is_num_typed_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_num_typed_p(S, IntVars) ->
    K = al_map_get_or(IntVars, S, nil),
    ((K =:= num) orelse (K =:= 'ret-num')).

%% Return true if a variable is statically known to hold a proper list.
% -spec xao_var_is_list_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_list_p(S, IntVars) ->
    (al_map_get_or(IntVars, S, nil) =:= list).

%% Return the final element of a non-empty proper list.
% -spec xao_last_elem(list(A)) -> A.
xao_last_elem(Xs) ->
    case al_null(al_cdr(Xs)) of
        true -> al_car(Xs);
        false -> xao_last_elem(al_cdr(Xs))
    end.

%% Return true if an operator is one of the 61-bit fixnum arithmetic or bitwise ops.
xao_fix_op_p(Op) ->
    case Op of
        'fx+' -> true;
        'fx-' -> true;
        'fx*' -> true;
        fxand -> true;
        fxor -> true;
        fxxor -> true;
        fxshl -> true;
        fxshr -> true;
        _ -> nil
    end.

%% Return true if a unary operator always returns an integer when it does not trap.
xao_int_ret1_op_p(Op) ->
    case Op of
        len -> true;
        length -> true;
        'string-length' -> true;
        'vec-len' -> true;
        'map-len' -> true;
        'char-code' -> true;
        _ -> nil
    end.

%% Verify that every argument expression produces an exact integer result.
xao_int_expr_list_p(Args, Shadow, IntVars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_int_result_p(al_car(Args), Shadow, IntVars)) of
            true -> xao_int_expr_list_p(al_cdr(Args), Shadow, IntVars);
            false -> nil
        end
    end.

%% Conservatively prove that an expression evaluates to an exact integer whenever it does not trap.
xao_int_result_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> xao_var_is_int_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Alen = xao_proper_list_len(al_cdr(Expr)),
                case maps:is_key(Op, Shadow) of
                    true -> nil;
                    false -> case al_truthy(xao_fix_op_p(Op)) of
                        true -> ((Alen =:= 2) orelse ((Op =:= 'fx-') andalso (Alen =:= 1)));
                        false -> case al_truthy(xao_int_ret1_op_p(Op)) of
                            true -> (Alen =:= 1);
                            false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                                true -> case ((Alen =:= 2) orelse ((Op =:= '-') andalso (Alen =:= 1))) of
                                    true ->
                                        xao_int_expr_list_p(al_cdr(Expr), Shadow, IntVars);
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Conservatively prove that an expression evaluates to a 61-bit fixnum (safe for eq identity preservation).
xao_fix_result_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> xao_fixnum_fits(Expr);
        false -> case is_atom(Expr) of
            true -> xao_var_is_fix_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Alen = xao_proper_list_len(al_cdr(Expr)),
                case (not maps:is_key(Op, Shadow)) of
                    true ->
                        case al_truthy(xao_fix_op_p(Op)) of
                            true ->
                                ((Alen =:= 2) orelse ((Op =:= 'fx-') andalso (Alen =:= 1)));
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Verify that every expression in a list is both total (trap-free) and produces a 61-bit fixnum.
xao_total_fix_list_p(Args, Shadow, IntVars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_total_fix_p(al_car(Args), Shadow, IntVars)) of
            true -> xao_total_fix_list_p(al_cdr(Args), Shadow, IntVars);
            false -> nil
        end
    end.

%% Prove that an expression evaluates without trapping to a 61-bit fixnum.
xao_total_fix_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> xao_fixnum_fits(Expr);
        false -> case is_atom(Expr) of
            true -> xao_var_is_fix_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Args = al_cdr(Expr),
                case (maps:is_key(Op, Shadow) orelse (not al_truthy(xao_fix_op_p(Op)))) of
                    true -> nil;
                    false ->
                        Alen = xao_proper_list_len(Args),
                        case ((Alen =:= 2) orelse ((Op =:= 'fx-') andalso (Alen =:= 1))) of
                            true ->
                                xao_total_fix_list_p(Args, Shadow, IntVars);
                            false -> nil
                        end
                end;
                false -> nil
            end
        end
    end.

%% Verify that every expression in a list is both total (trap-free) and produces an exact integer.
xao_total_int_list_p(Args, Shadow, IntVars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_total_int_p(al_car(Args), Shadow, IntVars)) of
            true -> xao_total_int_list_p(al_cdr(Args), Shadow, IntVars);
            false -> nil
        end
    end.

%% Prove that an expression evaluates without trapping to an exact integer.
xao_total_int_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> xao_var_is_int_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Args = al_cdr(Expr),
                case maps:is_key(Op, Shadow) of
                    true -> nil;
                    false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                        true -> Alen = xao_proper_list_len(Args),
                        case ((Alen =:= 2) orelse ((Op =:= '-') andalso (Alen =:= 1))) of
                            true ->
                                xao_total_int_list_p(Args, Shadow, IntVars);
                            false -> nil
                        end;
                        false -> case al_truthy(xao_fix_op_p(Op)) of
                            true -> Alen_1 = xao_proper_list_len(Args),
                            case ((Alen_1 =:= 2) orelse ((Op =:= 'fx-') andalso (Alen_1 =:= 1))) of
                                true ->
                                    xao_total_fix_list_p(Args, Shadow, IntVars);
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Conservatively prove that an expression produces a proper list whenever it does not trap.
xao_list_result_p(Expr, Shadow, IntVars) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> (not maps:is_key('__xa_nil_sym', Shadow));
        false -> case is_atom(Expr) of
            true -> xao_var_is_list_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                case (Op =:= quote) of
                    true -> case al_truthy(xao_list_len_eq(Expr, 2)) of
                        true ->
                            xao_proper_list_p(al_car(al_cdr(Expr)));
                        false -> nil
                    end;
                    false -> case maps:is_key(Op, Shadow) of
                        true -> nil;
                        false -> case (Op =:= list) of
                            true -> true;
                            false -> case (Op =:= reverse) of
                                true -> xao_list_len_eq(al_cdr(Expr), 1);
                                false -> case (Op =:= cons) of
                                    true -> case al_truthy(xao_list_len_eq(al_cdr(Expr), 2)) of
                                        true ->
                                            xao_list_result_p(al_nth(2, Expr), Shadow, IntVars);
                                        false -> nil
                                    end;
                                    false -> case (Op =:= append) of
                                        true -> Args = al_cdr(Expr),
                                        case (Args =:= nil orelse Args =:= []) of
                                            true -> true;
                                            false -> xao_list_result_p(xao_last_elem(Args), Shadow, IntVars)
                                        end;
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Return true if a unary type/boolean predicate never traps on any Alien value.
xao_total_pred1_op_p(Op) ->
    case Op of
        'not' -> true;
        null -> true;
        pairp -> true;
        numberp -> true;
        stringp -> true;
        symbolp -> true;
        vecp -> true;
        mapp -> true;
        pidp -> true;
        f64p -> true;
        'f32-vecp' -> true;
        'f64-vecp' -> true;
        'i32-vecp' -> true;
        'u8-vecp' -> true;
        _ -> nil
    end.

%% Return true if an operator is a binary exact-integer comparison (<, >, <=, >=, =).
xao_total_cmp_int_op_p(Op) ->
    case Op of
        '<' -> true;
        '>' -> true;
        '<=' -> true;
        '>=' -> true;
        '=' -> true;
        _ -> nil
    end.

%% Return true if an operator is a binary fixnum comparison (fx<, fx>, fx<=, fx>=, fx=).
xao_total_cmp_fix_op_p(Op) ->
    case Op of
        'fx<' -> true;
        'fx>' -> true;
        'fx<=' -> true;
        'fx>=' -> true;
        'fx=' -> true;
        _ -> nil
    end.

%% Verify that every expression in a list is guaranteed not to trap under type/effect context `tctx`.
xao_total_expr_list_ctx_p(Args, Shadow, IntVars, Tctx) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_total_expr_ctx_p(al_car(Args), Shadow, IntVars, Tctx)) of
            true -> xao_total_expr_list_ctx_p(al_cdr(Args), Shadow, IntVars, Tctx);
            false -> nil
        end
    end.

%% Conservatively prove that an expression terminates without trapping and references only in-scope variables under `tctx`.
xao_total_expr_ctx_p(Expr, Shadow, IntVars, Tctx) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> case (is_atom(Expr) andalso (not (Expr =:= true)) andalso (not (Expr =:= nil orelse Expr =:= []))) of
            true ->
                Ivk = al_map_get_or(IntVars, Expr, nil),
                ((al_map_get_or(Shadow, Expr, nil) =:= true) orelse
                    ((not (Ivk =:= nil orelse Ivk =:= [])) andalso (not (Ivk =:= 'non-int'))));
            false -> true
        end;
        false -> case (not (is_atom(al_car(Expr)) andalso al_truthy(xao_proper_list_p(Expr)))) of
            true -> nil;
            false -> Op = al_car(Expr),
            Args = al_cdr(Expr),
            case (Op =:= quote) of
                true -> xao_list_len_eq(Args, 1);
                false -> case (Op =:= 'if') of
                    true -> Alen = xao_proper_list_len(Args),
                    case ((Alen =:= 2) orelse (Alen =:= 3)) of
                        true ->
                            xao_total_expr_list_ctx_p(Args, Shadow, IntVars, Tctx);
                        false -> nil
                    end;
                    false -> case ((Op =:= 'and') orelse (Op =:= 'or') orelse (Op =:= progn)) of
                        true -> xao_total_expr_list_ctx_p(Args, Shadow, IntVars, Tctx);
                        false -> case maps:is_key(Op, Shadow) of
                            true -> nil;
                            false -> Alen_1 = xao_proper_list_len(Args),
                            case al_truthy(xao_total_pred1_op_p(Op)) of
                                true -> case (Alen_1 =:= 1) of
                                    true ->
                                        xao_total_expr_list_ctx_p(Args, Shadow, IntVars, Tctx);
                                    false -> nil
                                end;
                                false -> case ((Op =:= eq) orelse (Op =:= equal) orelse (Op =:= cons) orelse (Op =:= append)) of
                                    true -> case (Alen_1 =:= 2) of
                                        true ->
                                            xao_total_expr_list_ctx_p(Args, Shadow, IntVars, Tctx);
                                        false -> nil
                                    end;
                                    false -> case (Op =:= reverse) of
                                        true -> case (Alen_1 =:= 1) of
                                            true ->
                                                xao_total_expr_list_ctx_p(Args, Shadow, IntVars, Tctx);
                                            false -> nil
                                        end;
                                        false -> case ((Op =:= list) orelse (Op =:= vec)) of
                                            true -> xao_total_expr_list_ctx_p(Args, Shadow, IntVars, Tctx);
                                            false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                                                true -> case ((Alen_1 =:= 2) orelse ((Op =:= '-') andalso (Alen_1 =:= 1))) of
                                                    true ->
                                                        xao_total_int_list_p(Args, Shadow, IntVars);
                                                    false -> nil
                                                end;
                                                false -> case al_truthy(xao_total_cmp_int_op_p(Op)) of
                                                    true -> case (Alen_1 =:= 2) of true -> xao_total_int_list_p(Args, Shadow, IntVars); false -> nil end;
                                                    false -> case al_truthy(xao_fix_op_p(Op)) of
                                                        true -> case ((Alen_1 =:= 2) orelse ((Op =:= 'fx-') andalso (Alen_1 =:= 1))) of
                                                            true ->
                                                                xao_total_fix_list_p(Args, Shadow, IntVars);
                                                            false -> nil
                                                        end;
                                                        false -> case al_truthy(xao_total_cmp_fix_op_p(Op)) of
                                                            true -> case (Alen_1 =:= 2) of true -> xao_total_fix_list_p(Args, Shadow, IntVars); false -> nil end;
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
    end.

%% Conservatively prove that an expression terminates without trapping and references only in-scope variables (default empty type context).
xao_total_expr_p(Expr, Shadow, IntVars) ->
    xao_total_expr_ctx_p(Expr, Shadow, IntVars, nil).

%% Dispatch a law's type/totality guard kind under type/effect context `tctx`.
xao_expr_satisfies_req_ctx_p(E, Kind, Shadow, IntVars, Tctx) ->
    case (Kind =:= int) of
        true -> xao_int_result_p(E, Shadow, IntVars);
        false -> case (Kind =:= fix) of
            true -> xao_fix_result_p(E, Shadow, IntVars);
            false -> case (Kind =:= 'total-int') of
                true -> xao_total_int_p(E, Shadow, IntVars);
                false -> case (Kind =:= 'total-fix') of
                    true -> xao_total_fix_p(E, Shadow, IntVars);
                    false -> case (Kind =:= list) of
                        true -> xao_list_result_p(E, Shadow, IntVars);
                        false -> case (Kind =:= total) of
                            true -> xao_total_expr_ctx_p(E, Shadow, IntVars, Tctx);
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Dispatch a law's type/totality guard kind (int, fix, total-int, total-fix, list, total) on an expression.
xao_expr_satisfies_req_p(E, Kind, Shadow, IntVars) ->
    xao_expr_satisfies_req_ctx_p(E, Kind, Shadow, IntVars, nil).

%% Return true if any pattern in a list references a lexically shadowed operator or literal symbol.
xao_pat_uses_shadow_list_p(Pats, Shadow) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> nil;
        false -> case al_truthy(xao_pat_uses_shadow_p(al_car(Pats), Shadow)) of
            true -> true;
            false -> xao_pat_uses_shadow_list_p(al_cdr(Pats), Shadow)
        end
    end.

%% Check whether a compiled law pattern mentions any shadowed operator, t, or nil binding.
xao_pat_uses_shadow_p(Pat, Shadow) ->
    case ((Shadow =:= nil orelse Shadow =:= []) orelse (al_len(Shadow) =:= 0)) of
        true -> nil;
        false ->
            Tag = al_car(Pat),
            case (Tag =:= papp) of
                true -> case maps:is_key(al_nth(1, Pat), Shadow) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xao_pat_uses_shadow_list_p(al_nth(2, Pat), Shadow)
                end;
                false -> case (Tag =:= plit) of
                    true -> V = al_cdr(Pat),
                    case (V =:= nil orelse V =:= []) of
                        true -> maps:is_key('__xa_nil_sym', Shadow);
                        false -> case is_atom(V) of
                            true -> maps:is_key(V, Shadow);
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end
    end.

%% Verify that every matched variable requiring purity bound a pure expression under type/effect context `tctx`.
xao_check_env_pure_ctx(Pvars, Env, ImpureFns, Shadow, Tctx) ->
    case (Pvars =:= nil orelse Pvars =:= []) of
        true -> true;
        false ->
            V = al_car(Pvars),
            case (not maps:is_key(V, Env)) of
                true -> nil;
                false -> case al_truthy(xao_pure_expr_sh_ctx_p(maps:get(V, Env, nil), Shadow, ImpureFns, Tctx)) of
                    true -> xao_check_env_pure_ctx(al_cdr(Pvars), Env, ImpureFns, Shadow, Tctx);
                    false -> nil
                end
            end
    end.

%% Verify that every matched variable requiring purity bound a pure expression.
xao_check_env_pure(Pvars, Env, ImpureFns, Shadow) ->
    xao_check_env_pure_ctx(Pvars, Env, ImpureFns, Shadow, nil).

%% Verify that every matched variable satisfies its law's type and totality guard requirements under `tctx`.
xao_check_env_reqs_ctx(Reqs, Env, Shadow, IntVars, Tctx) ->
    case (Reqs =:= nil orelse Reqs =:= []) of
        true -> true;
        false ->
            Rq = al_car(Reqs),
            V = al_car(Rq),
            Kind = al_cdr(Rq),
            case (not maps:is_key(V, Env)) of
                true -> nil;
                false -> case al_truthy(xao_expr_satisfies_req_ctx_p(maps:get(V, Env, nil), Kind, Shadow, IntVars, Tctx)) of
                    true -> xao_check_env_reqs_ctx(al_cdr(Reqs), Env, Shadow, IntVars, Tctx);
                    false -> nil
                end
            end
    end.

%% Verify that every matched variable satisfies its law's type and totality guard requirements.
xao_check_env_reqs(Reqs, Env, Shadow, IntVars) ->
    xao_check_env_reqs_ctx(Reqs, Env, Shadow, IntVars, nil).

%% Built-in laws whose result is statically narrower than the redex: the compiler types and/or forms, car/cdr of a
%% cons, (append nil x) and generic + - * results as `any`, while the result is a typed variable or literal, so the
%% rewrite could expose a static type error in typed or dead code.
% -spec xao_type_narrowing_law_p(any()) -> boolean().
xao_type_narrowing_law_p(Rname) ->
    ((Rname =:= 'and-true') orelse
        (Rname =:= 'and-false') orelse
        (Rname =:= 'or-false') orelse
        (Rname =:= 'or-true') orelse
        (Rname =:= 'append-nil-l') orelse
        (Rname =:= 'car-cons') orelse
        (Rname =:= 'cdr-cons') orelse
        (Rname =:= 'add-zero-r') orelse
        (Rname =:= 'add-zero-l') orelse
        (Rname =:= 'sub-zero-r') orelse
        (Rname =:= 'sub-self') orelse
        (Rname =:= 'mul-one-r') orelse
        (Rname =:= 'mul-one-l') orelse
        (Rname =:= 'mul-zero-r') orelse
        (Rname =:= 'mul-zero-l') orelse
        (Rname =:= 'add-sub-cancel') orelse
        (Rname =:= 'sub-add-cancel')).

%% Static class the compiler certainly gives an if branch: fixnum literals, fixnum-kind variables (i64/int/fixnum
%% parameters, fixnum lets) and fixnum/length ops are i64, other literals have their own class; nil means unknown.
% -spec xao_branch_class(any(), any(), xao_sym_any_map()) -> any().
xao_branch_class(E, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(E)) of
        true -> case al_truthy(xao_fixnum_fits(E)) of
            true -> i64;
            false -> bigint
        end;
        false -> case is_atom(E) of
            true -> case (al_map_get_or(IntVars, E, nil) =:= fix) of
                true -> i64;
                false -> nil
            end;
            false -> case is_number(E) of
                true -> f64;
                false -> case is_list(E) of
                    true -> str;
                    false -> case al_truthy(xao_fl_form_p(E)) of
                        true -> f64;
                        false -> case (not ((is_list(E) andalso E =/= []) andalso
                            is_atom(al_car(E)) andalso
                            al_truthy(xao_proper_list_p(E)))) of
                            true -> nil;
                            false -> case (al_car(E) =:= quote) of
                                true -> case (al_truthy(xao_list_len_eq(E, 2)) andalso
                                    is_atom(al_car(al_cdr(E))) andalso
                                    (not al_null(al_car(al_cdr(E))))) of
                                    true -> sym;
                                    false -> nil
                                end;
                                false -> case maps:is_key(al_car(E), Shadow) of
                                    true -> nil;
                                    false -> case al_truthy(xao_fix_op_p(al_car(E))) of
                                        true -> case (al_truthy(xao_list_len_eq(E, 3)) orelse
                                            ((al_car(E) =:= 'fx-') andalso al_truthy(xao_list_len_eq(E, 2)))) of
                                            true -> i64;
                                            false -> nil
                                        end;
                                        false -> case al_truthy(xao_int_ret1_op_p(al_car(E))) of
                                            true -> case al_truthy(xao_list_len_eq(E, 2)) of
                                                true -> i64;
                                                false -> nil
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

%% An if-true/if-false rewrite keeps the static type only when both branches are equal or share a certain class
%% (the compiler types (if t a b) as the join of both branches, `any` when they differ).
% -spec xao_if_branches_same_class_p(any(), any(), any(), xao_sym_any_map()) -> boolean().
xao_if_branches_same_class_p(A, B, Shadow, IntVars) ->
    case (A =:= B) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Ca = xao_branch_class(A, Shadow, IntVars),
                ((not (Ca =:= nil orelse Ca =:= [])) andalso (Ca =:= xao_branch_class(B, Shadow, IntVars)))
            end
    end.

%% Literal, quoted symbol or fixnum variable: statically valid and bound, so dropping it never hides an unbound name
%% or a bad call that made the original fail to compile.
% -spec xao_trivial_term_p(any(), any(), xao_sym_any_map()) -> boolean().
xao_trivial_term_p(E, Shadow, IntVars) ->
    case (not al_null(xao_branch_class(E, Shadow, IntVars))) of
        true ->
            case (not (is_list(E) andalso E =/= [])) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xao_fl_form_p(E) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (al_car(E) =:= quote)
                    end
            end;
        false -> nil
    end.

%% if-true/if-false: the kept and dropped branches must share a certain class (the compiler joins them) and the dropped
%% branch must be trivial, or both branches equal.
% -spec xao_if_drop_ok_p(any(), any(), any(), xao_sym_any_map()) -> boolean().
xao_if_drop_ok_p(Kept, Dropped, Shadow, IntVars) ->
    case (Kept =:= Dropped) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(xao_trivial_term_p(Dropped, Shadow, IntVars)) of
                true ->
                    xao_if_branches_same_class_p(Kept, Dropped, Shadow, IntVars);
                false -> nil
            end
    end.

%% Root exception: at the root of a def body declaring a plain return type of class k, a narrowing rewrite whose result
%% certainly has class k passes the return check, and callers only see the declaration; car/cdr-cons drop trivially.
% -spec xao_root_narrow_ok_p(any(), any(), any(), any(), xao_sym_any_map(), any()) -> boolean().
xao_root_narrow_ok_p(Rname, Env, Res, Shadow, IntVars, K) ->
    case (not (K =:= nil orelse K =:= [])) of
        true ->
            case (xao_branch_class(Res, Shadow, IntVars) =:= K) of
                true ->
                    case (Rname =:= 'car-cons') of
                        true -> case maps:is_key(b, Env) of
                            true ->
                                xao_trivial_term_p(maps:get(b, Env, nil), Shadow, IntVars);
                            false -> nil
                        end;
                        false -> case (Rname =:= 'cdr-cons') of
                            true -> case maps:is_key(a, Env) of
                                true ->
                                    xao_trivial_term_p(maps:get(a, Env, nil), Shadow, IntVars);
                                false -> nil
                            end;
                            false -> true
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Return true if a built-in rewrite law is an i64/integer-specific algebraic rule.
% -spec xao_i64_law_p(any()) -> boolean().
xao_i64_law_p(Rname) ->
    ((Rname =:= 'fxmul-2-r') orelse
        (Rname =:= 'fxmul-4-r') orelse
        (Rname =:= 'fxmul-8-r') orelse
        (Rname =:= 'fxmul-2-l') orelse
        (Rname =:= 'fxmul-4-l') orelse
        (Rname =:= 'fxmul-8-l') orelse
        (Rname =:= 'fxadd-zero-r') orelse
        (Rname =:= 'fxadd-zero-l') orelse
        (Rname =:= 'fxsub-zero-r') orelse
        (Rname =:= 'fxsub-self') orelse
        (Rname =:= 'fxadd-sub-cancel') orelse
        (Rname =:= 'fxsub-add-cancel') orelse
        (Rname =:= 'fxmul-one-r') orelse
        (Rname =:= 'fxmul-one-l') orelse
        (Rname =:= 'fxmul-zero-r') orelse
        (Rname =:= 'fxmul-zero-l') orelse
        (Rname =:= 'fxand-zero-r') orelse
        (Rname =:= 'fxand-zero-l') orelse
        (Rname =:= 'fxor-zero-r') orelse
        (Rname =:= 'fxor-zero-l') orelse
        (Rname =:= 'fxxor-zero-r') orelse
        (Rname =:= 'fxxor-zero-l') orelse
        (Rname =:= 'fxxor-self') orelse
        (Rname =:= 'fxshl-zero') orelse
        (Rname =:= 'fxshr-zero') orelse
        (Rname =:= 'fxadd-comm') orelse
        (Rname =:= 'fxadd-assoc') orelse
        (Rname =:= 'fxmul-comm') orelse
        (Rname =:= 'fxmul-distrib') orelse
        (Rname =:= 'add-zero-r') orelse
        (Rname =:= 'add-zero-l') orelse
        (Rname =:= 'sub-zero-r') orelse
        (Rname =:= 'sub-self') orelse
        (Rname =:= 'mul-one-r') orelse
        (Rname =:= 'mul-one-l') orelse
        (Rname =:= 'mul-zero-r') orelse
        (Rname =:= 'mul-zero-l') orelse
        (Rname =:= 'add-sub-cancel') orelse
        (Rname =:= 'sub-add-cancel') orelse
        (Rname =:= 'add-comm') orelse
        (Rname =:= 'add-assoc') orelse
        (Rname =:= 'mul-comm') orelse
        (Rname =:= 'mul-distrib')).

%% Built-in laws that stay sound on a value whose declared static type is exact `int`: the exact ring rewrites over
%% Z and the structural, type-agnostic ones. Every other rewrite, the fixnum-only `fx` family and all custom laws
%% included, fails closed on an `int` or `num` operand instead of assuming 61-bit wrap-or-trap semantics.
% -spec xao_exact_int_safe_law_p(any()) -> boolean().
xao_exact_int_safe_law_p(Rname) ->
    ((Rname =:= 'add-comm') orelse
        (Rname =:= 'add-assoc') orelse
        (Rname =:= 'mul-comm') orelse
        (Rname =:= 'mul-distrib') orelse
        (Rname =:= 'add-zero-r') orelse
        (Rname =:= 'add-zero-l') orelse
        (Rname =:= 'sub-zero-r') orelse
        (Rname =:= 'sub-self') orelse
        (Rname =:= 'mul-one-r') orelse
        (Rname =:= 'mul-one-l') orelse
        (Rname =:= 'mul-zero-r') orelse
        (Rname =:= 'mul-zero-l') orelse
        (Rname =:= 'add-sub-cancel') orelse
        (Rname =:= 'sub-add-cancel') orelse
        (Rname =:= 'if-true') orelse
        (Rname =:= 'if-false') orelse
        (Rname =:= 'if-same') orelse
        (Rname =:= 'and-true') orelse
        (Rname =:= 'and-false') orelse
        (Rname =:= 'or-false') orelse
        (Rname =:= 'or-true') orelse
        (Rname =:= 'append-nil-l') orelse
        (Rname =:= 'car-cons') orelse
        (Rname =:= 'cdr-cons')).

%% Iterative scan for a variable of declared `int` or `num` type anywhere inside an expression, vectors and quoted
%% subforms included, so the fail-closed fixnum guard never misses an operand buried in a nested form; `num-only`
%% narrows the scan to the numeric kind alone.
% local
% -spec xao_expr_has_kind_loop(list(any()), xao_sym_any_map(), boolean()) -> boolean().
xao_expr_has_kind_loop(Stk, IntVars, NumOnly) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_list(E) andalso E =/= []) of
                true -> xao_expr_has_kind_loop([al_car(E) | al_cons(al_cdr(E), Rem)], IntVars, NumOnly);
                false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                    true -> xao_expr_has_kind_loop(xao_push_vec_elems(E, al_wrap((al_len(E) - 1)), Rem), IntVars, NumOnly);
                    false -> case (is_atom(E) andalso
                        (not (E =:= nil orelse E =:= [])) andalso
                        al_truthy(case al_truthy(NumOnly) of
                            true -> xao_var_is_num_typed_p(E, IntVars);
                            false -> xao_var_is_nonfix_typed_p(E, IntVars)
                        end)) of
                        true -> true;
                        false -> xao_expr_has_kind_loop(Rem, IntVars, NumOnly)
                    end
                end
            end
    end.

%% Return true if an expression mentions any value of declared static type `int`/`integer` or `num`/`number`.
% -spec xao_expr_has_nonfix_typed_p(any(), xao_sym_any_map()) -> boolean().
xao_expr_has_nonfix_typed_p(E, IntVars) ->
    xao_expr_has_kind_loop([E], IntVars, nil).

%% Return true if an expression mentions any value of declared static type `num`/`number`.
% -spec xao_expr_has_num_typed_p(any(), xao_sym_any_map()) -> boolean().
xao_expr_has_num_typed_p(E, IntVars) ->
    xao_expr_has_kind_loop([E], IntVars, true).

%% Strictest fail-closed kind an expression forces on a binder that captures its value, so the `int`/`num` facts
%% of the operands survive every binding form instead of decaying into a plain integer or non-int fact: nil when no
%% `int` or `num` value is involved, `'exact-int` when no `num` value is involved and the expression provably
%% produces an exact integer, and `'num` otherwise.
% -spec xao_expr_taint_kind(any(), any(), xao_sym_any_map()) -> any().
xao_expr_taint_kind(E, Shadow, IntVars) ->
    case (not al_truthy(xao_expr_has_nonfix_typed_p(E, IntVars))) of
        true -> nil;
        false -> case ((not al_truthy(xao_expr_has_num_typed_p(E, IntVars))) andalso
            al_truthy(xao_int_result_p(E, Shadow, IntVars))) of
            true -> 'exact-int';
            false -> num
        end
    end.

%% Kind a scrutinee forces on every variable its match patterns bind: its `int`/`num` taint first (the strictest
%% fact), then `'non-int` when the scrutinee may be a non-integer, else no fact at all.
% -spec xao_scrutinee_pvar_kind(any(), boolean(), any(), xao_sym_any_map()) -> any().
xao_scrutinee_pvar_kind(E, MayBeNonInt, Shadow, IntVars) ->
    Tk = xao_expr_taint_kind(E, Shadow, IntVars),
    case (not (Tk =:= nil orelse Tk =:= [])) of
        true -> Tk;
        false -> case al_truthy(MayBeNonInt) of
            true -> 'non-int';
            false -> nil
        end
    end.

%% Record one type-environment kind for a list of binder symbols.
% -spec xao_intvars_put_syms(list(any()), any(), xao_sym_any_map()) -> xao_sym_any_map().
xao_intvars_put_syms(Syms, K, Iv) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Iv;
        false ->
            S = al_car(Syms),
            case is_atom(S) of
                true -> xao_intvars_put_syms(al_cdr(Syms), K, al_put(Iv, S, K));
                false -> xao_intvars_put_syms(al_cdr(Syms), K, Iv)
            end
    end.

%% Bind match pattern variables with the kind their scrutinee forces: no fact, `'non-int`, or the scrutinee's
%% fail-closed `int`/`num` taint, which a pattern variable must inherit so a fixnum rewrite cannot observe it.
% -spec xao_intvars_bind_pat_vars(list(any()), any(), xao_sym_any_map()) -> xao_sym_any_map().
xao_intvars_bind_pat_vars(Pvars, K, Iv) ->
    case (K =:= nil orelse K =:= []) of
        true -> xao_intvars_del_syms(Pvars, Iv);
        false -> case (K =:= 'non-int') of
            true -> xao_intvars_mark_non_int_syms(Pvars, Iv);
            false -> xao_intvars_put_syms(Pvars, K, Iv)
        end
    end.

%% Return true if any law-matched substitution entry mentions an `int`- or `num`-typed value.
% -spec xao_env_has_nonfix_typed_p(any(), any(), xao_sym_any_map()) -> boolean().
xao_env_has_nonfix_typed_p(Ks, Env, IntVars) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(xao_expr_has_nonfix_typed_p(maps:get(al_car(Ks), Env, nil), IntVars)) of
            true -> true;
            false -> xao_env_has_nonfix_typed_p(al_cdr(Ks), Env, IntVars)
        end
    end.

%% Fail-closed T11 guard: a rewrite that is not certified sound over exact integers may not fire when any matched
%% operand mentions an `int` or `num` value, since neither carries the fix61 range those rewrites reason with.
% -spec xao_law_exact_int_blocked_p(any(), any(), any(), xao_sym_any_map()) -> boolean().
xao_law_exact_int_blocked_p(Rname, Ks, Env, IntVars) ->
    case (not al_truthy(xao_exact_int_safe_law_p(Rname))) of
        true ->
            xao_env_has_nonfix_typed_p(Ks, Env, IntVars);
        false -> nil
    end.

%% Push a list of expressions paired with a shared `(sh, iv)` environment onto the non-int analysis worklist.
xao_push_ni_exprs(Xs, Sh, Iv, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xao_push_ni_exprs(al_cdr(Xs), Sh, Iv, al_cons(al_vec([al_car(Xs), Sh, Iv]), Stk))
    end.

%% Push result-position cond clause tails onto the non-int worklist and report whether a catch-all clause was seen.
xao_push_ni_cond(Clauses, Sh, Iv, Stk, HasCa) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> al_cons(HasCa, Stk);
        false ->
            Cl = al_car(Clauses),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl)))) of
                true -> [nil];
                false ->
                    Tst = al_car(Cl),
                    Ca = case HasCa of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case is_atom(Tst) of
                                true ->
                                    case (not maps:is_key(Tst, Sh)) of true -> xao_cond_marker_p(Tst); false -> nil end;
                                false -> nil
                            end
                    end,
                    xao_push_ni_cond(al_cdr(Clauses), Sh, Iv, al_cons(al_vec([xao_last_elem(Cl), Sh, Iv]), Stk), Ca)
            end
    end.

%% Push result-position case clause tails onto the non-int worklist and report whether an else/t catch-all clause was seen.
xao_push_ni_case(Clauses, Sh, Iv, Stk, HasCa) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> al_cons(HasCa, Stk);
        false ->
            Cl = al_car(Clauses),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl)))) of
                true -> [nil];
                false ->
                    Ca = case HasCa of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            ((al_car(Cl) =:= 'else') orelse (al_car(Cl) =:= true))
                    end,
                    xao_push_ni_case(
                        al_cdr(Clauses),
                        Sh,
                        Iv,
                        al_cons(al_vec([xao_last_elem(al_cdr(Cl)), Sh, Iv]), Stk),
                        Ca
                    )
            end
    end.

%% Push result-position match clause tails onto the non-int worklist, binding pattern vars with the kind their
%% scrutinee forces (`'non-int`, or its fail-closed `int`/`num` taint).
xao_push_ni_match(Clauses, Sh, Iv, ScrutK, Stk) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Clauses),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl)))) of
                true -> [nil];
                false ->
                    {values, Pat, _Hg, _G, Body, _Wkw} = xao_split_match_clause(Cl),
                    case (Body =:= nil orelse Body =:= []) of
                        true -> [nil];
                        false ->
                            Pvars = xao_collect_match_pat_vars(Pat, nil),
                            Csh = xao_shadow_add_syms(Pvars, Sh),
                            Civ = xao_intvars_bind_pat_vars(Pvars, ScrutK, Iv),
                            xao_push_ni_match(
                                al_cdr(Clauses),
                                Sh,
                                Iv,
                                ScrutK,
                                al_cons(al_vec([xao_last_elem(Body), Csh, Civ]), Stk)
                            )
                    end
            end
    end.

%% Propagate positional `'non-int` facts from `(values e1 ...)` into `bind`/`mv-let` binders, with declared `int`
%% and `num` binders taking their fail-closed kind and untyped binders inheriting their value's `int`/`num` taint.
xao_bind_mv_values_loop(Vars, Vals, Shadow, EvalIv, TargetIv, Tctx) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> TargetIv;
        false ->
            V = al_car(Vars),
            Ps = xao_param_sym(V),
            Pt = xao_param_type(V),
            Dk = xao_declared_type_kind_al(Pt, xao_tctx_aliases(Tctx)),
            HasVal = (is_list(Vals) andalso Vals =/= []),
            Tk = case al_truthy(HasVal) of
                true -> xao_expr_taint_kind(al_car(Vals), Shadow, EvalIv);
                false -> nil
            end,
            Nvals = case al_truthy(HasVal) of
                true -> al_cdr(Vals);
                false -> nil
            end,
            case (Ps =:= nil orelse Ps =:= []) of
                true -> xao_bind_mv_values_loop(al_cdr(Vars), Nvals, Shadow, EvalIv, TargetIv, Tctx);
                false ->
                    Iv1 = case (not (Dk =:= nil orelse Dk =:= [])) of
                        true -> al_put(TargetIv, Ps, Dk);
                        false -> case (not (Tk =:= nil orelse Tk =:= [])) of
                            true -> al_put(TargetIv, Ps, Tk);
                            false -> case (al_truthy(xao_non_int_type_p(Pt)) orelse
                                (not al_truthy(HasVal)) orelse
                                al_truthy(xao_expr_may_be_non_int_ctx_p(al_car(Vals), Shadow, EvalIv, Tctx))) of
                                true -> al_put(TargetIv, Ps, 'non-int');
                                false -> maps:remove(Ps, TargetIv)
                            end
                        end
                    end,
                    xao_bind_mv_values_loop(al_cdr(Vars), Nvals, Shadow, EvalIv, Iv1, Tctx)
            end
    end.

%% Propagate non-int status and the `int`/`num` taint of a single-expression `bind`/`mv-let` RHS into its binders,
%% with declared `int` and `num` binders keeping their own fail-closed kind.
% -spec xao_bind_mv_single_loop(any(), boolean(), any(), any(), any()) -> any().
xao_bind_mv_single_loop(Vars, RhsNi, RhsTk, TargetIv, Aliases) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> TargetIv;
        false ->
            V = al_car(Vars),
            Ps = xao_param_sym(V),
            Pt = xao_param_type(V),
            Dk = xao_declared_type_kind_al(Pt, Aliases),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> xao_bind_mv_single_loop(al_cdr(Vars), RhsNi, RhsTk, TargetIv, Aliases);
                false ->
                    Iv1 = case (not (Dk =:= nil orelse Dk =:= [])) of
                        true -> al_put(TargetIv, Ps, Dk);
                        false -> case (not (RhsTk =:= nil orelse RhsTk =:= [])) of
                            true -> al_put(TargetIv, Ps, RhsTk);
                            false -> case (al_truthy(RhsNi) orelse al_truthy(xao_non_int_type_p(Pt))) of
                                true -> al_put(TargetIv, Ps, 'non-int');
                                false -> maps:remove(Ps, TargetIv)
                            end
                        end
                    end,
                    xao_bind_mv_single_loop(al_cdr(Vars), RhsNi, RhsTk, Iv1, Aliases)
            end
    end.

%% Update `target-iv` for `bind`/`mv-let` binders, propagating union/pid/non-int status precisely from `(values ...)` or single-expr RHS.
xao_bind_update_mv_intvars(Vars, Rhs, Shadow, EvalIv, TargetIv, Tctx) ->
    case ((is_list(Rhs) andalso Rhs =/= []) andalso
        al_truthy(xao_proper_list_p(Rhs)) andalso
        (al_car(Rhs) =:= values) andalso
        (not maps:is_key(values, Shadow))) of
        true -> xao_bind_mv_values_loop(Vars, al_cdr(Rhs), Shadow, EvalIv, TargetIv, Tctx);
        false ->
            xao_bind_mv_single_loop(
                Vars,
                xao_expr_may_be_non_int_ctx_p(Rhs, Shadow, EvalIv, Tctx),
                xao_expr_taint_kind(Rhs, Shadow, EvalIv),
                TargetIv,
                xao_tctx_aliases(Tctx)
            )
    end.

%% Conservative tail-recursive worklist checking whether an expression may evaluate to a non-integer value under type/effect context `tctx`.
% -spec xao_expr_may_be_non_int_loop_ctx(any(), any()) -> boolean().
xao_expr_may_be_non_int_loop_ctx(Stk, Tctx) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Item = al_car(Stk),
            E = al_at(Item, 0),
            Sh = al_at(Item, 1),
            Iv = al_at(Item, 2),
            Rem = al_cdr(Stk),
            case al_truthy(xao_int_lit_p(E)) of
                true -> xao_expr_may_be_non_int_loop_ctx(Rem, Tctx);
                false -> case ((E =:= nil orelse E =:= []) orelse
                    (E =:= true) orelse
                    is_list(E) orelse
                    is_float(E) orelse
                    al_truthy(xao_fl_form_p(E))) of
                    true -> true;
                    false -> case is_atom(E) of
                        true -> K = al_map_get_or(Iv, E, nil),
                        case ((K =:= 'non-int') orelse (K =:= list) orelse (K =:= num)) of
                            true -> true;
                            false -> xao_expr_may_be_non_int_loop_ctx(Rem, Tctx)
                        end;
                        false -> case (not ((is_list(E) andalso E =/= []) andalso
                            al_truthy(xao_proper_list_p(E)) andalso
                            is_atom(al_car(E)))) of
                            true -> true;
                            false -> Hd = al_car(E),
                            Args = al_cdr(E),
                            case al_truthy(xao_int_result_p(E, Sh, Iv)) of
                                true -> xao_expr_may_be_non_int_loop_ctx(Rem, Tctx);
                                false -> case maps:is_key(Hd, Sh) of
                                    true -> true;
                                    false -> case (Hd =:= 'if') of
                                        true -> case al_truthy(xao_list_len_eq(Args, 3)) of
                                            true ->
                                                xao_expr_may_be_non_int_loop_ctx(
                                                    [al_vec([al_car(al_cdr(Args)), Sh, Iv]) | al_cons(al_vec([al_nth(2, Args), Sh, Iv]), Rem)],
                                                    Tctx
                                                );
                                            false -> true
                                        end;
                                        false -> case ((Hd =:= progn) orelse (Hd =:= 'with-arena') orelse (Hd =:= 'catch-return')) of
                                            true -> case (is_list(Args) andalso Args =/= []) of
                                                true -> xao_expr_may_be_non_int_loop_ctx(al_cons(al_vec([xao_last_elem(Args), Sh, Iv]), Rem), Tctx);
                                                false -> true
                                            end;
                                            false -> case (Hd =:= 'or') of
                                                true -> case (is_list(Args) andalso Args =/= []) of
                                                    true -> xao_expr_may_be_non_int_loop_ctx(xao_push_ni_exprs(Args, Sh, Iv, Rem), Tctx);
                                                    false -> true
                                                end;
                                                false -> case (((Hd =:= 'let') orelse (Hd =:= 'par-let')) andalso
                                                    (xao_proper_list_len(E) >= 3) andalso
                                                    al_truthy(xao_proper_list_p(al_car(al_cdr(E)))) andalso
                                                    al_truthy(xao_valid_let_binds_with_p(al_car(al_cdr(E)), nil, Tctx))) of
                                                    true -> Bnds = al_car(al_cdr(E)),
                                                    Body = al_cdr(al_cdr(E)),
                                                    Muts = xao_collect_setq_vars_list(Body, xao_binds_rhs_setq_syms(Bnds, nil)),
                                                    Iv0 = xao_intvars_del_mut_syms(Muts, Iv),
                                                    {values, Bsh, Biv0} = xao_let_update_envs_ctx(Bnds, Sh, Iv0, Sh, Iv0, Tctx),
                                                    Biv = xao_intvars_del_mut_syms(Muts, Biv0),
                                                    xao_expr_may_be_non_int_loop_ctx(al_cons(al_vec([xao_last_elem(Body), Bsh, Biv]), Rem), Tctx);
                                                    false -> case ((Hd =:= 'let*') andalso
                                                        (xao_proper_list_len(E) >= 3) andalso
                                                        al_truthy(xao_proper_list_p(al_car(al_cdr(E)))) andalso
                                                        al_truthy(xao_valid_let_binds_with_p(al_car(al_cdr(E)), nil, Tctx))) of
                                                        true -> Bnds_1 = al_car(al_cdr(E)),
                                                        Body_1 = al_cdr(al_cdr(E)),
                                                        Muts_1 = xao_collect_setq_vars_list(Body_1, xao_binds_rhs_setq_syms(Bnds_1, nil)),
                                                        Iv0_1 = xao_intvars_del_mut_syms(Muts_1, Iv),
                                                        {values, Bsh_1, Biv_1} = xao_letstar_final_envs_ctx(Bnds_1, Sh, Iv0_1, Muts_1, Tctx),
                                                        xao_expr_may_be_non_int_loop_ctx(al_cons(al_vec([xao_last_elem(Body_1), Bsh_1, Biv_1]), Rem), Tctx);
                                                        false -> case (((Hd =:= bind) orelse (Hd =:= 'mv-let')) andalso
                                                            (xao_proper_list_len(E) >= 4) andalso
                                                            al_truthy(xao_proper_list_p(al_car(al_cdr(E)))) andalso
                                                            al_truthy(xao_valid_typed_binders_with_p(al_car(al_cdr(E)), Tctx))) of
                                                            true -> Vars = al_car(al_cdr(E)),
                                                            Rhs = al_nth(2, E),
                                                            Body_2 = al_cdr(al_cdr(al_cdr(E))),
                                                            Bsh_2 = xao_shadow_add_params(Vars, Sh),
                                                            Iv0_2 = xao_intvars_del_mut_syms(xao_collect_setq_vars(Rhs, nil), Iv),
                                                            Biv_2 = xao_bind_update_mv_intvars(Vars, Rhs, Sh, Iv, Iv0_2, Tctx),
                                                            xao_expr_may_be_non_int_loop_ctx(al_cons(al_vec([xao_last_elem(Body_2), Bsh_2, Biv_2]), Rem), Tctx);
                                                            false -> case (Hd =:= 'cond') of
                                                                true -> R = xao_push_ni_cond(Args, Sh, Iv, Rem, nil),
                                                                case al_truthy(al_car(R)) of
                                                                    true -> xao_expr_may_be_non_int_loop_ctx(al_cdr(R), Tctx);
                                                                    false -> true
                                                                end;
                                                                false -> case ((Hd =:= 'case') andalso (is_list(Args) andalso Args =/= [])) of
                                                                    true -> Iv0_3 = xao_intvars_del_mut_syms(xao_collect_setq_vars(al_car(Args), nil), Iv),
                                                                    R_1 = xao_push_ni_case(al_cdr(Args), Sh, Iv0_3, Rem, nil),
                                                                    case al_truthy(al_car(R_1)) of
                                                                        true -> xao_expr_may_be_non_int_loop_ctx(al_cdr(R_1), Tctx);
                                                                        false -> true
                                                                    end;
                                                                    false -> case ((Hd =:= match) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                        true -> Scrut = al_car(Args),
                                                                        ScrutK = xao_scrutinee_pvar_kind(Scrut, xao_expr_may_be_non_int_ctx_p(Scrut, Sh, Iv, Tctx), Sh, Iv),
                                                                        Iv0_4 = xao_intvars_del_mut_syms(xao_collect_setq_vars(Scrut, nil), Iv),
                                                                        R_2 = xao_push_ni_match(al_cdr(Args), Sh, Iv0_4, ScrutK, Rem),
                                                                        case al_truthy(al_car(R_2)) of
                                                                            true -> xao_expr_may_be_non_int_loop_ctx(al_cdr(R_2), Tctx);
                                                                            false -> true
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
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Return true if an expression may evaluate to a non-i64 value under type/effect context `tctx`.
% -spec xao_expr_may_be_non_int_ctx_p(any(), any(), xao_sym_any_map(), any()) -> boolean().
xao_expr_may_be_non_int_ctx_p(E, Shadow, IntVars, Tctx) ->
    xao_expr_may_be_non_int_loop_ctx([al_vec([E, Shadow, IntVars])], Tctx).

%% Return true if an expression may evaluate to a non-i64 value (default empty type context).
% -spec xao_expr_may_be_non_int_p(any(), any(), xao_sym_any_map()) -> boolean().
xao_expr_may_be_non_int_p(E, Shadow, IntVars) ->
    xao_expr_may_be_non_int_loop_ctx([al_vec([E, Shadow, IntVars])], nil).

%% Return true if any law-matched substitution entry maps to a potentially non-i64 expression under `shadow`, `int-vars`, and `tctx`.
% -spec xao_env_has_non_int_ctx_p(any(), any(), any(), xao_sym_any_map(), any()) -> boolean().
xao_env_has_non_int_ctx_p(Ks, Env, Shadow, IntVars, Tctx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(xao_expr_may_be_non_int_ctx_p(maps:get(al_car(Ks), Env, nil), Shadow, IntVars, Tctx)) of
            true -> true;
            false -> xao_env_has_non_int_ctx_p(al_cdr(Ks), Env, Shadow, IntVars, Tctx)
        end
    end.

%% Return true if any law-matched substitution entry maps to a potentially non-i64 expression under `shadow` and `int-vars`.
% -spec xao_env_has_non_int_p(any(), any(), any(), xao_sym_any_map()) -> boolean().
xao_env_has_non_int_p(Ks, Env, Shadow, IntVars) ->
    xao_env_has_non_int_ctx_p(Ks, Env, Shadow, IntVars, nil).

%% Static-type guard for one law instance under type/effect context `tctx`. The T11 exact-int gate runs first: an
%% `int` or `num` operand carries no fix61 range, so every rewrite outside the exact-integer-safe set fails closed.
% -spec xao_law_type_ok_k_ctx_p(any(), any(), any(), any(), xao_sym_any_map(), any(), any()) -> boolean().
xao_law_type_ok_k_ctx_p(Rname, Env, Res, Shadow, IntVars, K, Tctx) ->
    case al_truthy(xao_law_exact_int_blocked_p(Rname, maps:keys(Env), Env, IntVars)) of
        true -> nil;
        false -> case (al_truthy(xao_i64_law_p(Rname)) andalso
            al_truthy(xao_env_has_non_int_ctx_p(maps:keys(Env), Env, Shadow, IntVars, Tctx))) of
            true -> nil;
            false -> case (K =:= untyped) of
                true -> true;
                false -> case al_truthy(xao_type_narrowing_law_p(Rname)) of
                    true -> xao_root_narrow_ok_p(Rname, Env, Res, Shadow, IntVars, K);
                    false -> case (Rname =:= 'if-true') of
                        true -> case maps:is_key(a, Env) of
                            true ->
                                case maps:is_key(b, Env) of
                                    true ->
                                        xao_if_drop_ok_p(maps:get(a, Env, nil), maps:get(b, Env, nil), Shadow, IntVars);
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> case (Rname =:= 'if-false') of
                            true -> case maps:is_key(a, Env) of
                                true ->
                                    case maps:is_key(b, Env) of
                                        true ->
                                            xao_if_drop_ok_p(maps:get(b, Env, nil), maps:get(a, Env, nil), Shadow, IntVars);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                            false -> true
                        end
                    end
                end
            end
        end
    end.

%% Static-type guard for one law instance (default empty type context).
% -spec xao_law_type_ok_k_p(any(), any(), any(), any(), xao_sym_any_map(), any()) -> boolean().
xao_law_type_ok_k_p(Rname, Env, Res, Shadow, IntVars, K) ->
    xao_law_type_ok_k_ctx_p(Rname, Env, Res, Shadow, IntVars, K, nil).

%% Independently verify a single root-level rewrite step (const-fold or forward/backward law) with full guards.
xao_verify_root_step(SubFrom, SubTo, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars) ->
    xao_verify_root_step_k_ctx(
        SubFrom,
        SubTo,
        RuleName,
        Dir,
        LawMap,
        ImpureFns,
        Shadow,
        IntVars,
        nil,
        nil
    ).

%% Root step verifier under type mode `k` and effect/alias context `tctx`.
xao_verify_root_step_k_ctx(SubFrom, SubTo, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, K, Tctx) ->
    case (RuleName =:= 'const-fold') of
        true -> case ((Dir =:= fwd) andalso
            (is_list(SubFrom) andalso SubFrom =/= []) andalso
            al_truthy(xao_list_len_eq(SubFrom, 3)) andalso
            is_atom(al_car(SubFrom)) andalso
            (not maps:is_key(al_car(SubFrom), Shadow))) of
            true ->
                Ev0 = xao_eval_const_fold(al_nth(0, SubFrom), al_nth(1, SubFrom), al_nth(2, SubFrom)),
                Ev = case (al_truthy(al_car(Ev0)) orelse (not ((K =:= i64) orelse (K =:= untyped)))) of
                    true -> Ev0;
                    false -> xao_eval_generic_fold(al_nth(0, SubFrom), al_nth(1, SubFrom), al_nth(2, SubFrom))
                end,
                case al_truthy(al_car(Ev)) of
                    true ->
                        (is_number(SubTo) andalso (al_cdr(Ev) =:= SubTo));
                    false -> nil
                end;
            false -> nil
        end;
        false -> case (not maps:is_key(RuleName, LawMap)) of
            true -> nil;
            false -> Law = maps:get(RuleName, LawMap, nil),
            case (al_truthy(xao_pat_uses_shadow_p(xao_law_lhs(Law), Shadow)) orelse
                al_truthy(xao_pat_uses_shadow_p(xao_law_rhs(Law), Shadow))) of
                true -> nil;
                false -> case (Dir =:= fwd) of
                    true -> M = xao_match_sexp(xao_law_lhs(Law), SubFrom, #{}),
                    case (M =:= nil orelse M =:= []) of
                        true -> nil;
                        false ->
                            Env = al_cdr(M),
                            case (not (al_truthy(xao_check_env_pure_ctx(xao_law_fwd_pure(Law), Env, ImpureFns, Shadow, Tctx)) andalso
                                al_truthy(xao_check_env_reqs_ctx(xao_law_fwd_reqs(Law), Env, Shadow, IntVars, Tctx)) andalso
                                al_truthy(xao_law_type_ok_k_ctx_p(RuleName, Env, SubTo, Shadow, IntVars, K, Tctx)))) of
                                true -> nil;
                                false ->
                                    Inst = xao_subst_sexp(xao_law_rhs(Law), Env),
                                    case al_truthy(al_car(Inst)) of true -> (al_cdr(Inst) =:= SubTo); false -> nil end
                            end
                    end;
                    false -> case ((Dir =:= bwd) andalso al_truthy(xao_law_bidi(Law))) of
                        true -> M_1 = xao_match_sexp(xao_law_rhs(Law), SubFrom, #{}),
                        case (M_1 =:= nil orelse M_1 =:= []) of
                            true -> nil;
                            false ->
                                Env_1 = al_cdr(M_1),
                                case (not (al_truthy(xao_check_env_pure_ctx(xao_law_bwd_pure(Law), Env_1, ImpureFns, Shadow, Tctx)) andalso
                                    al_truthy(xao_check_env_reqs_ctx(xao_law_bwd_reqs(Law), Env_1, Shadow, IntVars, Tctx)) andalso
                                    al_truthy(xao_law_type_ok_k_ctx_p(RuleName, Env_1, SubTo, Shadow, IntVars, K, Tctx)))) of
                                    true -> nil;
                                    false ->
                                        Inst_1 = xao_subst_sexp(xao_law_lhs(Law), Env_1),
                                        case al_truthy(al_car(Inst_1)) of true -> (al_cdr(Inst_1) =:= SubTo); false -> nil end
                                end
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Root step verifier under type mode k (see xao-law-type-ok-k-p) without extra effect/alias context.
xao_verify_root_step_k(SubFrom, SubTo, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, K) ->
    xao_verify_root_step_k_ctx(
        SubFrom,
        SubTo,
        RuleName,
        Dir,
        LawMap,
        ImpureFns,
        Shadow,
        IntVars,
        K,
        nil
    ).

%% Find exact single differing pair in two equal-length lists; returns (nil) if 0 or >1 diffs,
%% or (cons t (cons a b)) if exactly 1 diff.
xao_find_single_diff_loop(Xs, Ys, Found) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(Xs) andalso Xs =/= [])) orelse (not (is_list(Ys) andalso Ys =/= []))) of
            true -> nil;
            false -> case (al_car(Xs) =:= al_car(Ys)) of
                true -> xao_find_single_diff_loop(al_cdr(Xs), al_cdr(Ys), Found);
                false -> case (not (Found =:= nil orelse Found =:= [])) of
                    true -> nil;
                    false -> xao_find_single_diff_loop(al_cdr(Xs), al_cdr(Ys), al_cons(al_car(Xs), al_car(Ys)))
                end
            end
        end
    end.

%% Find the unique differing binding RHS between two structurally identical let binding lists.
xao_find_single_bind_diff(B1, B2, Found) ->
    case ((B1 =:= nil orelse B1 =:= []) andalso (B2 =:= nil orelse B2 =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(B1) andalso B1 =/= [])) orelse (not (is_list(B2) andalso B2 =/= []))) of
            true -> nil;
            false -> P1 = al_car(B1),
            P2 = al_car(B2),
            case (not ((is_list(P1) andalso P1 =/= []) andalso
                (is_list(P2) andalso P2 =/= []) andalso
                al_truthy(xao_list_len_eq(P1, 2)) andalso
                al_truthy(xao_list_len_eq(P2, 2)) andalso
                (al_car(P1) =:= al_car(P2)))) of
                true -> nil;
                false -> case (al_car(al_cdr(P1)) =:= al_car(al_cdr(P2))) of
                    true -> xao_find_single_bind_diff(al_cdr(B1), al_cdr(B2), Found);
                    false -> case (not (Found =:= nil orelse Found =:= [])) of
                        true -> nil;
                        false -> xao_find_single_bind_diff(al_cdr(B1), al_cdr(B2), al_cons(al_car(al_cdr(P1)), al_car(al_cdr(P2))))
                    end
                end
            end
        end
    end.

%% Infer fix/int/list/non-int type knowledge for a binding under `tctx`, respecting declared non-int annotations and RHS non-int propagation.
%% A declared `int` or `num` binder keeps its fail-closed kind, and an untyped binder inherits the `int`/`num` taint
%% of its RHS, so neither can be refined into a fixnum fact by the shape of the right-hand side.
xao_bind_update_intvars_into_ctx(B, Shadow, EvalIv, TargetIv, Tctx) ->
    Vs = xao_bind_var_sym(B),
    case (Vs =:= nil orelse Vs =:= []) of
        true -> TargetIv;
        false ->
            HasRhs = case (is_list(B) andalso B =/= []) of true -> xao_list_len_eq(B, 2); false -> nil end,
            Bt = xao_bind_var_type(B),
            Dk = xao_declared_type_kind_al(Bt, xao_tctx_aliases(Tctx)),
            Tk = case al_truthy(HasRhs) of
                true -> xao_expr_taint_kind(al_car(al_cdr(B)), Shadow, EvalIv);
                false -> nil
            end,
            case (not (Dk =:= nil orelse Dk =:= [])) of
                true -> al_put(TargetIv, Vs, Dk);
                false -> case al_truthy(xao_non_int_type_p(Bt)) of
                    true -> case (al_truthy(HasRhs) andalso
                        al_truthy(xao_list_type_p(Bt)) andalso
                        al_truthy(xao_list_result_p(al_car(al_cdr(B)), Shadow, EvalIv))) of
                        true -> al_put(TargetIv, Vs, list);
                        false -> al_put(TargetIv, Vs, 'non-int')
                    end;
                    false -> case (not (Tk =:= nil orelse Tk =:= [])) of
                        true -> al_put(TargetIv, Vs, Tk);
                        false -> case (al_truthy(HasRhs) andalso al_truthy(xao_fix_result_p(al_car(al_cdr(B)), Shadow, EvalIv))) of
                            true -> al_put(TargetIv, Vs, fix);
                            false -> case (al_truthy(HasRhs) andalso al_truthy(xao_int_result_p(al_car(al_cdr(B)), Shadow, EvalIv))) of
                                true -> al_put(TargetIv, Vs, int);
                                false -> case (al_truthy(HasRhs) andalso al_truthy(xao_list_result_p(al_car(al_cdr(B)), Shadow, EvalIv))) of
                                    true -> al_put(TargetIv, Vs, list);
                                    false -> case (al_truthy(HasRhs) andalso
                                        al_truthy(xao_expr_may_be_non_int_ctx_p(al_car(al_cdr(B)), Shadow, EvalIv, Tctx))) of
                                        true -> al_put(TargetIv, Vs, 'non-int');
                                        false -> maps:remove(Vs, TargetIv)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Infer fix/int/list/non-int type knowledge for a binding without extra effect/alias context.
xao_bind_update_intvars_into(B, Shadow, EvalIv, TargetIv) ->
    xao_bind_update_intvars_into_ctx(B, Shadow, EvalIv, TargetIv, nil).

%% Update an integer/list type environment in place from one let* binding under `tctx`.
xao_bind_update_intvars_ctx(B, Shadow, Iv, Tctx) ->
    xao_bind_update_intvars_into_ctx(B, Shadow, Iv, Iv, Tctx).

%% Update an integer/list type environment in place from one let* binding.
xao_bind_update_intvars(B, Shadow, Iv) ->
    xao_bind_update_intvars_into_ctx(B, Shadow, Iv, Iv, nil).

%% Extend shadow and type environments for a parallel let/par-let body under `tctx`.
xao_let_update_envs_ctx(Binds, Shadow, Iv, Bsh, Biv, Tctx) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, Bsh, Biv};
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            case (Vs =:= nil orelse Vs =:= []) of
                true -> xao_let_update_envs_ctx(al_cdr(Binds), Shadow, Iv, Bsh, Biv, Tctx);
                false ->
                    xao_let_update_envs_ctx(
                        al_cdr(Binds),
                        Shadow,
                        Iv,
                        al_put(Bsh, Vs, true),
                        xao_bind_update_intvars_into_ctx(B, Shadow, Iv, Biv, Tctx),
                        Tctx
                    )
            end
    end.

%% Extend shadow and type environments for a parallel let/par-let body using the outer evaluation scope.
xao_let_update_envs(Binds, Shadow, Iv, Bsh, Biv) ->
    xao_let_update_envs_ctx(Binds, Shadow, Iv, Bsh, Biv, nil).

%% Advance shadow and type environments through sequential let* bindings up to a target binding.
xao_letstar_step_envs(Binds, TargetB, Shadow, Iv) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, Shadow, Iv};
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            case (B =:= TargetB) of
                true -> {values, Shadow, Iv};
                false ->
                    Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                        true -> Shadow;
                        false -> al_put(Shadow, Vs, true)
                    end,
                    Iv1 = xao_bind_update_intvars(B, Shadow, Iv),
                    xao_letstar_step_envs(al_cdr(Binds), TargetB, Sh1, Iv1)
            end
    end.

%% Find the single differing expression in two lists while invalidating type facts for preceding setq mutations.
xao_find_single_diff_prefix(Xs, Ys, Iv, Found) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(Xs) andalso Xs =/= [])) orelse (not (is_list(Ys) andalso Ys =/= []))) of
            true -> nil;
            false -> case (al_car(Xs) =:= al_car(Ys)) of
                true -> Iv1 = case (Found =:= nil orelse Found =:= []) of
                    true -> xao_intvars_del_mut_syms(xao_collect_setq_vars(al_car(Xs), nil), Iv);
                    false -> Iv
                end,
                xao_find_single_diff_prefix(al_cdr(Xs), al_cdr(Ys), Iv1, Found);
                false -> case (not (Found =:= nil orelse Found =:= [])) of
                    true -> nil;
                    false -> xao_find_single_diff_prefix(al_cdr(Xs), al_cdr(Ys), Iv, al_vec([al_car(Xs), al_car(Ys), Iv]))
                end
            end
        end
    end.

%% Find the single differing binding RHS while invalidating type facts for earlier binding setqs.
xao_find_single_bind_diff_iv(B1, B2, Iv, Found) ->
    case ((B1 =:= nil orelse B1 =:= []) andalso (B2 =:= nil orelse B2 =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(B1) andalso B1 =/= [])) orelse (not (is_list(B2) andalso B2 =/= []))) of
            true -> nil;
            false -> P1 = al_car(B1),
            P2 = al_car(B2),
            case (not ((is_list(P1) andalso P1 =/= []) andalso
                (is_list(P2) andalso P2 =/= []) andalso
                al_truthy(xao_list_len_eq(P1, 2)) andalso
                al_truthy(xao_list_len_eq(P2, 2)) andalso
                (al_car(P1) =:= al_car(P2)))) of
                true -> nil;
                false -> case (al_car(al_cdr(P1)) =:= al_car(al_cdr(P2))) of
                    true -> Iv1 = case (Found =:= nil orelse Found =:= []) of
                        true -> xao_intvars_del_mut_syms(xao_collect_setq_vars(al_car(al_cdr(P1)), nil), Iv);
                        false -> Iv
                    end,
                    xao_find_single_bind_diff_iv(al_cdr(B1), al_cdr(B2), Iv1, Found);
                    false -> case (not (Found =:= nil orelse Found =:= [])) of
                        true -> nil;
                        false -> xao_find_single_bind_diff_iv(
                            al_cdr(B1),
                            al_cdr(B2),
                            Iv,
                            al_vec([al_car(al_cdr(P1)), al_car(al_cdr(P2)), Iv])
                        )
                    end
                end
            end
        end
    end.

%% Find the single differing let* binding RHS while tracking sequential shadowing, setq invalidation, and `tctx`.
xao_find_letstar_bind_diff_ctx(B1, B2, Shadow, Iv, Muts, Found, Tctx) ->
    case ((B1 =:= nil orelse B1 =:= []) andalso (B2 =:= nil orelse B2 =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(B1) andalso B1 =/= [])) orelse (not (is_list(B2) andalso B2 =/= []))) of
            true -> nil;
            false -> P1 = al_car(B1),
            P2 = al_car(B2),
            case (not ((is_list(P1) andalso P1 =/= []) andalso
                (is_list(P2) andalso P2 =/= []) andalso
                al_truthy(xao_list_len_eq(P1, 2)) andalso
                al_truthy(xao_list_len_eq(P2, 2)) andalso
                (al_car(P1) =:= al_car(P2)))) of
                true -> nil;
                false -> case (al_car(al_cdr(P1)) =:= al_car(al_cdr(P2))) of
                    true -> Vs = xao_bind_var_sym(P1),
                    Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                        true -> Shadow;
                        false -> al_put(Shadow, Vs, true)
                    end,
                    Iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(al_car(al_cdr(P1)), nil), Iv),
                    Iv1 = xao_intvars_del_mut_syms(Muts, xao_bind_update_intvars_ctx(P1, Shadow, Iv0, Tctx)),
                    xao_find_letstar_bind_diff_ctx(al_cdr(B1), al_cdr(B2), Sh1, Iv1, Muts, Found, Tctx);
                    false -> case (not (Found =:= nil orelse Found =:= [])) of
                        true -> nil;
                        false -> Rec = al_vec([al_car(al_cdr(P1)), al_car(al_cdr(P2)), Shadow, Iv]),
                        xao_find_letstar_bind_diff_ctx(al_cdr(B1), al_cdr(B2), Shadow, Iv, Muts, Rec, Tctx)
                    end
                end
            end
        end
    end.

%% Find the single differing let* binding RHS without extra effect/alias context.
xao_find_letstar_bind_diff(B1, B2, Shadow, Iv, Muts, Found) ->
    xao_find_letstar_bind_diff_ctx(B1, B2, Shadow, Iv, Muts, Found, nil).

%% Compute the shadow and type environments active in a let* body after all sequential bindings under `tctx`.
xao_letstar_final_envs_ctx(Binds, Shadow, Iv, Muts, Tctx) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, Shadow, Iv};
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                true -> Shadow;
                false -> al_put(Shadow, Vs, true)
            end,
            Iv0 = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xao_intvars_del_mut_syms(xao_collect_setq_vars(al_car(al_cdr(B)), nil), Iv);
                false -> Iv
            end,
            Iv1 = xao_intvars_del_mut_syms(Muts, xao_bind_update_intvars_ctx(B, Shadow, Iv0, Tctx)),
            xao_letstar_final_envs_ctx(al_cdr(Binds), Sh1, Iv1, Muts, Tctx)
    end.

%% Compute the shadow and type environments active in a let* body after all sequential bindings.
xao_letstar_final_envs(Binds, Shadow, Iv, Muts) ->
    xao_letstar_final_envs_ctx(Binds, Shadow, Iv, Muts, nil).

%% Collect all variables mutated by setq inside the RHS expressions of a binding list.
xao_binds_rhs_setq_syms(Binds, Acc) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> Acc;
        false ->
            B = al_car(Binds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xao_binds_rhs_setq_syms(al_cdr(Binds), xao_collect_setq_vars(al_car(al_cdr(B)), Acc));
                false -> xao_binds_rhs_setq_syms(al_cdr(Binds), Acc)
            end
    end.

%% Congruence step under let/par-let: either the bindings are unchanged and one body form differs (verified
%% under the parallel-binding envs) or the body is unchanged and exactly one binding RHS differs.
xao_vstep_let(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    B1 = al_car(al_cdr(From)),
    B2 = al_car(al_cdr(To)),
    Body1 = al_cdr(al_cdr(From)),
    Body2 = al_cdr(al_cdr(To)),
    case (B1 =:= B2) of
        true -> case (not (al_truthy(xao_proper_list_p(B1)) andalso al_truthy(xao_valid_let_binds_with_p(B1, nil, Tctx)))) of
            true -> nil;
            false ->
                Muts = xao_collect_setq_vars_list(Body1, xao_binds_rhs_setq_syms(B1, nil)),
                Iv0 = xao_intvars_del_mut_syms(Muts, IntVars),
                {values, Bsh, Biv0} = xao_let_update_envs_ctx(B1, Shadow, Iv0, Shadow, Iv0, Tctx),
                Biv = xao_intvars_del_mut_syms(Muts, Biv0),
                D = xao_find_single_diff_prefix(Body1, Body2, Biv, nil),
                case (not (D =:= nil orelse D =:= [])) of
                    true ->
                        begin
                            Rec = al_cdr(D),
                            xao_verify_one_step_ctx_eff(
                                al_at(Rec, 0),
                                al_at(Rec, 1),
                                RuleName,
                                Dir,
                                LawMap,
                                ImpureFns,
                                Bsh,
                                al_at(Rec, 2),
                                Tctx
                            )
                        end;
                    false -> nil
                end
        end;
        false -> case (Body1 =:= Body2) of
            true -> case (not (al_truthy(xao_proper_list_p(B1)) andalso al_truthy(xao_valid_let_binds_with_p(B1, nil, Tctx)))) of
                true -> nil;
                false ->
                    Muts_1 = xao_collect_setq_vars_list(Body1, xao_binds_rhs_setq_syms(B1, nil)),
                    Iv0_1 = xao_intvars_del_mut_syms(Muts_1, IntVars),
                    D_1 = xao_find_single_bind_diff_iv(B1, B2, Iv0_1, nil),
                    case (not (D_1 =:= nil orelse D_1 =:= [])) of
                        true ->
                            begin
                                Rec_1 = al_cdr(D_1),
                                xao_verify_one_step_ctx_eff(
                                    al_at(Rec_1, 0),
                                    al_at(Rec_1, 1),
                                    RuleName,
                                    Dir,
                                    LawMap,
                                    ImpureFns,
                                    Shadow,
                                    al_at(Rec_1, 2),
                                    Tctx
                                )
                            end;
                        false -> nil
                    end
            end;
            false -> nil
        end
    end.

%% Congruence step under let*: one body form differs under the final sequential envs, or exactly one
%% binding RHS differs under the envs of the bindings before it.
xao_vstep_letstar(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    B1 = al_car(al_cdr(From)),
    B2 = al_car(al_cdr(To)),
    Body1 = al_cdr(al_cdr(From)),
    Body2 = al_cdr(al_cdr(To)),
    case (B1 =:= B2) of
        true -> case (not (al_truthy(xao_proper_list_p(B1)) andalso al_truthy(xao_valid_let_binds_with_p(B1, nil, Tctx)))) of
            true -> nil;
            false ->
                Muts = xao_collect_setq_vars_list(Body1, xao_binds_rhs_setq_syms(B1, nil)),
                Iv0 = xao_intvars_del_mut_syms(Muts, IntVars),
                {values, Bsh, Biv} = xao_letstar_final_envs_ctx(B1, Shadow, Iv0, Muts, Tctx),
                D = xao_find_single_diff_prefix(Body1, Body2, Biv, nil),
                case (not (D =:= nil orelse D =:= [])) of
                    true ->
                        begin
                            Rec = al_cdr(D),
                            xao_verify_one_step_ctx_eff(
                                al_at(Rec, 0),
                                al_at(Rec, 1),
                                RuleName,
                                Dir,
                                LawMap,
                                ImpureFns,
                                Bsh,
                                al_at(Rec, 2),
                                Tctx
                            )
                        end;
                    false -> nil
                end
        end;
        false -> case (Body1 =:= Body2) of
            true -> case (not (al_truthy(xao_proper_list_p(B1)) andalso al_truthy(xao_valid_let_binds_with_p(B1, nil, Tctx)))) of
                true -> nil;
                false ->
                    Muts_1 = xao_collect_setq_vars_list(Body1, xao_binds_rhs_setq_syms(B1, nil)),
                    Iv0_1 = xao_intvars_del_mut_syms(Muts_1, IntVars),
                    D_1 = xao_find_letstar_bind_diff_ctx(B1, B2, Shadow, Iv0_1, Muts_1, nil, Tctx),
                    case (not (D_1 =:= nil orelse D_1 =:= [])) of
                        true ->
                            begin
                                Rec_1 = al_cdr(D_1),
                                xao_verify_one_step_ctx_eff(
                                    al_at(Rec_1, 0),
                                    al_at(Rec_1, 1),
                                    RuleName,
                                    Dir,
                                    LawMap,
                                    ImpureFns,
                                    al_at(Rec_1, 2),
                                    al_at(Rec_1, 3),
                                    Tctx
                                )
                            end;
                        false -> nil
                    end
            end;
            false -> nil
        end
    end.

%% Congruence step under lambda: params and return prefix must match, and one body form differs under the
%% param-shadowed envs.
xao_vstep_lambda(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    case (not ((xao_proper_list_len(From) >= 3) andalso
        al_truthy(xao_list_len_eq(From, xao_proper_list_len(To))))) of
        true -> nil;
        false ->
            {values, Ok1, Ps1, Rpre1, Body1} = xao_split_lambda_parts_with(From, Tctx),
            {values, Ok2, Ps2, Rpre2, Body2} = xao_split_lambda_parts_with(To, Tctx),
            case (not (al_truthy(Ok1) andalso al_truthy(Ok2) andalso (Ps1 =:= Ps2) andalso (Rpre1 =:= Rpre2))) of
                true -> nil;
                false ->
                    Psh = xao_shadow_add_params(Ps1, Shadow),
                    Muts = xao_collect_setq_vars_list(Body1, nil),
                    Piv = xao_intvars_del_mut_syms(
                        Muts,
                        xao_intvars_update_binder_params_al(Ps1, IntVars, xao_tctx_aliases(Tctx))
                    ),
                    D = xao_find_single_diff_prefix(Body1, Body2, Piv, nil),
                    case (not (D =:= nil orelse D =:= [])) of
                        true ->
                            begin
                                Rec = al_cdr(D),
                                xao_verify_one_step_ctx_eff(
                                    al_at(Rec, 0),
                                    al_at(Rec, 1),
                                    RuleName,
                                    Dir,
                                    LawMap,
                                    ImpureFns,
                                    Psh,
                                    al_at(Rec, 2),
                                    Tctx
                                )
                            end;
                        false -> nil
                    end
            end
    end.

%% Congruence step under mv-let/bind: identical valid binders, then either the RHS differs or one body form
%% differs under the binder-shadowed envs.
xao_vstep_mv_bind(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    case (not ((xao_proper_list_len(From) >= 4) andalso
        al_truthy(xao_list_len_eq(From, xao_proper_list_len(To))) andalso
        (al_car(al_cdr(From)) =:= al_car(al_cdr(To))) andalso
        al_truthy(xao_proper_list_p(al_car(al_cdr(From)))) andalso
        al_truthy(xao_valid_typed_binders_with_p(al_car(al_cdr(From)), Tctx)))) of
        true -> nil;
        false ->
            Rhs1 = al_nth(2, From),
            Rhs2 = al_nth(2, To),
            Body1 = al_cdr(al_cdr(al_cdr(From))),
            Body2 = al_cdr(al_cdr(al_cdr(To))),
            case (Body1 =:= Body2) of
                true -> xao_verify_one_step_ctx_eff(Rhs1, Rhs2, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                false -> case (Rhs1 =:= Rhs2) of
                    true -> Bsh = xao_shadow_add_params(al_car(al_cdr(From)), Shadow),
                    Iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(Rhs1, nil), IntVars),
                    Biv = xao_bind_update_mv_intvars(al_car(al_cdr(From)), Rhs1, Shadow, IntVars, Iv0, Tctx),
                    D = xao_find_single_diff_prefix(Body1, Body2, Biv, nil),
                    case (not (D =:= nil orelse D =:= [])) of
                        true ->
                            begin
                                Rec = al_cdr(D),
                                xao_verify_one_step_ctx_eff(
                                    al_at(Rec, 0),
                                    al_at(Rec, 1),
                                    RuleName,
                                    Dir,
                                    LawMap,
                                    ImpureFns,
                                    Bsh,
                                    al_at(Rec, 2),
                                    Tctx
                                )
                            end;
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Congruence step under case: either the scrutinee differs, or one clause with the same keys differs in
%% exactly one body form.
xao_vstep_case(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    S1 = al_car(al_cdr(From)),
    S2 = al_car(al_cdr(To)),
    Cs1 = al_cdr(al_cdr(From)),
    Cs2 = al_cdr(al_cdr(To)),
    case (Cs1 =:= Cs2) of
        true -> xao_verify_one_step_ctx_eff(S1, S2, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
        false -> case (S1 =:= S2) of
            true -> D = xao_find_single_diff_loop(Cs1, Cs2, nil),
            case (D =:= nil orelse D =:= []) of
                true -> nil;
                false ->
                    C1 = al_car(al_cdr(D)),
                    C2 = al_cdr(al_cdr(D)),
                    case (not ((is_list(C1) andalso C1 =/= []) andalso
                        (is_list(C2) andalso C2 =/= []) andalso
                        al_truthy(xao_proper_list_p(C1)) andalso
                        al_truthy(xao_proper_list_p(C2)) andalso
                        al_pairp(al_cdr(C1)) andalso
                        al_pairp(al_cdr(C2)) andalso
                        (al_car(C1) =:= al_car(C2)))) of
                        true -> nil;
                        false ->
                            Iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(S1, nil), IntVars),
                            Db = xao_find_single_diff_prefix(al_cdr(C1), al_cdr(C2), Iv0, nil),
                            case (not (Db =:= nil orelse Db =:= [])) of
                                true ->
                                    begin
                                        Rec = al_cdr(Db),
                                        xao_verify_one_step_ctx_eff(
                                            al_at(Rec, 0),
                                            al_at(Rec, 1),
                                            RuleName,
                                            Dir,
                                            LawMap,
                                            ImpureFns,
                                            Shadow,
                                            al_at(Rec, 2),
                                            Tctx
                                        )
                                    end;
                                false -> nil
                            end
                    end
            end;
            false -> nil
        end
    end.

%% Congruence step under match/recv-match: the scrutinee differs, an :after clause differs in its timeout or
%% body, or one same-pattern clause body differs under its pattern-bound envs (a :when guard never changes).
xao_vstep_match(Hd, From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    IsM = (Hd =:= match),
    S1 = case al_truthy(IsM) of
        true -> al_car(al_cdr(From));
        false -> nil
    end,
    S2 = case al_truthy(IsM) of
        true -> al_car(al_cdr(To));
        false -> nil
    end,
    Cs1 = case al_truthy(IsM) of
        true -> al_cdr(al_cdr(From));
        false -> al_cdr(From)
    end,
    Cs2 = case al_truthy(IsM) of
        true -> al_cdr(al_cdr(To));
        false -> al_cdr(To)
    end,
    case (al_truthy(IsM) andalso (Cs1 =:= Cs2)) of
        true -> xao_verify_one_step_ctx_eff(S1, S2, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
        false -> case ((not al_truthy(IsM)) orelse (S1 =:= S2)) of
            true -> D = xao_find_single_diff_loop(Cs1, Cs2, nil),
            case (D =:= nil orelse D =:= []) of
                true -> nil;
                false ->
                    C1 = al_car(al_cdr(D)),
                    C2 = al_cdr(al_cdr(D)),
                    case (not ((is_list(C1) andalso C1 =/= []) andalso
                        (is_list(C2) andalso C2 =/= []) andalso
                        al_truthy(xao_proper_list_p(C1)) andalso
                        al_truthy(xao_proper_list_p(C2)) andalso
                        al_pairp(al_cdr(C1)) andalso
                        al_pairp(al_cdr(C2)))) of
                        true -> nil;
                        false -> case ((not al_truthy(IsM)) andalso
                            al_pairp(al_car(C1)) andalso
                            al_pairp(al_car(C2)) andalso
                            is_atom(al_car(al_car(C1))) andalso
                            (string:lowercase(al_str(al_car(al_car(C1)))) =:= ":after") andalso
                            (al_car(al_car(C1)) =:= al_car(al_car(C2)))) of
                            true -> A1 = al_car(C1),
                            A2 = al_car(C2),
                            case ((al_cdr(C1) =:= al_cdr(C2)) andalso
                                al_pairp(al_cdr(A1)) andalso
                                al_pairp(al_cdr(A2)) andalso
                                (al_cdr(al_cdr(A1)) =:= al_cdr(al_cdr(A2)))) of
                                true -> xao_verify_one_step_ctx_eff(
                                    al_car(al_cdr(A1)),
                                    al_car(al_cdr(A2)),
                                    RuleName,
                                    Dir,
                                    LawMap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars,
                                    Tctx
                                );
                                false -> case (A1 =:= A2) of
                                    true -> Iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars_list(al_cdr(A1), nil), IntVars),
                                    Db = xao_find_single_diff_prefix(al_cdr(C1), al_cdr(C2), Iv0, nil),
                                    case (not (Db =:= nil orelse Db =:= [])) of
                                        true ->
                                            begin
                                                Rec = al_cdr(Db),
                                                xao_verify_one_step_ctx_eff(
                                                    al_at(Rec, 0),
                                                    al_at(Rec, 1),
                                                    RuleName,
                                                    Dir,
                                                    LawMap,
                                                    ImpureFns,
                                                    Shadow,
                                                    al_at(Rec, 2),
                                                    Tctx
                                                )
                                            end;
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end;
                            false -> case (not (al_car(C1) =:= al_car(C2))) of
                                true -> nil;
                                false -> Pvars = xao_collect_match_pat_vars(al_car(C1), nil),
                                Csh = xao_shadow_add_syms(Pvars, Shadow),
                                ScrutNi = case (not al_truthy(IsM)) of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        xao_expr_may_be_non_int_ctx_p(S1, Shadow, IntVars, Tctx)
                                end,
                                Iv0_1 = case al_truthy(IsM) of
                                    true -> xao_intvars_del_mut_syms(xao_collect_setq_vars(S1, nil), IntVars);
                                    false -> IntVars
                                end,
                                ScrutK = case al_truthy(IsM) of
                                    true -> xao_scrutinee_pvar_kind(S1, ScrutNi, Shadow, IntVars);
                                    false -> 'non-int'
                                end,
                                Civ = xao_intvars_bind_pat_vars(Pvars, ScrutK, Iv0_1),
                                Db_1 = xao_find_single_diff_prefix(al_cdr(C1), al_cdr(C2), Civ, nil),
                                case (not (Db_1 =:= nil orelse Db_1 =:= [])) of
                                    true ->
                                        case (not (is_atom(al_car(al_at(al_cdr(Db_1), 0))) andalso
                                            (string:lowercase(al_str(al_car(al_at(al_cdr(Db_1), 0)))) =:= ":when"))) of
                                            true ->
                                                begin
                                                    Rec_1 = al_cdr(Db_1),
                                                    xao_verify_one_step_ctx_eff(
                                                        al_at(Rec_1, 0),
                                                        al_at(Rec_1, 1),
                                                        RuleName,
                                                        Dir,
                                                        LawMap,
                                                        ImpureFns,
                                                        Csh,
                                                        al_at(Rec_1, 2),
                                                        Tctx
                                                    )
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end
                        end
                    end
            end;
            false -> nil
        end
    end.

%% Congruence step under cond: exactly one same-length clause differs in one position, never in an else/t
%% test.
xao_vstep_cond(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    D = xao_find_single_diff_prefix(al_cdr(From), al_cdr(To), IntVars, nil),
    case (D =:= nil orelse D =:= []) of
        true -> nil;
        false ->
            Drec = al_cdr(D),
            C1 = al_at(Drec, 0),
            C2 = al_at(Drec, 1),
            Iv0 = al_at(Drec, 2),
            case (not ((is_list(C1) andalso C1 =/= []) andalso
                (is_list(C2) andalso C2 =/= []) andalso
                al_truthy(xao_proper_list_p(C1)) andalso
                al_truthy(xao_proper_list_p(C2)) andalso
                al_truthy(xao_list_len_eq(C1, xao_proper_list_len(C2))))) of
                true -> nil;
                false ->
                    Dc = xao_find_single_diff_prefix(C1, C2, Iv0, nil),
                    case (Dc =:= nil orelse Dc =:= []) of
                        true -> nil;
                        false ->
                            Crec = al_cdr(Dc),
                            case ((al_at(Crec, 0) =:= al_car(C1)) andalso ((al_car(C1) =:= 'else') orelse (al_car(C1) =:= true))) of
                                true -> nil;
                                false ->
                                    xao_verify_one_step_ctx_eff(
                                        al_at(Crec, 0),
                                        al_at(Crec, 1),
                                        RuleName,
                                        Dir,
                                        LawMap,
                                        ImpureFns,
                                        Shadow,
                                        al_at(Crec, 2),
                                        Tctx
                                    )
                            end
                    end
            end
    end.

%% Zero-trust congruence step verifier locating the single rewritten subterm across scoping, control forms, and effect/alias context `tctx`.
xao_verify_one_step_ctx_eff(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx) ->
    case (From =:= To) of
        true -> nil;
        false -> case al_truthy(xao_verify_root_step_k_ctx(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, nil, Tctx)) of
            true -> true;
            false -> case (not ((is_list(From) andalso From =/= []) andalso
                (is_list(To) andalso To =/= []) andalso
                al_truthy(xao_proper_list_p(From)) andalso
                al_truthy(xao_proper_list_p(To)) andalso
                is_atom(al_car(From)) andalso
                (al_car(From) =:= al_car(To)))) of
                true -> nil;
                false -> Hd = al_car(From),
                case (Hd =:= quote) of
                    true -> nil;
                    false -> case (Hd =:= defvar) of
                        true -> nil;
                        false -> case (Hd =:= '->>') of
                            true -> nil;
                            false -> case ((Hd =:= future) andalso
                                al_truthy(xao_list_len_eq(From, 2)) andalso
                                al_truthy(xao_list_len_eq(To, 2))) of
                                true -> xao_verify_one_step_ctx_eff(
                                    al_car(al_cdr(From)),
                                    al_car(al_cdr(To)),
                                    RuleName,
                                    Dir,
                                    LawMap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars,
                                    Tctx
                                );
                                false -> case (((Hd =:= 'let') orelse (Hd =:= 'par-let')) andalso
                                    (xao_proper_list_len(From) >= 3) andalso
                                    al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                    true -> xao_vstep_let(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                                    false -> case ((Hd =:= 'let*') andalso
                                        (xao_proper_list_len(From) >= 3) andalso
                                        al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                        true -> xao_vstep_letstar(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                                        false -> case (Hd =:= lambda) of
                                            true -> xao_vstep_lambda(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                                            false -> case ((Hd =:= 'mv-let') orelse (Hd =:= bind)) of
                                                true -> xao_vstep_mv_bind(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                                                false -> case ((Hd =:= 'case') andalso
                                                    (xao_proper_list_len(From) >= 2) andalso
                                                    al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                                    true -> xao_vstep_case(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                                                    false -> case (((Hd =:= match) orelse (Hd =:= 'recv-match')) andalso
                                                        (xao_proper_list_len(From) >= case (Hd =:= match) of
                                                            true -> 2;
                                                            false -> 1
                                                        end) andalso
                                                        al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                                        true -> xao_vstep_match(Hd, From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                                                        false -> case ((Hd =:= 'cond') andalso al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                                            true -> xao_vstep_cond(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, Tctx);
                                                            false -> case (Hd =:= while) of
                                                                true -> IvW = xao_intvars_del_mut_syms(xao_collect_setq_vars_list(al_cdr(From), nil), IntVars),
                                                                D = xao_find_single_diff_loop(al_cdr(From), al_cdr(To), nil),
                                                                case (not (D =:= nil orelse D =:= [])) of
                                                                    true ->
                                                                        xao_verify_one_step_ctx_eff(
                                                                            al_car(al_cdr(D)),
                                                                            al_cdr(al_cdr(D)),
                                                                            RuleName,
                                                                            Dir,
                                                                            LawMap,
                                                                            ImpureFns,
                                                                            Shadow,
                                                                            IvW,
                                                                            Tctx
                                                                        );
                                                                    false -> nil
                                                                end;
                                                                false -> case ((Hd =:= setq) andalso
                                                                    al_truthy(xao_list_len_eq(From, 3)) andalso
                                                                    al_truthy(xao_list_len_eq(To, 3)) andalso
                                                                    (al_car(al_cdr(From)) =:= al_car(al_cdr(To)))) of
                                                                    true -> xao_verify_one_step_ctx_eff(
                                                                        al_nth(2, From),
                                                                        al_nth(2, To),
                                                                        RuleName,
                                                                        Dir,
                                                                        LawMap,
                                                                        ImpureFns,
                                                                        Shadow,
                                                                        IntVars,
                                                                        Tctx
                                                                    );
                                                                    false -> D_1 = xao_find_single_diff_prefix(al_cdr(From), al_cdr(To), IntVars, nil),
                                                                    case (not (D_1 =:= nil orelse D_1 =:= [])) of
                                                                        true ->
                                                                            begin
                                                                                Rec = al_cdr(D_1),
                                                                                xao_verify_one_step_ctx_eff(
                                                                                    al_at(Rec, 0),
                                                                                    al_at(Rec, 1),
                                                                                    RuleName,
                                                                                    Dir,
                                                                                    LawMap,
                                                                                    ImpureFns,
                                                                                    Shadow,
                                                                                    al_at(Rec, 2),
                                                                                    Tctx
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
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Zero-trust congruence step verifier without extra effect/alias context.
xao_verify_one_step_ctx(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars) ->
    xao_verify_one_step_ctx_eff(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, nil).

%% Verify a single equational rewrite step under empty lexical shadow and type environments.
xao_verify_one_step(From, To, RuleName, Dir, LawMap, ImpureFns) ->
    xao_verify_one_step_ctx_eff(From, To, RuleName, Dir, LawMap, ImpureFns, #{}, #{}, nil).

%% Replay and verify a sequential chain of proof steps from source expression to target expression.
xao_verify_chain_loop(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars) ->
    xao_verify_chain_loop_k_ctx(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars, nil, nil).

%% Chain verifier for a def body root of declared class `k` under effect/alias context `tctx`.
xao_verify_chain_loop_k_ctx(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars, K, Tctx) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> (Cur =:= Target);
        false ->
            St = al_car(Steps),
            Sfrom = al_nth(0, St),
            Sto = al_nth(1, St),
            Srule = al_nth(2, St),
            Sdir = al_nth(3, St),
            case (not (Cur =:= Sfrom)) of
                true -> nil;
                false -> case (not (al_truthy(xao_verify_one_step_ctx_eff(Sfrom, Sto, Srule, Sdir, LawMap, ImpureFns, Shadow, IntVars, Tctx)) orelse
                    ((not (K =:= nil orelse K =:= [])) andalso
                        al_truthy(xao_verify_root_step_k_ctx(Sfrom, Sto, Srule, Sdir, LawMap, ImpureFns, Shadow, IntVars, K, Tctx))))) of
                    true -> nil;
                    false -> xao_verify_chain_loop_k_ctx(Sto, Target, al_cdr(Steps), LawMap, ImpureFns, Shadow, IntVars, K, Tctx)
                end
            end
    end.

%% Chain verifier for a def body root of declared class k without extra effect/alias context.
xao_verify_chain_loop_k(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars, K) ->
    xao_verify_chain_loop_k_ctx(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars, K, nil).

%% Independently verify an entire e-graph proof certificate under a lexical shadow and type context.
xao_verify_rewrite_ctx(OrigExpr, OptExpr, ProofSteps, Laws, ImpureFns, Shadow, IntVars) ->
    case (ProofSteps =:= nil orelse ProofSteps =:= []) of
        true -> (OrigExpr =:= OptExpr);
        false ->
            LawMap = xao_build_law_map(Laws),
            xao_verify_chain_loop(OrigExpr, OptExpr, ProofSteps, LawMap, ImpureFns, Shadow, IntVars)
    end.

%% Independently verify an equational proof certificate with an interprocedural impure-function map.
xao_verify_rewrite_with(OrigExpr, OptExpr, ProofSteps, Laws, ImpureFns) ->
    xao_verify_rewrite_ctx(OrigExpr, OptExpr, ProofSteps, Laws, ImpureFns, #{}, #{}).

%% Independently verify an equational proof certificate under default empty environments.
xao_verify_rewrite(OrigExpr, OptExpr, ProofSteps, Laws) ->
    xao_verify_rewrite_ctx(OrigExpr, OptExpr, ProofSteps, Laws, nil, #{}, #{}).

al_toplevel() ->
    xao_builtin_law_suite(
        (rx_fix([al_cons(x, fix)]))(rx_tint([al_cons(x, 'total-int')]), rx_tfix([al_cons(x, 'total-fix')]), rxy_fix_int([al_cons(x, fix), al_cons(y, 'total-int')]), rxy_tint([al_cons(x, 'total-int'), al_cons(y, 'total-int')]), rxy_fix([al_cons(x, fix), al_cons(y, 'total-fix')]), rxy_tfix([al_cons(x, 'total-fix'), al_cons(y, 'total-fix')]), rxyz_tint([al_cons(x, 'total-int'), al_cons(y, 'total-int'), al_cons(z, 'total-int')]), rxyz_tfix([al_cons(x, 'total-fix'), al_cons(y, 'total-fix'), al_cons(z, 'total-fix')]), rc_total([al_cons(c, total)]), rxs_total([al_cons(xs, total)]), rab_total([al_cons(a, total), al_cons(b, total)])),
        [xao_def_law('add-zero-r', nil, x(), (x + 0), x, nil, nil, 'rx-fix'), xao_def_law('add-zero-l', nil, x(), (0 + x), x, nil, nil, 'rx-fix'), xao_def_law('sub-zero-r', nil, x(), (x - 0), x, nil, nil, 'rx-fix'), xao_def_law('sub-self', nil, x(), (x - x), 0, x(), nil, 'rx-tint'), xao_def_law('mul-one-r', nil, x(), (x * 1), x, nil, nil, 'rx-fix'), xao_def_law('mul-one-l', nil, x(), (1 * x), x, nil, nil, 'rx-fix'), xao_def_law('mul-zero-r', nil, x(), (x * 0), 0, x(), nil, 'rx-tint'), xao_def_law('mul-zero-l', nil, x(), (0 * x), 0, x(), nil, 'rx-tint'), xao_def_law('add-sub-cancel', nil, x(y), ((x - y) + y), x, y(), nil, 'rxy-fix-int'), xao_def_law('sub-add-cancel', nil, x(y), ((x + y) - y), x, y(), nil, 'rxy-fix-int'), xao_def_law('fxadd-zero-r', nil, x(), al_wrap((x + 0)), x, nil, nil, 'rx-fix'), xao_def_law('fxadd-zero-l', nil, x(), al_wrap((0 + x)), x, nil, nil, 'rx-fix'), xao_def_law('fxsub-zero-r', nil, x(), al_wrap((x - 0)), x, nil, nil, 'rx-fix'), xao_def_law('fxsub-self', nil, x(), al_wrap((x - x)), 0, x(), nil, 'rx-tfix'), xao_def_law('fxadd-sub-cancel', nil, x(y), al_wrap((al_wrap((x - y)) + y)), x, y(), nil, 'rxy-fix'), xao_def_law('fxsub-add-cancel', nil, x(y), al_wrap((al_wrap((x + y)) - y)), x, y(), nil, 'rxy-fix'), xao_def_law('fxmul-one-r', nil, x(), al_wrap((x * 1)), x, nil, nil, 'rx-fix'), xao_def_law('fxmul-one-l', nil, x(), al_wrap((1 * x)), x, nil, nil, 'rx-fix'), xao_def_law('fxmul-zero-r', nil, x(), al_wrap((x * 0)), 0, x(), nil, 'rx-tfix'), xao_def_law('fxmul-zero-l', nil, x(), al_wrap((0 * x)), 0, x(), nil, 'rx-tfix'), xao_def_law('fxmul-2-r', nil, x(), al_wrap((x * 2)), al_wrap((x bsl 1))), xao_def_law('fxmul-4-r', nil, x(), al_wrap((x * 4)), al_wrap((x bsl 2))), xao_def_law('fxmul-8-r', nil, x(), al_wrap((x * 8)), al_wrap((x bsl 3))), xao_def_law('fxmul-2-l', nil, x(), al_wrap((2 * x)), al_wrap((x bsl 1))), xao_def_law('fxmul-4-l', nil, x(), al_wrap((4 * x)), al_wrap((x bsl 2))), xao_def_law('fxmul-8-l', nil, x(), al_wrap((8 * x)), al_wrap((x bsl 3))), xao_def_law('fxand-zero-r', nil, x(), (x band 0), 0, x(), nil, 'rx-tfix'), xao_def_law('fxand-zero-l', nil, x(), (0 band x), 0, x(), nil, 'rx-tfix'), xao_def_law('fxor-zero-r', nil, x(), (x bor 0), x, nil, nil, 'rx-fix'), xao_def_law('fxor-zero-l', nil, x(), (0 bor x), x, nil, nil, 'rx-fix'), xao_def_law('fxxor-zero-r', nil, x(), (x bxor 0), x, nil, nil, 'rx-fix'), xao_def_law('fxxor-zero-l', nil, x(), (0 bxor x), x, nil, nil, 'rx-fix'), xao_def_law('fxxor-self', nil, x(), (x bxor x), 0, x(), nil, 'rx-tfix'), xao_def_law('fxshl-zero', nil, x(), al_wrap((x bsl 0)), x, nil, nil, 'rx-fix'), xao_def_law('fxshr-zero', nil, x(), (x bsr 0), x, nil, nil, 'rx-fix'), xao_def_law('add-comm', true, x(y), (x + y), (y + x), x(y), x(y), 'rxy-tint', 'rxy-tint'), xao_def_law(
            'add-assoc',
            true,
            x(y, z),
            ((x + y) + z),
            (x + (y + z)),
            x(y, z),
            x(y, z),
            'rxyz-tint',
            'rxyz-tint'
        ), xao_def_law('mul-comm', true, x(y), (x * y), (y * x), x(y), x(y), 'rxy-tint', 'rxy-tint'), xao_def_law(
            'mul-distrib',
            true,
            x(y, z),
            (x * (y + z)),
            ((x * y) + (x * z)),
            x(y, z),
            x(y, z),
            'rxyz-tint',
            'rxyz-tint'
        ), xao_def_law(
            'fxadd-comm',
            true,
            x(y),
            al_wrap((x + y)),
            al_wrap((y + x)),
            x(y),
            x(y),
            'rxy-tfix',
            'rxy-tfix'
        ), xao_def_law(
            'fxadd-assoc',
            true,
            x(y, z),
            al_wrap((al_wrap((x + y)) + z)),
            al_wrap((x + al_wrap((y + z)))),
            x(y, z),
            x(y, z),
            'rxyz-tfix',
            'rxyz-tfix'
        ), xao_def_law(
            'fxmul-comm',
            true,
            x(y),
            al_wrap((x * y)),
            al_wrap((y * x)),
            x(y),
            x(y),
            'rxy-tfix',
            'rxy-tfix'
        ), xao_def_law(
            'fxmul-distrib',
            true,
            x(y, z),
            al_wrap((x * al_wrap((y + z)))),
            al_wrap((al_wrap((x * y)) + al_wrap((x * z)))),
            x(y, z),
            x(y, z),
            'rxyz-tfix',
            'rxyz-tfix'
        ), xao_def_law(
            'if-true',
            nil,
            a(b),
            case true of
                true -> a;
                false -> b
            end,
            a
        ), xao_def_law(
            'if-false',
            nil,
            a(b),
            case al_truthy(nil) of
                true -> a;
                false -> b
            end,
            b
        ), xao_def_law(
            'if-same',
            nil,
            c(a),
            case al_truthy(c) of
                true -> a;
                false -> a
            end,
            a,
            c(a),
            nil,
            'rc-total'
        ), xao_def_law('and-true', nil, x(), case true of true -> x; false -> nil end, x), xao_def_law('and-false', nil, x(), case al_truthy(nil) of true -> x; false -> nil end, nil), xao_def_law(
            'or-false',
            nil,
            x(),
            case nil of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> x end,
            x
        ), xao_def_law(
            'or-true',
            nil,
            x(),
            case true of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> x end,
            true
        ), xao_def_law('append-nil-l', nil, xs(), (nil ++ xs), xs, nil, nil, 'rxs-total'), xao_def_law('car-cons', nil, a(b), al_car(al_cons(a, b)), a, b(), nil, 'rab-total'), xao_def_law('cdr-cons', nil, a(b), al_cdr(al_cons(a, b)), b, a(), nil, 'rab-total')]
    ).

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

