% [Alien pure view (erlang) | 7 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_xao_abi_entry_check/1, xa_xao_abi_entry_rel_ok_p/6, xa_xao_abi_entry_owners_bin/5, xa_xao_abi_entry_owners/2, xa_xao_abi_entry_obj_rels/6, xa_xao_abi_entry_rels_loop/2, xa_xao_abi_entry_verify_links/2]).

%% Vet the `abi-entry` records of one XIF1 interface text before it is parsed; the stub accepts every interface.
% -spec xa_xao_abi_entry_check(string()) -> boolean().
xa_xao_abi_entry_check(Text) ->
    true.

%% True when the relocation against worker alias `sym` in linked object `obj` (index `oi`) is a checked direct call
%% or jump backed by a matching importer record and provider descriptor, given every linked object `iobjs`, the target
%% (`is-a64`) and the alias owners `owners` (alias -> defining object index); the stub accepts it.
% -spec xa_xao_abi_entry_rel_ok_p(string(), integer(), list(), list(xal_idxobjpair()), boolean(), xal_intmap()) -> boolean().
xa_xao_abi_entry_rel_ok_p(Sym, Oi, Obj, Iobjs, IsA64, Owners) ->
    true.

%% `(vec owners err)` after recording every `__air_w_*` definition of the packed `[u32 off, u32 slen, sym]*` table
%% `bin` of object `oi` in `owners`; `err` names an alias a second object defines (no COMDAT folding), else nil.
% -spec xa_xao_abi_entry_owners_bin(string(), integer(), integer(), integer(), xal_intmap()) -> list().
xa_xao_abi_entry_owners_bin(Bin, Pos, N, Oi, Owners) ->
    case (Pos >= N) of
        true -> al_vec([Owners, nil]);
        false ->
            Slen = xal_read_u32_at(Bin, al_wrap((Pos + 4))),
            S0 = al_wrap((Pos + 8)),
            Sym = xal_read_slice_at(Bin, S0, Slen, "def sym"),
            WP = string_eq_at(Sym, 0, "__air_w_"),
            Prev = case al_truthy(WP) of
                true -> maps:get(Sym, Owners, nil);
                false -> nil
            end,
            case (not al_truthy(WP)) of
                true -> xa_xao_abi_entry_owners_bin(Bin, al_wrap((S0 + Slen)), N, Oi, Owners);
                false -> case ((not (Prev =:= nil orelse Prev =:= [])) andalso (not (Prev =:= Oi))) of
                    true -> al_vec([
                        Owners,
                        ("Link error: guard-eliding worker alias " ++ Sym ++ " is defined twice or by a foreign object")
                    ]);
                    false -> xa_xao_abi_entry_owners_bin(Bin, al_wrap((S0 + Slen)), N, Oi, al_put(Owners, Sym, Oi))
                end
            end
    end.

%% `(vec owners err)` over the global text and deferred closure definition tables of every user object of `iobjs`
%% (the objects xal-check-dup-syms walks), pinning each worker alias to its one defining object.
% -spec xa_xao_abi_entry_owners(list(xal_idxobjpair()), xal_intmap()) -> list().
xa_xao_abi_entry_owners(Iobjs, Owners) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> al_vec([Owners, nil]);
        false ->
            Oi = al_car(al_car(Iobjs)),
            Obj = al_cdr(al_car(Iobjs)),
            case (al_truthy(al_at(Obj, 2)) orelse (not al_truthy(xal_obj_has_local_pfx(al_at(Obj, 0))))) of
                true -> xa_xao_abi_entry_owners(al_cdr(Iobjs), Owners);
                false ->
                    R1 = xa_xao_abi_entry_owners_bin(al_at(Obj, 7), 0, al_len(al_at(Obj, 7)), Oi, Owners),
                    R2 = case al_truthy(al_at(R1, 1)) of
                        true -> R1;
                        false -> xa_xao_abi_entry_owners_bin(al_at(Obj, 15), 0, al_len(al_at(Obj, 15)), Oi, al_at(R1, 0))
                    end,
                    case al_truthy(al_at(R2, 1)) of
                        true -> R2;
                        false -> xa_xao_abi_entry_owners(al_cdr(Iobjs), al_at(R2, 0))
                    end
            end
    end.

%% First diagnostic for a relocation of object `obj` (index `oi`, packed relocation symbol table `rbin`) against a
%% worker alias that xa-xao-abi-entry-rel-ok-p rejects, or nil; `ctx` is `(vec iobjs is-a64 owners)`.
% -spec xa_xao_abi_entry_obj_rels(string(), integer(), integer(), integer(), list(), list()) -> any().
xa_xao_abi_entry_obj_rels(Rbin, Pos, N, Oi, Obj, Ctx) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            {values, Sym, Npos} = xal_read_str_at(Rbin, Pos),
            case (al_truthy(string_eq_at(Sym, 0, "__air_w_")) andalso
                (not al_truthy(xa_xao_abi_entry_rel_ok_p(Sym, Oi, Obj, al_at(Ctx, 0), al_at(Ctx, 1), al_at(Ctx, 2))))) of
                true -> ("Link error: relocation against guard-eliding worker alias " ++ Sym ++ " in " ++ al_str(al_at(Obj, 0)) ++ " is not a checked direct call");
                false -> xa_xao_abi_entry_obj_rels(Rbin, Npos, N, Oi, Obj, Ctx)
            end
    end.

%% First relocation diagnostic over the final packed relocation tables of the objects `xs` (fresh or decoded), or nil.
% -spec xa_xao_abi_entry_rels_loop(list(xal_idxobjpair()), list()) -> any().
xa_xao_abi_entry_rels_loop(Xs, Ctx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Obj = al_cdr(al_car(Xs)),
            Err = xa_xao_abi_entry_obj_rels(al_at(Obj, 13), 0, al_len(al_at(Obj, 13)), al_car(al_car(Xs)), Obj, Ctx),
            case al_truthy(Err) of
                true -> Err;
                false -> xa_xao_abi_entry_rels_loop(al_cdr(Xs), Ctx)
            end
    end.

%% Full `abi-entry` link check over every linked object `iobjs` for the target `is-a64`: pin each worker alias to one
%% defining object, then check every relocation against one; returns the first diagnostic or nil.
% -spec xa_xao_abi_entry_verify_links(list(xal_idxobjpair()), boolean()) -> any().
xa_xao_abi_entry_verify_links(Iobjs, IsA64) ->
    Ow = xa_xao_abi_entry_owners(Iobjs, #{}),
    case al_truthy(al_at(Ow, 1)) of
        true -> al_at(Ow, 1);
        false -> xa_xao_abi_entry_rels_loop(Iobjs, al_vec([Iobjs, IsA64, al_at(Ow, 0)]))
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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

