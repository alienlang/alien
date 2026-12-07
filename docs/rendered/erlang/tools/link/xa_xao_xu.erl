% [Alien pure view (erlang) | 52 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_xu_head_p/1, xal_xu_zenc/1, xal_xu_zenc_loop/4, xal_xu_hex/1, xal_xu_base/1, xal_xu_bimpl_pfx/2, xal_xu_tdef_name/2, xal_xu_tname_p/1, xal_xu_modname_p/1, xal_xu_count_byte/4, xal_xu_modname_loop/4, xal_xu_tnames_p/1, xal_xu_targets_comp/3, xal_xu_comp_p/1, xal_xu_comp_loop/3, xal_xu_meth_p/1, xal_xu_owner_p/1, xal_xu_ivars_p/2, xal_xu_lstrs_p/1, xal_xu_bdef_p/2, xal_xu_tps_p/1, xal_xu_bdefs_p/3, xal_xu_links_p/2, xal_xu_targets_p/1, xal_xu_valid_p/3, xal_xu_parse/1, xal_xu_tgen_forms/2, xal_xu_dup_key/1, xal_xu_impl_names/3, xal_xu_mangled/2, xal_xu_some_named_p/2, xal_xu_target/2, xal_xu_pats/3, xal_xu_unit/8, xal_xu_links_err/4, xal_xu_tgen_err/3, xal_xu_sig_names/2, xal_xu_own_err/7, xal_xu_tmpl_names_ok_p/3, xal_xu_zenc_member_p/2, xal_xu_pfx_named_p/2, xal_xu_trait_map/4, xal_xu_unit_traits/3, xal_xu_meth_bases/2, xal_xu_str_bases/2, xal_xu_unit_mods/2, xal_xu_all_targets/4, xal_xu_unit_targets/3, xal_xu_check/6, xal_xu_coherence/3, xal_run_self_test_xu/0, xal_xu_first_valid/1]).

%% Tests whether a lowercase head names a Wave-T18E record.
% -spec xal_xu_head_p(string()) -> boolean().
xal_xu_head_p(H) ->
    xal_t15_member_p(H, ["__xa_pimpl_meta", "__xa_pimpl_none", "__xa_tdef_meta", "__xa_tdef_none"]).

%% The z-encoding of the shared naming contract (`xa-tr-zenc`): `z` doubles to `zz`, other lowercase letters and
%% digits stay and every other byte becomes `z<hh>`.
% -spec xal_xu_zenc(string()) -> string().
xal_xu_zenc(S) ->
    Low = string:lowercase(S),
    xal_xu_zenc_loop(Low, 0, al_len(Low), nil).

%% Byte loop of `xal-xu-zenc`.
% -spec xal_xu_zenc_loop(string(), integer(), integer(), xal_strlist()) -> string().
xal_xu_zenc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            xal_xu_zenc_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_cons(case (C =:= 122) of
                    true -> "zz";
                    false -> case (((C >= 97) andalso (C =< 122)) orelse ((C >= 48) andalso (C =< 57))) of
                        true -> al_sub(S, I, al_wrap((I + 1)));
                        false -> ("z" ++ (xal_xu_hex((C bsr 4)) ++ xal_xu_hex((C band 15))))
                    end
                end, Acc)
            )
    end.

%% Lowercase hex digit of a nibble.
% -spec xal_xu_hex(integer()) -> string().
xal_xu_hex(V) ->
    al_sub("0123456789abcdef", V, al_wrap((V + 1))).

%% Base name of a possibly module-qualified name.
% -spec xal_xu_base(string()) -> string().
xal_xu_base(Nm) ->
    Sl = xal_xif_last_slash(Nm, 0, al_len(Nm), -1),
    case (Sl < 0) of
        true -> Nm;
        false -> al_sub(Nm, al_wrap((Sl + 1)), al_len(Nm))
    end.

%% Name prefix of the method templates of one parameterized impl, `__xat_bimpl_<trait>_<comp>_`.
% -spec xal_xu_bimpl_pfx(string(), string()) -> string().
xal_xu_bimpl_pfx(Tlow, Comp) ->
    ("__xat_bimpl_" ++ (xal_xu_zenc(Tlow) ++ ("_" ++ (Comp ++ "_")))).

%% Name of the default-method template of one trait method, `__xat_tdef_<trait>_<method>`.
% -spec xal_xu_tdef_name(string(), string()) -> string().
xal_xu_tdef_name(Tlow, M) ->
    ("__xat_tdef_" ++ (xal_xu_zenc(Tlow) ++ ("_" ++ xal_xu_zenc(xal_xu_base(M))))).

%% A published trait name: non-empty, lowercase, outside `__xat_`, without spaces, and a plain name or one
%% `mod/name` qualifier whose module part is a valid module name (the compiler's `xa-trxu-tname-p`).
% -spec xal_xu_tname_p(any()) -> boolean().
xal_xu_tname_p(S) ->
    case is_list(S) of
        true ->
            case (al_len(S) > 0) of
                true ->
                    case (S =:= string:lowercase(S)) of
                        true ->
                            case (string_find(S, "__xat_", 0) < 0) of
                                true ->
                                    case (string_find(S, " ", 0) < 0) of
                                        true ->
                                            begin
                                                Sl = string_find(S, "/", 0),
                                                case (Sl < 0) of
                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                    _ ->
                                                        case (Sl > 0) of
                                                            true ->
                                                                case (Sl < al_wrap((al_len(S) - 1))) of
                                                                    true ->
                                                                        case (string_find(S, "/", al_wrap((Sl + 1))) < 0) of
                                                                            true ->
                                                                                xal_xu_modname_p(al_sub(S, 0, Sl));
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end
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
    end.

%% A module name: 1..64 bytes of dot-separated segments, each a letter or `_` followed by letters, digits, `_` or
%% `-` (the compiler's `xa-mod-valid-name-p`).
% -spec xal_xu_modname_p(string()) -> boolean().
xal_xu_modname_p(S) ->
    case (al_len(S) >= 1) of
        true ->
            case (al_len(S) =< 64) of
                true ->
                    case (xal_xu_count_byte(S, 46, 0, 0) =< 7) of
                        true ->
                            xal_xu_modname_loop(S, 0, al_len(S), true);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Number of bytes `b` in `s` from `i`.
% -spec xal_xu_count_byte(string(), integer(), integer(), integer()) -> integer().
xal_xu_count_byte(S, B, I, Acc) ->
    case (I >= al_len(S)) of
        true -> Acc;
        false ->
            xal_xu_count_byte(
                S,
                B,
                al_wrap((I + 1)),
                case (al_at(S, I) =:= B) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Byte loop of `xal-xu-modname-p`; `start` is true at the first byte of a segment.
% -spec xal_xu_modname_loop(string(), integer(), integer(), boolean()) -> boolean().
xal_xu_modname_loop(S, I, N, Start) ->
    case (I >= N) of
        true -> (not al_truthy(Start));
        false ->
            C = al_at(S, I),
            case (C =:= 46) of
                true -> case al_truthy(Start) of
                    true -> nil;
                    false -> xal_xu_modname_loop(S, al_wrap((I + 1)), N, true)
                end;
                false -> case (((C >= 97) andalso (C =< 122)) orelse (C =:= 95)) of
                    true -> xal_xu_modname_loop(S, al_wrap((I + 1)), N, nil);
                    false -> case ((not al_truthy(Start)) andalso (((C >= 48) andalso (C =< 57)) orelse (C =:= 45))) of
                        true -> xal_xu_modname_loop(S, al_wrap((I + 1)), N, nil);
                        false -> nil
                    end
                end
            end
    end.

%% Every string of a list is a valid published trait name.
% -spec xal_xu_tnames_p(any()) -> boolean().
xal_xu_tnames_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xal_xu_tname_p(al_car(Xs)))) of
            true -> xal_xu_tnames_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% The mangled component of a target list (the compiler's `xa-trxu-targets-comp`): per position `zv` for an impl
%% variable, the z-encoded name of a named type, the z-encoded head of a constructor pattern, joined by `__`; nil
%% for any other shape.
% -spec xal_xu_targets_comp(any(), xal_strlist(), any()) -> any().
xal_xu_targets_comp(Ts, Ivs, Acc) ->
    case (not (is_list(Ts) andalso Ts =/= [])) of
        true -> Acc;
        false ->
            T0 = al_car(Ts),
            C = case (is_atom(T0) andalso
                (not (T0 =:= nil orelse T0 =:= [])) andalso
                al_truthy(xal_t15_member_p(string:lowercase(al_str(T0)), Ivs))) of
                true -> "zv";
                false -> case (is_atom(T0) andalso (not (T0 =:= nil orelse T0 =:= []))) of
                    true -> xal_xu_zenc(al_str(T0));
                    false -> case ((is_list(T0) andalso T0 =/= []) andalso is_atom(al_car(T0)) andalso (not al_null(al_car(T0)))) of
                        true -> xal_xu_zenc(al_str(al_car(T0)));
                        false -> nil
                    end
                end
            end,
            case (C =:= nil orelse C =:= []) of
                true -> nil;
                false ->
                    xal_xu_targets_comp(
                        al_cdr(Ts),
                        Ivs,
                        case (Acc =:= nil orelse Acc =:= []) of
                            true -> C;
                            false -> (Acc ++ ("__" ++ C))
                        end
                    )
            end
    end.

%% A mangled component: non-empty lowercase letters, digits and `_`.
% -spec xal_xu_comp_p(any()) -> boolean().
xal_xu_comp_p(S) ->
    case is_list(S) of
        true ->
            case (al_len(S) > 0) of true -> xal_xu_comp_loop(S, 0, al_len(S)); false -> nil end;
        false -> nil
    end.

%% Byte loop of `xal-xu-comp-p`.
% -spec xal_xu_comp_loop(string(), integer(), integer()) -> boolean().
xal_xu_comp_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            C = al_at(S, I),
            (((C >= 97) andalso (C =< 122)) orelse ((C >= 48) andalso (C =< 57)) orelse (C =:= 95))
        end) of
            true -> xal_xu_comp_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% A default-method name: a non-empty lowercase base name outside `__xat_`.
% -spec xal_xu_meth_p(any()) -> boolean().
xal_xu_meth_p(S) ->
    (is_list(S) andalso
        (al_len(S) > 0) andalso
        (S =:= string:lowercase(S)) andalso
        (string_find(S, "/", 0) < 0) andalso
        (string_find(S, "__xat_", 0) < 0)).

%% An owner slot: "" (a top-level impl) or a lowercase module name.
% -spec xal_xu_owner_p(any()) -> boolean().
xal_xu_owner_p(S) ->
    case is_list(S) of
        true ->
            case (S =:= "") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (S =:= string:lowercase(S)) of true -> xal_xu_modname_p(S); false -> nil end
            end;
        false -> nil
    end.

%% Impl variable slot: proper lists of non-empty lowercase strings with distinct unqualified variable names, each
%% constraint a valid trait name.
% -spec xal_xu_ivars_p(any(), xal_strset()) -> boolean().
xal_xu_ivars_p(Es, Seen) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case (not (is_list(Es) andalso Es =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Es)) andalso
                al_truthy(xal_xif_proper_list_p(al_car(Es))) andalso
                al_truthy(xal_xu_lstrs_p(al_car(Es))) andalso
                (not maps:is_key(al_car(al_car(Es)), Seen)) andalso
                al_truthy(xal_xu_meth_p(al_car(al_car(Es)))) andalso
                al_truthy(xal_xu_tnames_p(al_cdr(al_car(Es))))) of
                true -> xal_xu_ivars_p(al_cdr(Es), al_put(Seen, al_car(al_car(Es)), true));
                false -> nil
            end
        end
    end.

%% A proper list of non-empty lowercase strings.
% -spec xal_xu_lstrs_p(any()) -> boolean().
xal_xu_lstrs_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            is_list(al_car(Xs)) andalso
            (al_len(al_car(Xs)) > 0) andalso
            (al_car(Xs) =:= string:lowercase(al_car(Xs)))) of
            true -> xal_xu_lstrs_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% One parameterized-impl method template: a proper definition whose header names a template of this impl over
%% valid generic parameters (constrained or not), with proper parameters and a body.
% -spec xal_xu_bdef_p(any(), string()) -> boolean().
xal_xu_bdef_p(F, Pfx) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(F)) of
                true ->
                    case (xal_list_len(F) >= 4) of
                        true ->
                            case is_atom(al_car(F)) of
                                true ->
                                    case (not al_null(al_car(F))) of
                                        true ->
                                            case al_truthy(xal_t15_member_p(string:lowercase(al_str(al_car(F))), ["def", "def-", "defun", "defun-local"])) of
                                                true ->
                                                    case al_truthy(begin
                                                        Hdr = al_nth(1, F),
                                                        case (is_list(Hdr) andalso Hdr =/= []) of
                                                            true ->
                                                                case al_truthy(xal_xif_proper_list_p(Hdr)) of
                                                                    true ->
                                                                        case is_atom(al_car(Hdr)) of
                                                                            true ->
                                                                                case (not al_null(al_car(Hdr))) of
                                                                                    true ->
                                                                                        case al_pairp(al_cdr(Hdr)) of
                                                                                            true ->
                                                                                                case al_truthy(begin
                                                                                                    Nm = string:lowercase(al_str(al_car(Hdr))),
                                                                                                    case (al_len(Nm) > al_len(Pfx)) of
                                                                                                        true ->
                                                                                                            case al_truthy(string_eq_at(Nm, 0, Pfx)) of
                                                                                                                true ->
                                                                                                                    xal_xu_comp_p(al_sub(Nm, al_len(Pfx), al_len(Nm)));
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end
                                                                                                end) of
                                                                                                    true ->
                                                                                                        xal_xu_tps_p(al_cdr(Hdr));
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
                                                    end) of
                                                        true ->
                                                            case al_truthy(xal_xif_proper_list_p(al_nth(2, F))) of
                                                                true ->
                                                                    xal_tgen_has_body_p(al_cdr(al_cdr(al_cdr(F))));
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
    end.

%% Generic parameters of a method template header: bare or constrained entries, or a `:where` tail.
% -spec xal_xu_tps_p(any()) -> boolean().
xal_xu_tps_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            is_atom(al_car(Xs)) andalso
            (string:lowercase(al_str(al_car(Xs))) =:= ":where")) of
            true -> xal_t15_where_p(al_cdr(Xs));
            false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xal_tgen_tp_p(al_car(Xs)))) of
                true -> xal_xu_tps_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Every template of a group, with distinct names.
% -spec xal_xu_bdefs_p(any(), string(), xal_strset()) -> boolean().
xal_xu_bdefs_p(Ds, Pfx, Seen) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case (not (is_list(Ds) andalso Ds =/= [])) of
            true -> nil;
            false -> case (al_truthy(xal_xu_bdef_p(al_car(Ds), Pfx)) andalso
                (not maps:is_key(string:lowercase(al_str(al_car(al_nth(1, al_car(Ds))))), Seen))) of
                true -> xal_xu_bdefs_p(
                    al_cdr(Ds),
                    Pfx,
                    al_put(Seen, string:lowercase(al_str(al_car(al_nth(1, al_car(Ds))))), true)
                );
                false -> nil
            end
        end
    end.

%% A transported group's link list: Wave-T14 entries (`xal-tgen-links-p` per entry, against its own module), and a
%% private entry only for a module-qualified function of the owning module.
% -spec xal_xu_links_p(any(), string()) -> boolean().
xal_xu_links_p(Ls, Own) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> true;
        false -> case (not (is_list(Ls) andalso Ls =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Ls)) andalso
                al_truthy(xal_xif_proper_list_p(al_car(Ls))) andalso
                (xal_list_len(al_car(Ls)) =:= 6) andalso
                al_truthy(xal_tgen_name_p(al_nth(0, al_car(Ls)))) andalso
                al_truthy(xal_tgen_links_p([al_car(Ls)], xal_tgen_mod_of(al_nth(0, al_car(Ls))))) andalso
                ((al_nth(4, al_car(Ls)) =:= true) orelse
                    ((al_len(Own) > 0) andalso (xal_tgen_mod_of(al_nth(0, al_car(Ls))) =:= Own)))) of
                true -> xal_xu_links_p(al_cdr(Ls), Own);
                false -> nil
            end
        end
    end.

%% A non-empty proper list of type expressions.
% -spec xal_xu_targets_p(any()) -> boolean().
xal_xu_targets_p(Ts) ->
    case (is_list(Ts) andalso Ts =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(Ts)) of true -> xal_t15_tyx_p([Ts]); false -> nil end;
        false -> nil
    end.

%% `xal-xif-valid-meta-p` arm for the Wave-T18E heads (mirrors `xa-trxu-valid-meta-p` in the compiler); every
%% record must be spelled in the compiler's lowercase.
% -spec xal_xu_valid_p(string(), string(), any()) -> boolean().
xal_xu_valid_p(H, M, F) ->
    case al_truthy(string_eq_at(M, 0, ("(" ++ (H ++ " ")))) of
        true ->
            case al_truthy(xal_xu_tname_p(al_nth(1, F))) of
                true ->
                    case (H =:= "__xa_pimpl_meta") of
                        true -> case (xal_list_len(F) =:= 9) of
                            true ->
                                case al_truthy(xal_xu_comp_p(al_nth(2, F))) of
                                    true ->
                                        case al_truthy(xal_xu_targets_p(al_nth(3, F))) of
                                            true ->
                                                case al_truthy(xal_xif_proper_list_p(al_nth(4, F))) of
                                                    true ->
                                                        case al_truthy(xal_xu_ivars_p(al_nth(4, F), #{})) of
                                                            true ->
                                                                case al_truthy(xal_xu_owner_p(al_nth(5, F))) of
                                                                    true ->
                                                                        case al_truthy(xal_t15_ivars_used_p(xal_t15_ivar_names(al_nth(4, F), nil), al_nth(3, F))) of
                                                                            true ->
                                                                                case (xal_xu_targets_comp(al_nth(3, F), xal_t15_ivar_names(al_nth(4, F), nil), nil) =:= al_nth(2, F)) of
                                                                                    true ->
                                                                                        case al_pairp(al_nth(6, F)) of
                                                                                            true ->
                                                                                                case al_truthy(xal_xu_bdefs_p(al_nth(6, F), xal_xu_bimpl_pfx(al_nth(1, F), al_nth(2, F)), #{})) of
                                                                                                    true ->
                                                                                                        case al_truthy(xal_xu_links_p(al_nth(7, F), al_nth(5, F))) of
                                                                                                            true ->
                                                                                                                xal_tgen_frees_p(al_nth(8, F));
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
                        end;
                        false -> case (H =:= "__xa_tdef_meta") of
                            true -> case (xal_list_len(F) =:= 7) of
                                true ->
                                    case al_truthy(xal_xu_meth_p(al_nth(2, F))) of
                                        true ->
                                            case al_truthy(xal_xu_owner_p(al_nth(3, F))) of
                                                true ->
                                                    case (al_nth(3, F) =:= xal_tgen_mod_of(al_nth(1, F))) of
                                                        true ->
                                                            case al_truthy(xal_tgen_def_p(al_nth(4, F), xal_xu_tdef_name(al_nth(1, F), al_nth(2, F)))) of
                                                                true ->
                                                                    case al_truthy(xal_xu_links_p(al_nth(5, F), al_nth(3, F))) of
                                                                        true ->
                                                                            xal_tgen_frees_p(al_nth(6, F));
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
                            false -> case (H =:= "__xa_pimpl_none") of
                                true -> case (xal_list_len(F) =:= 4) of
                                    true ->
                                        case al_truthy(xal_xu_comp_p(al_nth(2, F))) of
                                            true ->
                                                (is_list(al_nth(3, F)) andalso (al_len(al_nth(3, F)) > 0));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                                false -> case (H =:= "__xa_tdef_none") of
                                    true -> case (xal_list_len(F) =:= 4) of
                                        true ->
                                            case al_truthy(xal_xu_meth_p(al_nth(2, F))) of
                                                true ->
                                                    (is_list(al_nth(3, F)) andalso (al_len(al_nth(3, F)) > 0));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Parses one metadata text into its form, or nil.
% -spec xal_xu_parse(string()) -> any().
xal_xu_parse(M) ->
    R = al_try_parse_lisp(M),
    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
        true -> al_car(al_at(R, 1));
        false -> nil
    end.

%% The Wave-T14 import shape `(__xa_tgen_meta <name> t <def> <links> <frees>)` of the templates of one Wave-T18E
%% record text, prepended to `acc` (refusals carry none), so `xal-tgen-tokens` and `xal-tgen-link-map` see them.
% -spec xal_xu_tgen_forms(string(), list(any())) -> list(any()).
xal_xu_tgen_forms(M, Acc) ->
    H = xal_t15_meta_head(M),
    F = case ((H =:= "__xa_pimpl_meta") orelse (H =:= "__xa_tdef_meta")) of
        true -> xal_xu_parse(M);
        false -> nil
    end,
    case (not (is_list(F) andalso F =/= [])) of
        true -> Acc;
        false -> case (H =:= "__xa_tdef_meta") of
            true -> al_cons(['__xa_tgen_meta', "", true, al_nth(4, F), al_nth(5, F), al_nth(6, F)], Acc);
            false -> al_cons(['__xa_tgen_meta', "", true, nil, al_nth(7, F), al_nth(8, F)], Acc)
        end
    end.

%% Duplicate key of a Wave-T18E record: one transport (or refusal) per parameterized impl component and per trait
%% default method in the manifest.
% -spec xal_xu_dup_key(string()) -> any().
xal_xu_dup_key(M) ->
    H = xal_t15_meta_head(M),
    F = xal_xu_parse(M),
    case (not ((is_list(F) andalso F =/= []) andalso
        (xal_list_len(F) >= 3) andalso
        is_list(al_nth(1, F)) andalso
        is_list(al_nth(2, F)))) of
        true -> nil;
        false -> case ((H =:= "__xa_pimpl_meta") orelse (H =:= "__xa_pimpl_none")) of
            true -> al_cons("pimpl", (al_nth(1, F) ++ (" at " ++ al_nth(2, F))));
            false -> al_cons("tdef", (al_nth(1, F) ++ (" method " ++ al_nth(2, F))))
        end
    end.

%% Mangled method names of the impl records of one trait in one unit's metadata texts.
% -spec xal_xu_impl_names(xal_strlist(), string(), xal_strset()) -> xal_strset().
xal_xu_impl_names(Ms, Tlow, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false ->
            H = xal_t15_meta_head(al_car(Ms)),
            F = case ((H =:= "__xa_impl_meta") orelse (H =:= "__xa_impl_meta2")) of
                true -> xal_xu_parse(al_car(Ms));
                false -> nil
            end,
            xal_xu_impl_names(
                al_cdr(Ms),
                Tlow,
                case ((is_list(F) andalso F =/= []) andalso (xal_list_len(F) >= 4) andalso (al_nth(1, F) =:= Tlow)) of
                    true -> xal_xu_mangled(al_nth(3, F), Acc);
                    false -> Acc
                end
            )
    end.

%% Adds the mangled names of a `(("<m>" "<mangled>") ...)` list.
% -spec xal_xu_mangled(any(), xal_strset()) -> xal_strset().
xal_xu_mangled(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_pairp(al_cdr(al_car(Ps))) andalso
            is_list(al_nth(1, al_car(Ps)))) of
            true -> xal_xu_mangled(al_cdr(Ps), al_put(Acc, al_nth(1, al_car(Ps)), true));
            false -> xal_xu_mangled(al_cdr(Ps), Acc)
        end
    end.

%% Tests whether some template of a group is named by an impl record of the same unit.
% -spec xal_xu_some_named_p(any(), xal_strset()) -> boolean().
xal_xu_some_named_p(Ds, Names) ->
    case (not (is_list(Ds) andalso Ds =/= [])) of
        true -> nil;
        false -> case maps:is_key(string:lowercase(al_str(al_car(al_nth(1, al_car(Ds))))), Names) of
            true -> true;
            false -> xal_xu_some_named_p(al_cdr(Ds), Names)
        end
    end.

%% One overlap target `(vec trait patterns display unit-index)` of a parameterized-impl transport record: its
%% targets with every declared variable as a pattern variable and every other position a constructor pattern or
%% a concrete key, the shape `xal-t15-overlap-p` compares.
% -spec xal_xu_target(any(), integer()) -> any().
xal_xu_target(F, Idx) ->
    al_vec([
        al_nth(1, F),
        xal_xu_pats(al_nth(3, F), xal_t15_ivar_names(al_nth(4, F), nil), nil),
        xal_t15_pats_show(al_nth(3, F), nil),
        Idx
    ]).

%% Pattern form of a target list.
% -spec xal_xu_pats(any(), xal_strlist(), list(any())) -> list(any()).
xal_xu_pats(Ts, Ivs, Acc) ->
    case (not (is_list(Ts) andalso Ts =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            T0 = al_car(Ts),
            xal_xu_pats(
                al_cdr(Ts),
                Ivs,
                al_cons(case (is_atom(T0) andalso
                    (not (T0 =:= nil orelse T0 =:= [])) andalso
                    al_truthy(xal_t15_member_p(string:lowercase(al_str(T0)), Ivs))) of
                    true -> T0;
                    false -> case ((is_list(T0) andalso T0 =/= []) andalso is_atom(al_car(T0))) of
                        true -> T0;
                        false -> case is_atom(T0) of
                            true -> string:lowercase(al_str(T0));
                            false -> format_sexp(T0)
                        end
                    end
                end, Acc)
            )
    end.

%% Checks every Wave-T18E record of one unit against what that unit itself publishes, so no unit can speak for
%% another unit's trait, impl or module. A parameterized-impl transport must name only method templates of its
%% trait (`xal-xu-tmpl-names-ok-p`), at least one of them listed by an impl record of the same unit, with an owner
%% module the unit defines; a parameterized-impl refusal must match an impl record of the unit; a default-method
%% record or refusal must come from the unit that publishes the trait, for a method the trait declares (and, for a
%% `meta2` trait, lists as defaulted). Returns `(error . targets)` with the transport targets added.
% -spec xal_xu_unit(xal_strlist(), xal_strlist(), integer(), list(any()), xal_strlist(), #{string() => any()}, xal_strset(), xal_strset()) -> any().
xal_xu_unit(Ms, All, Idx, Prev, Paths, Tm, Mods, Sn) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> al_cons(nil, Prev);
        false ->
            H = xal_t15_meta_head(al_car(Ms)),
            F = case (al_truthy(xal_xu_head_p(H)) orelse (H =:= "__xa_tgen_meta")) of
                true -> xal_xu_parse(al_car(Ms));
                false -> nil
            end,
            E = case (not (is_list(F) andalso F =/= [])) of
                true -> nil;
                false -> case (H =:= "__xa_tgen_meta") of
                    true -> xal_xu_tgen_err(F, Mods, Sn);
                    false -> xal_xu_own_err(H, F, All, Idx, Tm, Mods, Sn)
                end
            end,
            case (not (is_list(F) andalso F =/= [])) of
                true -> xal_xu_unit(al_cdr(Ms), All, Idx, Prev, Paths, Tm, Mods, Sn);
                false -> case al_truthy(E) of
                    true -> al_cons(("Link error: " ++ (H ++ (" record of " ++ (al_nth(1, F) ++ (" in " ++ (al_nth(Idx, Paths) ++ (": " ++ E))))))), Prev);
                    false -> case (not (H =:= "__xa_pimpl_meta")) of
                        true -> xal_xu_unit(al_cdr(Ms), All, Idx, Prev, Paths, Tm, Mods, Sn);
                        false -> Tg = xal_xu_target(F, Idx),
                        Oe = xal_t15_overlap_one(Tg, Prev, Paths),
                        case al_truthy(Oe) of
                            true -> al_cons(Oe, Prev);
                            false -> xal_xu_unit(al_cdr(Ms), All, Idx, al_cons(Tg, Prev), Paths, Tm, Mods, Sn)
                        end
                    end
                end
            end
    end.

%% Ownership error of the link list of a template record published by one unit, or nil. Every function a template
%% of a unit calls is a function of that unit, so an entry claiming a public function must name one of the unit's
%% `S` signatures, and a private entry must name a function of the record's home module `home`, which the unit
%% must define: a forged entry can name no other unit's function, public flag or not.
% -spec xal_xu_links_err(any(), string(), xal_strset(), xal_strset()) -> any().
xal_xu_links_err(Ls, Home, Mods, Sn) ->
    case (not (is_list(Ls) andalso Ls =/= [])) of
        true -> nil;
        false -> case (al_nth(4, al_car(Ls)) =:= true) of
            true -> case maps:is_key(al_nth(0, al_car(Ls)), Sn) of
                true -> xal_xu_links_err(al_cdr(Ls), Home, Mods, Sn);
                false -> ("link entry " ++ (al_nth(0, al_car(Ls)) ++ " is not a public function of that unit"))
            end;
            false -> case ((al_len(Home) > 0) andalso
                maps:is_key(Home, Mods) andalso
                (xal_tgen_mod_of(al_nth(0, al_car(Ls))) =:= Home)) of
                true -> xal_xu_links_err(al_cdr(Ls), Home, Mods, Sn);
                false -> ("link entry " ++ (al_nth(0, al_car(Ls)) ++ " is not a function of a module that unit defines"))
            end
        end
    end.

%% Ownership error of a Wave-T14 `__xa_tgen_meta` record: a module-qualified template must belong to a module its
%% unit defines, and its link list obeys `xal-xu-links-err`.
% -spec xal_xu_tgen_err(any(), xal_strset(), xal_strset()) -> any().
xal_xu_tgen_err(F, Mods, Sn) ->
    Home = xal_tgen_mod_of(al_nth(1, F)),
    case ((al_len(Home) > 0) andalso (not maps:is_key(Home, Mods))) of
        true -> "its module is not defined by that unit";
        false -> xal_xu_links_err(al_nth(4, F), Home, Mods, Sn)
    end.

%% Lowercase names of a unit's `S` signatures.
% -spec xal_xu_sig_names(xal_veclist(), xal_strset()) -> xal_strset().
xal_xu_sig_names(Sigs, Acc) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> Acc;
        false -> xal_xu_sig_names(al_cdr(Sigs), al_put(Acc, string:lowercase(al_at(al_car(Sigs), 0)), true))
    end.

%% Ownership error of one parsed Wave-T18E record of unit `idx`, or nil.
% -spec xal_xu_own_err(string(), any(), xal_strlist(), integer(), #{string() => any()}, xal_strset(), xal_strset()) -> any().
xal_xu_own_err(H, F, All, Idx, Tm, Mods, Sn) ->
    Tr = maps:get(al_nth(1, F), Tm, nil),
    case (H =:= "__xa_pimpl_meta") of
        true -> case (not ((al_nth(5, F) =:= "") orelse maps:is_key(al_nth(5, F), Mods))) of
            true -> "its owner module is not defined by that unit";
            false -> case al_truthy(xal_xu_links_err(al_nth(7, F), al_nth(5, F), Mods, Sn)) of
                true -> xal_xu_links_err(al_nth(7, F), al_nth(5, F), Mods, Sn);
                false -> case (Tr =:= nil orelse Tr =:= []) of
                    true -> "no unit publishes the trait";
                    false -> case (not al_truthy(xal_xu_tmpl_names_ok_p(al_nth(6, F), xal_xu_bimpl_pfx(al_nth(1, F), al_nth(2, F)), al_at(Tr, 1)))) of
                        true -> "a template is not a method of the trait at that impl";
                        false -> case (not al_truthy(xal_xu_some_named_p(al_nth(6, F), xal_xu_impl_names(All, al_nth(1, F), #{})))) of
                            true -> "it matches no impl record of that unit";
                            false -> nil
                        end
                    end
                end
            end
        end;
        false -> case (H =:= "__xa_pimpl_none") of
            true -> case al_truthy(xal_xu_pfx_named_p(
                maps:keys(xal_xu_impl_names(All, al_nth(1, F), #{})),
                xal_xu_bimpl_pfx(al_nth(1, F), al_nth(2, F))
            )) of
                true -> nil;
                false -> "it matches no impl record of that unit"
            end;
            false -> case ((Tr =:= nil orelse Tr =:= []) orelse (not (al_at(Tr, 0) =:= Idx))) of
                true -> "that unit does not publish the trait";
                false -> case (not al_truthy(xal_t15_member_p(al_nth(2, F), al_at(Tr, 1)))) of
                    true -> "the trait declares no such method";
                    false -> case ((H =:= "__xa_tdef_meta") andalso
                        (not (al_at(Tr, 2) =:= any)) andalso
                        (not al_truthy(xal_t15_member_p(al_nth(2, F), al_at(Tr, 2))))) of
                        true -> "the trait declares no default for that method";
                        false -> case (H =:= "__xa_tdef_meta") of
                            true -> xal_xu_links_err(al_nth(5, F), al_nth(3, F), Mods, Sn);
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Tests whether every template of a group is named `<prefix><method>` for a method of the trait.
% -spec xal_xu_tmpl_names_ok_p(any(), string(), xal_strlist()) -> boolean().
xal_xu_tmpl_names_ok_p(Ds, Pfx, Ms) ->
    case (not (is_list(Ds) andalso Ds =/= [])) of
        true -> true;
        false -> case al_truthy(begin
            Nm = string:lowercase(al_str(al_car(al_nth(1, al_car(Ds))))),
            case al_truthy(string_eq_at(Nm, 0, Pfx)) of
                true ->
                    xal_xu_zenc_member_p(al_sub(Nm, al_len(Pfx), al_len(Nm)), Ms);
                false -> nil
            end
        end) of
            true -> xal_xu_tmpl_names_ok_p(al_cdr(Ds), Pfx, Ms);
            false -> nil
        end
    end.

%% Tests whether a mangled method component is the z-encoding of a method base name of a list.
% -spec xal_xu_zenc_member_p(string(), xal_strlist()) -> boolean().
xal_xu_zenc_member_p(C, Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false -> case (xal_xu_zenc(al_car(Ms)) =:= C) of
            true -> true;
            false -> xal_xu_zenc_member_p(C, al_cdr(Ms))
        end
    end.

%% Tests whether some name of a list starts with `pfx`.
% -spec xal_xu_pfx_named_p(xal_strlist(), string()) -> boolean().
xal_xu_pfx_named_p(Ns, Pfx) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false -> case al_truthy(string_eq_at(al_car(Ns), 0, Pfx)) of
            true -> true;
            false -> xal_xu_pfx_named_p(al_cdr(Ns), Pfx)
        end
    end.

%% Every trait record of the manifest, `trait -> (vec unit-index method-base-names defaulted-base-names-or-any)`:
%% a `meta2` record lists its defaulted methods, an old-shape record does not (`any`).
% -spec xal_xu_trait_map(integer(), integer(), xal_idxvecmap(), #{string() => any()}) -> #{string() => any()}.
xal_xu_trait_map(I, N, Imap, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xal_xu_trait_map(
                al_wrap((I + 1)),
                N,
                Imap,
                xal_xu_unit_traits(al_at(maps:get(I, Imap, nil), 1), I, Acc)
            )
    end.

%% Adds one unit's trait records to a trait map.
% -spec xal_xu_unit_traits(xal_strlist(), integer(), #{string() => any()}) -> #{string() => any()}.
xal_xu_unit_traits(Ms, Idx, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false ->
            H = xal_t15_meta_head(al_car(Ms)),
            F = case ((H =:= "__xa_trait_meta") orelse (H =:= "__xa_trait_meta2")) of
                true -> xal_xu_parse(al_car(Ms));
                false -> nil
            end,
            xal_xu_unit_traits(
                al_cdr(Ms),
                Idx,
                case ((is_list(F) andalso F =/= []) andalso (xal_list_len(F) >= 5) andalso is_list(al_nth(1, F))) of
                    true ->
                        al_put(Acc, al_nth(1, F), al_vec([
                    Idx,
                    xal_xu_meth_bases(al_nth(4, F), nil),
                    case (H =:= "__xa_trait_meta2") of
                        true -> xal_xu_str_bases(al_nth(7, F), nil);
                        false -> any
                    end
                ]));
                    false -> Acc
                end
            )
    end.

%% Lowercase base names of the method tuples of a trait record.
% -spec xal_xu_meth_bases(any(), xal_strlist()) -> xal_strlist().
xal_xu_meth_bases(Ms, Acc) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ms)) andalso is_list(al_car(al_car(Ms)))) of
            true -> xal_xu_meth_bases(al_cdr(Ms), al_cons(string:lowercase(xal_xu_base(al_car(al_car(Ms)))), Acc));
            false -> xal_xu_meth_bases(al_cdr(Ms), Acc)
        end
    end.

%% Lowercase base names of a list of strings.
% -spec xal_xu_str_bases(any(), xal_strlist()) -> xal_strlist().
xal_xu_str_bases(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> case is_list(al_car(Xs)) of
            true -> xal_xu_str_bases(al_cdr(Xs), al_cons(string:lowercase(xal_xu_base(al_car(Xs))), Acc));
            false -> xal_xu_str_bases(al_cdr(Xs), Acc)
        end
    end.

%% Names of the modules a unit defines (its `__xa_mod_meta` records).
% -spec xal_xu_unit_mods(xal_strlist(), xal_strset()) -> xal_strset().
xal_xu_unit_mods(Ms, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false ->
            F = case (xal_t15_meta_head(al_car(Ms)) =:= "__xa_mod_meta") of
                true -> xal_xu_parse(al_car(Ms));
                false -> nil
            end,
            xal_xu_unit_mods(
                al_cdr(Ms),
                case ((is_list(F) andalso F =/= []) andalso is_list(al_nth(1, F))) of
                    true -> al_put(Acc, string:lowercase(al_nth(1, F)), true);
                    false -> Acc
                end
            )
    end.

%% Collects the impl targets every unit publishes (`xal-t15-impl-target`) into one list.
% -spec xal_xu_all_targets(integer(), integer(), xal_idxvecmap(), list(any())) -> list(any()).
xal_xu_all_targets(I, N, Imap, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xal_xu_all_targets(
                al_wrap((I + 1)),
                N,
                Imap,
                xal_xu_unit_targets(al_at(maps:get(I, Imap, nil), 1), I, Acc)
            )
    end.

%% Adds one unit's impl targets.
% -spec xal_xu_unit_targets(xal_strlist(), integer(), list(any())) -> list(any()).
xal_xu_unit_targets(Ms, Idx, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false ->
            Tg = xal_t15_impl_target(al_car(Ms), Idx),
            xal_xu_unit_targets(
                al_cdr(Ms),
                Idx,
                case (Tg =:= nil orelse Tg =:= []) of
                    true -> Acc;
                    false -> al_cons(Tg, Acc)
                end
            )
    end.

%% Manifest-wide Wave-T18E check, run after the Wave-T15 overlap pass: every Wave-T18E record is owned by the unit
%% that publishes it (`xal-xu-own-err`), and every transport's targets overlap no impl target (concrete or pattern,
%% transport targets included) of another unit. Returns an error string or nil.
% -spec xal_xu_check(integer(), integer(), xal_idxvecmap(), xal_strlist(), list(any()), #{string() => any()}) -> any().
xal_xu_check(I, N, Imap, Paths, Prev, Tm) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ms = al_at(maps:get(I, Imap, nil), 1),
            R = xal_xu_unit(
                Ms,
                Ms,
                I,
                Prev,
                Paths,
                Tm,
                xal_xu_unit_mods(Ms, #{}),
                xal_xu_sig_names(
                    case (al_len(maps:get(I, Imap, nil)) > 2) of
                        true -> al_at(maps:get(I, Imap, nil), 2);
                        false -> nil
                    end,
                    #{}
                )
            ),
            case al_truthy(al_car(R)) of
                true -> al_car(R);
                false -> xal_xu_check(al_wrap((I + 1)), N, Imap, Paths, al_cdr(R), Tm)
            end
    end.

%% Wave-T15 overlap pass followed by the Wave-T18E check (`xal-xif-dup-check`).
% -spec xal_xu_coherence(integer(), xal_idxvecmap(), xal_strlist()) -> any().
xal_xu_coherence(N, Imap, Paths) ->
    E = xal_t15_overlap_check(0, N, Imap, Paths, nil),
    case al_truthy(E) of
        true -> E;
        false ->
            xal_xu_check(
                0,
                N,
                Imap,
                Paths,
                xal_xu_all_targets(0, N, Imap, nil),
                xal_xu_trait_map(0, N, Imap, #{})
            )
    end.

%% Wave-T18E linker checks: well-formed transport and refusal records accepted and forged ones rejected (slot counts,
%% components, template names of another impl or trait, private links outside the owning module, a mismatched owner,
%% duplicate variables, a capitalized head); the import shape handing link lists to callers; one transport per key;
%% a transport naming no impl record of its unit or overlapping another unit's impl rejected; and COMDAT folding of
%% transported instances (equal identities fold, a differing member identity fails the link).
% -spec xal_run_self_test_xu() -> string() | nil.
xal_run_self_test_xu() ->
    Def1 = "(defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a)) (y (list a))) -> i64 (m/count x 0))",
    Stub = "(defun (m/count a) ((xs (list a)) (n i64)) -> i64 nil)",
    Lk = ("((\"m/count\" 2 0 0 nil " ++ Stub ++ "))"),
    Pm = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " (\"null\"))"),
    Tdef = "(defun (__xat_tdef_mz2ford_gt (a m/ord)) ((x a) (y a)) -> bool (> (m/cmp x y) 0))",
    Td = ("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" " ++ Tdef ++ " () (\">\"))"),
    Ok = [
        Pm,
        Td,
        "(__xa_pimpl_none \"m/ord\" \"list\" \"it calls hid\")",
        "(__xa_tdef_none \"m/ord\" \"gt\" \"it calls hid\")"
    ],
    Bad = [
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ ")"),
        ("(__xa_pimpl_meta \"m/ord\" \"LIST\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"vec\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/eq\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"q\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\") (\"a\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" () " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" () ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ " " ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" ((defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a))) -> i64)) " ++ Lk ++ " ())"),
        ("(__XA_PIMPL_META \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_tdef_meta \"m/ord\" \"lt\" \"m\" " ++ Tdef ++ " () ())"),
        ("(__xa_tdef_meta \"m/ord\" \"gt\" \"\" " ++ Tdef ++ " () ())"),
        ("(__xa_tdef_meta \"m/ord\" \"m/gt\" \"m\" " ++ Tdef ++ " () ())"),
        "(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" (defun (__xat_tdef_mz2ford_gt a) ((x a)) -> bool t) () ())",
        ("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" " ++ Tdef ++ " ((\"q/count\" 2 0 0 nil (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"not a trait\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\") (\"b\")) \"m\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m..x\" (" ++ Def1 ++ ") " ++ Lk ++ " ())"),
        "(__xa_pimpl_none \"m/ord\" \"list\" \"\")",
        "(__xa_tdef_none \"m/ord\" \"gt\")"
    ],
    Fs = xal_tgen_forms([Pm, Td], nil),
    Im = "(__xa_impl_meta \"m/ord\" \"list\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))",
    Tr = "(__xa_trait_meta \"m/ord\" \"m/ord\" \"a\" ((\"m/cmp\" ((\"x\" a) (\"y\" a)) i64 nil) (\"m/gt\" ((\"x\" a) (\"y\" a)) bool nil)))",
    Md = "(__xa_mod_meta \"m\" (\"ord\" \"cmp\" \"gt\") nil nil nil)",
    Sq = "(__xa_trait_meta2 \"m/seq\" \"Seq\" (\"c\") ((\"seq-len\" ((\"xs\" c)) i64 nil nil) (\"seq-empty\" ((\"xs\" c)) bool nil nil)) () () (\"seq-empty\"))",
    Tdl = "(__xa_tdef_meta \"m/seq\" \"seq-len\" \"m\" (defun (__xat_tdef_mz2fseq_seqz2dlen (c m/seq)) ((xs c)) -> i64 0) () ())",
    Rogue = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ " (defun (__xat_bimpl_mz2ford_list_rogue (a m/ord)) ((x (list a))) -> i64 0)) " ++ Lk ++ " ())"),
    U0 = [Tr, Md, Im, Pm, Td],
    Pubq = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" ++ Def1 ++ ") ((\"q/count\" 2 0 0 t (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())"),
    Tg = "(__xa_tgen_meta \"q/sort\" t (defun (q/sort (a m/ord)) ((xs (list a))) -> (list a) xs) () ())",
    Imv = "(__xa_impl_meta \"m/ord\" \"vec\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))",
    Paths = ["a.xao", "b.xao"],
    Inst = "xfn:__xat_impl_mz2ford_list_p_cmp",
    Gid = al_put(#{}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 41),
    O1 = xal_st_dup_obj("o11111111_", [Inst], Gid),
    O2 = xal_st_dup_obj("o22222222_", [Inst], Gid),
    O3 = xal_st_dup_obj("o33333333_", [Inst], al_put(#{}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 42)),
    case (not ((xal_xu_zenc("m/ord") =:= "mz2ford") andalso (xal_xu_zenc("zed") =:= "zzed"))) of
        true -> "Self-test failed: Wave-T18E z-encoding differs from the compiler's naming contract";
        false -> case (not (al_truthy(xal_xif_valid_meta_p(al_nth(0, Ok))) andalso
            al_truthy(xal_xif_valid_meta_p(al_nth(1, Ok))) andalso
            al_truthy(xal_xif_valid_meta_p(al_nth(2, Ok))) andalso
            al_truthy(xal_xif_valid_meta_p(al_nth(3, Ok))))) of
            true -> "Self-test failed: XIF1 rejected a well-formed Wave-T18E transport or refusal record";
            false -> case al_truthy(xal_st_any_valid_meta_p(Bad)) of
                true -> ("Self-test failed: XIF1 accepted a malformed or forged Wave-T18E record " ++ xal_xu_first_valid(Bad));
                false -> case (not ((xal_list_len(Fs) =:= 2) andalso
                    maps:is_key("m/count", xal_tgen_link_map(Fs, #{})) andalso
                    maps:is_key(">", xal_tgen_tokens(Fs, #{}, #{})) andalso
                    maps:is_key("null", xal_tgen_tokens(Fs, #{}, #{})))) of
                    true -> "Self-test failed: Wave-T18E link and free lists do not reach the caller's externs and references";
                    false -> case (not (xal_xif_meta_dup_key(Pm) =:= al_cons("pimpl", "m/ord at list"))) of
                        true -> "Self-test failed: Wave-T18E duplicate key";
                        false -> case (not al_null(xal_xu_coherence(1, al_put(#{}, 0, al_vec([nil, U0])), Paths))) of
                            true -> ("Self-test failed: records owned by their unit were rejected: " ++ al_str(xal_xu_coherence(1, al_put(#{}, 0, al_vec([nil, U0])), Paths)));
                            false -> case (not al_truthy(xal_st_has_p(
                                xal_xu_coherence(1, al_put(#{}, 0, al_vec([nil, [Tr, Md, Pm]])), Paths),
                                "matches no impl record"
                            ))) of
                                true -> "Self-test failed: a transport without an impl record of its unit was accepted";
                                false -> case (not al_truthy(xal_st_has_p(
                                    xal_xu_coherence(
                                        2,
                                        al_put(al_put(#{}, 0, al_vec([nil, [Tr, Md, Imv, Pm]])), 1, al_vec([nil, [Im]])),
                                        Paths
                                    ),
                                    "overlapping impls of trait m/ord"
                                ))) of
                                    true -> "Self-test failed: a transport overlapping another unit's impl was accepted";
                                    false -> case (not al_truthy(xal_st_has_p(
                                        xal_xu_coherence(
                                            2,
                                            al_put(al_put(#{}, 0, al_vec([nil, [Tr, Md]])), 1, al_vec([nil, [Im, Pm]])),
                                            Paths
                                        ),
                                        "owner module is not defined by that unit"
                                    ))) of
                                        true -> "Self-test failed: a transport naming another unit's module as its owner was accepted";
                                        false -> case (not al_truthy(xal_st_has_p(
                                            xal_xu_coherence(2, al_put(al_put(#{}, 0, al_vec([nil, [Tr, Md]])), 1, al_vec([nil, [Td]])), Paths),
                                            "does not publish the trait"
                                        ))) of
                                            true -> "Self-test failed: a default-method record published by a unit that does not own the trait was accepted";
                                            false -> case (not al_truthy(xal_st_has_p(
                                                xal_xu_coherence(
                                                    2,
                                                    al_put(al_put(#{}, 0, al_vec([nil, [Tr, Md]])), 1, al_vec([nil, [al_nth(3, Ok)]])),
                                                    Paths
                                                ),
                                                "does not publish the trait"
                                            ))) of
                                                true -> "Self-test failed: a default-method refusal published by a unit that does not own the trait was accepted";
                                                false -> case (not al_truthy(xal_st_has_p(
                                                    xal_xu_coherence(
                                                        2,
                                                        al_put(al_put(#{}, 0, al_vec([nil, [Tr, Md, Im]])), 1, al_vec([nil, [al_nth(2, Ok)]])),
                                                        Paths
                                                    ),
                                                    "matches no impl record"
                                                ))) of
                                                    true -> "Self-test failed: a parameterized-impl refusal published by a unit without that impl was accepted";
                                                    false -> case (not al_truthy(xal_st_has_p(
                                                        xal_xu_coherence(1, al_put(#{}, 0, al_vec([nil, [Sq, Md, Tdl]])), Paths),
                                                        "declares no default"
                                                    ))) of
                                                        true -> "Self-test failed: a default-method record for a method without a default was accepted";
                                                        false -> case (not al_truthy(xal_st_has_p(
                                                            xal_xu_coherence(1, al_put(#{}, 0, al_vec([nil, [Tr, Md, Im, Rogue]])), Paths),
                                                            "not a method of the trait"
                                                        ))) of
                                                            true -> "Self-test failed: a transport smuggling a template that is no method of the trait was accepted";
                                                            false -> case (not al_truthy(xal_st_has_p(
                                                                xal_xu_coherence(1, al_put(#{}, 0, al_vec([nil, [Tr, Md, Im, Pubq]])), Paths),
                                                                "q/count is not a public function"
                                                            ))) of
                                                                true -> "Self-test failed: a transport link entry claiming another unit's function public was accepted";
                                                                false -> case (not al_null(xal_xu_coherence(
                                                                    1,
                                                                    al_put(#{}, 0, al_vec([nil, [Tr, Md, Im, Pubq], [al_vec(["q/count", 2, ""])]])),
                                                                    Paths
                                                                ))) of
                                                                    true -> "Self-test failed: a transport link entry naming a public function of its unit was rejected";
                                                                    false -> case (not al_truthy(xal_st_has_p(
                                                                        xal_xu_coherence(1, al_put(#{}, 0, al_vec([nil, [Md, Tg]])), Paths),
                                                                        "its module is not defined by that unit"
                                                                    ))) of
                                                                        true -> "Self-test failed: a template record of a module its unit does not define was accepted";
                                                                        false -> case (not al_null(xal_check_dup_syms([al_cons(0, O1), al_cons(1, O2)]))) of
                                                                            true -> "Self-test failed: equal transported impl instances in two units were not folded";
                                                                            false -> case (not al_truthy(xal_st_has_p(xal_check_dup_syms([al_cons(0, O1), al_cons(1, O3)]), "differs between"))) of
                                                                                true -> "Self-test failed: transported impl instances with different identities were folded";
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
    end.

%% First metadata text of a list that `xal-xif-valid-meta-p` accepts, or "" (self-test diagnostics).
% -spec xal_xu_first_valid(xal_strlist()) -> string().
xal_xu_first_valid(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> "";
        false -> case al_truthy(xal_xif_valid_meta_p(al_car(Ms))) of
            true -> al_car(Ms);
            false -> xal_xu_first_valid(al_cdr(Ms))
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

