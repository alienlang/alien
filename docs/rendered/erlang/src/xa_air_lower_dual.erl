% [Alien pure view (erlang) | 83 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_l_dual_on_p/1, xa_air_l_dual_wname/1, xa_air_l_dual_target/1, xa_air_l_dual_root/2, xa_air_l_dual_cand_p/6, xa_air_l_dual_shadow_p/1, xa_air_l_dual_op_names_p/1, xa_air_l_dual_op_name_p/1, xa_air_l_dual_shadow_scan/1, xa_air_l_dual_binders_op_p/1, xa_air_l_dual_patterns_op_p/1, xa_air_l_dual_push_all/2, xa_air_l_dual_f64_p/1, xa_air_l_dual_names_p/2, xa_air_l_dual_cands/8, xa_air_l_dual_merge/3, xa_air_l_dual_filter/4, xa_air_l_dual_ctx/4, xa_air_l_dual_noraw_p/2, xa_air_l_dual_skip/1, xa_air_l_dual_finish/7, xa_air_l_dual_tail_callees/3, xa_air_l_dual_tail_reach/3, xa_air_l_dual_chosen/3, xa_air_l_dual_sigs/2, xa_air_l_dual_split/5, xa_air_l_dual_wrapper/2, xa_air_l_dual_syms/2, xa_air_l_dual_shared_set/1, xa_air_l_dual_relevant/2, xa_air_l_dual_body_map/2, xa_air_l_dual_reach/3, xa_air_l_dual_names_in/4, xa_air_l_dual_keep_defs/3, xa_air_l_dual_def_set/2, xa_air_l_dual_class_fix/5, xa_air_l_dual_all_map/2, xa_air_l_dual_class_round/5, xa_air_l_dual_unleaked/2, xa_air_l_dual_any_ix_p/2, xa_air_l_dual_leak_map/3, xa_air_l_dual_leaky/5, xa_air_l_dual_tailargs/4, xa_air_l_dual_body_lasts/2, xa_air_l_dual_tail_items/1, xa_air_l_dual_param_guards/4, xa_air_l_dual_bind_names/2, xa_air_l_dual_bind_one/2, xa_air_l_dual_class_p/4, xa_air_l_dual_add_ix/2, xa_air_l_dual_has_ix_p/2, xa_air_l_dual_arg_items/4, xa_air_l_dual_fresh_op_p/1, xa_air_l_dual_int_p/3, xa_air_l_dual_tails/4, xa_air_l_dual_clause_tails/4, xa_air_l_dual_last/2, xa_air_l_dual_items/3, xa_air_l_dual_let_binds/6, xa_air_l_dual_binder_name/1, xa_air_l_dual_clear_p/4, xa_air_l_dual_occ/3, xa_air_l_dual_safe/4, xa_air_l_dual_occ_args/3, xa_air_l_dual_sym_is_p/2, xa_air_l_dual_tailc/3, xa_air_l_dual_clause_lasts/2, xa_air_l_dual_push_last/2, xa_air_int_gpr_arg_count/1, xa_air_int_fp_arg_count/1, xa_air_int_arg_entries/6, xa_air_int_ret_entries/5, xa_air_int_arg_layout/4, xa_air_int_arg_slot/2, xa_air_int_ret_slot/2, xa_air_int_fp_arg_reg_p/2, xa_air_int_fp_ret_reg_p/2, xa_air_int_call_layout/2, xa_air_int_param_types/2, xa_air_int_mfn_param_reps/3, xa_air_int_fn_layout/2, xa_air_int_term_layout/4, xa_air_dual_abi_desc/4]).

%% True when dual entries may be built: not for an `.xao` unit (other units call its names directly), the sandbox (its
%% step budget counts calls), `--profile` (counters are kept per name) or `--check-contracts`.
xa_air_l_dual_on_p(Cmod) ->
    Op = xa_cmod_xcmobjpfx(Cmod),
    (((Op =:= nil orelse Op =:= []) orelse (al_len(Op) =:= 0)) andalso
        al_null(xa_cmod_xcmprof(Cmod)) andalso
        (not al_truthy(xa_cmod_sandbox_p(Cmod))) andalso
        (not al_truthy(xa_cmod_contracts_p(Cmod)))).

%% Name of the raw worker of dual-entry function `nm`.
xa_air_l_dual_wname(Nm) ->
    ("__air_lam_" ++ (Nm ++ "_f64")).

%% Worker the signature `sig` of a dual-entry function sends direct calls to (slots 6..7 `'dual W`), else nil.
xa_air_l_dual_target(Sig) ->
    case (xa_air_l_nth_or_nil(Sig, 6) =:= dual) of
        true -> xa_air_l_nth_or_nil(Sig, 7);
        false -> nil
    end.

%% Lambda-lifting root of definition `fname`: a dual-entry worker lifts its lambdas as its wrapper's own, so they get
%% the wrapper's labels and backtrace name.
xa_air_l_dual_root(Fname, FnSigs) ->
    O = case is_list(Fname) of
        true -> xa_air_lam_owner(Fname);
        false -> nil
    end,
    case (is_list(O) andalso (xa_air_l_dual_target(xa_sb_get_val(O, FnSigs)) =:= Fname)) of
        true -> O;
        false -> Fname
    end.

%% True when definition `d` is a dual-entry candidate: visible outside its module, neither the entry, a main
%% definition nor a runtime hook, with an `f64` parameter guard or a single `f64` return guard, string parameter names,
%% a worker name free both as a definition and as a parameter (the wrapper's call of the worker would reach the
%% parameter), no local binding of an f64 builtin name (xa-air-l-dual-shadow-p), and not an -O2 inlinable struct field
%% accessor (7c inlines those instead).
xa_air_l_dual_cand_p(D, Locals, Exports, FnSigs, Cmod, Tfn) ->
    Nm = al_nth(0, D),
    Rg = al_nth(7, D),
    case is_list(Nm) of
        true ->
            case al_null(al_nth(5, D)) of
                true ->
                    case (not (Nm =:= Tfn)) of
                        true ->
                            case ((not al_truthy(xa_sb_get_val(Nm, Locals))) orelse al_truthy(xa_sb_has_p(Nm, Exports))) of
                                true ->
                                    case (not al_truthy(xa_air_l_cw_hook_name_p(Nm))) of
                                        true ->
                                            case (al_truthy(xa_air_l_dual_f64_p(al_nth(6, D))) orelse
                                                ((al_nth(2, D) =:= 1) andalso
                                                    (is_list(Rg) andalso Rg =/= []) andalso
                                                    al_null(al_cdr(Rg)) andalso
                                                    (al_car(Rg) =:= "f64"))) of
                                                true ->
                                                    case al_truthy(xa_air_l_dual_names_p(al_nth(9, D), xa_list_len(al_nth(1, D)))) of
                                                        true ->
                                                            ((not al_truthy(xa_sb_has_p(xa_air_l_dual_wname(Nm), FnSigs))) andalso
                                                                (not al_truthy(xa_sb_has_p(
                                                                    xa_air_l_dual_wname(Nm),
                                                                    xa_air_l_dual_bind_names(al_nth(9, D), xa_air_l_dual_bind_names(al_nth(1, D), #{}))
                                                                ))) andalso
                                                                (not al_truthy(xa_air_l_dual_shadow_p(D))) andalso
                                                                (not (al_truthy(xa_cmod_o2_p(Cmod)) andalso
                                                                    (not al_null(xa_cmod_typtbl(Cmod))) andalso
                                                                    (not al_null(xa_air_l_sacc_entry(D, FnSigs, Cmod))))));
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
    end.

%% True when `d` binds the name of an f64 builtin the unboxed convention reads as an unboxed use
%% (xa-air-l-rcc-f64-op-class) as a parameter, a `let`/`let*`/`bind`/`mv-let`/`lambda` binder or a `match` pattern
%% variable: a call of that local would get a raw parameter re-boxed, a new object in place of the caller's.
xa_air_l_dual_shadow_p(D) ->
    case xa_air_l_dual_binders_op_p(al_nth(9, D)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_air_l_dual_binders_op_p(al_nth(1, D)) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_l_dual_shadow_scan(
                        case al_pairp(al_nth(4, D)) of
                            true -> al_nth(4, D);
                            false -> nil
                        end
                    )
            end
    end.

%% True when a symbol or string anywhere in the worklist `stk` (a `match` pattern, deep) names an f64 builtin.
xa_air_l_dual_op_names_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case al_pairp(al_car(Stk)) of
            true -> xa_air_l_dual_op_names_p([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))]);
            false -> case al_truthy(xa_air_l_dual_op_name_p(al_car(Stk))) of
                true -> true;
                false -> xa_air_l_dual_op_names_p(al_cdr(Stk))
            end
        end
    end.

%% True when binder `b` (a string or symbol) names an f64 builtin the unboxed convention reads as an unboxed use.
xa_air_l_dual_op_name_p(B) ->
    H = case is_list(B) of
        true -> xa_bi_name(B);
        false -> case (is_atom(B) andalso (not (B =:= nil orelse B =:= []))) of
            true -> xa_bi_name(al_str(B));
            false -> nil
        end
    end,
    (is_list(H) andalso
        ((xa_air_l_rcc_f64_op_class(H, nil) > 0) orelse
            (H =:= "f64-vec-set") orelse
            (H =:= "f32-vec-set") orelse
            (H =:= "ffi-write-f64") orelse
            (H =:= "ffi-write-f32"))).

%% True when a form of the worklist `stk` binds an f64 builtin name (xa-air-l-dual-shadow-p).
xa_air_l_dual_shadow_scan(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case (not al_pairp(al_car(Stk))) of
            true -> xa_air_l_dual_shadow_scan(al_cdr(Stk));
            false -> E = al_car(Stk),
            H = case (is_atom(al_car(E)) andalso (not al_null(al_car(E)))) of
                true -> al_str(al_car(E));
                false -> ""
            end,
            case (((H =:= "let") orelse
                    (H =:= "let*") orelse
                    (H =:= "bind") orelse
                    (H =:= "mv-let") orelse
                    (H =:= "lambda")) andalso
                al_pairp(al_cdr(E)) andalso
                al_truthy(xa_air_l_dual_binders_op_p(al_nth(1, E)))) of
                true -> true;
                false -> case ((H =:= "match") andalso
                    al_truthy(xa_air_l_dual_patterns_op_p(
                        case al_pairp(al_cdr(E)) of
                            true -> al_cdr(al_cdr(E));
                            false -> nil
                        end
                    ))) of
                    true -> true;
                    false -> xa_air_l_dual_shadow_scan(xa_air_l_dual_push_all(E, al_cdr(Stk)))
                end
            end
        end
    end.

%% True when a binder list `bs` (names, `(name init)` or `((name type) init)` forms) names an f64 builtin.
xa_air_l_dual_binders_op_p(Bs) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> xa_air_l_dual_op_name_p(Bs);
        false -> case al_truthy(xa_air_l_dual_op_name_p(
            case (not al_pairp(al_car(Bs))) of
                true -> al_car(Bs);
                false -> case al_pairp(al_car(al_car(Bs))) of
                    true -> al_car(al_car(al_car(Bs)));
                    false -> al_car(al_car(Bs))
                end
            end
        )) of
            true -> true;
            false -> xa_air_l_dual_binders_op_p(al_cdr(Bs))
        end
    end.

%% True when the pattern of a `match` clause of `cls` holds an f64 builtin name (a pattern variable).
xa_air_l_dual_patterns_op_p(Cls) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Cls)) andalso al_truthy(xa_air_l_dual_op_names_p([al_car(al_car(Cls))]))) of
            true -> true;
            false -> xa_air_l_dual_patterns_op_p(al_cdr(Cls))
        end
    end.

%% Worklist `stk` plus the elements of the (possibly improper) list `xs`.
xa_air_l_dual_push_all(Xs, Stk) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xa_air_l_dual_push_all(al_cdr(Xs), al_cons(al_car(Xs), Stk));
        false -> Stk
    end.

%% True when a guard list holds an `f64` scalar guard.
xa_air_l_dual_f64_p(Gs) ->
    case (not (is_list(Gs) andalso Gs =/= [])) of
        true -> nil;
        false -> case (al_car(Gs) =:= "f64") of
            true -> true;
            false -> xa_air_l_dual_f64_p(al_cdr(Gs))
        end
    end.

%% True when `names` is a list of exactly `n` strings.
xa_air_l_dual_names_p(Names, N) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> (N =:= 0);
        false -> case ((not (is_list(Names) andalso Names =/= [])) orelse (not is_list(al_car(Names)))) of
            true -> nil;
            false -> xa_air_l_dual_names_p(al_cdr(Names), al_wrap((N - 1)))
        end
    end.

%% Dual-entry candidates of `defs` (none in `cands`, the closed-world candidates), each mapped to its guard kinds as
%% xa-air-l-cw-cands maps a candidate.
xa_air_l_dual_cands(Defs, Locals, Exports, FnSigs, Cmod, Tfn, Cands, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            xa_air_l_dual_cands(
                al_cdr(Defs),
                Locals,
                Exports,
                FnSigs,
                Cmod,
                Tfn,
                Cands,
                case (is_list(al_nth(0, D)) andalso
                    (not al_truthy(xa_sb_has_p(al_nth(0, D), Cands))) andalso
                    (not al_truthy(xa_sb_has_p(al_nth(0, D), Acc))) andalso
                    al_truthy(xa_air_l_dual_cand_p(D, Locals, Exports, FnSigs, Cmod, Tfn))) of
                    true -> xa_sb_put(al_nth(0, D), xa_air_l_cw_guards(D), Acc);
                    false -> Acc
                end
            )
    end.

%% Map `m` with the entries of `src` named by `ks` added.
xa_air_l_dual_merge(Ks, Src, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xa_air_l_dual_merge(al_cdr(Ks), Src, xa_sb_put(al_car(Ks), xa_sb_get_val(al_car(Ks), Src), M))
    end.

%% Set `acc` plus each key of `ks` that set `b` holds (`in-p` true) or lacks (`in-p` nil).
xa_air_l_dual_filter(Ks, B, InP, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xa_air_l_dual_filter(
                al_cdr(Ks),
                B,
                InP,
                case ((not al_truthy(xa_sb_has_p(al_car(Ks), B))) =:= (not al_truthy(InP))) of
                    true -> xa_sb_put(al_car(Ks), true, Acc);
                    false -> Acc
                end
            )
    end.

%% Closed-world context `ctx` with escaped set (slot 3) `esc`, boxed-return set (slot 13) `noraw` and set (slot 14)
%% `skip` of the functions only ever entered from outside (xa-air-l-rcc-tail-map).
xa_air_l_dual_ctx(Ctx, Esc, Noraw, Skip) ->
    al_vec([
        al_at(Ctx, 0),
        al_at(Ctx, 1),
        al_at(Ctx, 2),
        Esc,
        al_at(Ctx, 4),
        al_at(Ctx, 5),
        al_at(Ctx, 6),
        al_at(Ctx, 7),
        al_at(Ctx, 8),
        al_at(Ctx, 9),
        al_at(Ctx, 10),
        al_at(Ctx, 11),
        al_at(Ctx, 12),
        Noraw,
        Skip
    ]).

%% True when context `ctx` keeps dual-entry candidate `nm` boxed-return (used as a value, or not always fresh).
xa_air_l_dual_noraw_p(Nm, Ctx) ->
    case (al_len(Ctx) > 13) of true -> xa_sb_has_p(Nm, al_at(Ctx, 13)); false -> nil end.

%% The set of functions only ever entered from outside that context `ctx` carries (slot 14), else nil.
xa_air_l_dual_skip(Ctx) ->
    case (al_len(Ctx) > 14) of
        true -> al_at(Ctx, 14);
        false -> nil
    end.

%% Representations and rewritten definitions for the closed-world scan result `sr` (`(ctx . body-kinds)`) with the
%% dual-entry candidates of `dset` that have a direct call live (one only ever entered from outside gains nothing and,
%% when fresh, constrains no raw return, xa-air-l-rcc-tail-map), each one given a raw position split into its wrapper
%% and worker. A possibly shared definition that a candidate reaches through tail calls (`tr`) keeps a boxed return, as
%% the boxed candidate's tail call forces without dual entries. `sqs` are the definitions' setq sets
%% (xa-cwh-apply-defs). Returns `(fn-sigs defs)`.
xa_air_l_dual_finish(Defs, Sqs, Sr, Dset, FnSigs, Cmod, Tfn) ->
    Ctx = al_car(Sr),
    Esc = al_at(Ctx, 3),
    Rel = xa_air_l_dual_relevant(Defs, maps:keys(Dset)),
    Sh = xa_air_l_dual_shared_set(Rel),
    Tr = xa_air_l_dual_tail_reach(maps:keys(Dset), xa_air_l_dual_tail_callees(Rel, FnSigs, #{}), #{}),
    Eu = xa_air_l_dual_filter(maps:keys(Dset), Esc, nil, Esc),
    Live = xa_air_l_dual_filter(maps:keys(Dset), al_at(Ctx, 12), true, #{}),
    Outer = xa_air_l_dual_filter(
        maps:keys(xa_air_l_dual_filter(maps:keys(Dset), al_at(Ctx, 12), nil, #{})),
        Esc,
        nil,
        #{}
    ),
    Fs = xa_air_l_rcc_apply(
        Defs,
        xa_air_l_dual_ctx(
            Ctx,
            xa_air_l_dual_filter(maps:keys(Eu), Live, nil, #{}),
            xa_air_l_dual_filter(
                maps:keys(Tr),
                Sh,
                true,
                xa_air_l_dual_filter(
                    maps:keys(Live),
                    Sh,
                    true,
                    xa_air_l_dual_filter(maps:keys(Esc), Live, true, #{})
                )
            ),
            xa_air_l_dual_filter(maps:keys(Outer), Sh, nil, #{})
        ),
        xa_air_l_rcc_fp_cap(Cmod),
        FnSigs
    ),
    Duals = xa_air_l_dual_chosen(maps:keys(Live), Fs, #{}),
    Wctx = xa_air_l_dual_ctx(Ctx, xa_air_l_dual_filter(maps:keys(Eu), Duals, nil, #{}), #{}, #{}),
    Rdefs = xa_cwh_apply_defs(
        xa_air_l_cw_rewrite_defs(Defs, Wctx, al_cdr(Sr), Cmod, Tfn, nil),
        Sqs,
        al_at(Ctx, 10),
        nil
    ),
    case (al_len(Duals) =:= 0) of
        true -> [Fs, Rdefs];
        false -> [xa_air_l_dual_sigs(maps:keys(Duals), Fs), xa_air_l_dual_split(Defs, Rdefs, Duals, Cmod, nil)]
    end.

%% Map of each string definition name of `defs` to the set of definitions its body tail-calls (xa-air-l-rcc-tails).
xa_air_l_dual_tail_callees(Defs, FnSigs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            Nm = al_nth(0, al_car(Defs)),
            xa_air_l_dual_tail_callees(
                al_cdr(Defs),
                FnSigs,
                case is_list(Nm) of
                    true ->
                        xa_sb_put(
                            Nm,
                            xa_air_l_rcc_tails(xa_air_l_rcc_push_last(al_nth(4, al_car(Defs)), nil), FnSigs, #{}),
                            Acc
                        );
                    false -> Acc
                end
            )
    end.

%% Set `seen` plus the names of worklist `ks` and, transitively, the definitions they tail-call (`tm`,
%% xa-air-l-dual-tail-callees).
xa_air_l_dual_tail_reach(Ks, Tm, Seen) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Seen;
        false -> case al_truthy(xa_sb_has_p(al_car(Ks), Seen)) of
            true -> xa_air_l_dual_tail_reach(al_cdr(Ks), Tm, Seen);
            false -> Cs = xa_sb_get_val(al_car(Ks), Tm),
            xa_air_l_dual_tail_reach(
                case (Cs =:= nil orelse Cs =:= []) of
                    true -> al_cdr(Ks);
                    false -> xa_append_fast(maps:keys(Cs), al_cdr(Ks))
                end,
                Tm,
                xa_sb_put(al_car(Ks), true, Seen)
            )
        end
    end.

%% The names among `ks` that the representation table `fs` gives a raw parameter or return, as a set.
xa_air_l_dual_chosen(Ks, Fs, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xa_air_l_dual_chosen(
                al_cdr(Ks),
                Fs,
                case al_null(xa_air_l_rcc_of(al_car(Ks), Fs)) of
                    true -> Acc;
                    false -> xa_sb_put(al_car(Ks), true, Acc)
                end
            )
    end.

%% Signatures with each dual-entry function `nm` of `ks` boxed again, its slots 6..7 (`'dual W`) sending direct calls
%% to the worker `W`, which carries `nm`'s representation.
xa_air_l_dual_sigs(Ks, Fs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Fs;
        false ->
            Nm = al_car(Ks),
            Sig = xa_sb_get_val(Nm, Fs),
            W = xa_air_l_dual_wname(Nm),
            xa_air_l_dual_sigs(
                al_cdr(Ks),
                xa_sb_put(
                    Nm,
                    [al_nth(0, Sig), al_nth(1, Sig), al_nth(2, Sig), al_nth(3, Sig), al_nth(4, Sig), nil, dual, W],
                    xa_sb_put(W, Sig, Fs)
                )
            )
    end.

%% Definitions `rdefs` (rewritten from `defs`, in order) with each dual-entry function replaced by its wrapper and then
%% its worker, so the worker's code directly follows the wrapper's; the worker passes the shared W13-C guard-elision hook.
xa_air_l_dual_split(Defs, Rdefs, Duals, Cmod, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Defs),
            Nd = al_car(Rdefs),
            xa_air_l_dual_split(
                al_cdr(Defs),
                al_cdr(Rdefs),
                Duals,
                Cmod,
                case (is_list(al_nth(0, D)) andalso al_truthy(xa_sb_has_p(al_nth(0, D), Duals))) of
                    true -> [xa_air_l_worker_drop_guards(al_cons(xa_air_l_dual_wname(al_nth(0, D)), al_cdr(Nd))) | al_cons(xa_air_l_dual_wrapper(D, Cmod), Acc)];
                    false -> al_cons(Nd, Acc)
                end
            )
    end.

%% Boxed wrapper of dual-entry definition `d`: its parameters and scalar guards, its struct guards (field 12) around one
%% call of the worker, and no return guard (the worker's result is checked or proven; a raw one is boxed here).
xa_air_l_dual_wrapper(D, Cmod) ->
    Call = [al_cons(al_sym(xa_air_l_dual_wname(al_nth(0, D))), xa_air_l_dual_syms(al_nth(9, D), nil))],
    Sgi = case (xa_list_len(D) > 12) of
        true -> al_nth(12, D);
        false -> nil
    end,
    Body = case (Sgi =:= nil orelse Sgi =:= []) of
        true -> Call;
        false ->
            xa_air_l_cw_rewrap_body(
                [Call, al_nth(1, Sgi), al_nth(2, Sgi), al_nth(3, Sgi), al_nth(4, Sgi)],
                nil,
                Cmod
            )
    end,
    xa_dws_def_keep(
        D,
        [
            al_nth(0, D),
            al_nth(1, D),
            al_nth(2, D),
            al_nth(3, D),
            Body,
            nil,
            al_nth(6, D),
            nil,
            al_nth(8, D),
            al_nth(9, D),
            nil,
            nil
        ]
    ).

%% Symbols of parameter names, in order.
xa_air_l_dual_syms(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_dual_syms(al_cdr(Names), al_cons(al_sym(al_car(Names)), Acc))
    end.

%% Set of the definitions of `defs` whose result may be an existing object (class not empty): the least fixpoint of the
%% classes, so a cycle of definitions with fresh leaves stays fresh. When the fuel runs out every definition counts.
xa_air_l_dual_shared_set(Defs) ->
    Dn = xa_air_l_dual_def_set(Defs, #{}),
    Lk = xa_air_l_dual_leak_map(Defs, Dn, #{}),
    Cls = xa_air_l_dual_class_fix(Defs, Dn, Lk, #{}, al_wrap((al_wrap((2 * xa_list_len(Defs))) + 4))),
    xa_air_l_dual_filter(maps:keys(Cls), Cls, true, #{}).

%% The definitions of `defs` whose classes those of the definitions named `ks` can depend on: those and, transitively,
%% every definition whose name occurs in their bodies.
xa_air_l_dual_relevant(Defs, Ks) ->
    Dm = xa_air_l_dual_body_map(Defs, #{}),
    xa_air_l_dual_keep_defs(Defs, xa_air_l_dual_reach(Ks, Dm, #{}), nil).

%% Map of each string definition name of `defs` to the list of its bodies (a name may be defined twice).
xa_air_l_dual_body_map(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false -> case is_list(al_nth(0, al_car(Defs))) of
            true -> xa_air_l_dual_body_map(
                al_cdr(Defs),
                xa_sb_put(
                    al_nth(0, al_car(Defs)),
                    al_cons(al_nth(4, al_car(Defs)), xa_sb_get_val(al_nth(0, al_car(Defs)), Acc)),
                    Acc
                )
            );
            false -> xa_air_l_dual_body_map(al_cdr(Defs), Acc)
        end
    end.

%% Set `seen` plus the names of worklist `ks` and, transitively, every definition name of `dm` in their bodies.
xa_air_l_dual_reach(Ks, Dm, Seen) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Seen;
        false -> case (al_truthy(xa_sb_has_p(al_car(Ks), Seen)) orelse (not al_truthy(xa_sb_has_p(al_car(Ks), Dm)))) of
            true -> xa_air_l_dual_reach(al_cdr(Ks), Dm, Seen);
            false -> xa_air_l_dual_reach(
                xa_air_l_dual_names_in(xa_sb_get_val(al_car(Ks), Dm), Dm, Seen, al_cdr(Ks)),
                Dm,
                xa_sb_put(al_car(Ks), true, Seen)
            )
        end
    end.

%% Worklist `ks` plus each definition name of `dm` not yet `seen` that occurs anywhere in the forms of worklist `stk`.
xa_air_l_dual_names_in(Stk, Dm, Seen, Ks) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Ks;
        false -> case al_pairp(al_car(Stk)) of
            true -> xa_air_l_dual_names_in(xa_air_l_dual_push_all(al_car(Stk), al_cdr(Stk)), Dm, Seen, Ks);
            false -> case (is_atom(al_car(Stk)) andalso (not al_null(al_car(Stk)))) of
                true -> N = al_str(al_car(Stk)),
                xa_air_l_dual_names_in(
                    al_cdr(Stk),
                    Dm,
                    Seen,
                    case (al_truthy(xa_sb_has_p(N, Dm)) andalso (not al_truthy(xa_sb_has_p(N, Seen)))) of
                        true -> al_cons(N, Ks);
                        false -> Ks
                    end
                );
                false -> xa_air_l_dual_names_in(al_cdr(Stk), Dm, Seen, Ks)
            end
        end
    end.

%% The definitions of `defs` named in set `keep`, in order.
xa_air_l_dual_keep_defs(Defs, Keep, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(al_nth(0, al_car(Defs))) andalso al_truthy(xa_sb_has_p(al_nth(0, al_car(Defs)), Keep))) of
            true -> xa_air_l_dual_keep_defs(al_cdr(Defs), Keep, al_cons(al_car(Defs), Acc));
            false -> xa_air_l_dual_keep_defs(al_cdr(Defs), Keep, Acc)
        end
    end.

%% Set of the string names of `defs`.
xa_air_l_dual_def_set(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false -> case is_list(al_nth(0, al_car(Defs))) of
            true -> xa_air_l_dual_def_set(al_cdr(Defs), xa_sb_put(al_nth(0, al_car(Defs)), true, Acc));
            false -> xa_air_l_dual_def_set(al_cdr(Defs), Acc)
        end
    end.

%% Iterate xa-air-l-dual-class-round over `defs` (names `dn`, leaky parameters `lk`) until no class `cls` (name ->
%% non-empty index list or `'all`) grows.
xa_air_l_dual_class_fix(Defs, Dn, Lk, Cls, Fuel) ->
    R = xa_air_l_dual_class_round(Defs, Dn, Lk, Cls, nil),
    case al_null(al_cdr(R)) of
        true -> al_car(R);
        false -> case (Fuel =< 0) of
            true -> xa_air_l_dual_all_map(maps:keys(Dn), #{});
            false -> xa_air_l_dual_class_fix(Defs, Dn, Lk, al_car(R), al_wrap((Fuel - 1)))
        end
    end.

%% Map of every name of `ks` to `'all`.
xa_air_l_dual_all_map(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xa_air_l_dual_all_map(al_cdr(Ks), xa_sb_put(al_car(Ks), all, Acc))
    end.

%% One round: reclass each definition of `defs` from the classes `cls` (`'all` for one that binds an f64 builtin name,
%% which the use counts of xa-air-l-dual-clear-p would misread). Returns `(cls . changed)`.
xa_air_l_dual_class_round(Defs, Dn, Lk, Cls, Changed) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(Cls, Changed);
        false ->
            D = al_car(Defs),
            Nm = al_nth(0, D),
            Old = case is_list(Nm) of
                true -> xa_sb_get_val(Nm, Cls);
                false -> nil
            end,
            New = case ((not is_list(Nm)) orelse (Old =:= all)) of
                true -> Old;
                false -> case ((not (al_nth(3, D) =:= 0)) orelse al_truthy(xa_air_l_dual_shadow_p(D))) of
                    true -> all;
                    false -> xa_air_l_dual_unleaked(
                        xa_air_l_dual_class_p(xa_air_l_dual_tail_items(D), Dn, Cls, Old),
                        xa_sb_get_val(Nm, Lk)
                    )
                end
            end,
            Grew = (not (New =:= Old)),
            xa_air_l_dual_class_round(
                al_cdr(Defs),
                Dn,
                Lk,
                case al_truthy(Grew) of
                    true -> xa_sb_put(Nm, New, Cls);
                    false -> Cls
                end,
                case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Grew end
            )
    end.

%% Class `c`, or `'all` when it may hand back a parameter of `leaky` (indices, xa-air-l-dual-leak-map).
xa_air_l_dual_unleaked(C, Leaky) ->
    case ((is_list(C) andalso C =/= []) andalso al_truthy(xa_air_l_dual_any_ix_p(C, Leaky))) of
        true -> all;
        false -> C
    end.

%% True when an index of list `xs` is in list `ys`.
xa_air_l_dual_any_ix_p(Xs, Ys) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_l_dual_has_ix_p(al_car(Xs), Ys)) of
            true -> true;
            false -> xa_air_l_dual_any_ix_p(al_cdr(Xs), Ys)
        end
    end.

%% Map of each string definition name of `defs` to the indices of the parameters its body may keep or pass on (a use
%% that is neither a tail result, an unboxed f64 operand nor an argument of a tail call of a definition of `dn`).
xa_air_l_dual_leak_map(Defs, Dn, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            Nm = al_nth(0, D),
            xa_air_l_dual_leak_map(
                al_cdr(Defs),
                Dn,
                case is_list(Nm) of
                    true ->
                        xa_sb_put(
                            Nm,
                            xa_air_l_dual_leaky(
                                al_nth(9, D),
                                case al_pairp(al_nth(4, D)) of
                                    true -> al_nth(4, D);
                                    false -> nil
                                end,
                                Dn,
                                0,
                                xa_sb_get_val(Nm, Acc)
                            ),
                            Acc
                        );
                    false -> Acc
                end
            )
    end.

%% Indices from `i` of the names of `names` with another use in the forms `body` (xa-air-l-dual-leak-map), onto `acc`.
xa_air_l_dual_leaky(Names, Body, Dn, I, Acc) ->
    case (not (is_list(Names) andalso Names =/= [])) of
        true -> Acc;
        false ->
            xa_air_l_dual_leaky(
                al_cdr(Names),
                Body,
                Dn,
                al_wrap((I + 1)),
                case (is_list(al_car(Names)) andalso
                    (not (xa_air_l_dual_occ(Body, al_car(Names), 0) =:= al_wrap((xa_air_l_dual_safe(Body, al_car(Names), Dn, 0) + al_wrap((xa_air_l_dual_tailc(xa_air_l_dual_push_last(Body, nil), al_car(Names), 0) + xa_air_l_dual_tailargs(xa_air_l_dual_push_last(Body, nil), al_car(Names), Dn, 0)))))))) of
                    true -> al_cons(I, Acc);
                    false -> Acc
                end
            )
    end.

%% Arguments that are the symbol named `n` of the calls of definitions of `dn` in the tail positions of worklist `stk`
%% that end the function (not a `cond` test or an `and`/`or` operand before the last), onto `acc`: such a call hands
%% the argument back only as its callee's class says.
xa_air_l_dual_tailargs(Stk, N, Dn, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            H = case ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)) andalso (not al_null(al_car(E)))) of
                true -> al_str(al_car(E));
                false -> ""
            end,
            Args = case (is_list(E) andalso E =/= []) of
                true -> al_cdr(E);
                false -> nil
            end,
            case (not (is_list(E) andalso E =/= [])) of
                true -> xa_air_l_dual_tailargs(Rem, N, Dn, Acc);
                false -> case (H =:= "if") of
                    true -> xa_air_l_dual_tailargs(
                        xa_air_l_dual_push_all(
                            case (is_list(Args) andalso Args =/= []) of
                                true -> al_cdr(Args);
                                false -> nil
                            end,
                            Rem
                        ),
                        N,
                        Dn,
                        Acc
                    );
                    false -> case (H =:= "cond") of
                        true -> xa_air_l_dual_tailargs(xa_air_l_dual_body_lasts(Args, Rem), N, Dn, Acc);
                        false -> case (H =:= "case") of
                            true -> xa_air_l_dual_tailargs(
                                xa_air_l_dual_body_lasts(
                                    case (is_list(Args) andalso Args =/= []) of
                                        true -> al_cdr(Args);
                                        false -> nil
                                    end,
                                    Rem
                                ),
                                N,
                                Dn,
                                Acc
                            );
                            false -> case ((H =:= "progn") orelse (H =:= "and") orelse (H =:= "or")) of
                                true -> xa_air_l_dual_tailargs(xa_air_l_dual_push_last(Args, Rem), N, Dn, Acc);
                                false -> case ((H =:= "when") orelse (H =:= "unless") orelse (H =:= "let") orelse (H =:= "let*")) of
                                    true -> xa_air_l_dual_tailargs(
                                        xa_air_l_dual_push_last(
                                            case (is_list(Args) andalso Args =/= []) of
                                                true -> al_cdr(Args);
                                                false -> nil
                                            end,
                                            Rem
                                        ),
                                        N,
                                        Dn,
                                        Acc
                                    );
                                    false -> case ((H =:= "mv-let") orelse (H =:= "bind")) of
                                        true -> xa_air_l_dual_tailargs(
                                            xa_air_l_dual_push_last(
                                                case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> al_cdr(al_cdr(Args));
                                                    false -> nil
                                                end,
                                                Rem
                                            ),
                                            N,
                                            Dn,
                                            Acc
                                        );
                                        false -> case al_truthy(xa_sb_has_p(H, Dn)) of
                                            true -> xa_air_l_dual_tailargs(Rem, N, Dn, xa_air_l_dual_occ_args(Args, N, Acc));
                                            false -> xa_air_l_dual_tailargs(Rem, N, Dn, Acc)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Worklist `stk` plus the last form of each clause of `cls` that has a body (a test-only `cond` clause has none).
xa_air_l_dual_body_lasts(Cls, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false -> case (al_pairp(al_car(Cls)) andalso al_pairp(al_cdr(al_car(Cls)))) of
            true -> xa_air_l_dual_body_lasts(al_cdr(Cls), al_cons(al_car(lists:reverse(al_car(Cls))), Stk));
            false -> xa_air_l_dual_body_lasts(al_cdr(Cls), Stk)
        end
    end.

%% Worklist `((form . bound))` of definition `d`: its last body form, with each parameter bound to `(index . guard)`.
xa_air_l_dual_tail_items(D) ->
    case al_pairp(al_nth(4, D)) of
        true ->
            [
                al_cons(al_car(lists:reverse(al_nth(4, D))), xa_air_l_dual_param_guards(
                    al_nth(9, D),
                    al_nth(6, D),
                    0,
                    xa_air_l_dual_bind_names(al_nth(1, D), #{})
                ))
            ];
        false -> nil
    end.

%% Map `acc` plus each parameter name of `names` (from index `i`) bound to `(i . guard)` (guard `t` when it has none).
xa_air_l_dual_param_guards(Names, Gs, I, Acc) ->
    case (not (is_list(Names) andalso Names =/= [])) of
        true -> Acc;
        false ->
            xa_air_l_dual_param_guards(
                al_cdr(Names),
                case (is_list(Gs) andalso Gs =/= []) of
                    true -> al_cdr(Gs);
                    false -> nil
                end,
                al_wrap((I + 1)),
                case is_list(al_car(Names)) of
                    true ->
                        xa_sb_put(
                            al_car(Names),
                            al_cons(I, case ((is_list(Gs) andalso Gs =/= []) andalso is_list(al_car(Gs))) of
                                true -> al_car(Gs);
                                false -> true
                            end),
                            Acc
                        );
                    false -> Acc
                end
            )
    end.

%% Map `acc` plus the binder names of `xs` (strings, symbols, `(name init)` or `((name type) init)` forms) bound to `t`.
xa_air_l_dual_bind_names(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> xa_air_l_dual_bind_names(al_cdr(Xs), xa_air_l_dual_bind_one(al_car(Xs), Acc))
    end.

%% Map `acc` plus the name binder `b` introduces.
xa_air_l_dual_bind_one(B, Acc) ->
    case is_list(B) of
        true -> xa_sb_put(B, true, Acc);
        false -> case (is_atom(B) andalso (not (B =:= nil orelse B =:= []))) of
            true -> xa_sb_put(al_str(B), true, Acc);
            false -> case (is_list(B) andalso B =/= []) of
                true -> xa_air_l_dual_bind_one(al_car(B), Acc);
                false -> Acc
            end
        end
    end.

%% Class of the values the worklist `stk` of `(form . bound)` items may return, joined onto `acc` (an index list, or
%% `'all`), given the definition names `dn` and the classes `cls`; `bound` maps the names in scope (a parameter to
%% `(index . guard)`, a clear `let` local to `('let init . bound)` (xa-air-l-dual-let-binds), any other binder to `t`),
%% which also shadow call heads.
xa_air_l_dual_class_p(Stk, Dn, Cls, Acc) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (Acc =:= all)) of
        true -> Acc;
        false ->
            E = al_car(al_car(Stk)),
            Bd = al_cdr(al_car(Stk)),
            Hd = case ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)) andalso (not al_null(al_car(E)))) of
                true -> al_str(al_car(E));
                false -> nil
            end,
            Bn = case (Hd =:= nil orelse Hd =:= []) of
                true -> nil;
                false -> xa_bi_name(Hd)
            end,
            case (is_number(E) orelse is_float(E)) of
                true -> all;
                false -> case is_atom(E) of
                    true -> V = case (E =:= nil orelse E =:= []) of
                        true -> nil;
                        false -> xa_sb_get_val(al_str(E), Bd)
                    end,
                    case ((is_list(V) andalso V =/= []) andalso is_number(al_car(V))) of
                        true -> xa_air_l_dual_class_p(al_cdr(Stk), Dn, Cls, xa_air_l_dual_add_ix(al_car(V), Acc));
                        false -> case ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= 'let')) of
                            true -> xa_air_l_dual_class_p(al_cons(al_cdr(V), al_cdr(Stk)), Dn, Cls, Acc);
                            false -> all
                        end
                    end;
                    false -> case ((Hd =:= nil orelse Hd =:= []) orelse al_truthy(xa_sb_has_p(Hd, Bd))) of
                        true -> all;
                        false -> case al_truthy(xa_sb_has_p(Hd, Dn)) of
                            true -> C = xa_sb_get_val(Hd, Cls),
                            case (C =:= all) of
                                true -> all;
                                false -> xa_air_l_dual_class_p(xa_air_l_dual_arg_items(C, al_cdr(E), Bd, al_cdr(Stk)), Dn, Cls, Acc)
                            end;
                            false -> case al_truthy(xa_air_l_dual_fresh_op_p(Bn)) of
                                true -> xa_air_l_dual_class_p(al_cdr(Stk), Dn, Cls, Acc);
                                false -> case (Bn =:= "f64") of
                                    true -> xa_air_l_dual_class_p(
                                        case al_truthy(xa_air_l_dual_int_p(xa_air_l_nth_or_nil(E, 1), Bd, Dn)) of
                                            true -> al_cdr(Stk);
                                            false -> al_cons(al_cons(xa_air_l_nth_or_nil(E, 1), Bd), al_cdr(Stk))
                                        end,
                                        Dn,
                                        Cls,
                                        Acc
                                    );
                                    false -> Ks = xa_air_l_dual_tails(E, Bn, Bd, Dn),
                                    case (Ks =:= bad) of
                                        true -> all;
                                        false -> xa_air_l_dual_class_p(xa_append_fast(Ks, al_cdr(Stk)), Dn, Cls, Acc)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Index list `acc` with `i` added.
xa_air_l_dual_add_ix(I, Acc) ->
    case al_truthy(xa_air_l_dual_has_ix_p(I, Acc)) of
        true -> Acc;
        false -> al_cons(I, Acc)
    end.

%% True when index `i` is in list `xs`.
xa_air_l_dual_has_ix_p(I, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= I) of
            true -> true;
            false -> xa_air_l_dual_has_ix_p(I, al_cdr(Xs))
        end
    end.

%% Worklist `stk` plus an item for each argument of `args` at an index of `ix` (a callee may hand those back).
xa_air_l_dual_arg_items(Ix, Args, Bd, Stk) ->
    case (Ix =:= nil orelse Ix =:= []) of
        true -> Stk;
        false ->
            xa_air_l_dual_arg_items(
                al_cdr(Ix),
                Args,
                Bd,
                al_cons(al_cons(xa_air_l_nth_or_nil(Args, al_car(Ix)), Bd), Stk)
            )
    end.

%% True for a builtin whose every result is a newly boxed float, or that never returns (`error`).
xa_air_l_dual_fresh_op_p(Bn) ->
    (is_list(Bn) andalso
        ((Bn =:= "f64+") orelse
            (Bn =:= "f64-") orelse
            (Bn =:= "f64*") orelse
            (Bn =:= "f64/") orelse
            (Bn =:= "f64sqrt") orelse
            (Bn =:= "f64-vec-ref") orelse
            (Bn =:= "f32-vec-ref") orelse
            (Bn =:= "f64-vec-dot") orelse
            (Bn =:= "f32-vec-dot") orelse
            (Bn =:= "f32-vec-dot-at") orelse
            (Bn =:= "f64-vec-sum") orelse
            (Bn =:= "f32-vec-sum") orelse
            (Bn =:= "__xa_raw_f64_ref") orelse
            (Bn =:= "bits->f64") orelse
            (Bn =:= "bytes-f64-at") orelse
            (Bn =:= "ffi-read-f64") orelse
            (Bn =:= "ffi-read-f32") orelse
            (Bn =:= "ffi-f64-dot-ptr") orelse
            (Bn =:= "error"))).

%% True when `x` is never a float (so `(f64 x)` boxes a new one rather than returning `x`): an integer literal, a
%% parameter guarded as an integer, or a fixnum builtin call (no local or user definition `dn` of that name).
xa_air_l_dual_int_p(X, Bd, Dn) ->
    case is_number(X) of
        true -> true;
        false -> case is_atom(X) of
            true -> V = case (X =:= nil orelse X =:= []) of
                true -> nil;
                false -> xa_sb_get_val(al_str(X), Bd)
            end,
            ((is_list(V) andalso V =/= []) andalso
                is_number(al_car(V)) andalso
                ((al_cdr(V) =:= "i64") orelse (al_cdr(V) =:= "fix") orelse (al_cdr(V) =:= "int")));
            false -> case ((is_list(X) andalso X =/= []) andalso
                is_atom(al_car(X)) andalso
                (not al_null(al_car(X))) andalso
                (not al_truthy(xa_sb_has_p(al_str(al_car(X)), Bd))) andalso
                (al_truthy(xa_bi_alias_p(al_str(al_car(X)))) orelse
                    (not al_truthy(xa_sb_has_p(al_str(al_car(X)), Dn))))) of
                true -> H = xa_bi_name(al_str(al_car(X))),
                ((H =:= "fx+") orelse
                    (H =:= "fx-") orelse
                    (H =:= "fx*") orelse
                    (H =:= "fx/") orelse
                    (H =:= "fxmod") orelse
                    (H =:= "len"));
                false -> nil
            end
        end
    end.

%% Worklist items for the values form `e` (builtin head name `bn`, bound names `bd`, definition names `dn`) may return,
%% or `'bad` for a form this walk does not follow.
xa_air_l_dual_tails(E, Bn, Bd, Dn) ->
    case (Bn =:= "if") of
        true -> case (xa_list_len(E) =:= 4) of
            true -> [al_cons(al_nth(2, E), Bd), al_cons(al_nth(3, E), Bd)];
            false -> bad
        end;
        false -> case (Bn =:= "cond") of
            true -> xa_air_l_dual_clause_tails(al_cdr(E), Bd, true, nil);
            false -> case (Bn =:= "case") of
                true -> xa_air_l_dual_clause_tails(
                    case al_pairp(al_cdr(E)) of
                        true -> al_cdr(al_cdr(E));
                        false -> nil
                    end,
                    Bd,
                    nil,
                    nil
                );
                false -> case (Bn =:= "progn") of
                    true -> xa_air_l_dual_last(al_cdr(E), Bd);
                    false -> case ((Bn =:= "when") orelse (Bn =:= "unless")) of
                        true -> xa_air_l_dual_last(
                            case al_pairp(al_cdr(E)) of
                                true -> al_cdr(al_cdr(E));
                                false -> nil
                            end,
                            Bd
                        );
                        false -> case ((Bn =:= "let") orelse (Bn =:= "let*")) of
                            true -> Body = case al_pairp(al_cdr(E)) of
                                true -> al_cdr(al_cdr(E));
                                false -> nil
                            end,
                            xa_air_l_dual_last(Body, xa_air_l_dual_let_binds(al_nth(1, E), Body, (Bn =:= "let*"), Bd, Bd, Dn));
                            false -> case ((Bn =:= "mv-let") orelse (Bn =:= "bind")) of
                                true -> xa_air_l_dual_last(
                                    case (xa_list_len(E) >= 3) of
                                        true -> al_cdr(al_cdr(al_cdr(E)));
                                        false -> nil
                                    end,
                                    xa_air_l_dual_bind_names(al_nth(1, E), Bd)
                                );
                                false -> case ((Bn =:= "and") orelse (Bn =:= "or")) of
                                    true -> xa_air_l_dual_items(al_cdr(E), Bd, nil);
                                    false -> case (Bn =:= "->>") of
                                        true -> case (not al_pairp(al_cdr(E))) of
                                            true -> bad;
                                            false -> case al_null(al_cdr(al_cdr(E))) of
                                                true -> [al_cons(al_nth(1, E), Bd)];
                                                false -> S = al_car(lists:reverse(E)),
                                                [
                                                    al_cons(case is_atom(S) of
                                                        true -> [S];
                                                        false -> S
                                                    end, Bd)
                                                ]
                                            end
                                        end;
                                        false -> bad
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Items for the last forms of `cond` (`test-p`: a clause without a body yields its test) or `case` clauses `cls`.
xa_air_l_dual_clause_tails(Cls, Bd, TestP, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> case ((not al_pairp(al_car(Cls))) orelse
            ((not al_truthy(TestP)) andalso (not al_pairp(al_cdr(al_car(Cls)))))) of
            true -> bad;
            false -> xa_air_l_dual_clause_tails(
                al_cdr(Cls),
                Bd,
                TestP,
                al_cons(al_cons(al_car(lists:reverse(al_car(Cls))), Bd), Acc)
            )
        end
    end.

%% One item for the last form of body `forms`, or `'bad` when it is empty.
xa_air_l_dual_last(Forms, Bd) ->
    case (is_list(Forms) andalso Forms =/= []) of
        true -> [al_cons(al_car(lists:reverse(Forms)), Bd)];
        false -> bad
    end.

%% Items for every form of `xs` (each operand of `and`/`or` may be its value).
xa_air_l_dual_items(Xs, Bd, Acc) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xa_air_l_dual_items(al_cdr(Xs), Bd, al_cons(al_cons(al_car(Xs), Bd), Acc));
        false -> Acc
    end.

%% Bound map for the body `body` of a `let` (or, with `star`, a `let*`) with binders `bs`, extending `bd` (`bd0` is the
%% map outside the form): a binder clear in its scope (xa-air-l-dual-clear-p) maps to `('let init . bound)`, so a
%% result through it is its initial form's, any other to `t`.
xa_air_l_dual_let_binds(Bs, Body, Star, Bd0, Bd, Dn) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Bd;
        false ->
            B = al_car(Bs),
            N = xa_air_l_dual_binder_name(B),
            V = case (is_list(N) andalso
                (is_list(B) andalso B =/= []) andalso
                al_pairp(al_cdr(B)) andalso
                al_null(al_cdr(al_cdr(B))) andalso
                al_truthy(xa_air_l_dual_clear_p(N, xa_append_fast(al_cdr(Bs), Body), Body, Dn))) of
                true ->
                    ['let' | al_cons(al_nth(1, B), case al_truthy(Star) of
    true -> Bd;
    false -> Bd0
end)];
                false -> true
            end,
            xa_air_l_dual_let_binds(
                al_cdr(Bs),
                Body,
                Star,
                Bd0,
                case is_list(N) of
                    true -> xa_sb_put(N, V, Bd);
                    false -> Bd
                end,
                Dn
            )
    end.

%% Name a binder (`name`, `(name init)` or `((name type) init)`) introduces, or nil.
xa_air_l_dual_binder_name(B) ->
    case is_list(B) of
        true -> B;
        false -> case (is_atom(B) andalso (not (B =:= nil orelse B =:= []))) of
            true -> al_str(B);
            false -> case (is_list(B) andalso B =/= []) of
                true -> xa_air_l_dual_binder_name(al_car(B));
                false -> nil
            end
        end
    end.

%% True when every occurrence of the variable named `n` in the forms `scope` (the later binders and the body) is a
%% tail result of `body` or a direct operand of an unboxed f64 builtin, so its object can leave only as the result. Any
%% other use, a rebinding included, counts against it.
xa_air_l_dual_clear_p(N, Scope, Body, Dn) ->
    (xa_air_l_dual_occ(Scope, N, 0) =:= al_wrap((xa_air_l_dual_safe(Scope, N, Dn, 0) + xa_air_l_dual_tailc(xa_air_l_dual_push_last(Body, nil), N, 0)))).

%% Occurrences of the symbol named `n` anywhere in the forms of worklist `stk`, onto `acc`.
xa_air_l_dual_occ(Stk, N, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case al_pairp(al_car(Stk)) of
            true -> xa_air_l_dual_occ(xa_air_l_dual_push_all(al_car(Stk), al_cdr(Stk)), N, Acc);
            false -> case al_truthy(xa_air_l_dual_sym_is_p(al_car(Stk), N)) of
                true -> xa_air_l_dual_occ(al_cdr(Stk), N, al_wrap((Acc + 1)));
                false -> xa_air_l_dual_occ(al_cdr(Stk), N, Acc)
            end
        end
    end.

%% Occurrences of the symbol named `n` in the forms of worklist `stk` as a direct operand of an f64 builtin that the
%% unboxed convention consumes unboxed (xa-air-l-rcc-f64-op-class) and that neither keeps nor returns it.
xa_air_l_dual_safe(Stk, N, Dn, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case (not al_pairp(al_car(Stk))) of
            true -> xa_air_l_dual_safe(al_cdr(Stk), N, Dn, Acc);
            false -> E = al_car(Stk),
            Hd = case (is_atom(al_car(E)) andalso (not al_null(al_car(E)))) of
                true -> al_str(al_car(E));
                false -> nil
            end,
            K = case (is_list(Hd) andalso
                (not al_truthy(xa_sb_has_p(Hd, Dn))) andalso
                (xa_air_l_rcc_f64_op_class(xa_bi_name(Hd), nil) > 0)) of
                true -> xa_air_l_dual_occ_args(al_cdr(E), N, 0);
                false -> 0
            end,
            xa_air_l_dual_safe(xa_air_l_dual_push_all(E, al_cdr(Stk)), N, Dn, al_wrap((Acc + K)))
        end
    end.

%% Elements of `xs` that are the symbol named `n`, onto `acc`.
xa_air_l_dual_occ_args(Xs, N, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false ->
            xa_air_l_dual_occ_args(
                al_cdr(Xs),
                N,
                case al_truthy(xa_air_l_dual_sym_is_p(al_car(Xs), N)) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% True when `x` is the symbol named `n`.
xa_air_l_dual_sym_is_p(X, N) ->
    (is_atom(X) andalso (not (X =:= nil orelse X =:= [])) andalso (al_str(X) =:= N)).

%% Tail results of the forms of worklist `stk` that are the symbol named `n`, onto `acc` (the tail positions of
%% xa-air-l-dual-tails).
xa_air_l_dual_tailc(Stk, N, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            H = case ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)) andalso (not al_null(al_car(E)))) of
                true -> al_str(al_car(E));
                false -> ""
            end,
            Args = case (is_list(E) andalso E =/= []) of
                true -> al_cdr(E);
                false -> nil
            end,
            case (not (is_list(E) andalso E =/= [])) of
                true -> xa_air_l_dual_tailc(
                    Rem,
                    N,
                    case al_truthy(xa_air_l_dual_sym_is_p(E, N)) of
                        true -> al_wrap((Acc + 1));
                        false -> Acc
                    end
                );
                false -> case (H =:= "if") of
                    true -> xa_air_l_dual_tailc(
                        xa_air_l_dual_push_all(
                            case (is_list(Args) andalso Args =/= []) of
                                true -> al_cdr(Args);
                                false -> nil
                            end,
                            Rem
                        ),
                        N,
                        Acc
                    );
                    false -> case (H =:= "cond") of
                        true -> xa_air_l_dual_tailc(xa_air_l_dual_clause_lasts(Args, Rem), N, Acc);
                        false -> case (H =:= "case") of
                            true -> xa_air_l_dual_tailc(
                                xa_air_l_dual_clause_lasts(
                                    case (is_list(Args) andalso Args =/= []) of
                                        true -> al_cdr(Args);
                                        false -> nil
                                    end,
                                    Rem
                                ),
                                N,
                                Acc
                            );
                            false -> case (H =:= "progn") of
                                true -> xa_air_l_dual_tailc(xa_air_l_dual_push_last(Args, Rem), N, Acc);
                                false -> case ((H =:= "when") orelse (H =:= "unless") orelse (H =:= "let") orelse (H =:= "let*")) of
                                    true -> xa_air_l_dual_tailc(
                                        xa_air_l_dual_push_last(
                                            case (is_list(Args) andalso Args =/= []) of
                                                true -> al_cdr(Args);
                                                false -> nil
                                            end,
                                            Rem
                                        ),
                                        N,
                                        Acc
                                    );
                                    false -> case ((H =:= "mv-let") orelse (H =:= "bind")) of
                                        true -> xa_air_l_dual_tailc(
                                            xa_air_l_dual_push_last(
                                                case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> al_cdr(al_cdr(Args));
                                                    false -> nil
                                                end,
                                                Rem
                                            ),
                                            N,
                                            Acc
                                        );
                                        false -> case ((H =:= "and") orelse (H =:= "or")) of
                                            true -> xa_air_l_dual_tailc(xa_air_l_dual_push_all(Args, Rem), N, Acc);
                                            false -> case ((H =:= "->>") andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                                true -> xa_air_l_dual_tailc(al_cons(al_car(Args), Rem), N, Acc);
                                                false -> xa_air_l_dual_tailc(Rem, N, Acc)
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

%% Worklist `stk` plus the last form of each clause of `cls` (its test when it has no body).
xa_air_l_dual_clause_lasts(Cls, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false -> case al_pairp(al_car(Cls)) of
            true -> xa_air_l_dual_clause_lasts(al_cdr(Cls), al_cons(al_car(lists:reverse(al_car(Cls))), Stk));
            false -> xa_air_l_dual_clause_lasts(al_cdr(Cls), Stk)
        end
    end.

%% Worklist `stk` plus the last form of `forms`.
xa_air_l_dual_push_last(Forms, Stk) ->
    case (is_list(Forms) andalso Forms =/= []) of
        true -> al_cons(al_car(lists:reverse(Forms)), Stk);
        false -> Stk
    end.

%% GPR argument registers the direct conventions fill before TC `extra-args` (8 on AArch64, 6 on x86-64).
xa_air_int_gpr_arg_count(Target) ->
    case ((is_tuple(Target) andalso element(1, Target) =:= al_vec) andalso
        (xa_air_ra_tgt_name(Target) =:= "aarch64")) of
        true -> 8;
        false -> 6
    end.

%% FP argument registers the direct conventions fill before TC `extra-args`: the first 8 FP registers of `target`, or
%% all of them when it has fewer (6 on Win64).
xa_air_int_fp_arg_count(Target) ->
    N = xa_list_len(xa_air_ra_tgt_fp(Target)),
    case (N < 8) of
        true -> N;
        false -> 8
    end.

%% Argument entries `(gpr I)`, `(fp REG)` or `(extra E RK)` of the ordered reps `reps`, onto `acc` (reversed).
xa_air_int_arg_entries(Reps, Target, Gidx, Fidx, Eidx, Acc) ->
    case (Reps =:= nil orelse Reps =:= []) of
        true -> Acc;
        false ->
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(al_car(Reps))),
            FpP = ((Rk =:= fp) orelse (Rk =:= simd)),
            case (al_truthy(FpP) andalso (Fidx < xa_air_int_fp_arg_count(Target))) of
                true -> xa_air_int_arg_entries(
                    al_cdr(Reps),
                    Target,
                    Gidx,
                    al_wrap((Fidx + 1)),
                    Eidx,
                    al_cons([fp, al_nth(Fidx, xa_air_ra_tgt_fp(Target))], Acc)
                );
                false -> case al_truthy(FpP) of
                    true -> xa_air_int_arg_entries(
                        al_cdr(Reps),
                        Target,
                        Gidx,
                        al_wrap((Fidx + 1)),
                        al_wrap((Eidx + case (Rk =:= simd) of
                            true -> 2;
                            false -> 1
                        end)),
                        al_cons([extra, Eidx, Rk], Acc)
                    );
                    false -> case (Gidx < xa_air_int_gpr_arg_count(Target)) of
                        true -> xa_air_int_arg_entries(
                            al_cdr(Reps),
                            Target,
                            al_wrap((Gidx + 1)),
                            Fidx,
                            Eidx,
                            al_cons([gpr, Gidx], Acc)
                        );
                        false -> xa_air_int_arg_entries(
                            al_cdr(Reps),
                            Target,
                            al_wrap((Gidx + 1)),
                            Fidx,
                            al_wrap((Eidx + 1)),
                            al_cons([extra, Eidx, gpr], Acc)
                        )
                    end
                end
            end
    end.

%% Result entries `(gpr R)`, `(fp REG)` or `(mv-root K)` of the ordered result reps `reps`, onto `acc` (reversed).
xa_air_int_ret_entries(Reps, Target, Gidx, Fidx, Acc) ->
    case (Reps =:= nil orelse Reps =:= []) of
        true -> Acc;
        false ->
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(al_car(Reps))),
            FpP = ((Rk =:= fp) orelse (Rk =:= simd)),
            Trets = xa_air_ra_tgt_rets(Target),
            case al_truthy(FpP) of
                true -> xa_air_int_ret_entries(
                    al_cdr(Reps),
                    Target,
                    Gidx,
                    al_wrap((Fidx + 1)),
                    al_cons(case (Fidx < xa_air_int_fp_arg_count(Target)) of
                        true -> [fp, al_nth(Fidx, xa_air_ra_tgt_fp(Target))];
                        false -> ['fp-overflow', Fidx]
                    end, Acc)
                );
                false -> case (Gidx < xa_list_len(Trets)) of
                    true -> xa_air_int_ret_entries(
                        al_cdr(Reps),
                        Target,
                        al_wrap((Gidx + 1)),
                        Fidx,
                        al_cons([gpr, al_nth(Gidx, Trets)], Acc)
                    );
                    false -> xa_air_int_ret_entries(
                        al_cdr(Reps),
                        Target,
                        al_wrap((Gidx + 1)),
                        Fidx,
                        al_cons(['mv-root', al_wrap((Gidx - xa_list_len(Trets)))], Acc)
                    )
                end
            end
    end.

%% Layout `(args-vec rets-vec (n-fp-reg m-tier2 n-fp-ret))` of a signature under convention `conv` (`legacy`,
%% `raw-f64-v2`, `raw-mv`); the stub ignores `conv` and returns today's layout for every convention.
xa_air_int_arg_layout(Target, Conv, Preps, Rreps) ->
    [
        xa_air_list_to_vec(lists:reverse(xa_air_int_arg_entries(Preps, Target, 0, 0, 0, nil))),
        xa_air_list_to_vec(lists:reverse(xa_air_int_ret_entries(Rreps, Target, 0, 0, nil))),
        [8, 0, 8]
    ].

%% Argument entry of position `pos` in layout `lay`.
xa_air_int_arg_slot(Lay, Pos) ->
    al_at(al_nth(0, Lay), Pos).

%% Result entry of position `pos` in layout `lay`.
xa_air_int_ret_slot(Lay, Pos) ->
    al_at(al_nth(1, Lay), Pos).

%% True when the `fidx`-th FP/SIMD-class argument travels in an FP register under layout `lay` (nil: today's rule).
% -spec xa_air_int_fp_arg_reg_p(any(), any()) -> boolean().
xa_air_int_fp_arg_reg_p(Lay, Fidx) ->
    (Fidx < case (Lay =:= nil orelse Lay =:= []) of
    true -> 8;
    false -> al_nth(0, al_nth(2, Lay))
end).

%% True when the `fidx`-th FP/SIMD-class result returns in an FP register under layout `lay` (nil: today's rule).
% -spec xa_air_int_fp_ret_reg_p(any(), any()) -> boolean().
xa_air_int_fp_ret_reg_p(Lay, Fidx) ->
    (Fidx < case (Lay =:= nil orelse Lay =:= []) of
    true -> 8;
    false -> al_nth(2, al_nth(2, Lay))
end).

%% Layout a call-side consumer derives from the call instruction `ins` alone (its reserved `(abi ...)` clause), or nil
%% for today's convention. No instruction carries the clause until W13-B, so the stub always answers nil.
xa_air_int_call_layout(Ins, Target) ->
    nil.

%% Declared types of the AIR parameters `params` (untyped ones as "val"), onto `acc` (reversed).
xa_air_int_param_types(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Pty = xa_air_v_param_type(al_car(Params)),
            xa_air_int_param_types(
                al_cdr(Params),
                al_cons(case (Pty =:= nil orelse Pty =:= []) of
                    true -> "val";
                    false -> Pty
                end, Acc)
            )
    end.

%% Representations of the entry-block parameter vreg ids `params` in `vregs` (unknown ones as "val"), onto `acc`.
xa_air_int_mfn_param_reps(Vregs, Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Rep = xa_air_ra_vid_rep(Vregs, al_car(Params)),
            xa_air_int_mfn_param_reps(
                Vregs,
                al_cdr(Params),
                al_cons(case (Rep =:= nil orelse Rep =:= []) of
                    true -> "val";
                    false -> Rep
                end, Acc)
            )
    end.

%% Layout of the own signature of `fn` (an AIR function: parameters and results; an RA `ra-mfn`: its entry-block
%% parameters) under `target`, read by entry, return and RA-preference consumers; nil without a function or target.
%% The stub derives today's legacy layout, so every consumer keeps its current registers.
xa_air_int_fn_layout(Fn, Target) ->
    case (not (is_tuple(Target) andalso element(1, Target) =:= al_vec)) of
        true -> nil;
        false -> case ((is_list(Fn) andalso Fn =/= []) andalso (al_car(Fn) =:= 'air-fn')) of
            true -> xa_air_int_arg_layout(
                Target,
                legacy,
                lists:reverse(xa_air_int_param_types(xa_air_fn_params(Fn), nil)),
                xa_air_fn_rets(Fn)
            );
            false -> case ((is_tuple(Fn) andalso element(1, Fn) =:= al_vec) andalso
                (al_len(Fn) > 3) andalso
                (al_at(Fn, 0) =:= 'ra-mfn')) of
                true -> Blks = al_at(Fn, 3),
                xa_air_int_arg_layout(
                    Target,
                    legacy,
                    case (al_len(Blks) > 0) of
                        true -> lists:reverse(xa_air_int_mfn_param_reps(al_at(Fn, 2), al_at(al_at(Blks, 0), 3), nil));
                        false -> nil
                    end,
                    nil
                );
                false -> nil
            end
        end
    end.

%% Layout a block terminator `tm` (op `tm-op`) passes its operands under: the function's own layout `fn-lay` for `ret`,
%% the call layout for `tailcall` / `tailcall.u`, else nil (today's convention).
xa_air_int_term_layout(Tm, TmOp, FnLay, Target) ->
    case (TmOp =:= "ret") of
        true -> FnLay;
        false -> case ((TmOp =:= "tailcall") orelse (TmOp =:= "tailcall.u")) of
            true -> xa_air_int_call_layout(Tm, Target);
            false -> nil
        end
    end.

%% XAO object `obj` (XAO1 text or XAO7 bytes per `xao7-p`) of module `cmod` extended with one `(abi-desc ...)` record per
%% finalized guard-eliding worker of the AIR-L module `lmod` (ordered params and rets with rep, class and location, and
%% the dropped guards), called through xa-xao-abi-desc-emit. No worker exists yet, so `obj` is returned unchanged.
xa_air_dual_abi_desc(Cmod, Lmod, Xao7P, Obj) ->
    Obj.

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

