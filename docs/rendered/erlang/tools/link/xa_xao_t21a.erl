% [Alien pure view (erlang) | 43 fns, 0 structs | 4 effectful]
% effects: pmap=2
-module(alien_mod).
-export([xal_t21a_meta_p/2, xal_t21a_dup_key/1, xal_t21a_dup_step/5, xal_t21a_nt_names/1, xal_t21a_meta_needs_t21_p/2, xal_t21a_sig_needs_t21_p/2, xal_t21a_build_info/1, xal_t21a_info_of/1, xal_t21a_run_pipe/1, xal_t21a_chk_producer/2, xal_t21a_any_pending_p/1, xal_t21a_relax_pending/1, xal_t21a_any_t21_producer_p/2, xal_t21a_needs_refine_p/3, xal_t21a_meta_text_for/2, xal_t21a_text_of/4, xal_run_self_test_t21a/0]).

%% True when every entry of a `__xa_newtype_meta` type-parameter list is a non-empty lowercase string.
% local
% -spec xal_t21a_tparams_p(any()) -> boolean().
xal_t21a_tparams_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case (al_truthy(xal_t15_name_p(al_car(Xs))) andalso (al_car(Xs) =:= string:lowercase(al_car(Xs)))) of
                true -> xal_t21a_tparams_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% True when a raw base type slot is a non-boolean symbol or a non-empty proper list.
% local
% -spec xal_t21a_raw_type_p(any()) -> boolean().
xal_t21a_raw_type_p(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= [])) andalso (not (X =:= true))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of true -> xal_xif_proper_list_p(X); false -> nil end
    end.

%% Explicit-stack check that a serialized predicate list has no improper tails, no `__xa_` symbols, and <= 4096 nodes.
% local
% -spec xal_t21a_clean_p(list(), integer()) -> boolean().
xal_t21a_clean_p(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > 4096) of
            true -> nil;
            false -> case al_pairp(al_car(Stk)) of
                true -> case al_truthy(xal_xif_proper_list_p(al_car(Stk))) of
                    true -> xal_t21a_clean_p((al_car(Stk) ++ al_cdr(Stk)), al_wrap((N + 1)));
                    false -> nil
                end;
                false -> case (is_atom(al_car(Stk)) andalso
                    (not al_null(al_car(Stk))) andalso
                    al_truthy(begin
                        S = string:lowercase(al_str(al_car(Stk))),
                        ((al_len(S) >= 5) andalso (al_sub(S, 0, 5) =:= "__xa_"))
                    end)) of
                    true -> nil;
                    false -> xal_t21a_clean_p(al_cdr(Stk), al_wrap((N + 1)))
                end
            end
        end
    end.

%% Validates a 7-element `(__xa_newtype_meta name ntparams tparams base-raw field preds)` XIF1 record.
% -spec xal_t21a_meta_p(string(), any()) -> boolean().
xal_t21a_meta_p(M, F) ->
    case al_truthy(string_eq_at(M, 0, "(__xa_newtype_meta ")) of
        true ->
            case (xal_list_len(F) =:= 7) of
                true ->
                    begin
                        Nm = al_nth(1, F),
                        Ntp = al_nth(2, F),
                        Tps = al_nth(3, F),
                        Base = al_nth(4, F),
                        Fld = al_nth(5, F),
                        Preds = al_nth(6, F),
                        case al_truthy(xal_t15_name_p(Nm)) of
                            true ->
                                case (Nm =:= string:lowercase(Nm)) of
                                    true ->
                                        case is_number(Ntp) of
                                            true ->
                                                case (not is_float(Ntp)) of
                                                    true ->
                                                        case (Ntp >= 0) of
                                                            true ->
                                                                case al_truthy(xal_xif_proper_list_p(Tps)) of
                                                                    true ->
                                                                        case (xal_list_len(Tps) =:= Ntp) of
                                                                            true ->
                                                                                case al_truthy(xal_t21a_tparams_p(Tps)) of
                                                                                    true ->
                                                                                        case al_truthy(xal_t21a_raw_type_p(Base)) of
                                                                                            true ->
                                                                                                case al_truthy(xal_t21a_clean_p([Base], 0)) of
                                                                                                    true ->
                                                                                                        case al_truthy(xal_t15_name_p(Fld)) of
                                                                                                            true ->
                                                                                                                case (Preds =:= nil orelse Preds =:= []) of
                                                                                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                                                    _ ->
                                                                                                                        case (is_list(Preds) andalso Preds =/= []) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(xal_xif_proper_list_p(Preds)) of
                                                                                                                                    true ->
                                                                                                                                        xal_t21a_clean_p([Preds], 0);
                                                                                                                                    false -> nil
                                                                                                                                end;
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Duplicate-detection key `(cons "nt" <name>)` for a `__xa_newtype_meta` record, or nil if unparseable.
% -spec xal_t21a_dup_key(string()) -> any().
xal_t21a_dup_key(M) ->
    Nm = xal_xif_meta_name(M),
    case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> al_cons("nt", Nm)
    end.

%% Duplicate-walker step handling both newtype full-payload comparison and legacy unique-owner checks.
%% Identical `__xa_newtype_meta` payloads for one name merge across units; different payloads fail with
%% `cross-unit newtype mismatch: <n>`. Collisions between a newtype and a struct/data/type fail as duplicates.
% -spec xal_t21a_dup_step(string(), any(), integer(), xal_strlist(), #{string() => any()}) -> {any(), #{string() => any()}}.
xal_t21a_dup_step(M, Kn, Idx, Paths, Seen) ->
    Kind = al_car(Kn),
    Nm = al_cdr(Kn),
    Key = (Kind ++ ":" ++ Nm),
    Prev = maps:get(Key, Seen, nil),
    case (Kind =:= "nt") of
        true -> Tprev = maps:get(("typ:" ++ Nm), Seen, nil),
        case ((not (Tprev =:= nil orelse Tprev =:= [])) andalso (not (Tprev =:= Idx))) of
            true -> al_cons(("Link error: cross-unit newtype mismatch: " ++ Nm ++ " (conflicts with type in " ++ al_nth(Tprev, Paths) ++ " and " ++ al_nth(Idx, Paths) ++ ")"), Seen);
            false -> case (Prev =:= nil orelse Prev =:= []) of
                true -> al_cons(nil, al_put(Seen, Key, al_cons(Idx, M)));
                false -> case (al_cdr(Prev) =:= M) of
                    true -> al_cons(nil, Seen);
                    false -> al_cons(("Link error: cross-unit newtype mismatch: " ++ Nm ++ " (defined differently in " ++ al_nth(al_car(Prev), Paths) ++ " and " ++ al_nth(Idx, Paths) ++ ")"), Seen)
                end
            end
        end;
        false -> case ((Kind =:= "typ") andalso maps:is_key(("nt:" ++ Nm), Seen)) of
            true -> Nprev = maps:get(("nt:" ++ Nm), Seen, nil),
            case (not (al_car(Nprev) =:= Idx)) of
                true -> al_cons(("Link error: cross-unit newtype mismatch: " ++ Nm ++ " (conflicts with type in " ++ al_nth(al_car(Nprev), Paths) ++ " and " ++ al_nth(Idx, Paths) ++ ")"), Seen);
                false -> al_cons(nil, al_put(Seen, Key, Idx))
            end;
            false -> case ((not (Prev =:= nil orelse Prev =:= [])) andalso (not (Prev =:= Idx))) of
                true -> al_cons((xal_xif_dup_kind_msg(Kind) ++ Nm ++ " defined in both " ++ al_nth(Prev, Paths) ++ " and " ++ al_nth(Idx, Paths)), Seen);
                false -> al_cons(nil, al_put(Seen, Key, Idx))
            end
        end
    end.

%% Strips a single leading `!` or `&` sigil from a lowercased type name token.
% local
% -spec xal_t21a_strip_sigil(string()) -> string().
xal_t21a_strip_sigil(S) ->
    case ((al_len(S) > 1) andalso ((al_at(S, 0) =:= 33) orelse (al_at(S, 0) =:= 38))) of
        true -> al_sub(S, 1, al_len(S));
        false -> S
    end.

%% True for the five packed vector family base names (after sigil stripping).
% local
% -spec xal_t21a_packed_vec_p(string()) -> boolean().
xal_t21a_packed_vec_p(S) ->
    ((S =:= "i64-vec") orelse
        (S =:= "f64-vec") orelse
        (S =:= "f32-vec") orelse
        (S =:= "i32-vec") orelse
        (S =:= "u8-vec")).

%% Collects the set of all lowercase newtype names declared by `__xa_newtype_meta` across all units in `imap`.
% local
% -spec xal_t21a_collect_nt_metas(xal_strlist(), xal_strset()) -> xal_strset().
xal_t21a_collect_nt_metas(Ms, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false ->
            M = al_car(Ms),
            Nm = case (xal_t15_meta_head(M) =:= "__xa_newtype_meta") of
                true -> xal_xif_meta_name(M);
                false -> nil
            end,
            xal_t21a_collect_nt_metas(
                al_cdr(Ms),
                case al_truthy(Nm) of
                    true -> al_put(Acc, string:lowercase(Nm), true);
                    false -> Acc
                end
            )
    end.

%% Walks every unit index in `ks` to union all declared newtype names in `imap`.
% local
% -spec xal_t21a_nt_names_loop(xal_intlist(), xal_idxvecmap(), xal_strset()) -> xal_strset().
xal_t21a_nt_names_loop(Ks, Imap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Rec = maps:get(al_car(Ks), Imap, nil),
            xal_t21a_nt_names_loop(
                al_cdr(Ks),
                Imap,
                case (Rec =:= nil orelse Rec =:= []) of
                    true -> Acc;
                    false -> xal_t21a_collect_nt_metas(al_at(Rec, 1), Acc)
                end
            )
    end.

%% Set of all lowercase newtype names declared anywhere in `imap`.
% -spec xal_t21a_nt_names(xal_idxvecmap()) -> xal_strset().
xal_t21a_nt_names(Imap) ->
    xal_t21a_nt_names_loop(maps:keys(Imap), Imap, #{}).

%% Explicit-stack check whether any parsed type expression in `stk` mentions a known newtype or a compound vector length.
% local
% -spec xal_t21a_type_needs_t21_p(list(), xal_strset(), integer()) -> boolean().
xal_t21a_type_needs_t21_p(Stk, NtNames, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 100000)) of
        true -> nil;
        false -> case (is_atom(al_car(Stk)) andalso (not al_null(al_car(Stk)))) of
            true -> Low = xal_t21a_strip_sigil(string:lowercase(al_str(al_car(Stk)))),
            case maps:is_key(Low, NtNames) of
                true -> true;
                false -> xal_t21a_type_needs_t21_p(al_cdr(Stk), NtNames, al_wrap((N + 1)))
            end;
            false -> case al_pairp(al_car(Stk)) of
                true -> X = al_car(Stk),
                case (al_truthy(xal_xif_proper_list_p(X)) andalso
                    is_atom(al_car(X)) andalso
                    (not al_null(al_car(X)))) of
                    true ->
                        Hlow = xal_t21a_strip_sigil(string:lowercase(al_str(al_car(X)))),
                        Ln = xal_list_len(X),
                        case maps:is_key(Hlow, NtNames) of
                            true -> true;
                            false -> case ((Hlow =:= "vec") andalso (Ln =:= 3) andalso al_pairp(al_nth(2, X))) of
                                true -> true;
                                false -> case (al_truthy(xal_t21a_packed_vec_p(Hlow)) andalso (Ln =:= 2) andalso al_pairp(al_nth(1, X))) of
                                    true -> true;
                                    false -> xal_t21a_type_needs_t21_p(xal_xif_push_elems(al_cdr(X), al_cdr(Stk)), NtNames, al_wrap((N + 1)))
                                end
                            end
                        end;
                    false -> xal_t21a_type_needs_t21_p(xal_xif_push_elems(X, al_cdr(Stk)), NtNames, al_wrap((N + 1)))
                end;
                false -> xal_t21a_type_needs_t21_p(al_cdr(Stk), NtNames, al_wrap((N + 1)))
            end
        end
    end.

%% True when one XIF1 `M` metadata record requires the `t21` feature marker.
% -spec xal_t21a_meta_needs_t21_p(string(), xal_strset()) -> boolean().
xal_t21a_meta_needs_t21_p(M, NtNames) ->
    H = xal_t15_meta_head(M),
    case (H =:= "__xa_newtype_meta") of
        true -> true;
        false -> case ((H =:= "__xa_xif_feat") orelse
            (H =:= "__xa_mod_meta") orelse
            (H =:= "__xa_data_base") orelse
            (H =:= "__xa_tgen_retry") orelse
            (H =:= "__xa_tgen_none")) of
            true -> nil;
            false -> R = al_try_parse_lisp(M),
            case (not ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_pairp(al_car(al_at(R, 1))))) of
                true -> nil;
                false ->
                    F = al_car(al_at(R, 1)),
                    case ((H =:= "__xa_struct_meta") andalso (xal_list_len(F) >= 6)) of
                        true -> xal_t21a_type_needs_t21_p([al_nth(5, F)], NtNames, 0);
                        false -> case ((H =:= "__xa_data_meta") andalso (xal_list_len(F) >= 7)) of
                            true -> xal_t21a_type_needs_t21_p([al_nth(6, F)], NtNames, 0);
                            false -> case ((H =:= "__xa_type_meta") andalso (xal_list_len(F) >= 5)) of
                                true -> xal_t21a_type_needs_t21_p([al_nth(4, F)], NtNames, 0);
                                false -> case ((H =:= "__xa_trait_meta") orelse
                                    (H =:= "__xa_trait_meta2") orelse
                                    (H =:= "__xa_impl_meta") orelse
                                    (H =:= "__xa_impl_meta2") orelse
                                    (H =:= "__xa_tgen_meta")) of
                                    true -> xal_t21a_type_needs_t21_p([al_cdr(F)], NtNames, 0);
                                    false -> nil
                                end
                            end
                        end
                    end
            end
        end
    end.

%% True when any metadata entry of a unit requires the `t21` feature marker.
% local
% -spec xal_t21a_metas_need_t21_p(xal_strlist(), xal_strset()) -> boolean().
xal_t21a_metas_need_t21_p(Ms, NtNames) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false -> case al_truthy(xal_t21a_meta_needs_t21_p(al_car(Ms), NtNames)) of
            true -> true;
            false -> xal_t21a_metas_need_t21_p(al_cdr(Ms), NtNames)
        end
    end.

%% True when one XIF1 `S` signature stub mentions a known newtype or a compound vector length in type positions.
% -spec xal_t21a_sig_needs_t21_p(string(), xal_strset()) -> boolean().
xal_t21a_sig_needs_t21_p(Stub, NtNames) ->
    R = al_try_parse_lisp(Stub),
    case (not ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_pairp(al_car(al_at(R, 1))))) of
        true -> nil;
        false ->
            F = al_car(al_at(R, 1)),
            case (al_pairp(al_cdr(F)) andalso
                al_pairp(al_cdr(al_cdr(F))) andalso
                al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
                true ->
                    xal_t21a_type_needs_t21_p(
                        xal_xif_stub_param_types(al_nth(2, F), [al_cdr(al_cdr(al_cdr(F)))]),
                        NtNames,
                        0
                    );
                false -> nil
            end
    end.

%% True when any signature record of a unit requires the `t21` feature marker.
% local
% -spec xal_t21a_sigs_need_t21_p(xal_veclist(), xal_strset()) -> boolean().
xal_t21a_sigs_need_t21_p(Sigs, NtNames) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> nil;
        false -> case al_truthy(xal_t21a_sig_needs_t21_p(al_at(al_car(Sigs), 2), NtNames)) of
            true -> true;
            false -> xal_t21a_sigs_need_t21_p(al_cdr(Sigs), NtNames)
        end
    end.

%% Precomputes per-producer Wave-T21 status `(vec has-t21-marker needs-t21 err-or-nil)` for every unit in `imap`;
%% `needs-t21` covers Pillar A newtype records and mentions and the Pillar C compound-length and `#L:` scans.
% local
% -spec xal_t21a_build_pmap(xal_intlist(), xal_idxvecmap(), xal_strset(), xal_idxvecmap()) -> xal_idxvecmap().
xal_t21a_build_pmap(Ks, Imap, NtNames, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            U = al_car(Ks),
            Rec = maps:get(U, Imap, nil),
            Metas = case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> al_at(Rec, 1)
            end,
            Sigs = case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> al_at(Rec, 2)
            end,
            HasMk = xal_t15_member_p("(__xa_xif_feat \"t21\")", Metas),
            Needs = case xal_t21a_metas_need_t21_p(Metas, NtNames) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xal_t21a_sigs_need_t21_p(Sigs, NtNames) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xal_t21_metas_need_marker_p(Metas) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xal_t21_sigs_need_marker_p(Sigs)
                            end
                    end
            end,
            Err = case (al_truthy(Needs) andalso (not al_truthy(HasMk))) of
                true -> ("cross-unit interface of " ++ al_str(U) ++ " uses Wave-T21 records without the t21 marker");
                false -> nil
            end,
            xal_t21a_build_pmap(al_cdr(Ks), Imap, NtNames, al_put(Acc, U, al_vec([HasMk, Needs, Err])))
    end.

%% Builds cached Wave-T21 context `(vec nt-names pmap)` stored at slot 6 of `ictx`.
% -spec xal_t21a_build_info(xal_idxvecmap()) -> list().
xal_t21a_build_info(Imap) ->
    NtNames = xal_t21a_nt_names(Imap),
    al_vec([NtNames, xal_t21a_build_pmap(maps:keys(Imap), Imap, NtNames, #{})]).

%% Retrieves cached Wave-T21 info from `ictx` slot 6, building on demand for contexts without slot 6.
% -spec xal_t21a_info_of(list()) -> list().
xal_t21a_info_of(Ictx) ->
    Cached = al_vec_get_or(Ictx, 6, nil),
    case (Cached =:= nil orelse Cached =:= []) of
        true -> xal_t21a_build_info(al_at(Ictx, 0));
        false -> Cached
    end.

%% Runs an incremental build pipeline thunk under `xa-try`, turning a Wave-T21 producer-check trap into a pipeline error.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_t21a_run_pipe(fun(() -> list())) -> list().
xal_t21a_run_pipe(Thunk) ->
    R = al_try(Thunk),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> al_vec([nil, nil, 0, 0, al_str(al_at(R, 1)), nil])
    end.

%% Validates producer unit `pidx` against its own `(__xa_xif_feat "t21")` marker; traps with the exact Section 7.1
%% diagnostic if its metadata or signatures use Wave-T21 records without the marker.
% -spec xal_t21a_chk_producer(integer(), list()) -> boolean().
xal_t21a_chk_producer(Pidx, Ictx) ->
    Pmap = al_at(xal_t21a_info_of(Ictx), 1),
    Pinfo = maps:get(Pidx, Pmap, nil),
    case (al_truthy(Pinfo) andalso al_truthy(al_at(Pinfo, 2))) of
        true -> error(al_at(Pinfo, 2));
        false -> true
    end.

%% True when a producer in `pids` publishes Wave-T21 records without the `t21` marker (its producer check would trap).
% local
% -spec xal_t21a_pids_pending_p(xal_intlist(), xal_idxvecmap()) -> boolean().
xal_t21a_pids_pending_p(Pids, Pmap) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> nil;
        false ->
            Pinfo = maps:get(al_car(Pids), Pmap, nil),
            case (al_truthy(Pinfo) andalso al_truthy(al_at(Pinfo, 2))) of
                true -> true;
                false -> xal_t21a_pids_pending_p(al_cdr(Pids), Pmap)
            end
    end.

%% True when some unit's isolated interface names a sibling newtype without the `t21` marker it gains only from its
%% own phase-2 re-derivation.
% -spec xal_t21a_any_pending_p(list()) -> boolean().
xal_t21a_any_pending_p(Ictx) ->
    Pmap = al_at(xal_t21a_info_of(Ictx), 1),
    xal_t21a_pids_pending_p(maps:keys(Pmap), Pmap).

%% Marks every pending producer of `pmap` as carrying the marker (status `(vec t needs nil)`).
% local
% -spec xal_t21a_relax_pmap(xal_intlist(), xal_idxvecmap()) -> xal_idxvecmap().
xal_t21a_relax_pmap(Ks, Pmap) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Pmap;
        false ->
            Pinfo = maps:get(al_car(Ks), Pmap, nil),
            xal_t21a_relax_pmap(
                al_cdr(Ks),
                case (al_truthy(Pinfo) andalso al_truthy(al_at(Pinfo, 2))) of
                    true -> al_put(Pmap, al_car(Ks), al_vec([true, al_at(Pinfo, 1), nil]));
                    false -> Pmap
                end
            )
    end.

%% Phase-2-only interface context in which pending producers' groups count as marked: every unit of the build comes
%% from the same compiler, and the strict context is still used for the final interfaces and every object compile.
% -spec xal_t21a_relax_pending(list()) -> list().
xal_t21a_relax_pending(Ictx) ->
    Info = xal_t21a_info_of(Ictx),
    al_vec([
        al_at(Ictx, 0),
        al_at(Ictx, 1),
        al_at(Ictx, 2),
        al_at(Ictx, 3),
        al_vec_get_or(Ictx, 4, nil),
        al_vec_get_or(Ictx, 5, nil),
        al_vec([al_at(Info, 0), xal_t21a_relax_pmap(maps:keys(al_at(Info, 1)), al_at(Info, 1))])
    ]).

%% True when producer `pidx` carries `(__xa_xif_feat "t21")`.
% local
% -spec xal_t21a_prod_has_marker_p(integer(), list()) -> boolean().
xal_t21a_prod_has_marker_p(Pidx, Ictx) ->
    Pinfo = maps:get(Pidx, al_at(xal_t21a_info_of(Ictx), 1), nil),
    case (Pinfo =:= nil orelse Pinfo =:= []) of
        true -> nil;
        false -> al_at(Pinfo, 0)
    end.

%% True when any producer in `pids` has either Wave-T21 records or the `t21` feature marker.
% -spec xal_t21a_any_t21_producer_p(xal_intlist(), list()) -> boolean().
xal_t21a_any_t21_producer_p(Pids, Ictx) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> nil;
        false ->
            Pinfo = maps:get(al_car(Pids), al_at(xal_t21a_info_of(Ictx), 1), nil),
            case (al_truthy(Pinfo) andalso (al_truthy(al_at(Pinfo, 0)) orelse al_truthy(al_at(Pinfo, 1)))) of
                true -> true;
                false -> xal_t21a_any_t21_producer_p(al_cdr(Pids), Ictx)
            end
    end.

%% True when a `__xa_newtype_meta` record's base type mentions a sibling trigger outside its own type parameters.
% local
% -spec xal_t21a_nt_meta_needs_p(string(), integer(), #{string() => xal_intlist()}) -> boolean().
xal_t21a_nt_meta_needs_p(M, Self, Tmap) ->
    R = al_try_parse_lisp(M),
    case (not ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_pairp(al_car(al_at(R, 1))))) of
        true -> nil;
        false ->
            F = al_car(al_at(R, 1)),
            case (xal_list_len(F) =:= 7) of
                true -> xal_xif_syms_hit_sib(xal_xif_syms_loop([al_nth(4, F)], nil), al_nth(3, F), Self, Tmap);
                false -> nil
            end
    end.

%% Checks whether any `__xa_newtype_meta` in `metas` depends on a sibling trigger.
% local
% -spec xal_t21a_nt_metas_refine_p(xal_strlist(), integer(), #{string() => xal_intlist()}) -> boolean().
xal_t21a_nt_metas_refine_p(Metas, Self, Tmap) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> nil;
        false -> case (al_truthy(string_eq_at(al_car(Metas), 0, "(__xa_newtype_meta ")) andalso
            al_truthy(xal_t21a_nt_meta_needs_p(al_car(Metas), Self, Tmap))) of
            true -> true;
            false -> xal_t21a_nt_metas_refine_p(al_cdr(Metas), Self, Tmap)
        end
    end.

%% Checks whether any signature of unit `self` mentions a newtype declared by a sibling unit (triggering phase-2 refinement).
% local
% -spec xal_t21a_sigs_refine_p(xal_veclist(), integer(), xal_strset(), #{string() => xal_intlist()}) -> boolean().
xal_t21a_sigs_refine_p(Sigs, Self, NtNames, Tmap) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Stub = al_at(al_car(Sigs), 2),
            case al_truthy(xal_t21a_sig_needs_t21_p(Stub, NtNames)) of
                true ->
                    xal_xif_syms_hit_sib(xal_xif_meta_trig_syms(Stub), nil, Self, Tmap);
                false -> nil
            end
        end) of
            true -> true;
            false -> xal_t21a_sigs_refine_p(al_cdr(Sigs), Self, NtNames, Tmap)
        end
    end.

%% Phase-2 refinement gate for Wave-T21: re-derive unit `self` when its newtypes or signatures reference sibling newtypes.
% -spec xal_t21a_needs_refine_p(integer(), list(), list()) -> boolean().
xal_t21a_needs_refine_p(Self, Rec, Ictx) ->
    NtNames = al_at(xal_t21a_info_of(Ictx), 0),
    Tmap = al_at(Ictx, 1),
    case xal_t21a_nt_metas_refine_p(al_at(Rec, 1), Self, Tmap) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_len(NtNames) > 0) of
                true ->
                    xal_t21a_sigs_refine_p(al_at(Rec, 2), Self, NtNames, Tmap);
                false -> nil
            end
    end.

%% Adds every signature's producer index `(at (get smap nm) 0)` to producer set `acc`.
% local
% -spec xal_t21a_sig_prods(xal_strlist(), xal_vecmap(), xal_idxset()) -> xal_idxset().
xal_t21a_sig_prods(Snames, Smap, Acc) ->
    case (Snames =:= nil orelse Snames =:= []) of
        true -> Acc;
        false ->
            Rec = maps:get(al_car(Snames), Smap, nil),
            xal_t21a_sig_prods(
                al_cdr(Snames),
                Smap,
                case al_truthy(Rec) of
                    true -> al_put(Acc, al_at(Rec, 0), true);
                    false -> Acc
                end
            )
    end.

%% Filters sorted signature names `snames` to those produced by unit `pidx`, preserving sorted order.
% local
% -spec xal_t21a_sigs_for_prod(xal_strlist(), integer(), xal_vecmap(), xal_strlist()) -> xal_strlist().
xal_t21a_sigs_for_prod(Snames, Pidx, Smap, Acc) ->
    case (Snames =:= nil orelse Snames =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Rec = maps:get(al_car(Snames), Smap, nil),
            xal_t21a_sigs_for_prod(
                al_cdr(Snames),
                Pidx,
                Smap,
                case (al_truthy(Rec) andalso (al_at(Rec, 0) =:= Pidx)) of
                    true -> al_cons(al_car(Snames), Acc);
                    false -> Acc
                end
            )
    end.

%% Prepends `xs` onto `acc` in reverse order (so reversing `acc` yields `xs` in original order).
% local
% -spec xal_t21a_push_rev(xal_strlist(), xal_strlist()) -> xal_strlist().
xal_t21a_push_rev(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_t21a_push_rev(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Emits per-producer `(xif-unit <idx> <t21-p>)` boundary, that producer's metadata (if in `mods`), and its signatures
%% in sorted name order, accumulating items in reverse order into `acc`.
% local
% -spec xal_t21a_group_items_loop(xal_intlist(), xal_idxset(), xal_strlist(), list(), xal_strlist()) -> xal_strlist().
xal_t21a_group_items_loop(Pids, Mods, Snames, Ictx, Acc) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pids),
            _Chk = xal_t21a_chk_producer(P, Ictx),
            MRev = case maps:is_key(P, Mods) of
                true -> xal_xif_meta_items_one(al_at(maps:get(P, al_at(Ictx, 0), nil), 1), nil);
                false -> nil
            end,
            Psigs = xal_t21a_sigs_for_prod(Snames, P, al_at(Ictx, 2), nil),
            SRev = xal_xif_sig_items(Psigs, al_at(Ictx, 2), nil),
            case ((MRev =:= nil orelse MRev =:= []) andalso (SRev =:= nil orelse SRev =:= [])) of
                true -> xal_t21a_group_items_loop(al_cdr(Pids), Mods, Snames, Ictx, Acc);
                false ->
                    Bnd = ("(xif-unit " ++ al_str(P) ++ " " ++ case al_truthy(xal_t21a_prod_has_marker_p(P, Ictx)) of
    true -> "t";
    false -> "nil"
end ++ ")\n"),
                    _Th1 = Acc,
                    _Th2 = al_cons(Bnd, _Th1),
                    _Th3 = xal_t21a_push_rev(lists:reverse(MRev), _Th2),
                    _Th4 = xal_t21a_push_rev(lists:reverse(SRev), _Th3),
                    xal_t21a_group_items_loop(al_cdr(Pids), Mods, Snames, Ictx, _Th4)
            end
    end.

%% Formats `xal-xif-meta-text-for` output: uses `(xif-unit <idx> <t21-p>)` groups when any selected producer carries
%% Wave-T21 records or the `t21` marker, and keeps byte-identical flat output otherwise.
% -spec xal_t21a_meta_text_for(xal_idxset(), list()) -> string().
xal_t21a_meta_text_for(Mods, Ictx) ->
    Midx = xal_xif_sort_fx(maps:keys(Mods)),
    case (Midx =:= nil orelse Midx =:= []) of
        true -> "";
        false -> case al_truthy(xal_t21a_any_t21_producer_p(Midx, Ictx)) of
            true -> Items = xal_t21a_group_items_loop(Midx, Mods, nil, Ictx, nil),
            case (Items =:= nil orelse Items =:= []) of
                true -> "";
                false -> bytes_concat(al_cons("(", (lists:reverse(Items) ++ [")\n"])))
            end;
            false -> MItems = xal_xif_meta_items(Midx, Ictx, nil),
            case (MItems =:= nil orelse MItems =:= []) of
                true -> "";
                false -> bytes_concat(al_cons("(", (lists:reverse(MItems) ++ [")\n"])))
            end
        end
    end.

%% Formats `xal-xif-text-of` output: groups metadata and signatures per producer behind `(xif-unit <idx> <t21-p>)`
%% when any selected producer carries Wave-T21 records or `t21`, with `(xif-ustd ...)` outside all groups after the last.
% -spec xal_t21a_text_of(xal_idxset(), xal_strlist(), xal_strset(), list()) -> string().
xal_t21a_text_of(Mods, Snames, Ustd, Ictx) ->
    PAll = xal_t21a_sig_prods(Snames, al_at(Ictx, 2), Mods),
    Pids = xal_xif_sort_fx(maps:keys(PAll)),
    UItems = xal_xif_ustd_items(xal_sort_str_list(maps:keys(Ustd)), nil),
    case al_truthy(xal_t21a_any_t21_producer_p(Pids, Ictx)) of
        true ->
            GItems = xal_t21a_group_items_loop(Pids, Mods, Snames, Ictx, nil),
            case ((GItems =:= nil orelse GItems =:= []) andalso (UItems =:= nil orelse UItems =:= [])) of
                true -> "";
                false -> bytes_concat(al_cons("(", (lists:reverse(GItems) ++ (lists:reverse(UItems) ++ [")\n"]))))
            end;
        false ->
            Midx = xal_xif_sort_fx(maps:keys(Mods)),
            MItems = xal_xif_meta_items(Midx, Ictx, nil),
            SItems = xal_xif_sig_items(Snames, al_at(Ictx, 2), nil),
            case ((MItems =:= nil orelse MItems =:= []) andalso
                (SItems =:= nil orelse SItems =:= []) andalso
                (UItems =:= nil orelse UItems =:= [])) of
                true -> "";
                false -> bytes_concat(al_cons("(", (lists:reverse(MItems) ++ (lists:reverse(SItems) ++ (lists:reverse(UItems) ++ [")\n"])))))
            end
    end.

%% Runs a thunk under `xa-try` and verifies it traps with a message containing `needle`; returns nil on match or failure text.
% local
% !caps: !try
% -spec xal_t21a_st_expect_err(string(), string(), fun(() -> any())) -> string() | nil.
xal_t21a_st_expect_err(Label, Needle, Thunk) ->
    R = al_try(Thunk),
    case (al_at(R, 0) =:= ok) of
        true -> ("Self-test failed: t21a " ++ Label ++ ": expected error containing " ++ Needle ++ ", got ok");
        false -> case (string_find(al_str(al_at(R, 1)), Needle, 0) >= 0) of
            true -> nil;
            false -> ("Self-test failed: t21a " ++ Label ++ ": expected " ++ Needle ++ ", got " ++ al_str(al_at(R, 1)))
        end
    end.

%% Checks feature marker validation, 7-element `__xa_newtype_meta` validation, scanner version, header key, and `&` triggers.
% local
% -spec xal_t21a_st_records() -> string() | nil.
xal_t21a_st_records() ->
    Nt1 = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)",
    Nt2 = "(__xa_newtype_meta \"id\" 1 (\"a\") i64 \"val\" nil)",
    Nt3 = "(__xa_newtype_meta \"cb\" 1 (\"!e\") (fn (i64) i64 !e) \"val\" nil)",
    Nt4 = "(__xa_newtype_meta \"port\" 0 () i64 \"val\" ((and (>= p 1) (<= p 65535))))",
    Nt5 = "(__xa_newtype_meta \"acct/userid\" 0 () i64 \"val\" nil)",
    Bad = [
        "(__xa_xif_feat \"t99\")",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\")",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil extra)",
        "(__XA_NEWTYPE_META \"userid\" 0 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"UserId\" 0 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" -1 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (123) i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (\"A\") i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (a) i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () nil \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () __xa_evil \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () (vec __xa_evil) \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () i64 42 nil)",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" ((__xa_bad 1)))"
    ],
    Dh1 = al_at(xal_scan_sigs("(newtype UserId i64)\n"), 7),
    Dh2 = al_at(xal_scan_sigs("(newtype UserId f64)\n"), 7),
    Tmap = al_put(#{}, "buf", [0]),
    {values, Hk1, May1} = xal_iface_header_key("(newtype UserId i64)\n", "0123456789abcdef"),
    {values, Hk2, May2} = xal_iface_header_key("(newtype UserId f64)\n", "fedcba9876543210"),
    case (not (xal_sig_scanner_ver() =:= "xsg8-scan-v10")) of
        true -> "Self-test failed: t21a xal-sig-scanner-ver is not xsg8-scan-v10";
        false -> case (not (al_map_get_or(al_at(xal_scan_sigs("(def f-rec ((r (!record (:x i64)))) -> i64 1)"), 8), "f-rec", 0) =:= 1)) of
            true -> "Self-test failed: xal-scan-sigs missed !record uniqueness bit";
            false -> case (not (al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")")) andalso
                al_null(xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")")))) of
                true -> "Self-test failed: t21a feature marker validation or dup key";
                false -> case (not (al_truthy(xal_xif_valid_meta_p(Nt1)) andalso
                    al_truthy(xal_xif_valid_meta_p(Nt2)) andalso
                    al_truthy(xal_xif_valid_meta_p(Nt3)) andalso
                    al_truthy(xal_xif_valid_meta_p(Nt4)) andalso
                    al_truthy(xal_xif_valid_meta_p(Nt5)))) of
                    true -> "Self-test failed: t21a rejected a valid 7-element __xa_newtype_meta";
                    false -> case al_truthy(xal_st_any_valid_meta_p(Bad)) of
                        true -> "Self-test failed: t21a accepted a malformed __xa_newtype_meta or t99 marker";
                        false -> case ((not al_truthy(May1)) orelse
                            (not al_truthy(May2)) orelse
                            (al_len(Hk1) =:= 0) orelse
                            (Hk1 =:= Hk2)) of
                            true -> "Self-test failed: t21a xal-iface-header-key missed declaration-only newtype";
                            false -> case ((al_len(Dh1) =:= 0) orelse (Dh1 =:= Dh2)) of
                                true -> "Self-test failed: t21a xal-scan-sigs did not hash newtype declaration";
                                false -> case (not ((xal_xif_trig_idxs("&buf", Tmap) =:= [0]) andalso (xal_xif_trig_idxs("!buf", Tmap) =:= [0]))) of
                                    true -> "Self-test failed: t21a xal-xif-trig-idxs did not strip leading &";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Checks duplicate walker payload comparison: identical merge, conflicting payload rejection, and struct collision.
% local
% -spec xal_t21a_st_dups() -> string() | nil.
xal_t21a_st_dups() ->
    NtI = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)",
    NtF = "(__xa_newtype_meta \"userid\" 0 () f64 \"val\" nil)",
    StU = "(__xa_struct_meta \"userid\" 1 (1) 0 (i64) nil)",
    Paths = ["a.aln", "b.aln"],
    ImapSame = al_put(al_put(#{}, 0, al_vec([nil, [NtI], nil])), 1, al_vec([nil, [NtI], nil])),
    ImapDiff = al_put(al_put(#{}, 0, al_vec([nil, [NtI], nil])), 1, al_vec([nil, [NtF], nil])),
    ImapColl = al_put(al_put(#{}, 0, al_vec([nil, [StU], nil])), 1, al_vec([nil, [NtI], nil])),
    ErrSame = xal_xif_dup_check(0, 2, ImapSame, Paths, #{}),
    ErrDiff = xal_xif_dup_check(0, 2, ImapDiff, Paths, #{}),
    ErrColl = xal_xif_dup_check(0, 2, ImapColl, Paths, #{}),
    case (not (ErrSame =:= nil orelse ErrSame =:= [])) of
        true -> ("Self-test failed: t21a identical newtype metas did not merge: " ++ al_str(ErrSame));
        false -> case ((ErrDiff =:= nil orelse ErrDiff =:= []) orelse
            (string_find(ErrDiff, "cross-unit newtype mismatch: userid", 0) < 0)) of
            true -> ("Self-test failed: t21a conflicting newtype metas not rejected: " ++ al_str(ErrDiff));
            false -> case ((ErrColl =:= nil orelse ErrColl =:= []) orelse
                (string_find(ErrColl, "cross-unit newtype mismatch: userid", 0) < 0)) of
                true -> ("Self-test failed: t21a newtype/struct collision not rejected: " ++ al_str(ErrColl));
                false -> nil
            end
        end
    end.

%% Checks per-producer `t21` marker validation on metadata, signature-only producers, compound lengths, and both unit orders.
% local
% !caps: !try
% -spec xal_t21a_st_producers() -> string() | nil.
xal_t21a_st_producers() ->
    Mk = "(__xa_xif_feat \"t21\")",
    Nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)",
    SgNt = al_vec(["use-id", 1, "(def use-id ((u UserId)) -> i64 nil)"]),
    SgOk = al_vec(["plain", 1, "(def plain ((x i64)) -> i64 nil)"]),
    SgCl = al_vec(["grow", 1, "(def (grow N) ((v (vec i64 (+ N 1)))) -> i64 nil)"]),
    ImNomk = al_put(al_put(#{}, 0, al_vec([["userid"], [Nt], nil])), 1, al_vec([nil, nil, nil])),
    IcNomk = xal_xif_context(ImNomk, 2, #{}),
    ImSigOk = al_put(al_put(al_put(#{}, 0, al_vec([["userid"], [Mk, Nt], nil])), 1, al_vec([nil, [Mk], [SgNt]])), 2, al_vec([nil, nil, nil])),
    IcSigOk = xal_xif_context(ImSigOk, 3, #{}),
    ImSigBad = al_put(al_put(al_put(#{}, 0, al_vec([["userid"], [Mk, Nt], nil])), 1, al_vec([nil, nil, [SgNt]])), 2, al_vec([nil, nil, nil])),
    IcSigBad = xal_xif_context(ImSigBad, 3, #{}),
    ImRevBad = al_put(al_put(al_put(#{}, 0, al_vec([nil, nil, [SgNt]])), 1, al_vec([["userid"], [Mk, Nt], nil])), 2, al_vec([nil, nil, nil])),
    IcRevBad = xal_xif_context(ImRevBad, 3, #{}),
    ImAbOk = al_put(al_put(al_put(#{}, 0, al_vec([["userid"], [Mk, Nt], nil])), 1, al_vec([nil, nil, [SgOk]])), 2, al_vec([nil, nil, nil])),
    IcAbOk = xal_xif_context(ImAbOk, 3, #{}),
    ImBaOk = al_put(al_put(al_put(#{}, 0, al_vec([nil, nil, [SgOk]])), 1, al_vec([["userid"], [Mk, Nt], nil])), 2, al_vec([nil, nil, nil])),
    IcBaOk = xal_xif_context(ImBaOk, 3, #{}),
    ImClBad = al_put(al_put(#{}, 0, al_vec([nil, nil, [SgCl]])), 1, al_vec([nil, nil, nil])),
    IcClBad = xal_xif_context(ImClBad, 2, #{}),
    CUid = bytes_concat([bytes_u32(6), "userid"]),
    CUse = bytes_concat([bytes_u32(6), "use-id"]),
    CBoth = bytes_concat([bytes_u32(6), "userid", bytes_u32(5), "plain"]),
    CGrow = bytes_concat([bytes_u32(4), "grow"]),
    case xal_t21a_st_expect_err(
        "meta-without-marker",
        "cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
        fun() -> xal_xif_meta_text_for(1, CUid, "", "", IcNomk) end
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xal_t21a_st_expect_err(
                "sig-only-without-marker",
                "cross-unit interface of 1 uses Wave-T21 records without the t21 marker",
                fun() -> xal_xif_text_for(2, CUse, "", "", IcSigBad) end
            ) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xal_t21a_st_expect_err(
                        "two-prods-ba-rej",
                        "cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
                        fun() -> xal_xif_text_for(2, CUse, "", "", IcRevBad) end
                    ) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xal_t21a_st_expect_err(
                                "compound-len-without-marker",
                                "cross-unit interface of 0 uses Wave-T21 records without the t21 marker",
                                fun() -> xal_xif_text_for(1, CGrow, "", "", IcClBad) end
                            ) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    begin
                                        Ok1 = xal_xif_text_for(2, CUse, "", "", IcSigOk),
                                        Ok2 = xal_xif_text_for(2, CBoth, "", "", IcAbOk),
                                        Ok3 = xal_xif_text_for(2, CBoth, "", "", IcBaOk),
                                        case ((string_find(Ok1, "(xif-unit 0 t)\n", 0) < 0) orelse
                                            (string_find(Ok1, "(xif-unit 1 t)\n", 0) < 0) orelse
                                            (string_find(Ok1, "(xif-sig \"use-id\"", 0) < 0)) of
                                            true -> ("Self-test failed: t21a sig-only producer grouping: " ++ Ok1);
                                            false -> case ((string_find(Ok2, "(xif-unit 0 t)\n", 0) < 0) orelse
                                                (string_find(Ok2, "(xif-unit 1 nil)\n", 0) < 0)) of
                                                true -> ("Self-test failed: t21a two-producers AB grouping: " ++ Ok2);
                                                false -> case ((string_find(Ok3, "(xif-unit 0 nil)\n", 0) < 0) orelse
                                                    (string_find(Ok3, "(xif-unit 1 t)\n", 0) < 0)) of
                                                    true -> ("Self-test failed: t21a two-producers BA grouping: " ++ Ok3);
                                                    false -> nil
                                                end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Checks grouping layout: legacy units keep zero boundaries, T21 units emit per-producer groups, `xif-ustd` and pins
%% stay outside after the last group, and `xal-xif-meta-text-for` uses the same grouped format.
% local
% -spec xal_t21a_st_grouping() -> string() | nil.
xal_t21a_st_grouping() ->
    Mk = "(__xa_xif_feat \"t21\")",
    Nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)",
    St = "(__xa_struct_meta \"pt\" 1 (1) 0 (i64) nil)",
    SgA = al_vec(["alpha", 1, "(def alpha ((u UserId)) -> i64 nil)"]),
    SgB = al_vec(["beta", 1, "(def beta ((x i64)) -> i64 nil)"]),
    ImLeg = al_put(al_put(#{}, 0, al_vec([["pt"], [St], [SgB]])), 1, al_vec([nil, nil, nil])),
    IcLeg = xal_xif_context(ImLeg, 2, #{}),
    CLeg = bytes_concat([bytes_u32(2), "pt", bytes_u32(4), "beta"]),
    TLeg = xal_xif_text_for(1, CLeg, "", "", IcLeg),
    MLeg = xal_xif_meta_text_for(1, CLeg, "", "", IcLeg),
    ImT21 = al_put(al_put(al_put(#{}, 0, al_vec([["userid"], [Mk, Nt], [SgA]])), 1, al_vec([nil, nil, [SgB]])), 2, al_vec([nil, nil, nil])),
    IcT21 = xal_xif_context(ImT21, 3, al_put(#{}, "my-std", true)),
    CT21 = bytes_concat([bytes_u32(6), "userid", bytes_u32(5), "alpha", bytes_u32(4), "beta", bytes_u32(6), "my-std"]),
    TT21 = xal_xif_text_for(2, CT21, "", "", IcT21),
    TPin = xal_xif_items_with_pins(TT21, "(xif-meta (__xa_data_base \"d\" 1000))"),
    MT21 = xal_xif_meta_text_for(2, CT21, "", "", IcT21),
    PU0 = string_find(TPin, "(xif-unit 0 t)\n", 0),
    PNt = string_find(TPin, "(xif-meta (__xa_newtype_meta", 0),
    PAl = string_find(TPin, "(xif-sig \"alpha\"", 0),
    PU1 = string_find(TPin, "(xif-unit 1 nil)\n", 0),
    PBe = string_find(TPin, "(xif-sig \"beta\"", 0),
    PUs = string_find(TPin, "(xif-ustd \"my-std\")", 0),
    PDb = string_find(TPin, "(xif-meta (__xa_data_base", 0),
    case ((string_find(TLeg, "xif-unit", 0) >= 0) orelse (string_find(MLeg, "xif-unit", 0) >= 0)) of
        true -> "Self-test failed: t21a legacy non-T21 output emitted xif-unit boundary";
        false -> case (not ((PU0 >= 0) andalso
            (PNt > PU0) andalso
            (PAl > PNt) andalso
            (PU1 > PAl) andalso
            (PBe > PU1) andalso
            (PUs > PBe) andalso
            (PDb > PUs))) of
            true -> ("Self-test failed: t21a grouped output order wrong: " ++ TPin);
            false -> case ((string_find(MT21, "(xif-unit 0 t)\n", 0) < 0) orelse
                (string_find(MT21, "(xif-meta (__xa_newtype_meta", 0) < 0) orelse
                (string_find(MT21, "xif-sig", 0) >= 0)) of
                true -> ("Self-test failed: t21a meta-text-for grouping wrong: " ++ MT21);
                false -> case (not al_truthy(xal_t21a_needs_refine_p(1, al_vec([nil, nil, [SgA]]), IcT21))) of
                    true -> "Self-test failed: t21a phase-2 refine gate missed signature mentioning sibling newtype";
                    false -> nil
                end
            end
        end
    end.

%% Runs all Wave-T21 Pillar A linker self-tests, returning the first failure message or nil.
% !caps: !try
% -spec xal_run_self_test_t21a() -> string() | nil.
xal_run_self_test_t21a() ->
    case xal_t21a_st_records() of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xal_t21a_st_dups() of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xal_t21a_st_producers() of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xal_t21a_st_grouping()
                    end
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

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

