% [Alien pure view (erlang) | 6 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xao_t21a_field_name/1, xao_t21a_collect_entry/2, xao_t21a_bang_newtype_p/2, xao_t21a_validate_base/4, xao_t21a_shadow_newtype/2, xao_t21a_taint_newtype/3]).

%% Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`), or nil if invalid.
xao_t21a_field_name(F) ->
    N = xao_proper_list_len(F),
    case (N =:= 3) of
        true -> "val";
        false -> case ((N =:= 4) andalso al_truthy(xao_non_nil_sym_p(al_nth(3, F)))) of
            true -> Fn = string:lowercase(al_str(al_nth(3, F))),
            case ((al_len(Fn) =:= 0) orelse
                (Fn =:= "_") orelse
                (Fn =:= "p") orelse
                al_truthy(xao_str_has_slash(Fn))) of
                true -> nil;
                false -> Fn
            end;
            false -> nil
        end
    end.

%% Validate the syntactic shape of a `(newtype Hdr Base [field])` declaration and return `#(ok name entry)`.
% -spec xao_t21a_collect_entry(any(), any()) -> list().
xao_t21a_collect_entry(F, Seen) ->
    Fn = xao_t21a_field_name(F),
    case ((Fn =:= nil orelse Fn =:= []) orelse (not al_truthy(xao_type_hdr_valid_p(al_car(al_cdr(F)))))) of
        true -> al_vec([nil, "", nil]);
        false ->
            Hdr = al_car(al_cdr(F)),
            Name = string:lowercase(al_str(xao_type_hdr_name(Hdr))),
            Aps = xao_lower_syms_loop(xao_type_hdr_params(Hdr), nil),
            Ent = al_vec([nominal, Aps, al_nth(2, F), newtype]),
            case (al_truthy(xao_reserved_type_alias_name_p(Name)) orelse
                al_truthy(xao_str_has_slash(Name)) orelse
                maps:is_key(Name, Seen)) of
                true -> al_vec([nil, "", nil]);
                false -> al_vec([true, Name, Ent])
            end
    end.

%% True when `s` is `!<name>` naming a declared 0-arity newtype in `cur-al` (for affine newtype params like `!Buf`).
% -spec xao_t21a_bang_newtype_p(string(), any()) -> boolean().
xao_t21a_bang_newtype_p(S, CurAl) ->
    case (not (CurAl =:= nil orelse CurAl =:= [])) of
        true ->
            case (al_len(S) > 1) of
                true ->
                    case (al_at(S, 0) =:= 33) of
                        true ->
                            begin
                                Tail = al_sub(S, 1, al_len(S)),
                                case maps:is_key(Tail, CurAl) of
                                    true ->
                                        begin
                                            Ent = maps:get(Tail, CurAl, nil),
                                            ((is_tuple(Ent) andalso element(1, Ent) =:= al_vec) andalso
                                                (al_len(Ent) >= 4) andalso
                                                (al_at(Ent, 0) =:= nominal) andalso
                                                (al_at(Ent, 3) =:= newtype) andalso
                                                al_null(al_at(Ent, 1)))
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Validate a newtype's base type expression under its header's `(tpset, epset)` and `aliases` scope.
% -spec xao_t21a_validate_base(any(), any(), any(), any()) -> boolean().
xao_t21a_validate_base(Base, Tpset, Epset, Aliases) ->
    xao_type_expr_loop_eff_ctx([al_vec([Base, nil, nil, #{}, 0, nil])], Tpset, Epset, true, Aliases).

%% Record the type name and generated helpers (`make-<n>`, `<n>-p`, `<n>-<field>`, `<n>-with-<field>`) in the shadow set.
% -spec xao_t21a_shadow_newtype(any(), xao_uniq_shadow_set()) -> xao_uniq_shadow_set().
xao_t21a_shadow_newtype(F, Acc) ->
    SnSym = xao_type_hdr_name(al_car(al_cdr(F))),
    Fn = xao_t21a_field_name(F),
    case ((SnSym =:= nil orelse SnSym =:= []) orelse (Fn =:= nil orelse Fn =:= [])) of
        true -> Acc;
        false ->
            Sn = al_str(SnSym),
            M1 = xao_put_sym_type(Acc, SnSym),
            M2 = xao_put_sym_both(M1, al_sym(("make-" ++ Sn))),
            M3 = xao_put_sym_both(M2, al_sym((Sn ++ "-p"))),
            M4 = xao_put_sym_both(M3, al_sym((Sn ++ "-" ++ Fn))),
            xao_put_sym_both(M4, al_sym((Sn ++ "-with-" ++ Fn)))
    end.

%% Record fail-closed taint on `<n>-<field>` when a newtype's base resolves to `int` or `num`.
% -spec xao_t21a_taint_newtype(any(), xao_sym_any_map(), any()) -> xao_sym_any_map().
xao_t21a_taint_newtype(F, Acc, Aliases) ->
    SnSym = xao_type_hdr_name(al_car(al_cdr(F))),
    Fn = xao_t21a_field_name(F),
    case ((SnSym =:= nil orelse SnSym =:= []) orelse (Fn =:= nil orelse Fn =:= [])) of
        true -> Acc;
        false ->
            Sn = string:lowercase(al_str(SnSym)),
            Kind = xao_decl_result_taint_kind_al(al_nth(2, F), Aliases),
            case (Kind =:= nil orelse Kind =:= []) of
                true -> Acc;
                false -> xao_taints_put_sym(Acc, al_sym((Sn ++ "-" ++ Fn)), Kind)
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

